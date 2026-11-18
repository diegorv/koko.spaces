/// What the desk shows: the active workspace, the active workspace being
/// arranged, or every window at once (show all).
package enum DeskView: Equatable, Sendable {
    case normal
    case building
    case showingAll
}
