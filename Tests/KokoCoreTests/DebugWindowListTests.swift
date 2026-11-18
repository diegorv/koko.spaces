import KokoCore
import Testing

struct DebugWindowListTests {
    private func row(_ app: String, _ title: String?, _ windowID: UInt32, _ workspace: String) -> DebugWindowList.Row {
        DebugWindowList.Row(app: app, title: title, windowID: windowID, workspace: workspace)
    }

    /// After a first launch with Terminal (11 "~", 12 untitled) and Finder (21
    /// "Downloads"), Terminal's 12 moves to an unnumbered "Scratch" and Finder's
    /// 21 to a workspace 2 appended after it, so the order of the workspaces, the
    /// order by app and the order by workspace number all differ.
    private var stateAcrossThreeWorkspaces: WorkspaceState {
        let frame = Frame(x: 40, y: 60, width: 800, height: 500)
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [Fixtures.window(11, frame, title: "~"), Fixtures.window(12, frame)]),
            Fixtures.app(
                pid: 601, bundleID: "com.apple.finder", windows: [Fixtures.window(21, frame, title: "Downloads")]),
        ])
        let configuration = state.currentConfiguration
        for (id, number, name, windowID) in [(2, nil, "Scratch", UInt32(12)), (3, 2, "Code", UInt32(21))] {
            var workspace = Workspace(
                id: WorkspaceID(rawValue: id), number: number, name: name,
                arrangements: [configuration: Arrangement(zoneLayouts: [:], placements: [:])])
            let memberID = state.workspaces[0].members.first { member in
                member.value.window.flatMap { state.windows[$0]?.binding.windowID } == windowID
            }?.key
            if let memberID, let member = state.workspaces[0].members.removeValue(forKey: memberID),
                let key = member.window
            {
                workspace.members[memberID] = member
                // Invariant 4: a window outside the active workspace is parked.
                state.windows[key]?.visibility = .parked(lastShown: frame)
                let placement = state.workspaces[0].arrangements[configuration]?.placements.removeValue(
                    forKey: memberID)
                workspace.arrangements[configuration]?.placements[memberID] = placement
            }
            state.workspaces.append(workspace)
        }
        return state
    }

    @Test func `an empty state lists no window`() {
        #expect(DebugWindowList(state: WorkspaceState()).rows == [])
    }

    @Test func `one row per tracked window with app, title, window id and workspace, by workspace number, then app`() {
        let state = stateAcrossThreeWorkspaces
        expectInvariantsHold(state)

        let rows = DebugWindowList(state: state).rows

        #expect(
            rows == [
                row("com.apple.Terminal", "~", 11, "Workspace 1"),
                row("com.apple.finder", "Downloads", 21, "Code"),
                row("com.apple.Terminal", nil, 12, "Scratch"),
            ])
        #expect(rows.count == state.windows.count)
    }

    @Test func `within one workspace the rows are ordered by app, then window id`() {
        let frame = Frame(x: 40, y: 60, width: 800, height: 500)
        let state = Fixtures.launchedState(apps: [
            Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(32, frame)]),
            Fixtures.app(pid: 601, bundleID: "com.apple.Safari", windows: [Fixtures.window(41, frame)]),
            Fixtures.app(pid: 701, bundleID: "com.apple.Terminal", windows: [Fixtures.window(31, frame)]),
        ])
        expectInvariantsHold(state)

        #expect(DebugWindowList(state: state).rows.map(\.windowID) == [41, 31, 32])
    }

    @Test func `a row reads as app, title, window id and workspace`() {
        #expect(row("com.apple.Terminal", "~", 11, "Workspace 1").text == "com.apple.Terminal · ~ · 11 · Workspace 1")
        #expect(row("com.apple.Terminal", nil, 12, "Code").text == "com.apple.Terminal · (no title) · 12 · Code")
    }
}
