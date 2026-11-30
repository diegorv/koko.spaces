import Foundation

/// The desk `koko arrangement save` saved for one profile and one monitor
/// combination (`WorkspaceState.combination`): the workspace each slot
/// showed, and each workspace's arrangement there. It changes only by
/// another save, and by a rename of one of its slots
/// (`renamingSlot(_:to:in:)`) (`.scratch/display-profiles/spec.md`).
package struct SavedArrangement: Codable, Equatable, Sendable {
    /// The workspace each slot showed, by slot (an unclassified display by its key).
    package var shown: [String: WorkspaceID]
    /// The display each slot was at the save: the placements name it, and
    /// an apply moves them to the display that has the slot then.
    package var displays: [String: DisplayID]
    /// Every workspace at the save, in the state's order.
    package var workspaces: [SavedWorkspace]
    /// The wall-clock time of the save, to the second; nil for a save
    /// written before saves were stamped, until it is saved again.
    package var savedAt: Date?

    package init(
        shown: [String: WorkspaceID], displays: [String: DisplayID], workspaces: [SavedWorkspace],
        savedAt: Date? = nil
    ) {
        self.shown = shown
        self.displays = displays
        self.workspaces = workspaces
        self.savedAt = savedAt
    }

    private enum CodingKeys: String, CodingKey {
        case shown, displays, workspaces, savedAt
    }

    /// A profile's saved arrangements, by combination, once its slot `old`
    /// is renamed `new` (`koko display-rule rename`): a combination that
    /// holds the slot is re-keyed from the slots the arrangement was saved
    /// with (`displays`, since a slot name may contain a comma), renamed as
    /// `SlotRule.renamed` renames them and sorted again, and so are the keys
    /// of `shown` and `displays`. Every other combination is left as it is.
    /// A re-keyed arrangement can meet a stale one under the new name (a
    /// removed rule's saved arrangements stay, so `new` may be a removed
    /// slot's name); the re-keyed one is kept.
    package static func renamingSlot(
        _ old: String, to new: String, in saved: [String: SavedArrangement]
    ) -> [String: SavedArrangement] {
        func renamed<Value>(_ map: [String: Value]) -> [String: Value] {
            Dictionary(
                map.map { (SlotRule.renamed($0.key, from: old, to: new), $0.value) }, uniquingKeysWith: { a, _ in a })
        }
        var result: [String: SavedArrangement] = [:]
        var rekeyed: [(String, SavedArrangement)] = []
        for (combination, arrangement) in saved {
            let held = arrangement.displays.keys.sorted()
            let pieces =
                held.joined(separator: ",") == combination
                ? held : combination.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            let slots = pieces.map { SlotRule.renamed($0, from: old, to: new) }
            guard slots != pieces else {
                result[combination] = arrangement
                continue
            }
            var arrangement = arrangement
            arrangement.shown = renamed(arrangement.shown)
            arrangement.displays = renamed(arrangement.displays)
            rekeyed.append((slots.sorted().joined(separator: ","), arrangement))
        }
        for (combination, arrangement) in rekeyed { result[combination] = arrangement }
        return result
    }

    /// `Saved <date and time>`, in the system's medium date and short time
    /// style and the local time zone; `Saved` alone for a save from before
    /// saves were stamped (`savedAt` nil).
    package static func savedTimeText(_ savedAt: Date?) -> String {
        guard let savedAt else { return "Saved" }
        return "Saved " + DateFormatter.localizedString(from: savedAt, dateStyle: .medium, timeStyle: .short)
    }

    /// `savedAt` is an optional key holding an ISO 8601 UTC string, such
    /// as `2026-11-28T23:20:05Z`.
    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        shown = try container.decode([String: WorkspaceID].self, forKey: .shown)
        displays = try container.decode([String: DisplayID].self, forKey: .displays)
        workspaces = try container.decode([SavedWorkspace].self, forKey: .workspaces)
        savedAt = try container.decodeIfPresent(String.self, forKey: .savedAt).map {
            try Date($0, strategy: .iso8601)
        }
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(shown, forKey: .shown)
        try container.encode(displays, forKey: .displays)
        try container.encode(workspaces, forKey: .workspaces)
        try container.encodeIfPresent(savedAt?.formatted(.iso8601), forKey: .savedAt)
    }
}
