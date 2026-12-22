//
//  UtilsTests.swift
//  BezierKit
//
//  Created by Holmes Futrell on 5/12/19.
//  Copyright © 2019 Holmes Futrell. All rights reserved.
//

@testable import BezierKit
import XCTest

class UtilsTests: XCTestCase {
    func testClamp() {
        XCTAssertEqual(1.0, Utils.clamp(1.0, -1.0, 1.0))
        XCTAssertEqual(0.0, Utils.clamp(0.0, -1.0, 1.0))
        XCTAssertEqual(-1.0, Utils.clamp(-1.0, -1.0, 1.0))
        XCTAssertEqual(1.0, Utils.clamp(2.0, -1.0, 1.0))
        XCTAssertEqual(-1.0, Utils.clamp(-2.0, -1.0, 1.0))
        XCTAssertEqual(-1.0, Utils.clamp(-Double.infinity, -1.0, 1.0))
        XCTAssertEqual(1.0, Utils.clamp(+Double.infinity, -1.0, 1.0))
        XCTAssertEqual(-20.0, Utils.clamp(-20.0, -Double.infinity, 0.0))
        XCTAssertEqual(20.0, Utils.clamp(20.0, 0.0, Double.infinity))
        XCTAssertTrue(Utils.clamp(Double.nan, -1.0, 1.0).isNaN)
    }

    private func drootsQuadraticTestHelper(_ a: Double, _ b: Double, _ c: Double) -> [Double] {
        var roots: [Double] = []
        Utils.droots(a, b, c) {
            roots.append($0)
        }
        return roots
    }

