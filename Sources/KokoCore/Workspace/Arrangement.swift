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
}
