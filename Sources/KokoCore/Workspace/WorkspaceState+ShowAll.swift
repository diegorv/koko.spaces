extension WorkspaceState {
    /// The `showAll` rule (the spec's "Core rules"): the view becomes
    /// showingAll and every parked window is restored to its last shown
    /// frame. Memberships and placements do not change, so the active
    /// workspace is the one the desk returns to. While building it is
    /// refused with `finishBuildModeFirst` and changes nothing: build mode
    /// ends only when asked, never as a side effect of show all.
    /// `endShowAll` ends it; a hotkey or menu switch, or entering build
    /// mode, ends it too, with the HUD saying so (`handle(_:)`). Before the
    /// first launch nothing changes.
    mutating func showAll() -> [Effect] {
        guard isLaunched else { return [] }
        guard desk.view != .building else { return [Self.finishBuildModeFirst] }
        desk.view = .showingAll
        return restoreEveryParkedWindow()
    }

    /// The `endShowAll` rule, ⌃⌥⌘0 during show all and `koko show-all
    /// --off`: the normal view, every display re-asserted, so the hidden
    /// workspaces' windows are parked again, and the keyboard on the front
    /// window of the target display (`focusEffect(on:)`), never on a window
    /// just parked. Outside show all nothing changes.
    mutating func endShowAll() -> [Effect] {
        guard desk.view == .showingAll else { return [] }
        desk.view = .normal
        return reassertEveryDisplay() + (targetDisplay.map { focusEffect(on: $0) } ?? [])
    }

    /// The HUD line of a hotkey or menu row that ended show all as it
    /// switched, moved or entered build mode.
    static let showAllEnded = Effect.announce("Show all ended")

    /// Restores every parked window, left alone or not, to its last shown
    /// frame (invariant 5), in window-key order.
    mutating func restoreEveryParkedWindow() -> [Effect] {
        var restores: [Effect] = []
        for key in windows.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let window = windows[key], case .parked(let lastShown) = window.visibility else { continue }
            windows[key]?.visibility = .shown(frame: lastShown)
            restores.append(.restore(window: key, binding: window.binding, frame: lastShown))
        }
        return restores
    }
}
