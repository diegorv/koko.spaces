extension WorkspaceState {
    /// The `moveShownWorkspace` rule (⌃⌥⌘→, ⌃⌥⌘←): the target display
    /// (`targetDisplay`) and the display after it in `displaysInReadingOrder`
    /// (before it for `.previous`, wrapping around) swap their shown
    /// workspaces, as `swapShownWorkspaces(from:to:)` does, with the target
    /// display as the source and the neighbour as the destination.
    ///
    /// A target display that shows nothing changes nothing. With one display
    /// connected nothing changes and "No other display" is announced.
    mutating func moveShownWorkspace(_ direction: DisplayDirection) -> [Effect] {
        guard let source = targetDisplay, desk.shown[source] != nil else { return [] }
        let order = displaysInReadingOrder.map(\.id)
        guard order.count > 1 else { return [.announce("No other display")] }
        guard let index = order.firstIndex(of: source) else { return [] }
        let step = direction == .next ? 1 : order.count - 1
        let destination = order[(index + step) % order.count]
        return swapShownWorkspaces(from: source, to: destination)
    }

    /// The `swapShownWorkspaces` rule (`koko move-workspace`, and the body of
    /// ⌃⌥⌘→ and ⌃⌥⌘←): `source` and `destination` swap their shown
    /// workspaces, so neither is left empty and any other display is
    /// untouched. `destination` becomes the focused display and the moved
    /// workspace's front member is focused there (`focusEffect(on:)`), so
    /// the keyboard goes with it.
    ///
    /// Like a switch, it ends show all, build mode and the name prompt (a new
    /// workspace keeps its default name) and forgets a bare-desktop click.
    /// `previous` and `returning` are not touched: no workspace was hidden.
    /// Placements are not rewritten: the re-assert of every display restores
    /// each member shown with another display as its own to its placement
    /// resolved on the display that now shows it, so a move there and back
    /// puts every window back at its frame. A window left alone gets no
    /// effect and follows when it comes back (`followComebacks`).
    ///
    /// The same display twice, or a display that shows no workspace (one
    /// that is not connected included, invariant 1), changes nothing.
    mutating func swapShownWorkspaces(from source: DisplayID, to destination: DisplayID) -> [Effect] {
        guard source != destination, let moved = desk.shown[source], let arriving = desk.shown[destination]
        else { return [] }
        desk.view = .normal
        desk.buildDisplay = nil
        namePrompt = nil
        desktopClickDisplay = nil
        desk.shown[source] = arriving
        desk.shown[destination] = moved
        focusedDisplay = destination
        return reassertEveryDisplay() + focusEffect(on: destination)
    }
}
