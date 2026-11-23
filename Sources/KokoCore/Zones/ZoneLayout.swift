/// The zones of a workspace for one display configuration, as fractions of
/// a visible frame: whichever display shows the workspace resolves them in
/// its own. Each workspace owns its own copy.
package struct ZoneLayout: Codable, Equatable, Sendable {
    package var zones: [Zone]

    package init(zones: [Zone]) {
        self.zones = zones
    }

    /// A copy of the template's zones, each with a new id from the counters
    /// (UX-8) and the template's accordion mark for its number.
    package init(copying template: Template, ids: inout IDCounters) {
        self.init(rects: template.zones, accordions: template.accordions, ids: &ids)
    }

    /// A layout of `rects`, each zone with a new id from the counters, and
    /// each `accordions` mark on the zone with its number.
    package init(rects: [ZoneRect], accordions: [TemplateAccordion], ids: inout IDCounters) {
        self.init(
            zones: TemplateAccordion.zones(rects.map { Zone(id: ids.mintZoneID(), rect: $0) }, marked: accordions))
    }

    /// The zone that overlaps `rect` most, the first of them when overlaps
    /// are equal within `tieTolerance`; nil with no zones.
    package func zone(overlappingMost rect: ZoneRect) -> Zone? {
        var best: (zone: Zone, overlap: Double)?
        for zone in zones {
            let overlap = zone.rect.overlap(with: rect)
            if overlap > (best?.overlap ?? -.infinity) + Self.tieTolerance { best = (zone, overlap) }
        }
        return best?.zone
    }

    /// Overlaps are areas in the unit square. The thirds' overlaps with the
    /// whole display are each 1/3 but are computed from different edges, so
    /// they differ in the last bits; real differences (a divider moved, 60 / 40 against Halves) are far
    /// larger than this.
    private static let tieTolerance = 1e-9
}
