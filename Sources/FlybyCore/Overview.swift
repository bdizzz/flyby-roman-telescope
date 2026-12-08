import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A whole image at a small level (about 2K across), assembled from its tiles:
/// drawn underneath everything so the screen is never blank, and the source
/// of the data mask.
public struct Overview: @unchecked Sendable {
    public let level: Int
    /// Full-resolution pixels per overview pixel.
    public let scale: Double
    public let width: Int
    public let height: Int
    /// 8-bit RGBA, premultiplied, rows top to bottom.
    public let rgba: [UInt8]
    public let image: CGImage

    public var mask: DataMask {
        DataMask(width: width, height: height, rgba: rgba, bytesPerRow: width * 4)
    }

    public static func load(_ dzi: DeepZoomImage, session: URLSession, maxSize: Int = 2048) async throws -> Overview {
        let level = dzi.overviewLevel(maxSize: maxSize)
        let (columns, rows) = dzi.tileCount(atLevel: level)
        let tiles = try await withThrowingTaskGroup(of: (Int, Int, Data).self) { group in
            for c in 0..<columns {
                for r in 0..<rows {
                    group.addTask {
                        let (data, _) = try await session.data(from: dzi.tileURL(level: level, column: c, row: r))
                        return (c, r, data)
                    }
                }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }
        let (w, h) = dzi.size(atLevel: level)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw DeepZoomError.badManifest(dzi.manifestURL)
        }
        for (c, r, data) in tiles {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let tile = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
            let o = dzi.tileOrigin(column: c, row: r)
            // Core Graphics counts y from the bottom.
            ctx.draw(tile, in: CGRect(x: o.x, y: h - o.y - tile.height, width: tile.width, height: tile.height))
        }
        let bytes = UnsafeBufferPointer(start: ctx.data!.assumingMemoryBound(to: UInt8.self), count: w * h * 4)
        return Overview(level: level, scale: dzi.scale(ofLevel: level), width: w, height: h,
                        rgba: Array(bytes), image: ctx.makeImage()!)
    }

    /// The overview with its empty pixels tinted red, for checking the mask by eye.
    public func maskPreview() -> CGImage {
        var out = rgba
        let map = mask.emptyMap
        for p in 0..<(width * height) where map[p] == 1 {
            out[p * 4] = 200; out[p * 4 + 1] = 0; out[p * 4 + 2] = 0; out[p * 4 + 3] = 255
        }
        let ctx = CGContext(data: &out, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return ctx.makeImage()!
    }
}

public func writePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}
