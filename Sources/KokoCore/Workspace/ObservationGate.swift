/// Whether the observed rules ignore an observation and which of their work
/// waits, as `WorkspaceState.observationGate(for:)` reads it from the state
/// before the observation. The rules branch on it, and the event log names
/// its reasons, so a log line never tests the rules again (SW-48). Each
/// member is computed whatever the others say.
package struct ObservationGate: Equatable, Sendable {
    /// Why the rules ignore the whole observation. The raw value is the log word.
    package enum Ignored: String, Sendable {
        /// The session is locked: the observation may show no windows.
        case locked
        /// The observation read no display, as on a wake before they return.
        case noDisplays = "no displays"
    }

    /// Why the displays are not settled. The raw value is the log word.
    package enum Unsettled: String, Sendable {
        /// The observation shows other displays than the state holds
        /// (`hasSameDisplays(as:)`): a plug, an unplug, a frame change.
        case displaysUnsettled = "displays unsettled"
        /// A display change's desk re-assert waits for the button to be up
        /// (`WorkspaceState.isDeskReassertPending`).
        case reassertPending = "reassert pending"
    }

    /// Why the observation is ignored: locked before no displays; nil when it is handled.
    package let ignored: Ignored?
    /// Why the displays are not settled, a display change before a pending
    /// re-assert; nil when they are. Unsettled, no window crosses or escapes
    /// and no stray is rescued.
    package let unsettled: Unsettled?
    /// The left button is down: put-backs, fills, joins, rules, seats, the
    /// bar rule, re-parks, the rescue and a display change's re-assert wait
    /// for it to be up (story 55). Frame follows and size reports skip it
    /// too, read per window from the observation's own button state.
    package let waitsForButtonUp: Bool

    /// The displays are unchanged and no desk re-assert is pending.
    package var isSettled: Bool { unsettled == nil }

    /// The observation's displays differ from the state's in configuration,
    /// main display or a known display's frame (`hasSameDisplays(as:)`); not
    /// in order or a visible frame alone. Computed whatever `ignored` says,
    /// and the state may still not take the displays: one with no main
    /// display is refused (`adoptDisplays`).
    package var isDisplayChange: Bool { unsettled == .displaysUnsettled }

    package init(ignored: Ignored?, unsettled: Unsettled?, waitsForButtonUp: Bool) {
        self.ignored = ignored
        self.unsettled = unsettled
        self.waitsForButtonUp = waitsForButtonUp
    }
}

extension WorkspaceState {
    /// The gate of `observation`, asked of the state before it, before the
    /// observed rule adopts its displays: asked after, a display change would
    /// read as settled. Pure.
    package func observationGate(for observation: Observation) -> ObservationGate {
        let ignored: ObservationGate.Ignored? =
            if observation.isSessionLocked { .locked } else if observation.displays.isEmpty { .noDisplays } else { nil }
        let unsettled: ObservationGate.Unsettled? =
            if !hasSameDisplays(as: observation) {
                .displaysUnsettled
            } else if isDeskReassertPending { .reassertPending } else { nil }
        return ObservationGate(
            ignored: ignored, unsettled: unsettled, waitsForButtonUp: observation.isLeftMouseDown)
    }
}
