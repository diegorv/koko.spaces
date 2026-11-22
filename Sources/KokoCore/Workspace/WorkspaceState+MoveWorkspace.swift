extension WorkspaceState {
    /// The `moveShownWorkspace` rule (⌃⌥⌘→, ⌃⌥⌘←): the target display
    /// (`targetDisplay`) and the display after it in `displaysInReadingOrder`
    /// (before it for `.previous`, wrapping around) swap their shown
    /// workspaces, so neither is left empty and any other display is
    /// untouched. The destination becomes the focused display and the
    /// moved workspace's front member is focused there (`focusEffect(on:)`),
    /// so the keyboard goes with it.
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
    /// With one display connected nothing changes and "No other display" is
    /// announced.
    mutating func moveShownWorkspace(_ direction: DisplayDirection) -> [Effect] {
        guard let source = targetDisplay, let moved = desk.shown[source] else { return [] }
        let order = displaysInReadingOrder.map(\.id)
        guard order.count > 1 else { return [.announce("No other display")] }
        guard let index = order.firstIndex(of: source) else { return [] }
        let step = direction == .next ? 1 : order.count - 1
        let destination = order[(index + step) % order.count]
        guard let arriving = desk.shown[destination] else { return [] }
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
