/// What the Debug submenu lists: every tracked window with the app it belongs
/// to, its title, its CoreGraphics window id and its workspace. A pure
/// projection of the state, like the status menu model.
package struct DebugWindowList: Equatable, Sendable {
    /// One tracked window.
    package struct Row: Hashable, Sendable {
        /// The app's bundle id.
        package let app: String
        /// The last non-empty title, nil when the window never had one.
        package let title: String?
        package let windowID: UInt32
        /// The name of the workspace the window is a member of.
        package let workspace: String

        package init(app: String, title: String?, windowID: UInt32, workspace: String) {
            self.app = app
            self.title = title
            self.windowID = windowID
            self.workspace = workspace
        }

        /// The row as the menu shows it, as "com.apple.Terminal · ~ · 11 · Workspace 1".
        package var text: String {
            "\(app) · \(title ?? "(no title)") · \(windowID) · \(workspace)"
        }
    }

    /// By workspace number, unnumbered workspaces last, then by app, then by
    /// window id so the order never depends on dictionary order.
    package let rows: [Row]

    package init(state: WorkspaceState) {
        // Invariant 2: every tracked window is a member of exactly one
        // workspace, so walking the members gives one row per tracked window.
        let sorted = state.workspaces.flatMap { workspace in
            workspace.members.values.compactMap { member -> (Int, Row)? in
                guard let key = member.window, let window = state.windows[key] else { return nil }
                let row = Row(
                    app: window.fingerprint.app.rawValue, title: window.fingerprint.title,
                    windowID: window.binding.windowID, workspace: workspace.name)
                return (workspace.number ?? Int.max, row)
            }
        }
        .sorted { ($0.0, $0.1.app, $0.1.windowID) < ($1.0, $1.1.app, $1.1.windowID) }
        rows = sorted.map(\.1)
    }
}
