/// What the pointer drop rule did on a mouse-up, handed out through
/// `handle`'s inout overload for the drop line (SW-48): the drop decides on
/// the drag as the up's own follow leaves it, which neither the state
/// before nor the state after holds, and on what `cross` and
/// `moveDividers` return.
package struct DropReport: Equatable, Sendable {
    /// The drag as the mouse-up's own follow left it, before it went idle.
    package let drag: DragState
    /// The branch the drop rule took; nil when no move or resize was under way.
    package let outcome: Outcome?

    package init(drag: DragState, outcome: Outcome?) {
        self.drag = drag
        self.outcome = outcome
    }

    package enum Outcome: Equatable, Sendable {
        /// The rule's guard refused the drop.
        case stayed(Refusal)
        /// The window was placed in `zone` of `display`, after crossing there when needed.
        case snapped(zone: ZoneID, display: DisplayID)
        /// The window crossed to `workspace`, shown on `display`, with a free placement.
        case crossed(display: DisplayID, workspace: WorkspaceID)
        /// A resize took the divider branch in `workspace`; the magnet or the
        /// minimum-width clamp may have left the layout as it was.
        case movedDividers(workspace: WorkspaceID)
        /// A free placement was recorded on the window's own display.
        case free
        /// A free drop `workspace` could not record: it has no arrangement for `configuration`.
        case freeNotRecorded(workspace: WorkspaceID, configuration: DisplayConfigurationID)
        /// The rule recorded no placement: a move with the cursor on
        /// another display than the window's own and the frame centred off
        /// it, a frame centred on no display, or a cross that `cross`
        /// refused, which still accepts the placement and can restore the
        /// window below the bar.
        case nothing
    }

    /// Why the guard refused a drop, in the guard's order. The raw value is
    /// the log's word (SW-48).
    package enum Refusal: String, Sendable {
        case showAll = "show all"
        /// The window is untracked or not shown.
        case notShown = "not shown"
        /// The window's own display is not connected.
        case displayNotConnected = "display not connected"
        case noOwner = "no owner"
        /// No display shows the window's workspace.
        case hiddenWorkspace = "hidden workspace"
    }
}
