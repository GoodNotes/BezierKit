//
//  AugmentedGraph.swift
//  BezierKit
//
//  Created by Holmes Futrell on 8/28/18.
//  Copyright © 2018 Holmes Futrell. All rights reserved.
//

enum BooleanPathOperation {
    case union
    case subtract
    case intersect
    case removeCrossings
}

private class Node {
    let location: IndexedPathLocation
    var componentLocation: IndexedPathComponentLocation {
        return location.locationInComponent
    }

    var forwardEdge: Edge?
    var backwardEdge: Edge?
    private(set) var neighbors: [Node] = []
    let path: Path
    var pathComponent: PathComponent {
        return path.components[location.componentIndex]
    }

    init(location: IndexedPathLocation, in path: Path) {
        self.location = location
        self.path = path
    }

    func neighborsContain(_ node: Node) -> Bool {
        return neighbors.contains(where: { $0 === node })
    }

    /// Outlines are only linked in pairs, so where three of them meet two nodes can have just a neighbor in common.
    var nodesAtSameCrossing: [Node] {
        return [self] + neighbors + neighbors.flatMap { $0.neighbors }
    }

    func addNeighbor(_ node: Node) {
        assert(neighborsContain(node) == false)
        neighbors.append(node)
    }

    private func replaceNeighbor(_ node: Node, with replacement: Node) {
        for i in neighbors.indices where neighbors[i] === node {
            self.neighbors[i] = replacement
        }
    }

    func mergeNeighbors(of node: Node) {
        for neighbor in node.neighbors {
            if !neighbor.neighborsContain(self) {
                neighbor.replaceNeighbor(node, with: self)
            }
            if !neighborsContain(neighbor) {
                addNeighbor(neighbor)
            }
        }
    }

    /// Nodes can have strong reference cycles either through their neighbors or through their edges, unlinking all nodes when owner no longer holds instance prevents memory leakage
    func unlink() {
        neighbors = []
        forwardEdge = nil
        backwardEdge = nil
    }

    var allIncidentEdges: [(Edge, Bool)] {
        var result: [(Edge, Bool)] = []
        func callback(_ node: Node) {
            if let forward = node.forwardEdge { result.append((forward, true)) }
            if let backward = node.backwardEdge { result.append((backward, false)) }
        }
        callback(self)
        neighbors.forEach { callback($0) }
        return result
    }
}

private extension PathComponent {
    /// The middle of the first element that has a normal. An element without length does not, and cannot be classified.
    var sampleLocation: IndexedPathComponentLocation {
        let locations = (0 ..< numberOfElements).lazy.map { IndexedPathComponentLocation(elementIndex: $0, t: 0.5) }
        return locations.first { self.normal(at: $0).x.isFinite } ?? locations[0]
    }
}

private class Edge {
    enum Solution {
        case no
        case clockwise
        case counterClockwise
    }

    var visited: Bool = false
    var inSolution: Solution = .no
    var isInContour: Bool = false

    let endingNode: Node
    let startingNode: Node
    init(startingNode: Node, endingNode: Node) {
        self.startingNode = startingNode
        self.endingNode = endingNode
    }

    var needsVisiting: Bool {
        return visited == false && inSolution != .no
    }

    var component: PathComponent {
        let parentComponent = endingNode.pathComponent
        var nextLocation = endingNode.componentLocation
        if nextLocation == parentComponent.startingIndexedLocation {
            nextLocation = parentComponent.endingIndexedLocation
        }
        return endingNode.pathComponent.split(from: startingNode.componentLocation, to: nextLocation)
    }

    /// This edge and the ones on top of it, which are the same piece of the boundary
    var coincidentEdges: [Edge] {
        var edges = [self]
        for node in startingNode.nodesAtSameCrossing {
            for (edge, end) in [(node.forwardEdge, node.forwardEdge?.endingNode), (node.backwardEdge, node.backwardEdge?.startingNode)] {
                guard let edge = edge, let end = end, edges.contains(where: { $0 === edge }) == false else { continue }
                if end.nodesAtSameCrossing.contains(where: { $0 === endingNode }), isCoincident(with: edge) { edges.append(edge) }
            }
        }
        return edges
    }

