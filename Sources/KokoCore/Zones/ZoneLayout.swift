/// The zones of a workspace for one display configuration, as fractions of
/// a visible frame: whichever display shows the workspace resolves them in
/// its own. Each workspace owns its own copy.
package struct ZoneLayout: Codable, Equatable, Sendable {
    package var zones: [Zone]

    package init(zones: [Zone]) {
        self.zones = zones
    }

    /// A copy of the template's zones, each with a new id from the counters (UX-8).
    package init(copying template: Template, ids: inout IDCounters) {
        self.init(zones: template.zones.map { Zone(id: ids.mintZoneID(), rect: $0) })
    }

    /// The zone that overlaps `rect` most, the first of them on a tie; nil
    /// with no zones.
    package func zone(overlappingMost rect: ZoneRect) -> Zone? {
        // `max(by:)` keeps the first of equal elements.
        zones.max { $0.rect.overlap(with: rect) < $1.rect.overlap(with: rect) }
    }
}
