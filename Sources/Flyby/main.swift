import AppKit
import FlybyCore

// The development window: the screensaver in an ordinary window.
//
//   swift run Flyby [--scene SECONDS] [--dissolve SECONDS] [--time-scale X] [--flight-speed X]
//                   [--clock] [--no-zoom] [--keep-images] [--image N] [--seed N] [--size WxH] [--fullscreen] [--debug]
//                   [--snapshot PATH-with-%t.png --at T1,T2,...]
//
// Keys: N skips to the next image, F toggles full screen, Esc or Q quits.

var options = FlybyView.Options()
var size = NSSize(width: 1280, height: 720)
var fullscreen = false
var args = CommandLine.arguments.dropFirst()
func value() -> String { args.isEmpty ? "" : args.removeFirst() }
while let arg = args.first {
    args.removeFirst()
    switch arg {
    case "--scene": options.sceneDuration = Double(value()) ?? options.sceneDuration
    case "--dissolve": options.dissolveDuration = Double(value()) ?? options.dissolveDuration
    case "--time-scale": options.timeScale = Double(value()) ?? 1
    case "--flight-speed": options.flightSpeed = Double(value()) ?? 1
    case "--clock": options.showsClock = true
    case "--no-zoom": options.zoomsWhilePanning = false
    case "--keep-images": options.keepsImages = true
    case "--image": options.startIndex = Int(value())
    case "--seed": options.seed = UInt64(value()) ?? options.seed
    case "--debug": options.debug = true
    case "--fullscreen": fullscreen = true
    case "--size":
        let parts = value().split(separator: "x").compactMap { Double($0) }
        if parts.count == 2 { size = NSSize(width: parts[0], height: parts[1]) }
    case "--snapshot": options.snapshotPath = value()
    case "--at": options.snapshotTimes = value().split(separator: ",").compactMap { Double($0) }
    default:
        print("Unknown option \(arg)")
        exit(2)
    }
}
if options.snapshotPath != nil, options.snapshotTimes.isEmpty { options.snapshotTimes = [20] }
options.onSnapshotsDone = { NSApp.terminate(nil) }
print("Seed \(options.seed)")
// Keep App Nap from slowing a snapshot run that nobody's looking at.
let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical],
                                                     reason: "Flyby is running")

final class Window: NSWindow {
    var flyby: FlybyView?
    override func keyDown(with event: NSEvent) {
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "n": flyby?.skip()
        case "f": toggleFullScreen(nil)
        case "q", "\u{1b}": NSApp.terminate(nil)
        default: super.keyDown(with: event)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
let window = Window(contentRect: NSRect(origin: .zero, size: size),
                    styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
window.title = "Flyby: Roman Telescope"
window.backgroundColor = .black
window.collectionBehavior = [.fullScreenPrimary]
let flyby = try FlybyView(frame: NSRect(origin: .zero, size: size), options: options)
window.contentView = flyby
window.flyby = flyby
window.center()
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(flyby)
if fullscreen { window.toggleFullScreen(nil) }
app.activate(ignoringOtherApps: true)
app.run()
