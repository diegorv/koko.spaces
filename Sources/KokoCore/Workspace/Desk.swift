/// The one desk across every display (ADR-0007).
package struct Desk: Codable, Equatable, Sendable {
    /// Nil only before the first `launched` event; after it there is always one.
    package var active: WorkspaceID?
    package var previous: WorkspaceID?
    package var view: DeskView

    package init(active: WorkspaceID?, previous: WorkspaceID?, view: DeskView) {
        self.active = active
        self.previous = previous
        self.view = view
    }
}
