// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlybyRomanTelescope",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "FlybyCore", targets: ["FlybyCore"]),
        .executable(name: "Flyby", targets: ["Flyby"]),
        // The screensaver's code; scripts/build-saver.sh wraps it in a .saver bundle.
        .library(name: "FlybySaver", type: .dynamic, targets: ["FlybySaver"]),
    ],
    targets: [
        // Everything the app window and the screensaver share: Deep Zoom
        // manifests, tile math, and (later) the camera and the renderer.
        .target(name: "FlybyCore"),
        // A plain Mac app window running the same code, for development.
        .executableTarget(name: "Flyby", dependencies: ["FlybyCore"]),
        // The ScreenSaverView that System Settings loads, and its Options sheet.
        .target(name: "FlybySaver", dependencies: ["FlybyCore"]),
        .testTarget(name: "FlybyCoreTests", dependencies: ["FlybyCore"]),
    ],
    // AppKit and Metal code reads more simply without Swift 6's strict
    // concurrency checks; everything that touches them runs on the main thread.
    swiftLanguageModes: [.v5]
)
