/// Which way a workspace move goes in the display order
/// (`WorkspaceState.displaysInReadingOrder`), wrapping around at either end.
package enum DisplayDirection: Equatable, Sendable {
    case next, previous
}
