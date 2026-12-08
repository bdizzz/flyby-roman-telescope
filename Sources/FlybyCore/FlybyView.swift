import AppKit
import Metal
import MetalKit

/// The whole screensaver in one view: the app window and the `.saver`
/// bundle both just show one of these.
public final class FlybyView: NSView, MTKViewDelegate {
    public struct Options {
        /// Seconds on each image before dissolving to the next.
        public var sceneDuration = 180.0
        public var dissolveDuration = 4.0
        /// Runs the clock faster, for checking flights quickly.
        public var timeScale = 1.0
        /// Flies faster or slower than the calm default.
        public var flightSpeed = 1.0
        /// Shows the time in the bottom corner opposite the credit.
        public var showsClock = false
        /// Off: each image keeps one scale for its whole flight and only pans.
        public var zoomsWhilePanning = true
        /// Saves every downloaded tile for good, so nothing downloads twice.
        public var keepsImages = false
        /// Which catalog image to start on; random when nil.
        public var startIndex: Int?
        public var seed = UInt64.random(in: 1...UInt64.max)
        /// Prints what's on screen and the tile counts every second.
        public var debug = false
        /// Saves the screen as PNGs at these times (seconds on the clock).
        public var snapshotPath: String?
        public var snapshotTimes: [Double] = []
        public var onSnapshotsDone: (() -> Void)?

        public init() {}
    }

    private let options: Options
    private let mtkView: MTKView
    private let renderer: Renderer
    private let credit = CreditView(frame: .zero)
    private var order: [CatalogImage]
    private var orderIndex = 0
    private var rng: SplitMix64

    private var current: Scene?
    private var next: Scene?
    private var isFirstScene = true
    private var dissolveStart: Double?
    private var sceneA: MTLTexture?
    private var sceneB: MTLTexture?
    private let clockStart = CACurrentMediaTime()
    private var lastDebug = 0.0
    private var pendingSnapshots: [Double]
    private var snapshotTimer: Timer?

