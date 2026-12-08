/// How the runtime state differs between two states, which decides when the
/// Engine writes it (ADR-0005).
package enum RuntimeStateChange: Equatable, Sendable {
    case none
    /// Only window titles changed: the Engine writes them debounced.
    case titlesOnly
    /// Anything else the runtime state holds: the Engine writes it before any effect.
    case other
}

extension WorkspaceState {
    /// How the runtime state changes from `self` to `next`. Only the part
    /// the file holds is compared: the drag state, the eligibility
    /// decisions, the focused window, the closed focused window
    /// (`closedFocus`), the focused display, the bare-desktop
    /// click, the windows under the last mouse-down, the accordion padding, the waiting place settings, the
    /// `pointerFollowsDisplay` setting, the place
    /// clock (each place's end of validity and close time), the restore
    /// bursts and the first sightings are part of `==`, never of the file.
    package func runtimeStateChange(to next: WorkspaceState) -> RuntimeStateChange {
        let before = persistedPart
        let after = next.persistedPart
        guard before != after else { return .none }
        return before.withoutTitles == after.withoutTitles ? .titlesOnly : .other
    }

    private var persistedPart: WorkspaceState {
        var state = self
        state.drag = .idle
        state.eligibility = Eligibility()
        state.focusedWindow = nil
        state.closedFocus = nil
        state.focusedDisplay = nil
        state.desktopClickDisplay = nil
        state.desktopClickSawNoTrackedFront = false
        state.unfollowedWindows = []
        state.accordionPadding = AccordionPadding.defaultPoints
        state.waitingPlaceSettings = WaitingPlaceSettings()
        state.pointerFollowsDisplay = true
        state.placeClock = PlaceClock()
        state.restoreBursts = RestoreBursts()
        state.firstSightings = [:]
        return state
    }

    private var withoutTitles: WorkspaceState {
        var state = self
        for key in state.windows.keys {
            state.windows[key]?.fingerprint.title = nil
        }
        return state
    }
}
