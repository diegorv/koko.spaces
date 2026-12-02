/// What the focus border outlines: a projection of the state, never an
/// effect. The focused window is outlined only while it is a shown member
/// of a workspace some display shows, whichever display that is, not left
/// alone, placed in a zone in the current display configuration, with the
/// desk in the normal view and no drag under way.
package struct FocusBorderModel: Equatable, Sendable {
    /// The window's shown frame, global (SW-41); nil when nothing is outlined.
    package var frame: Frame?
    /// The outlined window's CoreGraphics window id, or nil when nothing is outlined.
    /// The border panel sits directly below this window and draws its stroke outside the window's frame.
    package var windowID: UInt32?

    package init(frame: Frame?, windowID: UInt32? = nil) {
        self.frame = frame
        self.windowID = windowID
    }

    package init(_ state: WorkspaceState) {
        guard state.drag == .idle, state.desk.view == .normal,
            let key = state.focusedWindow, let window = state.windows[key],
            !window.isLeftAlone, case .shown(let frame) = window.visibility,
            let workspace = state.workspaces.first(where: { $0.members.values.contains { $0.window == key } }),
            state.desk.shown.values.contains(workspace.id),
            let member = workspace.members.values.first(where: { $0.window == key }),
            case .zone = workspace.arrangements[state.currentConfiguration]?.placements[member.id]
        else {
            self.init(frame: nil)
            return
        }
        self.init(frame: frame, windowID: window.binding.windowID)
    }
}
