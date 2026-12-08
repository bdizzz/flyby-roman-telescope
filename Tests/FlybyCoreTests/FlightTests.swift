import Foundation
import Testing
@testable import FlybyCore

/// A 200 × 100 mask with data only in a centred disc of radius 45 and a
/// hole in its middle, standing in for a mosaic on an empty canvas.
func discMask() -> DataMask {
    let w = 200, h = 100
    var rgba = [UInt8](repeating: 0, count: w * h * 4)
    for y in 0..<h {
        for x in 0..<w {
            let d = hypot(Double(x) - 100, Double(y) - 50)
            if d < 45 && d > 4 {
                let i = (y * w + x) * 4
                rgba[i] = 80; rgba[i + 1] = UInt8(40 + (x * 7 + y * 13) % 120); rgba[i + 2] = 60; rgba[i + 3] = 255
            }
        }
    }
    return DataMask(width: w, height: h, rgba: rgba, bytesPerRow: w * 4)
}

/// Full resolution is 64× the mask: a 12800 × 6400 image, seen on a 1920 × 1080 screen.
func discPlanner() -> FlightPlanner {
    FlightPlanner(imageWidth: 12800, imageHeight: 6400, mask: discMask(), maskScale: 64,
                  viewportWidth: 1920, viewportHeight: 1080)
}

@Suite struct DataMaskTests {
    @Test func emptyFraction() {
        let m = discMask()
        #expect(m.emptyFraction(x0: 0, y0: 0, x1: 10, y1: 10) == 1)
        #expect(m.emptyFraction(x0: 110, y0: 45, x1: 120, y1: 55) == 0)
        #expect(m.emptyFraction(x0: -10, y0: -10, x1: 0, y1: 0) == 1)
        let half = m.emptyFraction(x0: 140, y0: 40, x1: 150, y1: 60)  // straddles the edge at x≈145
        #expect(half > 0.2 && half < 0.8)
    }

    @Test func interestPrefersData() {
        let m = discMask()
        #expect(m.interest(x0: 110, y0: 45, x1: 130, y1: 55) > m.interest(x0: 0, y0: 0, x1: 20, y1: 10))
    }
}

@Suite struct FlightTests {
    @Test func validity() {
        let p = discPlanner()
        #expect(p.isValid(Pose(x: 7900, y: 3200, logZoom: 0)))       // inside the disc, right of the hole
        #expect(!p.isValid(Pose(x: 6400, y: 3200, logZoom: 0)))      // on the hole
        #expect(!p.isValid(Pose(x: 500, y: 500, logZoom: 0)))        // empty canvas
        #expect(!p.isValid(Pose(x: 7680, y: 3200, logZoom: -0.5)))   // magnified past native
    }

    @Test func flightStaysOnData() throws {
        let planner = discPlanner()
        for seed in 1...5 {
            let path = try #require(FlightPath(planner: planner, seed: UInt64(seed), speed: 3))
            var previous = path.pose(at: 0)
            for i in 1...1200 {
                let pose = path.pose(at: Double(i) * 0.5)
                // The spline may bend a little past the checked straight legs, so allow a sliver.
                let r = planner.viewRect(pose)
                let empty = planner.mask.emptyFraction(x0: r.x0 / 64, y0: r.y0 / 64, x1: r.x1 / 64, y1: r.y1 / 64)
                #expect(empty < 0.02, "seed \(seed) at \(Double(i) * 0.5)s: \(pose)")
                #expect(pose.logZoom >= 0 && pose.logZoom <= planner.maxLogZoom)
                // Smooth: no jumps of more than a few screen pixels per half second.
                #expect(hypot(pose.x - previous.x, pose.y - previous.y) / pose.zoom < 400)
                previous = pose
            }
        }
    }

    @Test func noZoomKeepsOneScale() throws {
        var planner = discPlanner()
        planner.zoomsWhilePanning = false
        for seed in 1...5 {
            let path = try #require(FlightPath(planner: planner, seed: UInt64(seed), speed: 3))
            let start = path.pose(at: 0)
            var previous = start
            for i in 1...600 {
                let pose = path.pose(at: Double(i) * 0.5)
                #expect(abs(pose.logZoom - start.logZoom) < 1e-9, "seed \(seed) at \(Double(i) * 0.5)s")
                let r = planner.viewRect(pose)
                let empty = planner.mask.emptyFraction(x0: r.x0 / 64, y0: r.y0 / 64, x1: r.x1 / 64, y1: r.y1 / 64)
                #expect(empty < 0.02)
                #expect(hypot(pose.x - previous.x, pose.y - previous.y) / pose.zoom < 400)
                previous = pose
            }
        }
    }
}
