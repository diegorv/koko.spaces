/// What the focus border outlines: a projection of the state, never an
/// effect. The focused window is outlined only while it is a shown member
/// of the active workspace (the main display's, not the focused display's,
/// until MVP 03 Issue 13), not left alone, placed in a zone in the current
/// display configuration, with the desk in the normal view and no drag
/// under way.
package struct FocusBorderModel: Equatable, Sendable {
    /// The window's shown frame, global (SW-41); nil when nothing is outlined.
    package var frame: Frame?

    package init(frame: Frame?) {
        self.frame = frame
    }

    package init(_ state: WorkspaceState) {
        guard state.drag == .idle, state.desk.view == .normal,
            let key = state.focusedWindow, let window = state.windows[key],
            !window.isLeftAlone, case .shown(let frame) = window.visibility,
            let main = state.mainDisplay, let workspace = state.shownWorkspace(on: main.id),
            let member = workspace.members.values.first(where: { $0.window == key }),
            case .zone = workspace.arrangements[state.currentConfiguration]?.placements[member.id]
        else {
            self.init(frame: nil)
            return
        }
        self.init(frame: frame)
    }
}
