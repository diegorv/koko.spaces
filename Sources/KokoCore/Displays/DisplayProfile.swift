/// A named place the owner works in, such as `trabalho` or `casa`, with its
/// own slot rules and monitor preferences: a slot means the same thing
/// inside a profile, not across profiles (`.scratch/display-profiles/spec.md`).
package struct DisplayProfile: Codable, Equatable, Sendable {
    package var name: String
    /// In the order they were created, which breaks ties between rules.
    package var rules: [SlotRule]
    /// The slot each numbered workspace prefers, by number (`koko prefer`):
    /// a monitor that arrives with that slot shows the workspace when no
    /// saved arrangement covers the combination.
    package var preferredDisplays: [Int: String]

    package init(name: String, rules: [SlotRule] = [], preferredDisplays: [Int: String] = [:]) {
        self.name = name
        self.rules = rules
        self.preferredDisplays = preferredDisplays
    }

    private enum CodingKeys: String, CodingKey {
        case name, rules, preferredDisplays
    }

    /// A profile missing `rules` or `preferredDisplays` has none; a
    /// preference whose key is not a number in `AppRule.numbers`, or a
    /// `preferredDisplays` that is not an object of strings, is dropped.
    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let preferred = (try? container.decodeIfPresent([String: String].self, forKey: .preferredDisplays)) ?? [:]
        self.init(
            name: try container.decode(String.self, forKey: .name),
            rules: try container.decodeIfPresent([SlotRule].self, forKey: .rules) ?? [],
            preferredDisplays: Dictionary(
                preferred.compactMap { key, slot in
                    Int(key).flatMap { AppRule.numbers.contains($0) ? ($0, slot) : nil }
                }, uniquingKeysWith: { first, _ in first }))
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(rules, forKey: .rules)
        try container.encode(
            Dictionary(uniqueKeysWithValues: preferredDisplays.map { (String($0.key), $0.value) }),
            forKey: .preferredDisplays)
    }

    /// `profiles` after a workspace's number goes from `old` to `new`, each
    /// profile's preferences moved as `AppRule.renumbered` moves them.
    package static func renumbered(_ profiles: [DisplayProfile], from old: Int?, to new: Int?) -> [DisplayProfile] {
        profiles.map { profile in
            var profile = profile
            profile.preferredDisplays = AppRule.renumbered(profile.preferredDisplays, from: old, to: new)
            return profile
        }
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
