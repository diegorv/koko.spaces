/// A named place the owner works in, such as `trabalho` or `casa`, with its
/// own slot rules: a slot means the same thing inside a profile, not across
/// profiles (`.scratch/display-profiles/spec.md`).
package struct DisplayProfile: Codable, Equatable, Sendable {
    package var name: String
    /// In the order they were created, which breaks ties between rules.
    package var rules: [SlotRule]

    package init(name: String, rules: [SlotRule] = []) {
        self.name = name
        self.rules = rules
    }

    private enum CodingKeys: String, CodingKey {
        case name, rules
    }

    /// A profile missing `rules` has none.
    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            name: try container.decode(String.self, forKey: .name),
            rules: try container.decodeIfPresent([SlotRule].self, forKey: .rules) ?? [])
    }
}
