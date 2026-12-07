// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlybyRomanTelescope",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "FlybyCore", targets: ["FlybyCore"]),
        .executable(name: "Flyby", targets: ["Flyby"]),
    ],
    targets: [
        // Everything the app window and the screensaver share: Deep Zoom
        // manifests, tile math, and (later) the camera and the renderer.
        .target(name: "FlybyCore"),
        // A plain Mac app window running the same code, for development.
        .executableTarget(name: "Flyby", dependencies: ["FlybyCore"]),
        .testTarget(name: "FlybyCoreTests", dependencies: ["FlybyCore"]),
    ]
)
