/// An input to `WorkspaceState.handle(_:)`. Each case is handled by an
/// exhaustive switch (SW-40), so a new case lists every place it must be handled.
package enum Event: Equatable, Sendable {
    /// koko started. `persisted` is the runtime state read from disk, nil when there is none.
    case launched(persisted: WorkspaceState?, observation: Observation, bootSession: BootSessionID)
    /// A fresh observation, taken after an Accessibility, NSWorkspace, display or timer signal.
    case observed(Observation)
    /// An app was activated (⌘Tab, the Dock, a click) or its focused window changed. `focusedWindow`
    /// is the CoreGraphics id of the app's focused window, nil when it has none.
    case activated(pid: Int32, focusedWindow: UInt32?)
    /// Make a workspace the active one; for the active one, re-assert the desk.
    case switchTo(WorkspaceID)
    /// Create the next numbered, empty workspace and start building it.
    case newWorkspace
    /// A mouse event from the listen-only tap, or a ⇧ change during a drag.
    case pointer(PointerEvent)
    /// The user chose Quit: the last event before koko writes the runtime state and terminates.
    case quit
}
