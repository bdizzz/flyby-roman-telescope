import AppKit
import FlybyCore
import ScreenSaver

/// What System Settings loads: a ScreenSaverView holding one FlybyView,
/// plus the Options sheet.
@objc(FlybySaverView)
public final class FlybySaverView: ScreenSaverView {
    private var flyby: FlybyView?
    private lazy var settings = Settings(bundle: Bundle(for: FlybySaverView.self))
    private var optionsSheet: OptionsSheet?

    public override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        // The view draws itself (Metal), so the host needn't call animateOneFrame.
        animationTimeInterval = 1
        // Since macOS 14 the host process often isn't told to stop, and the
        // saver would keep flying (and downloading) behind the desktop.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(willStop), name: .init("com.apple.screensaver.willstop"), object: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    deinit { DistributedNotificationCenter.default().removeObserver(self) }

    public override func startAnimation() {
        super.startAnimation()
        if flyby == nil {
            var options = FlybyView.Options()
            options.showsClock = settings.showsClock
            options.zoomsWhilePanning = settings.zoomsWhilePanning
            options.keepsImages = settings.keepsImages
            flyby = try? FlybyView(frame: bounds, options: options)
            if let flyby {
                flyby.autoresizingMask = [.width, .height]
                addSubview(flyby)
            }
        }
        flyby?.isPaused = false
    }

    public override func stopAnimation() {
        super.stopAnimation()
        flyby?.isPaused = true
    }

    @objc private func willStop() {
        // A fresh start next time, with any changed options.
        flyby?.isPaused = true
        flyby?.removeFromSuperview()
        flyby = nil
    }

    public override func animateOneFrame() {}

    public override var hasConfigureSheet: Bool { true }

    public override var configureSheet: NSWindow? {
        let sheet = OptionsSheet(settings: settings)
        optionsSheet = sheet
        return sheet.window
    }
}

/// The Options, kept where screensavers keep theirs.
struct Settings {
    private let defaults: UserDefaults

    init(bundle: Bundle) {
        defaults = ScreenSaverDefaults(forModuleWithName: bundle.bundleIdentifier ?? "co.bryon.flyby-roman-telescope")
            ?? .standard
        defaults.register(defaults: ["showsClock": false, "zoomsWhilePanning": true, "keepsImages": false])
    }

    var showsClock: Bool {
        get { defaults.bool(forKey: "showsClock") }
        nonmutating set { defaults.set(newValue, forKey: "showsClock"); defaults.synchronize() }
    }

    var zoomsWhilePanning: Bool {
        get { defaults.bool(forKey: "zoomsWhilePanning") }
        nonmutating set { defaults.set(newValue, forKey: "zoomsWhilePanning"); defaults.synchronize() }
    }

    var keepsImages: Bool {
        get { defaults.bool(forKey: "keepsImages") }
        nonmutating set { defaults.set(newValue, forKey: "keepsImages"); defaults.synchronize() }
    }
}

/// The checkboxes, Cancel and OK. Changes apply the next time the saver starts.
final class OptionsSheet: NSObject {
    let window: NSWindow
    private let settings: Settings
    private let clock: NSButton
    private let zoom: NSButton
    private let keep: NSButton
    private let saved = NSTextField(labelWithString: "Saved now: …")

    init(settings: Settings) {
        self.settings = settings
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 200),
                          styleMask: [.titled], backing: .buffered, defer: false)
        clock = NSButton(checkboxWithTitle: "Show clock", target: nil, action: nil)
        zoom = NSButton(checkboxWithTitle: "Zoom while panning", target: nil, action: nil)
        keep = NSButton(checkboxWithTitle: "Keep downloaded images", target: nil, action: nil)
        super.init()
        clock.state = settings.showsClock ? .on : .off
        zoom.state = settings.zoomsWhilePanning ? .on : .off
        keep.state = settings.keepsImages ? .on : .off

        let about = NSTextField(wrappingLabelWithString: """
            Saves the images as they're shown, so nothing downloads twice. This takes \
            about 1 GB per hour of screensaver at first, growing more slowly as it \
            revisits places, up to about 13 GB once it has covered every part of all six. \
            Off, it keeps only the most recent 2 GB. Turning it off deletes the saved images.
            """)
        for label in [about, saved] {
            label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            label.textColor = .secondaryLabelColor
            label.preferredMaxLayoutWidth = 300
        }
        about.setContentCompressionResistancePriority(.required, for: .vertical)
        DispatchQueue.global(qos: .userInitiated).async { [saved] in
            let bytes = Network.savedImagesSize()
            let text = bytes == 0 ? "Nothing saved yet."
                : "Saved now: \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))"
            DispatchQueue.main.async { saved.stringValue = text }
        }

        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancel))
        cancel.keyEquivalent = "\u{1b}"
        let ok = NSButton(title: "OK", target: self, action: #selector(save))
        ok.keyEquivalent = "\r"
        let buttons = NSStackView()
        buttons.setViews([cancel, ok], in: .trailing)
        let stack = NSStackView(views: [clock, zoom, keep, about, saved, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stack.setCustomSpacing(4, after: keep)
        stack.setCustomSpacing(4, after: about)
        stack.setCustomSpacing(20, after: saved)
        about.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: 38).isActive = true
        saved.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: 38).isActive = true
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = window.contentView!
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            buttons.trailingAnchor.constraint(equalTo: stack.trailingAnchor, constant: -20),
            about.trailingAnchor.constraint(lessThanOrEqualTo: stack.trailingAnchor, constant: -20),
        ])
        window.setContentSize(NSSize(width: 360, height: stack.fittingSize.height))
    }

    @objc private func save() {
        settings.showsClock = clock.state == .on
        settings.zoomsWhilePanning = zoom.state == .on
        let keeps = keep.state == .on
        if keeps != settings.keepsImages {
            // Kept images replace the 2 GB cache; turning them off frees their space.
            if keeps { Network.clearCache() } else { Network.deleteSavedImages() }
        }
        settings.keepsImages = keeps
        close()
    }

    @objc private func cancel() { close() }

    private func close() {
        if let parent = window.sheetParent { parent.endSheet(window) } else { window.close() }
    }
}
