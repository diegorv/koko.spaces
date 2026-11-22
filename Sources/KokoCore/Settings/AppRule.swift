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
