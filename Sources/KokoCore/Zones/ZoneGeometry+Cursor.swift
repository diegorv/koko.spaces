import CoreGraphics

extension ZoneGeometry {
    /// The smallest of `zones` (global frames) that contains `point`, so a
    /// zone inside a larger one stays reachable. The one place this rule
    /// lives: the drag highlight, the overlay and the drop all go through it.
    /// Nil when no zone contains the point.
    package static func smallestZone(at point: CGPoint, in zones: [CGRect]) -> Int? {
        zones.indices.filter { zones[$0].contains(point) }
            .min { zones[$0].width * zones[$0].height < zones[$1].width * zones[$1].height }
    }
}
