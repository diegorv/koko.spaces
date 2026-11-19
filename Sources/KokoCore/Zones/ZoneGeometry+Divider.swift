// Copied in part from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/Zones.swift (minSide, magnet).

extension ZoneGeometry {
    /// One side of a zone.
    package enum Edge: Sendable {
        case left, right, top, bottom
    }

    /// The narrowest a zone gets, as a fraction of the visible frame on the
    /// moved axis, when a divider moves.
    static let minimumZoneFraction = 0.1

    /// The fractions of the visible frame a dropped divider snaps to.
    static let magnetStops: [Double] = [1.0 / 4, 1.0 / 3, 1.0 / 2, 2.0 / 3, 3.0 / 4]

    /// The nearest stop closer than `tolerance`, or the value as given: a
    /// magnet rather than a grid, so every other position can still be asked for.
    static func magnet(_ value: Double, tolerance: Double) -> Double {
        var best = value
        var closest = tolerance
        for stop in magnetStops where abs(stop - value) < closest {
            closest = abs(stop - value)
            best = stop
        }
        return best
    }

    /// The zones with the divider under one zone's edge moved to `position`
    /// (a fraction of the visible frame), snapped by the magnet and stopped
    /// before any zone of the divider gets narrower than `minimumZoneFraction`.
    ///
    /// The divider is the run of zone edges on the edge's line that overlap
    /// it end to end, grown until nothing more overlaps, so a zone that only
    /// touches the run at a corner keeps its rect. Zones before the line keep
    /// their origin; zones after it keep their far edge. The result is in the
    /// input's order, so the caller keeps each zone's id by index. Nil when
    /// the edge lies on the border of the visible frame. The zones come back
    /// unchanged when the divider's zones are already too narrow for any
    /// position to keep each of them at the minimum.
    package static func movingDivider(_ zones: [ZoneRect], at index: Int, edge: Edge, to position: Double)
        -> [ZoneRect]?
    {
        guard zones.indices.contains(index) else { return nil }
        // The hairline `overlaps` ignores, so float noise never splits a line.
        let epsilon = 0.001
        let isVertical = edge == .left || edge == .right
        func near(_ zone: ZoneRect) -> Double { isVertical ? zone.x : zone.y }
        func far(_ zone: ZoneRect) -> Double { isVertical ? zone.x + zone.w : zone.y + zone.h }
        func span(_ zone: ZoneRect) -> (start: Double, end: Double) {
            isVertical ? (zone.y, zone.y + zone.h) : (zone.x, zone.x + zone.w)
        }

        let isFarEdge = edge == .right || edge == .bottom
        let line = isFarEdge ? far(zones[index]) : near(zones[index])
        guard line > epsilon, line < 1 - epsilon else { return nil }

        // Every edge on the line: a zone before it has its far edge there, a zone after it its near edge.
        var pending = zones.indices.compactMap { i -> (index: Int, isBefore: Bool)? in
            if abs(far(zones[i]) - line) < epsilon { return (i, true) }
            if abs(near(zones[i]) - line) < epsilon { return (i, false) }
            return nil
        }
        pending.removeAll { $0.index == index }
        var run: [(index: Int, isBefore: Bool)] = [(index, isFarEdge)]
        var grew = true
        while grew {
            grew = false
            for candidate in pending {
                let a = span(zones[candidate.index])
                let touchesRun = run.contains {
                    let b = span(zones[$0.index])
                    return min(a.end, b.end) - max(a.start, b.start) > epsilon
                }
                if touchesRun {
                    run.append(candidate)
                    pending.removeAll { $0.index == candidate.index }
                    grew = true
                }
            }
        }

        let before = run.filter(\.isBefore).map { zones[$0.index] }
        let after = run.filter { !$0.isBefore }.map { zones[$0.index] }
        let lowest = before.map { near($0) + minimumZoneFraction }.max() ?? 0
        let highest = after.map { far($0) - minimumZoneFraction }.min() ?? 1
        // A stored layout already under the minimum leaves no valid position:
        // moving would turn a zone inside out.
        guard lowest <= highest else { return zones }
        let target = min(max(magnet(position, tolerance: DragTuning.standard.magnetDistance), lowest), highest)

        var result = zones
        for member in run {
            var zone = zones[member.index]
            let end = far(zone)
            switch (isVertical, member.isBefore) {
            case (true, true): zone.w = target - zone.x
            case (true, false): (zone.x, zone.w) = (target, end - target)
            case (false, true): zone.h = target - zone.y
            case (false, false): (zone.y, zone.h) = (target, end - target)
            }
            result[member.index] = zone
        }
        return result
    }
}
