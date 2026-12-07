import FlybyCore
import Foundation

// Placeholder until the prototype window lands: prints a manifest's pyramid.
let url = URL(string: CommandLine.arguments.dropFirst().first
    ?? "https://stsci-opo.org/STScI-01M8S7KHFSSGZG3Y26GBBRKDS8/manifest.dzi")!
let (data, _) = try await URLSession.shared.data(from: url)
let image = try DeepZoomImage.parse(data, manifestURL: url)
print("\(image.width) × \(image.height), \(image.maxLevel + 1) levels, \(image.tileSize)px \(image.format) tiles")
