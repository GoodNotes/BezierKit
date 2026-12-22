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

    // MARK: - incomplete results

    func testMissingCrossingIsReported() {
        let path1 = Path(components: [square(0, 0, 4)])
        let path2 = Path(components: [square(2, 2, 4)]).reversed()
        let crossings = path1.intersections(with: path2, accuracy: 1.0e-4)
        XCTAssertEqual(crossings.count, 2)
        func result(_ crossings: [PathIntersection]) -> Path? {
            return AugmentedGraph(path1: path1, path2: path2, intersections: crossings, operation: .subtract).performOperationIfComplete()
        }
        XCTAssertNotNil(result(crossings))
        XCTAssertNil(result([crossings[0]]))
        XCTAssertNil(result([crossings[1]]))
    }

    func testCompleteResultsAreReturned() {
        let overlapping = Path(components: [square(0, 0, 4), square(2, 2, 4)])
        XCTAssertEqual(overlapping.crossingsRemovedIfComplete(accuracy: 1.0e-4), overlapping.crossingsRemoved(accuracy: 1.0e-4))
        // squares that are identical, cancel each other out, share part of an edge, touch at a corner, are apart, are nested
        XCTAssertEqual(Path(components: [square(0, 0, 4), square(0, 0, 4)]).crossingsRemovedIfComplete()?.components.count, 1)
        XCTAssertEqual(Path(components: [square(0, 0, 4), square(0, 0, 4).reversed()]).crossingsRemovedIfComplete()?.isEmpty, true)
        XCTAssertNotNil(Path(components: [square(0, 0, 4), square(4, 1, 4)]).crossingsRemovedIfComplete())
        XCTAssertNotNil(Path(components: [square(0, 0, 4), square(4, 4, 4)]).crossingsRemovedIfComplete())
        XCTAssertEqual(Path(components: [square(0, 0, 4), square(9, 9, 4)]).crossingsRemovedIfComplete()?.components.count, 2)
        XCTAssertEqual(Path(components: [square(0, 0, 9), square(2, 2, 4)]).crossingsRemovedIfComplete()?.components.count, 1)
        let path = Path(components: [square(0, 0, 4)])
        let other = Path(components: [square(2, 2, 4)])
        XCTAssertEqual(path.subtractIfComplete(other, accuracy: 1.0e-4), path.subtract(other, accuracy: 1.0e-4))
        XCTAssertEqual(path.subtractIfComplete(path)?.isEmpty, true, "nothing is left, which is a complete result")
    }

    func testOutlinesThatShareAnEdgeWithThirdOutlineCrossingItAreComplete() {
        // The first two squares share their bottom edge and part of the others, and the third crosses that edge. Both bottom
        // edges are boundary, but only one is used. They meet the third square at the same point without being linked directly.
        let path = Path(components: [square(0, 0, 4), square(0, 0, 4), square(2, -2, 5)])
        let result = path.crossingsRemovedIfComplete(accuracy: 1.0e-4)
        XCTAssertEqual(result?.components.count, 1)
        XCTAssertEqual(result, path.crossingsRemoved(accuracy: 1.0e-4))
    }

    func testEdgesBetweenSameCrossingsThatDoNotCoincideAreReported() {
        // Without the second crossing one piece of the boundary is left over. Another edge between the same two crossings is in
        // a contour, but it is a different piece of the boundary.
        let path = Path(components: [polygon([(0, 1), (5, 2), (2, 4)]), polygon([(1, 2), (4, 1), (2, 6)])])
        var crossings = path.selfIntersections(accuracy: 1.0e-4)
        XCTAssertEqual(crossings.count, 4)
        func result() -> Path? {
            return AugmentedGraph(path1: path, path2: path, intersections: crossings, operation: .removeCrossings).performOperationIfComplete()
        }
        XCTAssertNotNil(result())
        crossings.remove(at: 1)
        XCTAssertNil(result())
    }

    func testBoundaryThatIsTracedTwiceIsReported() {
        // Every rectangle is there twice, so there are two edges for every piece of the boundary, and for some pieces both are used.
        let rectangles = [polygon([(1, 2), (6, 2), (6, 5), (1, 5)]), polygon([(1, 3), (6, 3), (6, 6), (1, 6)]), polygon([(1, 1), (2, 1), (2, 6), (1, 6)])]
        XCTAssertNotNil(Path(components: rectangles).crossingsRemovedIfComplete(accuracy: 1.0e-4))
        XCTAssertNil(Path(components: rectangles.flatMap { [$0, $0] }).crossingsRemovedIfComplete(accuracy: 1.0e-4))
    }
}