    /// Whether the other edge is so close that the two sides of this edge cannot be told apart from the sides of the other one
    func isCoincident(with edge: Edge) -> Bool {
        let point = component.point(at: component.sampleLocation)
        return edge.component.pointIsWithinDistanceOfBoundary(point, distance: AugmentedGraph.smallDistance)
    }

    func visitCoincidentEdges() {
        let component = self.component
        let location = component.sampleLocation
        let point = component.point(at: location)
        let normal = component.normal(at: location)
        let smallDistance: Double = AugmentedGraph.smallDistance
        let point1 = point + smallDistance * normal
        let point2 = point - smallDistance * normal
        func edgeIsCoincident(_ edge: Edge) -> Bool {
            let rule: PathFillRule = .evenOdd
            let component = edge.startingNode.pathComponent
            return component.contains(point1, using: rule) != component.contains(point2, using: rule)
        }
        func tValueIsIntervalEnd(_ t: Double) -> Bool {
            return t == 0 || t == 1
        }
        for edge in startingNode.neighbors.compactMap({ $0.forwardEdge }) {
            guard edge.visited == false else { continue }
            guard tValueIsIntervalEnd(startingNode.location.t) || tValueIsIntervalEnd(edge.startingNode.location.t) else { continue }
            guard tValueIsIntervalEnd(endingNode.location.t) || tValueIsIntervalEnd(edge.endingNode.location.t) else { continue }
            if edge.endingNode.neighborsContain(endingNode), edgeIsCoincident(edge) {
                edge.visited = true
            }
        }
        for edge in startingNode.neighbors.compactMap({ $0.backwardEdge }) {
            guard edge.visited == false else { continue }
            guard tValueIsIntervalEnd(startingNode.location.t) || tValueIsIntervalEnd(edge.endingNode.location.t) else { continue }
            guard tValueIsIntervalEnd(endingNode.location.t) || tValueIsIntervalEnd(edge.startingNode.location.t) else { continue }
            if edge.startingNode.neighborsContain(endingNode), edgeIsCoincident(edge) {
                edge.visited = true
            }
        }
    }
}

private class PathComponentGraph {
    private let nodes: [Node]
    init(for path: Path, componentIndex: Int, using intersections: [Node]) {
        var nodes = intersections
        let component = path.components[componentIndex]
        let startingLocation = IndexedPathLocation(componentIndex: componentIndex, locationInComponent: component.startingIndexedLocation)
        let endingLocation = IndexedPathLocation(componentIndex: componentIndex, locationInComponent: component.endingIndexedLocation)
        if nodes.first?.location != startingLocation {
            nodes.insert(Node(location: startingLocation, in: path), at: 0)
        }
        if nodes.last?.location != endingLocation {
            nodes.append(Node(location: endingLocation, in: path))
        }
        for i in 1 ..< nodes.count {
            let startingNode = nodes[i - 1]
            let endingNode = nodes[i]
            let edge = Edge(startingNode: startingNode, endingNode: endingNode)
            endingNode.backwardEdge = edge
            startingNode.forwardEdge = edge
        }
        // loop back the end to the start (if needed)
        if component.isClosed, let last = nodes.last, let first = nodes.first {
            if let secondToLast = last.backwardEdge?.startingNode {
                let edge = Edge(startingNode: secondToLast, endingNode: first)
                secondToLast.forwardEdge = edge
                first.backwardEdge = edge
            }
            first.mergeNeighbors(of: last)
            last.unlink()
            nodes.removeLast()
        }
        self.nodes = nodes
    }

    func forEachNode(callback: (_ node: Node) -> Void) {
        nodes.forEach { callback($0) }
    }

    func forEachEdge(callback: (_ edge: Edge) -> Void) {
        forEachNode { node in
            guard let edge = node.forwardEdge else { return }
            callback(edge)
        }
    }

    deinit {
        self.forEachNode { $0.unlink() }
    }
}

private class PathGraph {
    let path: Path
    let components: [PathComponentGraph]
    init(for path: Path, using intersections: [Node]) {
        self.path = path
        let intersectionsByComponent = { () -> [[Node]] in
            var temp = [[Node]](repeating: [], count: path.components.count)
            for intersection in intersections {
                temp[intersection.location.componentIndex].append(intersection)
            }
            return temp
        }()
        components = (0 ..< path.components.count).map {
            PathComponentGraph(for: path, componentIndex: $0, using: intersectionsByComponent[$0])
        }
    }
}

