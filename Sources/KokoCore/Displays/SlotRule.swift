import Foundation

/// A profile's rule naming a slot, such as `externo 01`: a display matches
/// it when its CoreGraphics UUID is in `uuids`, or when its name contains
/// `nameContains`, ignoring case.
package struct SlotRule: Codable, Equatable, Sendable {
    package var slot: String
    /// Nil for a rule that matches by UUID only.
    package var nameContains: String?
    package var uuids: [String]

    package init(slot: String, nameContains: String? = nil, uuids: [String] = []) {
        self.slot = slot
        self.nameContains = nameContains
        self.uuids = uuids
    }

    private enum CodingKeys: String, CodingKey {
        case slot, nameContains, uuids
    }

    /// A rule missing `uuids` matches by name only, so a hand-written rule
    /// may leave the list out.
    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            slot: try container.decode(String.self, forKey: .slot),
            nameContains: try container.decodeIfPresent(String.self, forKey: .nameContains),
            uuids: try container.decodeIfPresent([String].self, forKey: .uuids) ?? [])
    }

    /// The slot of the Mac's own panel, whatever the rules say.
    package static let builtIn = "built-in"
    /// What the CLI prints for a display no rule matches.
    package static let unclassified = "unclassified"

    /// The slot of each display that has one. The built-in panel is
    /// `built-in`. Any other display takes the first rule, in `rules` order
    /// (the order they were created), whose UUIDs list its UUID, else the
    /// first whose text its name contains; a display whose name is not known
    /// yet (nil or empty) matches only by UUID. Displays that match the same
    /// rule are told apart by position, as `DisplayID.identify` orders them:
    /// `externo 01#0`, `externo 01#1`. A display no rule matches has no
    /// entry: it is unclassified and keeps its display key.
    package static func slots(of displays: [Display], rules: [SlotRule]) -> [DisplayID: String] {
        var slots: [DisplayID: String] = [:]
        var matched: [Int: [Display]] = [:]
        for display in displays {
            if display.isBuiltIn {
                slots[display.id] = builtIn
            } else if let rule = rule(for: display, in: rules) {
                matched[rule, default: []].append(display)
            }
        }
        for (rule, group) in matched {
            guard group.count > 1 else {
                slots[group[0].id] = rules[rule].slot
                continue
            }
            let ordered = group.sorted { ($0.frame.x, $0.frame.y) < ($1.frame.x, $1.frame.y) }
            for (index, display) in ordered.enumerated() {
                slots[display.id] = "\(rules[rule].slot)#\(index)"
            }
        }
        return slots
    }

    /// `key` once the slot `old` is renamed `new`: `old` itself, and a
    /// monitor of its rule numbered `old#<n>` (`slots(of:rules:)`), take the
    /// new name; any other key, such as a longer name that starts with
    /// `old`, is returned as it is. Compared with case, as a slot is stored.
    package static func renamed(_ key: String, from old: String, to new: String) -> String {
        if key == old { return new }
        let prefix = old + "#"
        guard key.hasPrefix(prefix) else { return key }
        let number = key.dropFirst(prefix.count)
        guard !number.isEmpty, number.allSatisfy({ $0.isASCII && $0.isNumber }) else { return key }
        return new + "#" + number
    }

    /// The slots a workspace may prefer in a profile with `rules`, which
    /// `koko prefer` accepts and the Settings window offers: `built-in`, the
    /// rules' slots in order, then each of `displays`' slots (`externo
    /// 01#1`), in the order given, that is not already listed.
    package static func preferable(rules: [SlotRule], displays: [Display]) -> [String] {
        var known = [builtIn] + rules.map(\.slot)
        let connected = slots(of: displays, rules: rules)
        for display in displays {
            if let slot = connected[display.id], !known.contains(slot) { known.append(slot) }
        }
        return known
    }

    /// The index in `rules` of the rule `display` matches: by UUID first, then by name.
    package static func rule(for display: Display, in rules: [SlotRule]) -> Int? {
        if let byUUID = rules.firstIndex(where: { $0.uuids.contains(display.id.uuid) }) { return byUUID }
        guard let name = display.name, !name.isEmpty else { return nil }
        return rules.firstIndex { rule in
            guard let text = rule.nameContains, !text.isEmpty else { return false }
            return name.range(of: text, options: .caseInsensitive) != nil
        }
    }
}
