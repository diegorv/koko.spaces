/// The whole workspace state: one value, changed only by `handle(_:)`
/// (ADR-0002) and written to one file (ADR-0005).
package struct WorkspaceState: Equatable, Sendable {
    package var schemaVersion: Int
    /// Bindings recorded in another boot session are invalid.
    package var bootSession: BootSessionID
    /// False while koko runs.
    package var cleanShutdown: Bool
    /// By number, then creation order.
    package var workspaces: [Workspace]
    package var desk: Desk
    /// Managed windows on the main display (MVP 01).
    package var windows: [WindowKey: TrackedWindow]
    /// As last observed, main display first.
    package var displays: [Display]
    package var nextIDs: IDCounters
    /// Transient, never part of the runtime state.
    package var drag: DragState = .idle
    /// The eligibility decisions made so far. Transient, never part of the runtime state.
    package var eligibility = Eligibility()
    /// Members that have had focus, most recent first, each once: sending
    /// the front window away focuses the next one. Transient, never part of
    /// the runtime state.
    package var focusHistory: [MemberID] = []
    /// The tracked window that has focus now, as the last `activated` event
    /// left it; nil when the focused window is one koko does not track.
    /// Transient, never part of the runtime state.
    package var focusedWindow: WindowKey?
    /// The new workspace the name prompt asks a name for, while the prompt
    /// is open: from `newWorkspace` until its name is confirmed, it is
    /// cancelled, a switch or build mode ends. Transient, never part of the
    /// runtime state.
    package var namePrompt: WorkspaceID?
    /// True from a display change seen while the left mouse button was down
    /// until the desk re-assert runs on the first observation with the
    /// button up (story 55). Transient, never part of the runtime state.
    package var isDeskReassertPending = false
    /// True from a desktop focus that leaves a window not Finder's (a send or
    /// a switch with no shown member left) until Finder's next `activated`
    /// event, the one that focus most likely causes. Should the desktop not
    /// take the keyboard, Finder's key window comes forward instead, which may
    /// be one parked in another workspace.
    /// Transient, never part of the runtime state.
    package var isFinderActivationPending = false

    /// The state before the first `launched` event: no workspace yet.
    package init() {
        schemaVersion = RuntimeStateCodec.currentSchemaVersion
        bootSession = BootSessionID(rawValue: 0)
        cleanShutdown = false
        workspaces = []
        desk = Desk(active: nil, previous: nil, view: .normal)
        windows = [:]
        displays = []
        nextIDs = IDCounters()
    }

    package var mainDisplay: Display? { displays.first(where: \.isMain) }

    package var currentConfiguration: DisplayConfigurationID {
        DisplayConfigurationID(displays: displays.map(\.id))
    }

    package var activeWorkspace: Workspace? {
        workspaces.first { $0.id == desk.active }
    }
}

/// The runtime state's JSON shape (ADR-0005): every stored property but the
/// transient `drag`, `eligibility`, `focusHistory` and `focusedWindow`, which
/// a decoded state starts afresh.
extension WorkspaceState: Codable {
    private enum CodingKeys: String, CodingKey {
        case schemaVersion, bootSession, cleanShutdown, workspaces, desk, windows, displays, nextIDs
    }
}
