/// Everything a workspace remembers for one display configuration.
package struct Arrangement: Codable, Equatable, Sendable {
    /// The workspace's zone layout, resolved against the visible frame of
    /// whichever display shows the workspace. A copy of a template, never a
    /// reference (UX-8); nil when the workspace has no zones.
    package var zoneLayout: ZoneLayout?
    package var placements: [MemberID: Placement]
    /// The apps seated in each zone, in the order they were seated: a window
    /// of one that opens in or joins the workspace goes to that zone. Kept
    /// here, not in the zone, so a template saved from the layout holds zones
    /// only. An app sits in at most one zone of an arrangement (invariant 12).
    package var seats: [ZoneID: [BundleID]]
    /// The placements of members that left the workspace by a crossing,
    /// given back when they return (crossings-and-rules owner decision 2),
    /// and of the workspace's waiting places, given back when a window
    /// fills one (ADR-0015). Kept apart from `placements` so that everything
    /// reading those sees current members only (invariant 11).
    package var remembered: [MemberID: Placement]

    package init(
        zoneLayout: ZoneLayout?, placements: [MemberID: Placement], seats: [ZoneID: [BundleID]] = [:],
        remembered: [MemberID: Placement] = [:]
    ) {
        self.zoneLayout = zoneLayout
        self.placements = placements
        self.seats = seats
        self.remembered = remembered
    }

    private enum CodingKeys: String, CodingKey {
        case zoneLayout, placements, seats, remembered
    }

    /// A file from before `remembered` decodes with nothing remembered (SW-35).
    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        zoneLayout = try container.decodeIfPresent(ZoneLayout.self, forKey: .zoneLayout)
        placements = try container.decode([MemberID: Placement].self, forKey: .placements)
        seats = try container.decode([ZoneID: [BundleID]].self, forKey: .seats)
        remembered = try container.decodeIfPresent([MemberID: Placement].self, forKey: .remembered) ?? [:]
    }

    /// Seats `app` last in `zone`'s list, after taking it out of every
    /// other list, so it sits in one zone and the last seat wins.
    package mutating func seat(_ app: BundleID, in zone: ZoneID) {
        unseat(app)
        seats[zone, default: []].append(app)
    }

    /// Takes `app` out of every zone's list; a list left empty goes.
    package mutating func unseat(_ app: BundleID) {
        for (zone, apps) in seats where apps.contains(app) {
            let rest = apps.filter { $0 != app }
            seats[zone] = rest.isEmpty ? nil : rest
        }
    }

    /// The overlap rule: a layout of `rects`, each zone with a new id from
    /// the counters and the mark `accordions` gives its number (the old
    /// marks do not carry over), replaces the zone layout, and each member in
    /// a zone, whatever display its placement names, moves to the new zone
    /// that overlaps its old one most (the first of those equal within a
    /// tolerance, see `ZoneLayout.zone(overlappingMost:)`), keeping
    /// that display. Free placements stay. What the arrangement remembers
    /// of members away moves the same way. Each seated zone's apps move the
    /// same way; old zones that land on one new zone join their lists, in
    /// the old layout's order. Returns the new zone of each member that moved.
    @discardableResult
    package mutating func replaceZones(
        with rects: [ZoneRect], accordions: [TemplateAccordion], ids: inout IDCounters
    ) -> [MemberID: Zone] {
        let old = zoneLayout?.zones ?? []
        let layout = ZoneLayout(rects: rects, accordions: accordions, ids: &ids)
        zoneLayout = layout
        func remapped(_ placement: Placement) -> (placement: Placement, zone: Zone)? {
            guard case .zone(let id, let display) = placement, let from = old.first(where: { $0.id == id }),
                let to = layout.zone(overlappingMost: from.rect)
            else { return nil }
            return (.zone(id: to.id, display: display), to)
        }
        var moved: [MemberID: Zone] = [:]
        for (member, placement) in placements {
            guard let new = remapped(placement) else { continue }
            placements[member] = new.placement
            moved[member] = new.zone
        }
        for (member, placement) in remembered {
            guard let new = remapped(placement) else { continue }
            remembered[member] = new.placement
        }
        var remapped: [ZoneID: [BundleID]] = [:]
        for from in old {
            guard let apps = seats[from.id], let to = layout.zone(overlappingMost: from.rect) else { continue }
            remapped[to.id, default: []] += apps
        }
        seats = remapped
        return moved
    }
}