class AugmentedGraph {
    private let operation: BooleanPathOperation
    private let graph1: PathGraph
    private let graph2: PathGraph
    init(path1: Path, path2: Path, intersections: [PathIntersection], operation: BooleanPathOperation) {
        // take the pairwise intersections and make two mutually linked lists of intersections, one for each path
        self.operation = operation
        var path1Intersections: [Node] = []
        var path2Intersections: [Node] = []
        for intersection in intersections {
            let node1 = Node(location: intersection.indexedPathLocation1, in: path1)
            let node2 = Node(location: intersection.indexedPathLocation2, in: path2)
            node1.addNeighbor(node2)
            node2.addNeighbor(node1)
            path1Intersections.append(node1)
            if operation != .removeCrossings {
                path2Intersections.append(node2)
            } else {
                path1Intersections.append(node2)
            }
        }
        // sort each list of intersections and merge intersections that share the same location together
        AugmentedGraph.sortAndMergeDuplicates(of: &path1Intersections)
        if operation != .removeCrossings {
            AugmentedGraph.sortAndMergeDuplicates(of: &path2Intersections)
        }
        // create graph representations of the two paths
        graph1 = PathGraph(for: path1, using: path1Intersections)
        graph2 = (operation != .removeCrossings) ? PathGraph(for: path2, using: path2Intersections) : graph1
        // mark each edge as either included or excluded from the final result
        classifyEdges(in: graph1, isForFirstPath: true)
        if operation != .removeCrossings {
            classifyEdges(in: graph2, isForFirstPath: false)
        }
    }

    func performOperation() -> Path {
        func performOperation(for graph: PathGraph, appendingToComponents list: inout [PathComponent]) {
            for component in graph.components {
                component.forEachEdge { edge in
                    guard edge.needsVisiting else { return }
                    let node = edge.startingNode
                    guard let path = findUnvisitedPath(from: node, to: node, preferring: edge.inSolution) else { return }
                    guard path.count > 0 else { return }
                    path.forEach { $0.0.isInContour = true }
                    list.append(self.createComponent(using: path))
                }
            }
        }
        var components: [PathComponent] = []
        performOperation(for: graph1, appendingToComponents: &components)
        if operation != .removeCrossings {
            performOperation(for: graph2, appendingToComponents: &components)
        }
        return Path(components: components)
    }

    /// - Returns: `nil` unless every edge that is classified as boundary is in exactly one closed contour, where edges that lie
    /// on top of each other count as one. It is in none if a contour could not be closed, because a crossing is missing or an
    /// edge is classified wrongly. It is in two if edges on top of each other were both used, which for example fills a hole.
    /// A contour is lost without notice if none of its edges is classified as boundary.
    func performOperationIfComplete() -> Path? {
        let path = performOperation()
        var isComplete = true
        for graph in operation == .removeCrossings ? [graph1] : [graph1, graph2] {
            graph.components.forEach { $0.forEachEdge { edge in
                isComplete = isComplete && (edge.inSolution == .no || edge.coincidentEdges.filter { $0.isInContour }.count == 1)
            } }
        }
        return isComplete ? path : nil
    }
}

private extension AugmentedGraph {
    static var smallDistance: Double {
        return MemoryLayout<Double>.size > 4 ? 1.0e-6 : 1.0e-4
    }

    func classifyEdges(in graph: PathGraph, isForFirstPath _: Bool) {
        func classifyEdge(_ edge: Edge) {
            // TODO: we use a crummy point location
            let component = edge.component
            let location = component.sampleLocation
            let point = component.point(at: location)
            let normal = component.normal(at: location)
            let smallDistance: Double = AugmentedGraph.smallDistance
            let point1 = point + smallDistance * normal
            let point2 = point - smallDistance * normal
            let included1 = pointIsContainedInBooleanResult(point: point1, operation: operation)
            let included2 = pointIsContainedInBooleanResult(point: point2, operation: operation)
            if included1 != included2 {
                // if in solution is .clockwise we should take the hardest left turn possible when given a choice
                // otherwise take the hardest right turn
                edge.inSolution = included1 ? .clockwise : .counterClockwise
            }
        }
        func classifyComponentEdges(in component: PathComponentGraph) {
            component.forEachEdge { edge in
                classifyEdge(edge)
            }
        }
        graph.components.forEach { classifyComponentEdges(in: $0) }
    }

