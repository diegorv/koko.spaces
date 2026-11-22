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
    package var view: DeskView

    package init(
        shown: [DisplayID: WorkspaceID], previous: [DisplayID: WorkspaceID] = [:],
        returning: [DisplayID: WorkspaceID] = [:], view: DeskView
    ) {
        self.shown = shown
        self.previous = previous
        self.returning = returning
        self.view = view
    }

    /// A missing `previous` or `returning` decodes as an empty map.
    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        shown = try container.decode([DisplayID: WorkspaceID].self, forKey: .shown)
        previous = try container.decodeIfPresent([DisplayID: WorkspaceID].self, forKey: .previous) ?? [:]
        returning = try container.decodeIfPresent([DisplayID: WorkspaceID].self, forKey: .returning) ?? [:]
        view = try container.decode(DeskView.self, forKey: .view)
    }
}
