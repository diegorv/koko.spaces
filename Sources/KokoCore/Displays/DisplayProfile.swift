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

extension DisplayProfile {
    /// The one profile whose rules classify a connected display, with the
    /// first such display in `displays` order; nil when no profile does or
    /// more than one does, which keeps the last active profile. The built-in
    /// panel is `built-in` in every profile, so it matches none.
    package static func chosen(by displays: [Display], among profiles: [DisplayProfile])
        -> (name: String, display: Display)?
    {
        let matches = profiles.compactMap { profile -> (name: String, display: Display)? in
            let slots = SlotRule.slots(of: displays, rules: profile.rules)
            return displays.first { !$0.isBuiltIn && slots[$0.id] != nil }.map { (profile.name, $0) }
        }
        return matches.count == 1 ? matches[0] : nil
    }
}