    func pointIsContainedInBooleanResult(point: Point, operation: BooleanPathOperation) -> Bool {
        let rule: PathFillRule = (operation == .removeCrossings) ? .winding : .evenOdd
        let contained1 = graph1.path.contains(point, using: rule)
        let contained2 = operation != .removeCrossings ? graph2.path.contains(point, using: rule) : contained1
        switch operation {
        case .union:
            return contained1 || contained2
        case .intersect:
            return contained1 && contained2
        case .subtract:
            return contained1 && !contained2
        case .removeCrossings:
            return contained1
        }
    }

    static func sortAndMergeDuplicates(of nodes: inout [Node]) {
        guard nodes.count > 1 else { return }
        nodes.sort(by: { $0.location < $1.location })
        var currentUniqueIndex = 0
        for i in 1 ..< nodes.count {
            let node = nodes[i]
            if node.location == nodes[currentUniqueIndex].location {
                nodes[currentUniqueIndex].mergeNeighbors(of: node)
            } else {
                currentUniqueIndex += 1
                nodes[currentUniqueIndex] = node
            }
        }
        nodes = Array(nodes[0 ... currentUniqueIndex])
    }

    func findUnvisitedPath(from node: Node, to goal: Node, preferring: Edge.Solution) -> [(Edge, Bool)]? {
        let preferredDirection: Edge.Solution = (preferring == .clockwise) ? .clockwise : .counterClockwise
        let nonPreferredDirection: Edge.Solution = (preferring == .clockwise) ? .counterClockwise : .clockwise
        func pathUsingEdge(_ edge: Edge?, from _: Node, forwards: Bool) -> [(Edge, Bool)]? {
            guard let edge = edge, edge.needsVisiting else { return nil }
            edge.visited = true
            edge.visitCoincidentEdges()
            let nextNode = forwards ? edge.endingNode : edge.startingNode
            // we know which direction we went and our preferred winding direction, we can keep the same way
            let nextPreferring = forwards ? preferredDirection : nonPreferredDirection
            if let path = findUnvisitedPath(from: nextNode, to: goal, preferring: nextPreferring) {
                return [(edge, forwards)] + path
            } else {
                return nil
            }
        }
        func priority(_ tuple: (edge: Edge, forwards: Bool)) -> Int {
            let edge = tuple.edge
            let forwards = tuple.forwards
            if forwards, edge.inSolution == preferredDirection {
                return 3
            } else if !forwards, edge.inSolution == nonPreferredDirection {
                return 2
            } else if forwards {
                return 1
            } else {
                return 0
            }
        }
        // go through all unvisited edges in the solution
        // if we prefer clockwise take any foward edges with .clockwise, or backwards edges with .counterClockwise
        // if we prefer counterClockwise take any forward edges with .counterClockwise, or backwards edges with .clockWise
        var candidateList = node.allIncidentEdges
        candidateList.sort { priority($1) > priority($0) }
        while let last = candidateList.last {
            let edge: Edge = last.0
            let forwards: Bool = last.1
            let from: Node = forwards ? edge.startingNode : edge.endingNode
            if let result = pathUsingEdge(edge, from: from, forwards: forwards) {
                return result
            }
            candidateList.removeLast()
        }
        if node === goal || node.neighborsContain(goal) { return [] }
        return nil
    }

    func createComponent(using path: [(Edge, Bool)]) -> PathComponent {
        var points: [Point] = []
        var orders: [Int] = []
        func appendComponent(_ component: PathComponent) {
            if points.isEmpty { points.append(component.startingPoint) }
            points += component.points[1...]
            orders += component.orders
        }
        for (edge, forwards) in path {
            let component = edge.component
            appendComponent(forwards ? component : component.reversed())
        }
        points[points.count - 1] = points[0]
        return PathComponent(points: points, orders: orders)
    }
}
