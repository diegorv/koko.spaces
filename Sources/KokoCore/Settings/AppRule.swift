/// An app rule: a new window of `app` joins the workspace numbered
/// `workspace` instead of the one shown where it opened. In `settings.json`
/// it reads `{"app": "com.google.Chrome", "workspace": 2}`.
package struct AppRule: Codable, Equatable, Sendable {
    package var app: BundleID
    package var workspace: Int

    package init(app: BundleID, workspace: Int) {
        self.app = app
        self.workspace = workspace
    }

    /// The workspace numbers a rule or a preferred display may name.
    package static let numbers = 1...9

    /// `rules` with `app`'s rule set to `workspace`: a new app's rule goes
    /// last, a ruled app's changes in place, and nil removes it. The number
    /// is not checked.
    package static func rules(_ rules: [AppRule], setting app: BundleID, to workspace: Int?) -> [AppRule] {
        var rules = rules
        if let workspace {
            if let index = rules.firstIndex(where: { $0.app == app }) {
                rules[index].workspace = workspace
            } else {
                rules.append(AppRule(app: app, workspace: workspace))
            }
        } else {
            rules.removeAll { $0.app == app }
        }
        return rules
    }

    /// The rules and preferred displays after a workspace's number goes from
    /// `old` to `new` (`renumberWorkspace`): the entries of each number move
    /// to the other, so a free number's entries go to the old one, and an
    /// entry whose number goes to nil (a workspace left with no number) is
    /// dropped. The core's copies and the Engine's settings use this one
    /// rule; it is the same with `old` and `new` exchanged.
    package static func renumbered(
        _ rules: [AppRule], _ preferredDisplays: [Int: DisplayID], from old: Int?, to new: Int?
    ) -> (rules: [AppRule], preferredDisplays: [Int: DisplayID]) {
        let exchanged = { (number: Int) -> Int? in number == old ? new : number == new ? old : number }
        return (
            rules.compactMap { rule in exchanged(rule.workspace).map { AppRule(app: rule.app, workspace: $0) } },
            Dictionary(
                uniqueKeysWithValues: preferredDisplays.compactMap { entry in
                    exchanged(entry.key).map { ($0, entry.value) }
                })
        )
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
