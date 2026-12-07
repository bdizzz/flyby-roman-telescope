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
