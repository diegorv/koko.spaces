/// An app rule: a new window of `app` joins the workspace numbered
/// `workspace` instead of the one shown where it opened. With `switch` a
/// display also switches to that workspace and the window takes the
/// keyboard (crossings-and-rules owner decision 4). In `settings.json` it
/// reads `{"app": "com.google.Chrome", "workspace": 2}`, with
/// `"switch": true` only when set; a missing key reads false.
package struct AppRule: Codable, Equatable, Sendable {
    package var app: BundleID
    package var workspace: Int
    package var `switch`: Bool

    package init(app: BundleID, workspace: Int, switch: Bool = false) {
        self.app = app
        self.workspace = workspace
        self.switch = `switch`
    }

    private enum CodingKeys: String, CodingKey {
        case app, workspace, `switch`
    }

    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        app = try container.decode(BundleID.self, forKey: .app)
        workspace = try container.decode(Int.self, forKey: .workspace)
        self.switch = try container.decodeIfPresent(Bool.self, forKey: .switch) ?? false
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(app, forKey: .app)
        try container.encode(workspace, forKey: .workspace)
        if self.switch { try container.encode(true, forKey: .switch) }
    }

    /// The workspace numbers a rule or a preferred display may name.
    package static let numbers = 1...9

    /// `rules` with `app`'s rule set to `workspace` and `switch`: a new app's
    /// rule goes last, a ruled app's changes in place, and nil removes it. A
    /// nil `switch` keeps the ruled app's flag (false for a new rule). The
    /// number is not checked.
    package static func rules(
        _ rules: [AppRule], setting app: BundleID, to workspace: Int?, switch: Bool? = nil
    ) -> [AppRule] {
        var rules = rules
        if let workspace {
            if let index = rules.firstIndex(where: { $0.app == app }) {
                rules[index].workspace = workspace
                if let `switch` { rules[index].switch = `switch` }
            } else {
                rules.append(AppRule(app: app, workspace: workspace, switch: `switch` ?? false))
            }
        } else {
            rules.removeAll { $0.app == app }
        }
        return rules
    }

    /// The rules after a workspace's number goes from `old` to `new`
    /// (`renumberWorkspace`): the entries of each number move to the other,
    /// so a free number's entries go to the old one, and an entry whose
    /// number goes to nil (a workspace left with no number) is dropped. The
    /// core's copies and the Engine's settings use this one rule, and the
    /// profiles' preferences too (`DisplayProfile.renumbered`); it is the
    /// same with `old` and `new` exchanged.
    package static func renumbered(_ rules: [AppRule], from old: Int?, to new: Int?) -> [AppRule] {
        rules.compactMap { rule in
            exchanged(rule.workspace, old, new).map { AppRule(app: rule.app, workspace: $0, switch: rule.switch) }
        }
    }

    /// The entries of `byNumber` renumbered as `renumbered(_:from:to:)` renumbers rules.
    package static func renumbered<Value>(_ byNumber: [Int: Value], from old: Int?, to new: Int?) -> [Int: Value] {
        Dictionary(
            uniqueKeysWithValues: byNumber.compactMap { entry in
                exchanged(entry.key, old, new).map { ($0, entry.value) }
            })
    }

    private static func exchanged(_ number: Int, _ old: Int?, _ new: Int?) -> Int? {
        number == old ? new : number == new ? old : number
    }

    /// Reads the `appRules` list: a missing key or one that is not a list
    /// gives none; an entry that does not decode, names a workspace outside
    /// `numbers` or no app is dropped, as is a second rule for an app already
    /// ruled, the first winning.
    static func decode<Key: CodingKey>(from container: KeyedDecodingContainer<Key>, forKey key: Key) -> [AppRule] {
        let entries = (try? container.decodeIfPresent([Entry].self, forKey: key)) ?? []
        var seen: Set<BundleID> = []
        return entries.compactMap(\.rule).filter {
            numbers.contains($0.workspace) && !$0.app.rawValue.isEmpty && seen.insert($0.app).inserted
        }
    }

    /// One list entry, nil when it does not decode, so one bad entry does
    /// not drop the others.
    private struct Entry: Decodable {
        let rule: AppRule?

        init(from decoder: any Decoder) throws {
            rule = try? AppRule(from: decoder)
        }
    }
}
