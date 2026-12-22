//
//  AugmentedGraphTests.swift
//  BezierKitTests
//

@testable import BezierKit
import XCTest

final class AugmentedGraphTests: XCTestCase {
    private func polygon(_ points: [(Double, Double)]) -> PathComponent {
        let points = (points + [points[0]]).map { Point(x: $0.0, y: $0.1) }
        return PathComponent(points: points, orders: Array(repeating: 1, count: points.count - 1))
    }

    private func square(_ x: Double, _ y: Double, _ size: Double) -> PathComponent {
        return polygon([(x, y), (x + size, y), (x + size, y + size), (x, y + size)])
    }

    func testPathThatStartsWithCurveWithoutLengthIsNotLost() {
        // All control points of the first curve are the same, so it has no normal. The edge that starts with it could not be
        // classified, and the whole path was missing in the result.
        let corner = Point(x: 0, y: 0)
        let noLength = CubicCurve(p0: corner, p1: corner, p2: corner, p3: corner)
        let path = Path(components: [PathComponent(curves: [noLength] + square(0, 0, 4).curves)])
        let other = Path(components: [square(3, 3, 3)])
        for result in [path.subtract(other), Path(components: path.components + other.components).crossingsRemoved()] {
            XCTAssertEqual(result.components.count, 1)
            XCTAssertTrue(result.contains(Point(x: 1, y: 1)))
            XCTAssertTrue(result.contains(Point(x: 1, y: 3.5)))
        }
        XCTAssertFalse(path.subtract(other).contains(Point(x: 3.5, y: 3.5)))
    }
}
