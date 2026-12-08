import Foundation

/// Where the camera is: the image pixel at the screen's centre, and the zoom
/// as log2 of image pixels per screen pixel (0 is native, 1 shows twice as much).
public struct Pose: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var logZoom: Double

    public init(x: Double, y: Double, logZoom: Double) {
        self.x = x
        self.y = y
        self.logZoom = logZoom
    }

    public var zoom: Double { pow(2, logZoom) }

    static func + (a: Pose, b: Pose) -> Pose { Pose(x: a.x + b.x, y: a.y + b.y, logZoom: a.logZoom + b.logZoom) }
    static func * (k: Double, p: Pose) -> Pose { Pose(x: k * p.x, y: k * p.y, logZoom: k * p.logZoom) }
}

/// A small, seedable random number generator, so flights can be replayed.
public struct SplitMix64: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Picks places to fly to: only where the whole screen is covered by data,
/// preferring the busier parts of the image.
public struct FlightPlanner: Sendable {
    public var imageWidth: Double
    public var imageHeight: Double
    public var mask: DataMask
    /// Full-resolution pixels per mask pixel.
    public var maskScale: Double
    /// The screen, in pixels.
    public var viewportWidth: Double
    public var viewportHeight: Double
    /// How far out the camera may zoom (log2): 1.5 shows about 2.8 image pixels per screen pixel.
    public var maxLogZoom: Double = 1.5
    /// The share of the screen allowed to be empty canvas.
    public var maxEmpty: Double = 0.002
    /// Off: the camera keeps the zoom it starts with and only pans.
    public var zoomsWhilePanning = true

    public init(imageWidth: Double, imageHeight: Double, mask: DataMask, maskScale: Double,
                viewportWidth: Double, viewportHeight: Double) {
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.mask = mask
        self.maskScale = maskScale
        self.viewportWidth = viewportWidth
        self.viewportHeight = viewportHeight
    }

    /// The image area on screen at `pose`, in full-resolution pixels, grown by `pad`.
    public func viewRect(_ pose: Pose, pad: Double = 1) -> (x0: Double, y0: Double, x1: Double, y1: Double) {
        let hw = viewportWidth * pose.zoom * pad / 2, hh = viewportHeight * pose.zoom * pad / 2
        return (pose.x - hw, pose.y - hh, pose.x + hw, pose.y + hh)
    }

    private func maskRect(_ pose: Pose, pad: Double) -> (Double, Double, Double, Double) {
        let r = viewRect(pose, pad: pad)
        // Two extra mask pixels each side keep clear of the soft, compressed edges.
        return (r.x0 / maskScale - 2, r.y0 / maskScale - 2, r.x1 / maskScale + 2, r.y1 / maskScale + 2)
    }

    public func isValid(_ pose: Pose, pad: Double = 1) -> Bool {
        guard pose.logZoom >= -1e-9, pose.logZoom <= maxLogZoom + 1e-9 else { return false }
        let r = maskRect(pose, pad: pad)
        return mask.emptyFraction(x0: r.0, y0: r.1, x1: r.2, y1: r.3) <= maxEmpty
    }

    public func interest(_ pose: Pose) -> Double {
        let r = maskRect(pose, pad: 1)
        return mask.interest(x0: r.0, y0: r.1, x1: r.2, y1: r.3)
    }

    /// Whether the straight line between two poses stays on data.
    public func isClearPath(_ a: Pose, _ b: Pose, pad: Double = 1.1) -> Bool {
        for i in 0...12 {
            let t = Double(i) / 12
            if !isValid((1 - t) * a + t * b, pad: pad) { return false }
        }
        return true
    }

    /// A good place to start: busy, and with room around it.
    public func startPose<R: RandomNumberGenerator>(using rng: inout R) -> Pose? {
        var best: (Pose, Double)?
        var found = 0
        for _ in 0..<3000 where found < 40 {
            let p = Pose(x: Double.random(in: 0...imageWidth, using: &rng),
                         y: Double.random(in: 0...imageHeight, using: &rng),
                         logZoom: Double.random(in: 0...maxLogZoom, using: &rng))
            guard isValid(p, pad: 1.3) else { continue }
            found += 1
            let score = interest(p) * Double.random(in: 0.7...1, using: &rng)
            if best == nil || score > best!.1 { best = (p, score) }
        }
        return best?.0
    }

