import Foundation

/// The desk `koko arrangement save` saved for one profile and one monitor
/// combination (`WorkspaceState.combination`): the workspace each slot
/// showed, and each workspace's arrangement there. It changes only by
/// another save (`.scratch/display-profiles/spec.md`).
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
