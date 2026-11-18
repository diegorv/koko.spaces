/// A reusable zone layout the user picks from. Choosing one copies its zones
/// into the workspace, so later edits never flow back here.
package struct Template: Equatable, Sendable {
    package let name: String
    package let zones: [ZoneRect]

    package init(name: String, zones: [ZoneRect]) {
        self.name = name
        self.zones = zones
    }
}