    /// The next waypoint: about a screen away, mostly ahead (so the flight
    /// doesn't double back), with a gentle change of zoom.
    public func nextWaypoint<R: RandomNumberGenerator>(from current: Pose, previous: Pose?,
                                                       using rng: inout R) -> Pose? {
        let heading = previous.map { atan2(current.y - $0.y, current.x - $0.x) }
        for spread in [Double.pi / 3, Double.pi] {
            var best: (Pose, Double)?
            for _ in 0..<60 {
                let angle = (heading ?? Double.random(in: -Double.pi...Double.pi, using: &rng))
                    + Double.random(in: -spread...spread, using: &rng)
                let distance = Double.random(in: 0.5...1.2, using: &rng) * viewportWidth * current.zoom
                let logZoom = zoomsWhilePanning
                    ? min(maxLogZoom, max(0, current.logZoom + Double.random(in: -0.6...0.6, using: &rng)))
                    : current.logZoom
                let p = Pose(x: current.x + cos(angle) * distance, y: current.y + sin(angle) * distance,
                             logZoom: logZoom)
                guard isValid(p, pad: 1.1), isClearPath(current, p) else { continue }
                let score = interest(p) * Double.random(in: 0.6...1, using: &rng)
                if best == nil || score > best!.1 { best = (p, score) }
            }
            if let best { return best.0 }
        }
        return nil
    }

    /// Seconds to travel between two poses at a calm, steady screen speed:
    /// about a screen width every 100 seconds, whatever the resolution.
    public func duration(from a: Pose, to b: Pose, speed: Double = 1) -> Double {
        let zoom = pow(2, (a.logZoom + b.logZoom) / 2)
        let pan = hypot(b.x - a.x, b.y - a.y) / zoom
        let zoomChange = abs(b.logZoom - a.logZoom) * viewportWidth * 0.5
        let pixelsPerSecond = viewportWidth / 100 * speed
        return max(8, (pan + zoomChange) / pixelsPerSecond)
    }
}

/// A smooth flight through waypoints, added as the camera needs them. The
/// curve is a Catmull-Rom spline timed by each leg's length, so the speed
/// changes gently from leg to leg instead of stopping at each waypoint.
public final class FlightPath {
    public private(set) var planner: FlightPlanner
    private var points: [Pose]
    private var times: [Double]
    private var rng: SplitMix64
    private let speed: Double

    public init?(planner: FlightPlanner, seed: UInt64, speed: Double = 1) {
        self.planner = planner
        self.speed = speed
        rng = SplitMix64(seed: seed)
        guard let start = planner.startPose(using: &rng) else { return nil }
        // A copy of the start just before it eases the camera into motion.
        points = [start, start]
        times = [-20, 0]
    }

    public var start: Pose { points[1] }

    private func extend() {
        let current = points[points.count - 1]
        let previous = points.count > 2 ? points[points.count - 2] : nil
        // Stuck in a corner: go back the way it came.
        let next = planner.nextWaypoint(from: current, previous: previous, using: &rng)
            ?? points[max(0, points.count - 2)]
        times.append(times[times.count - 1] + planner.duration(from: current, to: next, speed: speed))
        points.append(next)
    }

    /// Where the camera is `t` seconds into the flight.
    public func pose(at t: Double) -> Pose {
        let t = max(0, t)
        while times.count < 4 || times[times.count - 2] <= t { extend() }
        var i = 1
        while times[i + 1] <= t { i += 1 }
        let (t0, t1, t2, t3) = (times[i - 1], times[i], times[i + 1], times[i + 2])
        let (p0, p1, p2, p3) = (points[i - 1], points[i], points[i + 1], points[i + 2])
        // Barry–Goldman's form of the non-uniform Catmull-Rom spline.
        let a1 = ((t1 - t) / (t1 - t0)) * p0 + ((t - t0) / (t1 - t0)) * p1
        let a2 = ((t2 - t) / (t2 - t1)) * p1 + ((t - t1) / (t2 - t1)) * p2
        let a3 = ((t3 - t) / (t3 - t2)) * p2 + ((t - t2) / (t3 - t2)) * p3
        let b1 = ((t2 - t) / (t2 - t0)) * a1 + ((t - t0) / (t2 - t0)) * a2
        let b2 = ((t3 - t) / (t3 - t1)) * a2 + ((t - t1) / (t3 - t1)) * a3
        var p = ((t2 - t) / (t2 - t1)) * b1 + ((t - t1) / (t2 - t1)) * b2
        // Never magnify past native resolution.
        p.logZoom = min(planner.maxLogZoom, max(0, p.logZoom))
        return p
    }
}
