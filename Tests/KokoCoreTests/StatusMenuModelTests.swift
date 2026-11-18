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

        #expect(StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false).label == "Workspace 1")
    }

    @Test func `a 30-character name shows as its first 11 characters and an ellipsis`() {
        var state = Fixtures.launchedState()
        state.workspaces[0].name = "Thirty characters long, really"
        #expect(state.workspaces[0].name.count == 30)
        expectInvariantsHold(state)

        #expect(StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false).label == "Thirty char…")
    }

    @Test func `a 12-character name shows whole`() {
        var state = Fixtures.launchedState()
        state.workspaces[0].name = "Twelve chars"

        #expect(StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false).label == "Twelve chars")
    }

    @Test func `the menu lists Workspace 1 checked with its shortcut, then Quit`() {
        let model = StatusMenuModel(state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(model.items == [row(1, "Workspace 1 · 0 windows", number: 1, isChecked: true), .quit])
    }

    @Test func `rows are ordered by number with a checkmark on the active one and unnumbered workspaces last`() {
        let state = stateWithFiveWorkspaces
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(
            model.items == [
                row(1, "Workspace 1 · 0 windows", number: 1),
                row(4, "Code · 0 windows", number: 2, isChecked: true),
                row(2, "Music · 0 windows", number: 3),
                row(3, "Scratch · 0 windows", number: nil),
                row(5, "Later · 0 windows", number: nil),
                .quit,
            ])
        #expect(model.label == "Code")
    }

    @Test func `numbered rows show the shortcut text and unnumbered rows show none`() {
        let rows = StatusMenuModel(state: stateWithFiveWorkspaces, trust: .trusted, isNativeTilingOn: false).items
            .compactMap { item in
                if case .workspace(let row) = item { row } else { nil }
            }

        #expect(rows.map(\.shortcut) == ["⌃⌥⌘1", "⌃⌥⌘2", "⌃⌥⌘3", nil, nil])
        #expect(rows.map(\.shortcutKey) == ["1", "2", "3", nil, nil])
    }

    @Test func `untrusted shows the warning glyph and the Accessibility row first`() {
        let model = StatusMenuModel(state: Fixtures.launchedState(), trust: .untrusted, isNativeTilingOn: false)

        #expect(model.showsWarning)
        #expect(
            model.items == [
                .accessibilityNeeded(detail: nil), row(1, "Workspace 1 · 0 windows", number: 1, isChecked: true), .quit,
            ])
        #expect(StatusMenuModel.accessibilityNeededTitle == "Accessibility permission needed")
    }

    @Test func `after a revocation the Accessibility row also says windows stay parked until it is granted`() {
        let model = StatusMenuModel(state: Fixtures.launchedState(), trust: .revoked, isNativeTilingOn: false)

        #expect(model.showsWarning)
        #expect(
            model.items.first
                == .accessibilityNeeded(detail: "Windows stay parked until the permission is granted again."))
    }

    @Test func `trusted shows neither the warning glyph nor the Accessibility row`() {
        let model = StatusMenuModel(state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(!model.showsWarning)
        #expect(!model.items.contains { if case .accessibilityNeeded = $0 { true } else { false } })
    }

    @Test(arguments: [AccessibilityTrust.untrusted, .revoked, .trusted])
    func `the tiling row shows only while native tiling is on`(trust: AccessibilityTrust) {
        let on = StatusMenuModel(state: Fixtures.launchedState(), trust: trust, isNativeTilingOn: true)
        let off = StatusMenuModel(state: Fixtures.launchedState(), trust: trust, isNativeTilingOn: false)

        #expect(on.items.filter { $0 == .nativeTilingOn }.count == 1)
        #expect(!off.items.contains(.nativeTilingOn))
        #expect(StatusMenuModel.nativeTilingTitle == "macOS window tiling is on…")
    }

    @Test func `untrusted with tiling on lists the Accessibility row, then the tiling row, then the workspaces`() {
        let model = StatusMenuModel(state: Fixtures.launchedState(), trust: .untrusted, isNativeTilingOn: true)

        #expect(
            model.items == [
                .accessibilityNeeded(detail: nil), .nativeTilingOn,
                row(1, "Workspace 1 · 0 windows", number: 1, isChecked: true),
                .quit,
            ])
    }

    private func workspaceRows(_ model: StatusMenuModel) -> [StatusMenuModel.WorkspaceRow] {
        model.items.compactMap { item in
            if case .workspace(let row) = item { row } else { nil }
        }
    }

    /// The state after a first launch with `count` managed windows on the main display.
    private func launchedState(windows count: Int) -> WorkspaceState {
        let windows = (0..<count).map { index in
            Fixtures.window(UInt32(index + 1), Frame(x: 40 + Double(index) * 20, y: 60, width: 800, height: 500))
        }
        return Fixtures.launchedState(apps: [Fixtures.app(pid: 501, windows: windows)])
    }

    @Test func `a workspace with three members reads "Workspace 1 · 3 windows"`() {
        let state = launchedState(windows: 3)
        expectInvariantsHold(state)
        #expect(state.workspaces.first?.members.count == 3)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(workspaceRows(model).map(\.title) == ["Workspace 1 · 3 windows"])
        #expect(model.label == "Workspace 1")
    }

    @Test func `a workspace with one member reads "1 window"`() {
        let state = launchedState(windows: 1)
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(workspaceRows(model).map(\.title) == ["Workspace 1 · 1 window"])
    }
}
