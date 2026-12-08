import Foundation

/// A Deep Zoom (DZI) image: a pyramid of square tiles, full resolution at the
/// highest level and halving at each level below it, down to a single pixel.
public struct DeepZoomImage: Sendable, Equatable {
    public var width: Int
    public var height: Int
    public var tileSize: Int
    public var overlap: Int
    public var format: String
    /// Where the manifest lives; tiles sit beside it in `<name>_files/<level>/<col>_<row>.<format>`.
    public var manifestURL: URL

    public init(width: Int, height: Int, tileSize: Int, overlap: Int, format: String, manifestURL: URL) {
        self.width = width
        self.height = height
        self.tileSize = tileSize
        self.overlap = overlap
        self.format = format
        self.manifestURL = manifestURL
    }

    /// The highest level: the one at full resolution.
    public var maxLevel: Int {
        Int((log2(Double(max(width, height)))).rounded(.up))
    }

    /// The image's size in pixels at `level`.
    public func size(atLevel level: Int) -> (width: Int, height: Int) {
        let scale = Double(1 << (maxLevel - level))
        return (Int((Double(width) / scale).rounded(.up)), Int((Double(height) / scale).rounded(.up)))
    }

    /// How many tiles across and down at `level`.
    public func tileCount(atLevel level: Int) -> (columns: Int, rows: Int) {
        let s = size(atLevel: level)
        return ((s.width + tileSize - 1) / tileSize, (s.height + tileSize - 1) / tileSize)
    }

    public func tileURL(level: Int, column: Int, row: Int) -> URL {
        let base = manifestURL.deletingPathExtension().lastPathComponent
        return manifestURL.deletingLastPathComponent()
            .appendingPathComponent("\(base)_files")
            .appendingPathComponent("\(level)")
            .appendingPathComponent("\(column)_\(row).\(format)")
    }

    /// Parses a `.dzi` manifest.
    public static func parse(_ data: Data, manifestURL: URL) throws -> DeepZoomImage {
        let parser = ManifestParser()
        let xml = XMLParser(data: data)
        xml.delegate = parser
        guard xml.parse(), let w = parser.width, let h = parser.height, let t = parser.tileSize else {
            throw DeepZoomError.badManifest(manifestURL)
        }
        return DeepZoomImage(width: w, height: h, tileSize: t, overlap: parser.overlap ?? 0,
                             format: parser.format ?? "jpg", manifestURL: manifestURL)
    }
}

public enum DeepZoomError: Error {
    case badManifest(URL)
}

private final class ManifestParser: NSObject, XMLParserDelegate {
    var width: Int?, height: Int?, tileSize: Int?, overlap: Int?, format: String?

    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        switch element {
        case "Image":
            tileSize = attributes["TileSize"].flatMap(Int.init)
            overlap = attributes["Overlap"].flatMap(Int.init)
            format = attributes["Format"]
        case "Size":
            width = attributes["Width"].flatMap(Int.init)
            height = attributes["Height"].flatMap(Int.init)
        default:
            break
        }
    }
}

extension DeepZoomImage {
    /// Full-resolution pixels per pixel of `level`.
    public func scale(ofLevel level: Int) -> Double {
        Double(1 << (maxLevel - level))
    }

    /// The level to draw at a zoom of `zoom` image pixels per screen pixel:
    /// the coarsest level that still has at least one pixel per screen pixel.
    public func level(forZoom zoom: Double) -> Int {
        let steps = Int(floor(log2(max(zoom, 1)) + 1e-9))
        return max(0, maxLevel - steps)
    }

    /// The coarsest level that fits within `maxSize` pixels on its longer side.
    public func overviewLevel(maxSize: Int = 2048) -> Int {
        var level = maxLevel
        while level > 0 {
            let s = size(atLevel: level)
            if max(s.width, s.height) <= maxSize { break }
            level -= 1
        }
        return level
    }

    /// The pixel the tile's image starts at, in `level` pixels: a tile carries
    /// `overlap` extra pixels on every side that has a neighbour.
    public func tileOrigin(column: Int, row: Int) -> (x: Int, y: Int) {
        (column * tileSize - (column > 0 ? overlap : 0), row * tileSize - (row > 0 ? overlap : 0))
    }

    /// The part of the image a tile is responsible for, without overlap, in `level` pixels.
    public func tileInterior(level: Int, column: Int, row: Int) -> (x: Int, y: Int, width: Int, height: Int) {
        let s = size(atLevel: level)
        let x = column * tileSize, y = row * tileSize
        return (x, y, min(tileSize, s.width - x), min(tileSize, s.height - y))
    }

    /// Fetches and parses a manifest.
    public static func load(_ url: URL, session: URLSession) async throws -> DeepZoomImage {
        let (data, _) = try await session.data(from: url)
        return try parse(data, manifestURL: url)
    }
}
