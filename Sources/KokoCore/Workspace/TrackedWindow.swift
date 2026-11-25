import CoreGraphics

/// A managed window koko currently knows. A window without a live binding is
/// not tracked, so the binding is never optional.
package struct TrackedWindow: Codable, Equatable, Sendable {
    package let key: WindowKey
    package var binding: LiveBinding
    package var fingerprint: Fingerprint
    /// The display the window is shown on, or was last shown on while
    /// parked: where it joined, was restored or was found at a relaunch. A
    /// display change makes it the new main display.
    package var display: DisplayID
    package var visibility: Visibility
    /// Minimized, app hidden, or in native fullscreen right now.
    package var isLeftAlone: Bool
    /// The top-left macOS reported for the window once its park landed
    /// (`Event.parkLanded`) or while it was seen parked, at a park point
    /// (`WorkspaceState.isParkPoint`), which can differ from the requested
    /// one: macOS may refuse a park's y. Kept
    /// outside `visibility` so that it outlives the switch that restores the
    /// window, since a failed or in-flight restore leaves it there. Nil
    /// before either, once the window is seen shown on its own display, and
    /// after a display change; a state saved without it loads as nil.
    package var parkedTopLeft: CGPoint?
    /// The frame koko last moved the window down from, off the bar's band
    /// (`WorkspaceState.keepBelowBar`). Seen at that frame again, its app
    /// put it back, and koko leaves it there so that the two do not fight.
    /// Nil before any such move and after any other restore koko sends for
    /// the window (`WorkspaceState.handle`); a state saved without it loads
    /// as nil.
    package var barMovedFrom: Frame?
    /// The frame of koko's last restore of the window (`WorkspaceState.handle`)
    /// while no observation has seen the window since that restore landed.
    /// The first frame seen after it is the answer to koko's own move: the
    /// same frame changes nothing, and another one is the frame the app
    /// settled on, which a free placement on the window's own display takes,
    /// while one mapped from another display keeps its frame there
    /// (`WorkspaceState.refresh`). Nil once seen; a state saved without it
    /// loads as nil.
    package var unansweredRestore: Frame?
    /// The frame of koko's put-back of the window after another app moved
    /// it onto another display (`WorkspaceState.putBack`), until the answer
    /// to a restore is seen. An answer to that put-back still on the other
    /// display is final: the window crosses instead of being put back on
    /// every scan. A state saved without it loads as nil.
    package var putBackFrame: Frame?

    package init(
        key: WindowKey, binding: LiveBinding, fingerprint: Fingerprint, display: DisplayID,
        visibility: Visibility, isLeftAlone: Bool, parkedTopLeft: CGPoint? = nil
    ) {
        self.key = key
        self.binding = binding
        self.fingerprint = fingerprint
        self.display = display
        self.visibility = visibility
        self.isLeftAlone = isLeftAlone
        self.parkedTopLeft = parkedTopLeft
    }
}
