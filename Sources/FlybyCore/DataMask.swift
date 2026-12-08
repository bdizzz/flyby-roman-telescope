import Foundation

/// Where an image has data, from a small overview of it. The mosaics sit on a
/// black canvas with ragged edges and gaps; those pixels are "empty". Summed-area tables answer "how much of this rectangle is empty?"
/// and "how busy is it?" in constant time.
public struct DataMask: Sendable {
    public let width: Int
    public let height: Int
    private var empty: [Int32]    // summed-area table, (width+1) × (height+1)
    private var lum: [Double]
    private var lum2: [Double]

    /// Which mask pixels count as empty, row by row (1 = empty), for previews.
    public let emptyMap: [UInt8]

    /// `rgba` is 8-bit RGBA, rows top to bottom. The empty canvas is solid
    /// black (or transparent), while dark sky is speckled with noise and faint
    /// stars, even where it is nearly black. So a pixel is empty only inside a
    /// solid block of near-black: near-black pixels are shrunk by `radius`
    /// (dropping the speckles) and grown back (restoring the canvas's edges).
    public init(width: Int, height: Int, rgba: [UInt8], bytesPerRow: Int,
                threshold: UInt8 = 2, radius: Int = 2) {
        self.width = width
        self.height = height
        var dark = [UInt8](repeating: 0, count: width * height)
        var luminance = [Double](repeating: 0, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                let i = y * bytesPerRow + x * 4
                let r = rgba[i], g = rgba[i + 1], b = rgba[i + 2], a = rgba[i + 3]
                dark[y * width + x] = (a < 128 || max(r, max(g, b)) <= threshold) ? 1 : 0
                luminance[y * width + x] = (0.2126 * Double(r) + 0.7152 * Double(g) + 0.0722 * Double(b)) / 255
            }
        }
        let side = 2 * radius + 1
        // Shrink: dark only if the whole block around it is dark (beyond the edge counts as dark).
        let darkTable = DataMask.table(dark, width, height)
        var core = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                let n = DataMask.boxSum(darkTable, width, height, x - radius, y - radius, x + radius + 1, y + radius + 1)
                let outside = side * side - DataMask.clippedArea(width, height, x - radius, y - radius, x + radius + 1, y + radius + 1)
                core[y * width + x] = (n + outside == side * side) ? 1 : 0
            }
        }
        // Grow back: empty if any core pixel is within the block.
        let coreTable = DataMask.table(core, width, height)
        var map = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                map[y * width + x] = DataMask.boxSum(coreTable, width, height, x - radius, y - radius,
                                                     x + radius + 1, y + radius + 1) > 0 ? 1 : 0
            }
        }
        emptyMap = map
        empty = DataMask.table(map, width, height).map { Int32($0) }
        let w1 = width + 1
        lum = [Double](repeating: 0, count: w1 * (height + 1))
        lum2 = [Double](repeating: 0, count: w1 * (height + 1))
        for y in 0..<height {
            var rowLum = 0.0, rowLum2 = 0.0
            for x in 0..<width {
                let l = luminance[y * width + x]
                rowLum += l
                rowLum2 += l * l
                lum[(y + 1) * w1 + x + 1] = lum[y * w1 + x + 1] + rowLum
                lum2[(y + 1) * w1 + x + 1] = lum2[y * w1 + x + 1] + rowLum2
            }
        }
    }

    private static func table(_ bits: [UInt8], _ width: Int, _ height: Int) -> [Int] {
        let w1 = width + 1
        var t = [Int](repeating: 0, count: w1 * (height + 1))
        for y in 0..<height {
            var row = 0
            for x in 0..<width {
                row += Int(bits[y * width + x])
                t[(y + 1) * w1 + x + 1] = t[y * w1 + x + 1] + row
            }
        }
        return t
    }

    private static func clippedArea(_ width: Int, _ height: Int, _ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> Int {
        max(0, min(x1, width) - max(x0, 0)) * max(0, min(y1, height) - max(y0, 0))
    }

    private static func boxSum(_ t: [Int], _ width: Int, _ height: Int, _ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> Int {
        let ax0 = min(max(x0, 0), width), ax1 = min(max(x1, 0), width)
        let ay0 = min(max(y0, 0), height), ay1 = min(max(y1, 0), height)
        let w1 = width + 1
        return t[ay1 * w1 + ax1] - t[ay0 * w1 + ax1] - t[ay1 * w1 + ax0] + t[ay0 * w1 + ax0]
    }

    private func sum<T: Numeric>(_ t: [T], _ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> T {
        let w1 = width + 1
        return t[y1 * w1 + x1] - t[y0 * w1 + x1] - t[y1 * w1 + x0] + t[y0 * w1 + x0]
    }

    /// Covers the rectangle (in mask pixels) with whole pixels; parts outside the mask count as empty.
    private func cells(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double)
        -> (total: Int, ix0: Int, iy0: Int, ix1: Int, iy1: Int) {
        let fx0 = Int(floor(x0)), fy0 = Int(floor(y0)), fx1 = Int(ceil(x1)), fy1 = Int(ceil(y1))
        let total = max(0, fx1 - fx0) * max(0, fy1 - fy0)
        let ix0 = min(max(fx0, 0), width), ix1 = min(max(fx1, 0), width)
        let iy0 = min(max(fy0, 0), height), iy1 = min(max(fy1, 0), height)
        return (total, ix0, iy0, ix1, iy1)
    }

    /// The share of the rectangle, in mask pixels, with no data. Outside the image counts as empty.
    public func emptyFraction(x0: Double, y0: Double, x1: Double, y1: Double) -> Double {
        let c = cells(x0, y0, x1, y1)
        guard c.total > 0 else { return 1 }
        let inside = (c.ix1 - c.ix0) * (c.iy1 - c.iy0)
        let emptyInside = inside > 0 ? Int(sum(empty, c.ix0, c.iy0, c.ix1, c.iy1)) : 0
        return Double(c.total - inside + emptyInside) / Double(c.total)
    }

    /// How busy the rectangle is: the spread of brightness plus a little of
    /// its mean, so nebulae and star clouds beat flat dark sky.
    public func interest(x0: Double, y0: Double, x1: Double, y1: Double) -> Double {
        let c = cells(x0, y0, x1, y1)
        let n = Double((c.ix1 - c.ix0) * (c.iy1 - c.iy0))
        guard n > 0 else { return 0 }
        let mean = sum(lum, c.ix0, c.iy0, c.ix1, c.iy1) / n
        let variance = max(0, sum(lum2, c.ix0, c.iy0, c.ix1, c.iy1) / n - mean * mean)
        return variance.squareRoot() + 0.5 * mean
    }
}
