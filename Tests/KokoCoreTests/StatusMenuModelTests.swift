import KokoCore
import Testing

struct StatusMenuModelTests {

    /// Workspace 1 from the first launch, then workspaces created in this order:
    /// "Music" (3), "Scratch" (no number), "Code" (2) and "Later" (no number).
    private var stateWithFiveWorkspaces: WorkspaceState {
        var state = Fixtures.launchedState()
        let created: [(Int?, String)] = [(3, "Music"), (nil, "Scratch"), (2, "Code"), (nil, "Later")]
        for (offset, (number, name)) in created.enumerated() {
            state.workspaces.append(
                Workspace(
                    id: WorkspaceID(rawValue: offset + 2), number: number, name: name,
                    arrangements: [state.currentConfiguration: Arrangement(zoneLayouts: [:], placements: [:])]))
        }
        state.desk.active = WorkspaceID(rawValue: 4)
        return state
    }

    private func row(_ id: Int, _ title: String, number: Int?, isChecked: Bool = false) -> StatusMenuModel.Item {
        .workspace(
            StatusMenuModel.WorkspaceRow(
                id: WorkspaceID(rawValue: id), title: title, isChecked: isChecked, number: number))
    }

    @Test func `the label shows the active workspace's name`() {
        let state = Fixtures.launchedState()
        expectInvariantsHold(state)

        #expect(StatusMenuModel(state: state).label == "Workspace 1")
    }

    @Test func `a 30-character name shows as its first 11 characters and an ellipsis`() {
        var state = Fixtures.launchedState()
        state.workspaces[0].name = "Thirty characters long, really"
        #expect(state.workspaces[0].name.count == 30)
        expectInvariantsHold(state)

        #expect(StatusMenuModel(state: state).label == "Thirty char…")
    }

    @Test func `a 12-character name shows whole`() {
        var state = Fixtures.launchedState()
        state.workspaces[0].name = "Twelve chars"

        #expect(StatusMenuModel(state: state).label == "Twelve chars")
    }

    @Test func `the menu lists Workspace 1 checked with its shortcut, then Quit`() {
        let model = StatusMenuModel(state: Fixtures.launchedState())

        #expect(model.items == [row(1, "Workspace 1", number: 1, isChecked: true), .quit])
    }

    @Test func `rows are ordered by number with a checkmark on the active one and unnumbered workspaces last`() {
        let state = stateWithFiveWorkspaces
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state)

        #expect(
            model.items == [
                row(1, "Workspace 1", number: 1),
                row(4, "Code", number: 2, isChecked: true),
                row(2, "Music", number: 3),
                row(3, "Scratch", number: nil),
                row(5, "Later", number: nil),
                .quit,
            ])
        #expect(model.label == "Code")
    }

    @Test func `numbered rows show the shortcut text and unnumbered rows show none`() {
        let rows = StatusMenuModel(state: stateWithFiveWorkspaces).items.compactMap { item in
            if case .workspace(let row) = item { row } else { nil }
        }

        #expect(rows.map(\.shortcut) == ["⌃⌥⌘1", "⌃⌥⌘2", "⌃⌥⌘3", nil, nil])
        #expect(rows.map(\.shortcutKey) == ["1", "2", "3", nil, nil])
    }
}
