/// Everything a workspace remembers for one display configuration.
package struct Arrangement: Codable, Equatable, Sendable {
    /// The workspace's zone layout, resolved against the visible frame of
    /// whichever display shows the workspace. A copy of a template, never a
    /// reference (UX-8); nil when the workspace has no zones.
    package var zoneLayout: ZoneLayout?
    package var placements: [MemberID: Placement]

    package init(zoneLayout: ZoneLayout?, placements: [MemberID: Placement]) {
        self.zoneLayout = zoneLayout
        self.placements = placements
    }

    /// The overlap rule: a layout of `rects`, each zone with a new id from
    /// the counters and the mark `accordions` gives its number (the old
    /// marks do not carry over), replaces the zone layout, and each member in
    /// a zone, whatever display its placement names, moves to the new zone
    /// that overlaps its old one most (the first of them on a tie), keeping
    /// that display. Free placements stay. Returns the new zone of each
    /// member that moved.
    @discardableResult
    package mutating func replaceZones(
        with rects: [ZoneRect], accordions: [TemplateAccordion], ids: inout IDCounters
    ) -> [MemberID: Zone] {
        let old = zoneLayout?.zones ?? []
        let layout = ZoneLayout(rects: rects, accordions: accordions, ids: &ids)
        zoneLayout = layout
        var moved: [MemberID: Zone] = [:]
        for (member, placement) in placements {
            guard case .zone(let id, let display) = placement, let from = old.first(where: { $0.id == id }),
                let to = layout.zone(overlappingMost: from.rect)
            else { continue }
            placements[member] = .zone(id: to.id, display: display)
            moved[member] = to
        }
        return moved
    }
}
