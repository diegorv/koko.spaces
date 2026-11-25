/// What each display shows, keyed by display id, never by "main": the main
/// display changes when the lid closes (ADR-0010).
package struct Desk: Codable, Equatable, Sendable {
    /// The workspace each connected display shows. Empty before the first
    /// `launched` event and while no main display is known.
    package var shown: [DisplayID: WorkspaceID]
    /// The workspace each display showed before its last switch.
    package var previous: [DisplayID: WorkspaceID]
    /// The workspace each display that is gone gets back when it returns.
    package var returning: [DisplayID: WorkspaceID]
    /// The returning workspace each connected display took by itself when
    /// a display went away (its own workspace had no members) and still
    /// shows, with no switch or workspace move on it since. A replug takes
    /// a returning workspace back from another display only when that
    /// display holds it; one the owner put there stays (ADR-0010).
    package var held: [DisplayID: WorkspaceID]
    package var view: DeskView
    /// The one display build mode works on: the target display when build
    /// mode started or ⌃⌥⌘N was pressed (owner question 8). Set exactly
    /// while the view is building (invariant 10).
    package var buildDisplay: DisplayID?

    package init(
        shown: [DisplayID: WorkspaceID], previous: [DisplayID: WorkspaceID] = [:],
        returning: [DisplayID: WorkspaceID] = [:], held: [DisplayID: WorkspaceID] = [:], view: DeskView,
        buildDisplay: DisplayID? = nil
    ) {
        self.shown = shown
        self.previous = previous
        self.returning = returning
        self.held = held
        self.view = view
        self.buildDisplay = buildDisplay
    }

    /// A missing `previous`, `returning` or `held` decodes as an empty map,
    /// and a missing `buildDisplay` (a file written before it existed) as nil.
    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        shown = try container.decode([DisplayID: WorkspaceID].self, forKey: .shown)
        previous = try container.decodeIfPresent([DisplayID: WorkspaceID].self, forKey: .previous) ?? [:]
        returning = try container.decodeIfPresent([DisplayID: WorkspaceID].self, forKey: .returning) ?? [:]
        held = try container.decodeIfPresent([DisplayID: WorkspaceID].self, forKey: .held) ?? [:]
        view = try container.decode(DeskView.self, forKey: .view)
        buildDisplay = try container.decodeIfPresent(DisplayID.self, forKey: .buildDisplay)
    }
}
