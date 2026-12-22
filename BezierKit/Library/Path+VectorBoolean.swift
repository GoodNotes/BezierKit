//
//  Path+VectorBoolean.swift
//  BezierKit
//
//  Created by Holmes Futrell on 2/8/21.
//  Copyright © 2021 Holmes Futrell. All rights reserved.
//

public extension Path {
    func subtract(_ other: Path, accuracy: Double = BezierKit.defaultIntersectionAccuracy) -> Path {
        return performBooleanOperation(.subtract, with: other.reversed(), accuracy: accuracy)
    }

    func union(_ other: Path, accuracy: Double = BezierKit.defaultIntersectionAccuracy) -> Path {
        guard isEmpty == false else {
            return other
        }
        guard other.isEmpty == false else {
            return self
        }
        return performBooleanOperation(.union, with: other, accuracy: accuracy)
    }

    func intersect(_ other: Path, accuracy: Double = BezierKit.defaultIntersectionAccuracy) -> Path {
        return performBooleanOperation(.intersect, with: other, accuracy: accuracy)
    }

    func crossingsRemoved(accuracy: Double = BezierKit.defaultIntersectionAccuracy) -> Path {
        return crossingsRemovedGraph(accuracy: accuracy).performOperation()
    }

    /// Same as `crossingsRemoved(accuracy:)`, but returns `nil` unless every edge that is classified as boundary is in exactly
    /// one contour. A contour is lost without notice if none of its edges is classified as boundary.
    func crossingsRemovedIfComplete(accuracy: Double = BezierKit.defaultIntersectionAccuracy) -> Path? {
        return crossingsRemovedGraph(accuracy: accuracy).performOperationIfComplete()
    }

    /// Same as `subtract(_:accuracy:)`, but returns `nil` in the same cases as `crossingsRemovedIfComplete(accuracy:)`.
    func subtractIfComplete(_ other: Path, accuracy: Double = BezierKit.defaultIntersectionAccuracy) -> Path? {
        return booleanOperationGraph(.subtract, with: other.reversed(), accuracy: accuracy).performOperationIfComplete()
    }
}

private extension Path {
    func crossingsRemovedGraph(accuracy: Double) -> AugmentedGraph {
        return AugmentedGraph(path1: self, path2: self, intersections: selfIntersections(accuracy: accuracy), operation: .removeCrossings)
    }

    func booleanOperationGraph(_ operation: BooleanPathOperation, with other: Path, accuracy: Double) -> AugmentedGraph {
        return AugmentedGraph(path1: self, path2: other, intersections: intersections(with: other, accuracy: accuracy), operation: operation)
    }

    func performBooleanOperation(_ operation: BooleanPathOperation, with other: Path, accuracy: Double) -> Path {
        return booleanOperationGraph(operation, with: other, accuracy: accuracy).performOperation()
    }
}
