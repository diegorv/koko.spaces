/// Everything a workspace remembers for one display configuration.
package struct Arrangement: Codable, Equatable, Sendable {
    /// Copies of templates, never references (UX-8).
    package var zoneLayouts: [DisplayID: ZoneLayout]
    package var placements: [MemberID: Placement]

    package init(zoneLayouts: [DisplayID: ZoneLayout], placements: [MemberID: Placement]) {
        self.zoneLayouts = zoneLayouts
        self.placements = placements
    }
}
