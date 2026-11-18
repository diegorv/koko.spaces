/// The zones a workspace uses on one display. Each workspace owns its own copy.
package struct ZoneLayout: Codable, Equatable, Sendable {
    package var zones: [Zone]

    package init(zones: [Zone]) {
        self.zones = zones
    }

    /// A copy of the template's zones, each with a new id from the counters (UX-8).
    package init(copying template: Template, ids: inout IDCounters) {
        self.init(zones: template.zones.map { Zone(id: ids.mintZoneID(), rect: $0) })
    }
}
