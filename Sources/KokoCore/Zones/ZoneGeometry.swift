// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/Zones.swift (ZoneGeometry).
import CoreGraphics

/// Pure zone math: where a zone lands on a display, and which zone a point or
/// a frame belongs to.
package enum ZoneGeometry {
    /// The frame a window ends up with: the fraction's share of the visible
    /// frame, less the gap on every side. Every way of reaching a zone goes
    /// through here, so they all land in the same place.
    package static func frame(for fraction: FractionRect, in visible: CGRect, gap: CGFloat = 0) -> CGRect {
        inset(
            CGRect(
                x: visible.minX + fraction.x * visible.width,
                y: visible.minY + fraction.y * visible.height,
                width: fraction.w * visible.width,
                height: fraction.h * visible.height),
            by: gap)
    }

    /// Insets a rect by the zone gap without ever turning it inside out: a wide
    /// gap on a narrow zone would otherwise produce a null rect, and the window
    /// would be sent to an infinite origin.
    package static func inset(_ rect: CGRect, by gap: CGFloat) -> CGRect {
        guard gap > 0, rect.width > 0, rect.height > 0 else { return rect }
        let minimumSide: CGFloat = 120
        let room = min(gap, max((rect.width - minimumSide) / 2, 0), max((rect.height - minimumSide) / 2, 0))
        return room > 0 ? rect.insetBy(dx: room, dy: room) : rect
    }

    /// Smallest rect covering both zones, which is what dropping a window
    /// across two of them means. Rounded up to a rectangle, so spanning an
    /// L-shaped pair takes the corner with it.
    package static func union(_ a: ZoneRect, _ b: ZoneRect) -> FractionRect {
        let x = min(a.x, b.x)
        let y = min(a.y, b.y)
        return FractionRect(x, y, max(a.x + a.w, b.x + b.w) - x, max(a.y + a.h, b.y + b.h) - y)
    }

    /// The zone whose shared edge the cursor is hovering, so a drop can cover
    /// both without any modifier.
    ///
    /// Tolerances are per axis because a fraction of a wide display is not the
    /// same distance as a fraction of a tall one; the caller converts points
    /// into both. Nil when nothing else is close enough, which is the common
    /// case: this runs on every mouse event of a drag.
    package static func neighbour(
        _ zones: [ZoneRect], of hovered: Int, atX x: Double, y: Double,
        toleranceX: Double, toleranceY: Double
    ) -> Int? {
        guard zones.indices.contains(hovered), toleranceX > 0 || toleranceY > 0 else { return nil }
        var best: (index: Int, distance: Double)?
        for (index, zone) in zones.enumerated() where index != hovered {
            let dx = max(zone.x - x, x - (zone.x + zone.w), 0)
            let dy = max(zone.y - y, y - (zone.y + zone.h), 0)
            guard dx <= toleranceX, dy <= toleranceY else { continue }
            // Normalized so the two axes can be compared at all.
            let distance = (toleranceX > 0 ? dx / toleranceX : 0) + (toleranceY > 0 ? dy / toleranceY : 0)
            if distance < best?.distance ?? .infinity { best = (index, distance) }
        }
        return best?.index
    }

    /// Which zone a recorded frame came out of, by how much of the two
    /// rectangles is the same rectangle.
    ///
    /// Intersection over union rather than nearest centre: a window filling the
    /// whole display has its centre inside every zone of a layout, and picking
    /// one of them would be arbitrary. Below half the same rectangle it is
    /// nobody's zone.
    package static func nearest(to frame: FractionRect, in zones: [ZoneRect]) -> Int? {
        var best: (index: Int, score: Double)?
        for (index, zone) in zones.enumerated() {
            let ix = min(zone.x + zone.w, frame.x + frame.w) - max(zone.x, frame.x)
            let iy = min(zone.y + zone.h, frame.y + frame.h) - max(zone.y, frame.y)
            guard ix > 0, iy > 0 else { continue }
            let intersection = ix * iy
            let union = zone.w * zone.h + frame.w * frame.h - intersection
            guard union > 0 else { continue }
            let score = intersection / union
            if score > best?.score ?? -.infinity { best = (index, score) }
        }
        guard let best, best.score >= 0.5 else { return nil }
        return best.index
    }

    /// Which zones a spanning rect swallows, by centre point: the same test
    /// the zone overlay uses to pick one, so what lights up is what a drop
    /// would land on.
    package static func covered(_ zones: [ZoneRect], by rect: FractionRect) -> Set<Int> {
        Set(
            zones.indices.filter {
                let cx = zones[$0].x + zones[$0].w / 2
                let cy = zones[$0].y + zones[$0].h / 2
                return cx >= rect.x && cx <= rect.x + rect.w && cy >= rect.y && cy <= rect.y + rect.h
            })
    }

    /// True when any zone at the given indices intersects another zone by
    /// more than a hairline (touching edges are fine).
    package static func overlaps(_ zones: [ZoneRect], at indices: [Int]) -> Bool {
        for index in indices where zones.indices.contains(index) {
            let zone = zones[index]
            for (i, other) in zones.enumerated() where i != index {
                let ix = min(zone.x + zone.w, other.x + other.w) - max(zone.x, other.x)
                let iy = min(zone.y + zone.h, other.y + other.h) - max(zone.y, other.y)
                if ix > 0.001 && iy > 0.001 { return true }
            }
        }
        return false
    }
}