    public init(frame: NSRect, options: Options = Options()) throws {
        self.options = options
        Network.keepsImages = options.keepsImages
        guard let device = MTLCreateSystemDefaultDevice() else { throw NSError(domain: "Flyby", code: 1) }
        mtkView = MTKView(frame: frame, device: device)
        mtkView.colorPixelFormat = .bgra8Unorm
        mtkView.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        mtkView.framebufferOnly = options.snapshotTimes.isEmpty
        mtkView.preferredFramesPerSecond = 60
        renderer = try Renderer(device: device, pixelFormat: mtkView.colorPixelFormat)
        rng = SplitMix64(seed: options.seed)
        var images = Catalog.images.shuffled(using: &rng)
        if let start = options.startIndex, Catalog.images.indices.contains(start) {
            images.removeAll { $0 == Catalog.images[start] }
            images.insert(Catalog.images[start], at: 0)
        }
        order = images
        pendingSnapshots = options.snapshotTimes.sorted()
        super.init(frame: frame)
        mtkView.autoresizingMask = [.width, .height]
        mtkView.delegate = self
        addSubview(mtkView)
        if !options.snapshotTimes.isEmpty {
            // Snapshots drive their own frames: the display's refresh, which
            // normally paces drawing, stops while the display sleeps.
            mtkView.isPaused = true
            mtkView.enableSetNeedsDisplay = false
            snapshotTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
                self?.mtkView.draw()
            }
        }
        credit.frame = bounds
        credit.showsClock = options.showsClock
        credit.autoresizingMask = [.width, .height]
        addSubview(credit)
    }

    required init?(coder: NSCoder) { fatalError() }

    private var time: Double { (CACurrentMediaTime() - clockStart) * options.timeScale }
    private var viewport: CGSize { mtkView.drawableSize }

    private func makeScene() -> Scene {
        let image = order[orderIndex % order.count]
        orderIndex += 1
        let scene = Scene(image: image, seed: rng.next(), flightSpeed: options.flightSpeed,
                          zoomsWhilePanning: options.zoomsWhilePanning)
        let device = renderer.device, viewport = viewport
        Task { @MainActor in await scene.load(device: device, viewport: viewport) }
        return scene
    }

    /// Stops drawing (and so fetching tiles) until resumed.
    public var isPaused: Bool {
        get { mtkView.isPaused }
        set { mtkView.isPaused = newValue }
    }

    /// Ends the current image now (the next one dissolves in once it's ready).
    public func skip() {
        guard let current, let start = current.startTime, dissolveStart == nil else { return }
        current.startTime = min(start, time - options.sceneDuration)
    }

    // MARK: - MTKViewDelegate

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        sceneA = nil
        sceneB = nil
        current?.plan(viewport: size)
        next?.plan(viewport: size)
    }

    public func draw(in view: MTKView) {
        let t = time
        advance(t)
        credit.update(time: t)
        render(t)
        if options.debug, t - lastDebug >= options.timeScale, let current, let start = current.startTime {
            lastDebug = t
            print(current.debugLine(at: t - start))
        }
    }

    private func advance(_ t: Double) {
        if current == nil || current!.failed { current = makeScene() }
        guard let current, current.isReady else { return }
        if current.startTime == nil {
            current.startTime = t
            credit.show(current.image, flip: false, at: t)
        }
        let sceneTime = t - current.startTime!
        if next == nil || next!.failed, sceneTime > options.sceneDuration - 45 { next = makeScene() }
        if !current.flippedCreditMidway, sceneTime > options.sceneDuration / 2 {
            current.flippedCreditMidway = true
            credit.flipSide(at: t)
        }
        if dissolveStart == nil, let next, next.isReady, sceneTime >= options.sceneDuration {
            dissolveStart = t
            next.startTime = t
            credit.show(next.image, flip: true, at: t)
        }
        if let d = dissolveStart, t - d >= options.dissolveDuration {
            self.current = next
            self.next = nil
            isFirstScene = false
            dissolveStart = nil
        }
        current.requestTiles(at: t - current.startTime!)
        if let next, next.isReady { next.requestTiles(at: t - (next.startTime ?? t)) }
    }

    private func offscreen(_ texture: inout MTLTexture?) -> MTLTexture {
        let size = viewport
        if let t = texture, t.width == Int(size.width), t.height == Int(size.height) { return t }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: mtkView.colorPixelFormat,
                                                         width: Int(size.width), height: Int(size.height), mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        texture = renderer.device.makeTexture(descriptor: d)
        return texture!
    }

    private func render(_ t: Double) {
        guard let drawable = mtkView.currentDrawable, let pass = mtkView.currentRenderPassDescriptor,
              let commands = renderer.queue.makeCommandBuffer() else { return }
        let size = viewport

        func drawScene(_ scene: Scene, into target: MTLRenderPassDescriptor) {
            let encoder = commands.makeRenderCommandEncoder(descriptor: target)!
            scene.draw(at: t - (scene.startTime ?? t), viewport: size, renderer: renderer, encoder: encoder)
            encoder.endEncoding()
        }

        // While dissolving, each image is drawn whole off screen and the two are
        // blended. The very first image fades in from black the same way.
        var layers: [(Scene, Float)] = []
        if let d = dissolveStart, let current, let next {
            let p = Float(min(1, (t - d) / options.dissolveDuration))
            layers = [(current, 1), (next, p * p * (3 - 2 * p))]
        } else if let current, let start = current.startTime, isFirstScene, t - start < options.dissolveDuration {
            let p = Float((t - start) / options.dissolveDuration)
            layers = [(current, p * p * (3 - 2 * p))]
        }
        if !layers.isEmpty {
            var textures: [MTLTexture] = []
            for (i, (scene, _)) in layers.enumerated() {
                let texture = i == 0 ? offscreen(&sceneA) : offscreen(&sceneB)
                let p = MTLRenderPassDescriptor()
                p.colorAttachments[0].texture = texture
                p.colorAttachments[0].loadAction = .clear
                p.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
                p.colorAttachments[0].storeAction = .store
                drawScene(scene, into: p)
                textures.append(texture)
            }
            let encoder = commands.makeRenderCommandEncoder(descriptor: pass)!
            let w = Float(size.width), h = Float(size.height)
            for (texture, (_, alpha)) in zip(textures, layers) {
                let q = Renderer.Quad(rect: [0, 0, w, h], uv: [0, 0, 1, 1], center: [w / 2, h / 2],
                                      viewport: [w, h], zoom: 1, alpha: alpha)
                renderer.draw(texture, quad: q, blended: true, in: encoder)
            }
            encoder.endEncoding()
        } else if let current, current.startTime != nil {
            drawScene(current, into: pass)
        } else {
            commands.makeRenderCommandEncoder(descriptor: pass)!.endEncoding()
        }

        if let next = pendingSnapshots.first, t >= next {
            pendingSnapshots.removeFirst()
            snapshot(drawable.texture, commands: commands, time: next)
        }
        commands.present(drawable)
        commands.commit()
    }

    // MARK: - Snapshots

    private func snapshot(_ texture: MTLTexture, commands: MTLCommandBuffer, time: Double) {
        guard let path = options.snapshotPath else { return }
        let w = texture.width, h = texture.height
        guard let buffer = renderer.device.makeBuffer(length: w * h * 4, options: .storageModeShared),
              let blit = commands.makeBlitCommandEncoder() else { return }
        blit.copy(from: texture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(),
                  sourceSize: MTLSize(width: w, height: h, depth: 1), to: buffer,
                  destinationOffset: 0, destinationBytesPerRow: w * 4, destinationBytesPerImage: w * h * 4)
        blit.endEncoding()
        let scale = window?.backingScaleFactor ?? 2
        let remaining = pendingSnapshots.count
        commands.addCompletedHandler { [weak self] _ in
            DispatchQueue.main.async {
                guard let self,
                      let ctx = CGContext(data: buffer.contents(), width: w, height: h, bitsPerComponent: 8,
                                          bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
                                              | CGBitmapInfo.byteOrder32Little.rawValue) else { return }
                self.credit.render(into: ctx, scale: scale)
                let url = URL(fileURLWithPath: path.replacingOccurrences(of: "%t", with: String(format: "%04.0f", time)))
                writePNG(ctx.makeImage()!, to: url)
                print("Saved \(url.path)")
                if remaining == 0 { self.options.onSnapshotsDone?() }
            }
        }
    }

    public override var acceptsFirstResponder: Bool { true }
}
