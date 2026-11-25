extension WorkspaceState {
    /// The `moveShownWorkspace` rule (⌃⌥⌘⇧→, ⌃⌥⌘⇧←): the target display's
    /// workspace (`targetDisplay`) moves to the display after it in
    /// `displaysInReadingOrder` (before it for `.previous`, wrapping around),
    /// as `moveWorkspaceToDisplay(from:to:)` moves it.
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
        return moveWorkspaceToDisplay(from: source, to: destination)
    }

    /// The `moveWorkspaceToDisplay` rule (`koko move-workspace` of a
    /// workspace another display shows, and the body of ⌃⌥⌘⇧→ and ⌃⌥⌘⇧←,
    /// ADR-0014): the workspace `source` shows goes to `destination`, and the
    /// one `destination` showed is hidden and becomes its `previous`, so
    /// ⌃⌥⌘B there brings it back. That workspace never fills `source`, so a
    /// move never ends as a swap. `source` shows the first of: the
    /// lowest-numbered hidden workspace whose preferred display
    /// (`preferredDisplays`) is `source`; the lowest-numbered hidden empty
    /// workspace that prefers no other connected display; a new workspace,
    /// minted as ⌃⌥⌘N mints it, with no name prompt and no build mode.
    /// `source`'s `previous` and every `returning` entry are not touched.
    ///
    /// `destination` becomes the focused display and the moved workspace's
    /// front member is focused there (`focusEffect(on:)`), so the keyboard
    /// goes with it. The re-assert of every display parks the hidden
    /// workspace's windows and restores those of the workspace `source` now
    /// shows; placements are not rewritten. Last, "<source's name> now shows
    /// <workspace name>" is announced, with " (new)" when it was minted: the
    /// HUD for the hotkey, a line of the reply's `messages` for the CLI. A
    /// display with no name (`Display.name`) is named by its key.
    ///
    /// Like a switch, it ends show all, and build mode and the name prompt
    /// when `source` or `destination` is the build display (a new workspace
    /// keeps its default name), and forgets a bare-desktop click.
    /// The same display twice, or a display that shows no workspace (one
    /// that is not connected included, invariant 1), changes nothing.
    mutating func moveWorkspaceToDisplay(from source: DisplayID, to destination: DisplayID) -> [Effect] {
        guard source != destination, let moved = desk.shown[source], let arriving = desk.shown[destination]
        else { return [] }
        endModes(changing: [source, destination])
        desktopClickDisplay = nil
        desk.shown[destination] = moved
        desk.previous[destination] = arriving
        let connected = Set(displays.map(\.id))
        let preferences = preferredDisplays
        let preferred = { (workspace: Workspace) in workspace.number.flatMap { preferences[$0] } }
        let kept =
            lowestHiddenWorkspace(where: { $0.id != arriving && preferred($0) == source })
            ?? lowestHiddenWorkspace(where: { workspace in
                guard workspace.id != arriving, workspace.members.isEmpty else { return false }
                return preferred(workspace).map { $0 == source || !connected.contains($0) } ?? true
            })
        let filler = kept ?? mintWorkspace()
        desk.shown[source] = filler
        focusedDisplay = destination
        let displayName = displays.first { $0.id == source }?.name ?? source.key
        let workspaceName = workspaces.first { $0.id == filler }?.name ?? ""
        let announce = "\(displayName) now shows \(workspaceName)" + (kept == nil ? " (new)" : "")
        return reassertEveryDisplay() + focusEffect(on: destination) + [.announce(announce)]
    }

    /// The `swapShownWorkspaces` rule (`koko swap`): `source` and
    /// `destination` swap their shown workspaces, so neither is left empty
    /// and any other display is untouched. `destination` becomes the focused
    /// display and the moved workspace's front member is focused there
    /// (`focusEffect(on:)`), so the keyboard goes with it.
    ///
    /// Like a switch, it ends show all, and build mode and the name prompt
    /// when `source` or `destination` is the build display (a new workspace
    /// keeps its default name), and forgets a bare-desktop click.
    /// `previous` and `returning` are not touched: no workspace was hidden.
    /// Placements are not rewritten: the re-assert of every display restores
    /// each member shown with another display as its own to its placement
    /// resolved on the display that now shows it, so a swap there and back
    /// puts every window back at its frame. A window left alone gets no
    /// effect and follows when it comes back (`followComebacks`).
    ///
    /// The same display twice, or a display that shows no workspace (one
    /// that is not connected included, invariant 1), changes nothing.
    mutating func swapShownWorkspaces(from source: DisplayID, to destination: DisplayID) -> [Effect] {
        guard source != destination, let moved = desk.shown[source], let arriving = desk.shown[destination]
        else { return [] }
        endModes(changing: [source, destination])
        desktopClickDisplay = nil
        desk.shown[source] = arriving
        desk.shown[destination] = moved
        focusedDisplay = destination
        return reassertEveryDisplay() + focusEffect(on: destination)
    }
}
