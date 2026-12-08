import Foundation
import Metal
import MetalKit

/// One image on screen: its overview, its tiles and the flight across it.
final class Scene {
    let image: CatalogImage
    let seed: UInt64
    let flightSpeed: Double
    let zoomsWhilePanning: Bool
    private(set) var dzi: DeepZoomImage?
    private(set) var overview: Overview?
    private(set) var overviewTexture: MTLTexture?
    private(set) var tiles: TileStore?
    private(set) var path: FlightPath?
    private(set) var failed = false
    /// When it began showing, on the engine's clock.
    var startTime: Double?
    var flippedCreditMidway = false

    var isReady: Bool { path != nil }

    init(image: CatalogImage, seed: UInt64, flightSpeed: Double, zoomsWhilePanning: Bool = true) {
        self.image = image
        self.seed = seed
        self.flightSpeed = flightSpeed
        self.zoomsWhilePanning = zoomsWhilePanning
    }

    @MainActor
    func load(device: MTLDevice, viewport: CGSize) async {
        do {
            let session = Network.session
            let dzi = try await DeepZoomImage.load(image.manifestURL, session: session)
            let overview = try await Overview.load(dzi, session: session)
            let texture = try await MTKTextureLoader(device: device).newTexture(cgImage: overview.image, options: [
                .SRGB: false, .generateMipmaps: true, .allocateMipmaps: true,
                .textureStorageMode: MTLStorageMode.private.rawValue,
            ])
            self.dzi = dzi
            self.overview = overview
            overviewTexture = texture
            tiles = TileStore(dzi: dzi, device: device, session: session)
            plan(viewport: viewport)
        } catch {
            NSLog("Flyby: couldn't load \(image.title): \(error)")
            failed = true
        }
    }

    /// (Re)plans the flight for a screen of `viewport` pixels.
    func plan(viewport: CGSize) {
        guard let dzi, let overview, viewport.width > 0 else { return }
        var planner = FlightPlanner(imageWidth: Double(dzi.width), imageHeight: Double(dzi.height),
                                    mask: overview.mask, maskScale: overview.scale,
                                    viewportWidth: viewport.width, viewportHeight: viewport.height)
        planner.zoomsWhilePanning = zoomsWhilePanning
        path = FlightPath(planner: planner, seed: seed, speed: flightSpeed)
        if path == nil { failed = true }
    }

    func pose(at sceneTime: Double) -> Pose? { path?.pose(at: sceneTime) }

    /// The tiles at `level` that cover the screen at `pose`, nearest the centre first.
    func visibleTiles(at pose: Pose, level: Int, pad: Double = 1) -> [TileStore.Key] {
        guard let dzi, let planner = path?.planner else { return [] }
        let r = planner.viewRect(pose, pad: pad)
        let s = dzi.scale(ofLevel: level) * Double(dzi.tileSize)
        let (columns, rows) = dzi.tileCount(atLevel: level)
        let c0 = max(0, Int(floor(r.x0 / s))), c1 = min(columns - 1, Int(floor((r.x1 - 1e-6) / s)))
        let r0 = max(0, Int(floor(r.y0 / s))), r1 = min(rows - 1, Int(floor((r.y1 - 1e-6) / s)))
        guard c0 <= c1, r0 <= r1 else { return [] }
        var keys: [TileStore.Key] = []
        for c in c0...c1 { for row in r0...r1 { keys.append(.init(level: level, column: c, row: row)) } }
        let cx = pose.x / s - 0.5, cy = pose.y / s - 0.5
        return keys.sorted { hypot(Double($0.column) - cx, Double($0.row) - cy) < hypot(Double($1.column) - cx, Double($1.row) - cy) }
    }

    /// Asks for what the screen needs now, then what it will need in a few seconds.
    func requestTiles(at sceneTime: Double) {
        guard let dzi, let tiles, let now = pose(at: sceneTime), let soon = pose(at: sceneTime + 6) else { return }
        let level = dzi.level(forZoom: now.zoom)
        let visible = visibleTiles(at: now, level: level)
        var wanted: [TileStore.Key] = []
        // At first, when most of the screen is missing, fill it in coarsely first.
        let loaded = visible.filter { tiles.has($0) }.count
        if loaded * 2 < visible.count, level - 2 > (overview?.level ?? 0) {
            wanted += visibleTiles(at: now, level: level - 2)
        }
        wanted += visible
        wanted += visibleTiles(at: soon, level: dzi.level(forZoom: soon.zoom), pad: 1.1)
        tiles.request(wanted)
        tiles.touch(wanted)
    }

    func draw(at sceneTime: Double, viewport: CGSize, renderer: Renderer, encoder: MTLRenderCommandEncoder) {
        guard let dzi, let overview, let overviewTexture, let tiles, let pose = pose(at: sceneTime) else { return }
        tiles.beginFrame()
        let center = SIMD2<Float>(Float(pose.x), Float(pose.y))
        let size = SIMD2<Float>(Float(viewport.width), Float(viewport.height))
        let zoom = Float(pose.zoom)
        func quad(_ rect: SIMD4<Float>, _ uv: SIMD4<Float>) -> Renderer.Quad {
            .init(rect: rect, uv: uv, center: center, viewport: size, zoom: zoom, alpha: 1)
        }
        let s = Float(overview.scale)
        renderer.draw(overviewTexture,
                      quad: quad([0, 0, Float(overview.width) * s, Float(overview.height) * s], [0, 0, 1, 1]),
                      blended: false, in: encoder)
        // Finer levels on top of coarser ones, so whatever has arrived shows
        // its best and nothing is ever blank. One level finer than needed is
        // drawn too, so zooming out doesn't blur while the coarser tiles load.
        let target = dzi.level(forZoom: pose.zoom)
        guard overview.level < dzi.maxLevel else { return }
        for level in (overview.level + 1)...min(target + 1, dzi.maxLevel) {
            let ls = Float(dzi.scale(ofLevel: level))
            for key in visibleTiles(at: pose, level: level) {
                guard let texture = tiles.texture(key) else { continue }
                let i = dzi.tileInterior(level: level, column: key.column, row: key.row)
                let o = dzi.tileOrigin(column: key.column, row: key.row)
                let tw = Float(texture.width), th = Float(texture.height)
                renderer.draw(texture, quad: quad(
                    [Float(i.x) * ls, Float(i.y) * ls, Float(i.width) * ls, Float(i.height) * ls],
                    [Float(i.x - o.x) / tw, Float(i.y - o.y) / th, Float(i.width) / tw, Float(i.height) / th]),
                    blended: false, in: encoder)
            }
        }
    }

    func debugLine(at sceneTime: Double) -> String {
        guard let dzi, let tiles, let pose = pose(at: sceneTime) else { return image.title }
        let level = dzi.level(forZoom: pose.zoom)
        let visible = visibleTiles(at: pose, level: level)
        let loaded = visible.filter { tiles.has($0) }.count
        return String(format: "%@ t=%.0fs  x=%.0f y=%.0f zoom=%.2f  level %d/%d  on screen %d/%d  cached %d  loading %d",
                      image.title, sceneTime, pose.x, pose.y, pose.zoom, level, dzi.maxLevel,
                      loaded, visible.count, tiles.cachedCount, tiles.inflightCount)
    }
}
