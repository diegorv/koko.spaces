/// A reusable zone layout the user picks from. Choosing one copies its zones
/// into the workspace, so later edits never flow back here. Its zones are
/// fractions of a display's visible frame, so it fits any display size.
package struct Template: Codable, Equatable, Sendable {
    package let name: String
    package let zones: [ZoneRect]

    package init(name: String, zones: [ZoneRect]) {
        self.name = name
        self.zones = zones
    }
}