    private func drootsCubicTestHelper(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> [Double] {
        var roots: [Double] = []
        Utils.droots(a, b, c, d) {
            roots.append($0)
        }
        return roots
    }

    func testDrootsCubicWorldIssue1() {
        var points: [Point] = [
            Point(x: 523.4257521858988, y: 691.8949684622992),
            Point(x: 523.1393916834338, y: 691.8714265856051),
            Point(x: 522.8595588275791, y: 691.7501129962762),
            Point(x: 522.6404735257349, y: 691.531027694432),
        ]
        let y = 691.87778055040201
        points = points.map { $0 - Point(x: 0, y: y) }
        let r = drootsCubicTestHelper(points[0].y, points[1].y, points[2].y, points[3].y)
        let filtered = r.filter { $0 >= 0 && $0 <= 1 }
        XCTAssertEqual(filtered.count, 1)
        XCTAssertEqual(filtered.first!, Double(0.1499651773565319), accuracy: 1.0e-3)
    }

    func testDrootsCubicWorldIssue2() {
        // this data is actually very close to a quadratic. It may get the wrong
        // answer is if is recognized as a cubic
        let points: [Double] = [
            0.0000010000090924222604,
            0.0000013261883395898622,
            -0.1484297874302456,
            -0.44529201466082213
        ]
        let r = drootsCubicTestHelper(points[0], points[1], points[2], points[3])
        let filtered = r.filter { $0 >= 0 && $0 <= 1 }
        XCTAssertEqual(filtered.count, 1)
        XCTAssertEqual(filtered.first!, Double(0.0014849), accuracy: 1.0e-4)
    }

    func testDrootsCubicWorldIssue3() {
        // this data causes issue #81 on GitHub
        // discriminant is positive but very close to zero (8.46e-10)
        // https://github.com/hfutrell/BezierKit/issues/81
        let firstValue: Double = -14.999127297400882
        let otherValues = 0.00087270259911775838
        let roots = drootsCubicTestHelper(firstValue, otherValues, otherValues, otherValues)
        XCTAssertEqual(roots.count, 1)
        XCTAssertEqual(roots[0], Double(0.961251), accuracy: 1.0e-4)
    }

    func testDrootsQuadratic() {
        let a = 0.36159566118413977
        let b: Double = -3.2979288390483816
        let c = 3.5401259561374445
        let roots = drootsQuadraticTestHelper(a, b, c)
        let accuracy = 1.0e-5
        XCTAssertEqual(roots[0], Double(0.053511820486391165), accuracy: accuracy)
        XCTAssertEqual(roots[1], Double(0.64370120305889711), accuracy: accuracy)
    }

    func testDrootsQuadraticEdgeCases() {
        let oneThird = Double(1.0 / 3.0)
        let twoThirds = Double(2.0 / 3.0)
        XCTAssertEqual(drootsQuadraticTestHelper(3, 6, 12), [-1])
        XCTAssertEqual(drootsQuadraticTestHelper(12, 6, 3), [2])
        XCTAssertEqual(drootsQuadraticTestHelper(12, 6, 4), [])
        XCTAssertEqual(drootsQuadraticTestHelper(2, 1, 0), [1])
        XCTAssertEqual(drootsQuadraticTestHelper(1, 1, 1), [])
        XCTAssertEqual(drootsQuadraticTestHelper(4, -5, 4), [oneThird, twoThirds])
        XCTAssertEqual(drootsQuadraticTestHelper(-4, 5, -4), [oneThird, twoThirds])
        XCTAssertEqual(drootsQuadraticTestHelper(Double.nan, Double.nan, Double.nan), [])
    }

    func testLinesIntersection() {
        let p0 = Point(x: 1, y: 2)
        let p1 = Point(x: 3, y: 4)
        let p2 = Point(x: 1, y: 4)
        let p3 = Point(x: 3, y: 2)
        let p4 = Point(x: 1, y: 3)
        let p5 = Point(x: 3, y: 5)
        let nanPoint = Point(x: Double.nan, y: Double.nan)
        // basic cases
        XCTAssertEqual(Point(x: 2, y: 3), Utils.linesIntersection(p0, p1, p2, p3), "these lines should intersect.")
        XCTAssertNil(Utils.linesIntersection(p0, p1, p4, p5), "these lines should NOT intersect.")
        // degenerate case
        XCTAssertNil(Utils.linesIntersection(nanPoint, nanPoint, p0, p1), "nothing should intersect a line that includes NaN values.")
    }

    func testSortedAndUniqued() {
        XCTAssertEqual([Int]().sortedAndUniqued(), [])
        XCTAssertEqual([1].sortedAndUniqued(), [1])
        XCTAssertEqual([1, 1].sortedAndUniqued(), [1])
        XCTAssertEqual([1, 3, 1].sortedAndUniqued(), [1, 3])
        XCTAssertEqual([1, 2, 4, 5, 5, 6].sortedAndUniqued(), [1, 2, 4, 5, 6])
    }

    func testMap() {
        XCTAssertEqual(Utils.map(5, 4, 6, 8, 12), 10, "midpoint of [4, 6] should map to midpoint of [8, 12] (which is 10)")
        XCTAssertEqual(Utils.map(0.75, 0, 1, 4, 8), 7, "75% the way between 0 and 1 should map to 75% between 4 and 8 (which is 7)")
        // might fail for precision reasons
        let tStart = 0.16559884114811005
        let tEnd = 0.45268493225341283
        XCTAssertEqual(Utils.map(0, 0, 1, tStart, tEnd), tStart, "start of first interval (0) should map to start of second interval exactly (tStart)")
        XCTAssertEqual(Utils.map(1, 0, 1, tStart, tEnd), tEnd, "end of first interval (1) should map to end of second interval exactly (tEnd)")
    }

    func testDrootsWithSmallLeadingCoefficient() {
        // The leading coefficient is small when a curve is almost symmetric or its control points almost evenly spaced.
        // One root is far away then, and the others must not lose their digits to it.
        for root in [0.1, 0.4, 0.45] {
            for far in [1.0e3, 1.0e4, 1.0e5, 1.0e6, 1.0e7, 1.0e8, 1.0e9, -1.0e4, -1.0e7] {
                // blossom of -4 * (t - root) * (t - 0.8) * (1 - t / far)
                func value(_ x: Double, _ y: Double, _ z: Double) -> Double {
                    func term(_ a: Double, _ b: Double, _ c: Double) -> Double { (a - root) * (b - 0.8) * (1 - c / far) }
                    return -4 * (term(x, y, z) + term(x, z, y) + term(y, x, z) + term(y, z, x) + term(z, x, y) + term(z, y, x)) / 6
                }
                let roots = drootsCubicTestHelper(value(0, 0, 0), value(0, 0, 1), value(0, 1, 1), value(1, 1, 1)).filter { 0 ... 1 ~= $0 }
                XCTAssertEqual(roots.count, 2, "far \(far)")
                XCTAssertEqual(roots.first ?? -1, root, accuracy: 1.0e-11, "far \(far)")
                XCTAssertEqual(roots.last ?? -1, 0.8, accuracy: 1.0e-11, "far \(far)")
            }
        }
        for small in [1.0e-2, 1.0e-4, 1.0e-5, 1.0e-6, 1.0e-8, 1.0e-12, 0] {
            // 2 - 4 * t + small * t^2, whose root is close to 0.5
            let roots = drootsQuadraticTestHelper(2, 0, -2 + small).filter { 0 ... 1 ~= $0 }
            XCTAssertEqual(roots.count, 1)
            let root = roots.first ?? -1
            XCTAssertEqual(2 - 4 * root + small * root * root, 0, accuracy: 1.0e-15, "small \(small)")
        }
    }

    func testDrootsDoubleRoot() {
        // 3 * (3 * t - 1)^2 * (3 * t - 3083): rounding must not turn the double root into no root
        let cubic = drootsCubicTestHelper(-9249, 9252, -12, -36960)
        XCTAssertEqual(cubic.count, 2)
        XCTAssertEqual(cubic.first ?? -1, 1.0 / 3.0, accuracy: 1.0e-7)
        XCTAssertEqual(cubic.last ?? -1, 3083.0 / 3.0, accuracy: 1.0e-9)
        // the radical is exactly zero, so there is one root
        XCTAssertEqual(drootsQuadraticTestHelper(0.01, -0.02, 0.04), [1.0 / 3.0])
        // no roots at all, and two roots that are close together
        XCTAssertEqual(drootsQuadraticTestHelper(1.0, -1.0 + 1.0e-12, 1.0), [])
        XCTAssertEqual(drootsQuadraticTestHelper(1.0, -1.0 - 1.0e-12, 1.0).count, 2)
    }

    func testDrootsWithSmallLeadingCoefficientKeepsEndRootsAndOrder() {
        // exact root at t = 1, the last one with a far root that is negative
        XCTAssertEqual(drootsCubicTestHelper(-666111, -437962, -215928, 0).filter { abs($0 - 1) < 1.0e-9 }.count, 1)
        let end = drootsCubicTestHelper(15739416, 7509809, 2263250, 0)
        XCTAssertEqual(end.filter { $0 == 1 }.count, 1)
        XCTAssertEqual(end, end.sorted())
        XCTAssertEqual(end.count, 3)
        let start = drootsCubicTestHelper(0, -4234929, -7429814, -9584571)
        XCTAssertEqual(start.filter { $0 == 0 }.count, 1)
        XCTAssertEqual(start, start.sorted())
        XCTAssertEqual(start.count, 3)
    }
}
