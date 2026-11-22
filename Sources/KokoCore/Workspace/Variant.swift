/// One named way a workspace is arranged ("side by side", "stacked"): its
/// own zones, dividers and the placement of each member, for each display
/// configuration. The active variant always holds the current state: there
/// is no save step.
package struct Variant: Codable, Equatable, Sendable {
    package var name: String
    package var arrangements: [DisplayConfigurationID: Arrangement]

    package init(name: String, arrangements: [DisplayConfigurationID: Arrangement]) {
        self.name = name
        self.arrangements = arrangements
    }
}
