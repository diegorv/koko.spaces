import CoreGraphics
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
                    arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])]))
        }
        state.desk.shown[Fixtures.mainDisplay.id] = WorkspaceID(rawValue: 4)
        return state
    }

    private func row(_ id: Int, _ title: String, number: Int?, isChecked: Bool = false) -> StatusMenuModel.Item {
        .workspace(
            StatusMenuModel.WorkspaceRow(
                id: WorkspaceID(rawValue: id), title: title, isChecked: isChecked, number: number,
                shortcut: number.map {
                    KeyCombination(Character(String($0)), modifiers: [.control, .option, .command])
                }
            ))
    }

    private func deleteRow(_ id: Int, _ name: String, number: Int?, isEnabled: Bool = true)
        -> StatusMenuModel.DeleteRow
    {
        StatusMenuModel.DeleteRow(id: WorkspaceID(rawValue: id), number: number, name: name, isEnabled: isEnabled)
    }

    /// The profile line and its items on a desk with no profile.
    private var noProfileItems: [StatusMenuModel.Item] {
        [
            .activeProfile(title: "No active profile"), .saveArrangement(title: "Save Arrangement", isEnabled: false),
            .profiles,
        ]
    }

    /// The Delete submenu of a desk with only Workspace 1: listed, and disabled (OQ-5).
    private var onlyDeleteMenu: StatusMenuModel.Item {
        .deleteMenu(rows: [deleteRow(1, "Workspace 1", number: 1, isEnabled: false)], isEnabled: false)
    }

    /// The Rename… item while the target display shows Workspace 1.
    private var renameWorkspace1: StatusMenuModel.Item { .rename(title: "Rename “Workspace 1”…") }

    private func renameTitle(_ model: StatusMenuModel) -> String? {
        model.items.lazy.compactMap { item in if case .rename(let title) = item { title } else { nil } }.first
    }

    /// The Delete submenu of `stateWithFiveWorkspaces`, in the switch rows' order.
    private var fiveDeleteMenu: StatusMenuModel.Item {
        .deleteMenu(
            rows: [
                deleteRow(1, "Workspace 1", number: 1), deleteRow(4, "Code", number: 2),
                deleteRow(2, "Music", number: 3), deleteRow(3, "Scratch", number: nil),
                deleteRow(5, "Later", number: nil),
            ], isEnabled: true)
    }

    @Test func `the label shows the active workspace's name`() {
        let state = Fixtures.launchedState()
        expectInvariantsHold(state)

        #expect(
            StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false).label
                == "Workspace 1")
    }

    @Test func `a 30-character name shows as its first 11 characters and an ellipsis`() {
        var state = Fixtures.launchedState()
        state.workspaces[0].name = "Thirty characters long, really"
        #expect(state.workspaces[0].name.count == 30)
        expectInvariantsHold(state)

        #expect(
            StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false).label
                == "Thirty char…")
    }

    @Test func `a 12-character name shows whole`() {
        var state = Fixtures.launchedState()
        state.workspaces[0].name = "Twelve chars"

        #expect(
            StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false).label
                == "Twelve chars")
    }

    @Test func `the menu lists Workspace 1 checked with its shortcut, then New workspace, Settings… and Quit`() {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(
            model.items == [
                row(1, "Workspace 1 · 0 windows", number: 1, isChecked: true), .newWorkspace, renameWorkspace1,
                onlyDeleteMenu, .arrangeWorkspace, .showAll,
            ] + noProfileItems + [.settings, .quit])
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
                .newWorkspace, .rename(title: "Rename “Code”…"), fiveDeleteMenu, .arrangeWorkspace, .showAll,
            ] + noProfileItems + [.settings, .quit])
        #expect(model.label == "Code")
    }

    @Test func `numbered rows show the shortcut text and unnumbered rows show none`() {
        let rows = StatusMenuModel(
            state: stateWithFiveWorkspaces, trust: .trusted, isNativeTilingOn: false
        ).items
            .compactMap { item in
                if case .workspace(let row) = item { row } else { nil }
            }

        #expect(rows.map(\.shortcut?.name) == ["⌃⌥⌘1", "⌃⌥⌘2", "⌃⌥⌘3", nil, nil])
        #expect(rows.map(\.shortcut?.keyEquivalent) == ["1", "2", "3", nil, nil])
    }

    @Test func `the shortcut texts follow the hotkeys in the settings`() {
        let hotkeys = HotkeySettings(
            switchModifiers: [.control, .option], newWorkspace: KeyCombination("T", modifiers: [.command, .shift]),
            buildMode: KeyCombination("/", modifiers: [.control, .option]),
            showAll: KeyCombination("A", modifiers: [.option]))

        let model = StatusMenuModel(
            state: stateWithFiveWorkspaces, trust: .trusted, isNativeTilingOn: false,
            hotkeys: hotkeys)

        let rows = model.items.compactMap { item in
            if case .workspace(let row) = item { row } else { nil }
        }
        #expect(rows.map(\.shortcut?.name) == ["⌃⌥1", "⌃⌥2", "⌃⌥3", nil, nil])
        #expect(model.newWorkspaceShortcut.name == "⌘⇧T")
        #expect(model.arrangeWorkspaceShortcut.name == "⌃⌥/")
        #expect(model.showAllShortcut.name == "⌥A")
    }

    @Test func `untrusted shows the warning glyph and the Accessibility row first`() {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .untrusted, isNativeTilingOn: false)

        #expect(model.showsWarning)
        #expect(
            model.items == [
                .accessibilityNeeded(detail: nil), row(1, "Workspace 1 · 0 windows", number: 1, isChecked: true),
                .newWorkspace, renameWorkspace1, onlyDeleteMenu, .arrangeWorkspace, .showAll,
            ] + noProfileItems + [.settings, .quit])
        #expect(StatusMenuModel.accessibilityNeededTitle == "Accessibility Permission Needed")
    }

    @Test func `after a revocation the Accessibility row also says windows stay parked until it is granted`() {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .revoked, isNativeTilingOn: false)

        #expect(model.showsWarning)
        #expect(
            model.items.first
                == .accessibilityNeeded(detail: "Windows stay parked until the permission is granted again."))
    }

    @Test func `trusted shows neither the warning glyph nor the Accessibility row`() {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(!model.showsWarning)
        #expect(!model.items.contains { if case .accessibilityNeeded = $0 { true } else { false } })
    }

    @Test(arguments: [AccessibilityTrust.untrusted, .revoked, .trusted])
    func `the tiling row shows only while native tiling is on`(trust: AccessibilityTrust) {
        let on = StatusMenuModel(
            state: Fixtures.launchedState(), trust: trust, isNativeTilingOn: true)
        let off = StatusMenuModel(
            state: Fixtures.launchedState(), trust: trust, isNativeTilingOn: false)

        #expect(on.items.filter { $0 == .nativeTilingOn }.count == 1)
        #expect(!off.items.contains(.nativeTilingOn))
        #expect(StatusMenuModel.nativeTilingTitle == "macOS Window Tiling Is On…")
    }

    @Test func `untrusted with tiling on lists the Accessibility row, then the tiling row, then the workspaces`() {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .untrusted, isNativeTilingOn: true)

        #expect(
            model.items == [
                .accessibilityNeeded(detail: nil), .nativeTilingOn,
                row(1, "Workspace 1 · 0 windows", number: 1, isChecked: true),
                .newWorkspace, renameWorkspace1, onlyDeleteMenu, .arrangeWorkspace, .showAll,
            ] + noProfileItems + [.settings, .quit])
    }

    @Test func `after the profile items comes Settings… with ⌘, and launch at login is not in the menu`() {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(Array(model.items.drop { $0 != .showAll }.dropFirst()) == noProfileItems + [.settings, .quit])
        #expect(StatusMenuModel.quitTitle == "Quit koko.spaces")
        #expect(StatusMenuModel.settingsTitle == "Settings…")
        #expect(StatusMenuModel.settingsShortcut.name == "⌘,")
        #expect(StatusMenuModel.settingsShortcut.keyEquivalent == ",")
    }

    @Test(arguments: [(false, [StatusMenuModel.Item.settings, .quit]), (true, [.settings, .debug, .quit])])
    func `the Debug submenu shows only while ⌥ is held as the menu opens`(
        showsDebug: Bool, last: [StatusMenuModel.Item]
    ) {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false, showsDebug: showsDebug)

        #expect(Array(model.items.suffix(last.count)) == last)
        #expect(model.items.filter { $0 == .debug }.count == (showsDebug ? 1 : 0))
    }

    @Test func `each workspace row carries a switch to its workspace`() {
        let model = StatusMenuModel(
            state: stateWithFiveWorkspaces, trust: .trusted, isNativeTilingOn: false)

        #expect(
            model.items.filter { if case .workspace = $0 { true } else { false } }.map(\.action) == [
                .switchTo(WorkspaceID(rawValue: 1)), .switchTo(WorkspaceID(rawValue: 4)),
                .switchTo(WorkspaceID(rawValue: 2)), .switchTo(WorkspaceID(rawValue: 3)),
                .switchTo(WorkspaceID(rawValue: 5)),
            ])
    }

    @Test func `the New workspace item carries newWorkspace and shows ⌃⌥⌘N`() {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(model.items.contains(.newWorkspace))
        #expect(StatusMenuModel.Item.newWorkspace.action == .newWorkspace)
        #expect(StatusMenuModel.newWorkspaceTitle == "New Workspace")
        #expect(model.newWorkspaceShortcut.name == "⌃⌥⌘N")
        #expect(model.newWorkspaceShortcut.keyEquivalent == "n")
        #expect(model.newWorkspaceShortcut.modifiers == [.control, .option, .command])
    }

    @Test func `the Arrange this workspace item enters build mode and shows ⌃⌥⌘M`() {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(model.items.contains(.arrangeWorkspace))
        #expect(StatusMenuModel.Item.arrangeWorkspace.action == .setBuildMode(true))
        #expect(StatusMenuModel.arrangeWorkspaceTitle == "Arrange This Workspace")
        #expect(model.arrangeWorkspaceShortcut.name == "⌃⌥⌘M")
        #expect(model.arrangeWorkspaceShortcut.keyEquivalent == "m")
    }

    @Test
    func
        `Show all windows shows all with ⌃⌥⌘0, Rename and the panel's Delete workspace are named with an ellipsis, and the menu's submenu is Delete Workspace`()
    {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(StatusMenuModel.Item.showAll.action == .showAll)
        #expect(StatusMenuModel.showAllTitle == "Show All Windows")
        #expect(model.showAllShortcut.name == "⌃⌥⌘0")
        #expect(model.showAllShortcut.keyEquivalent == "0")
        #expect(StatusMenuModel.renameTitle == "Rename…")
        #expect(StatusMenuModel.deleteWorkspaceTitle == "Delete workspace…")
        #expect(StatusMenuModel.deleteMenuTitle == "Delete Workspace")
    }

    @Test func `Rename… names the workspace the target display shows, in typographic quotes`() {
        var state = Fixtures.launchedState()
        for step: Event in [.newWorkspace, .rename(WorkspaceID(rawValue: 2), to: "Workspace 2"), .setBuildMode(false)] {
            _ = state.handle(step)
            expectInvariantsHold(state)
        }
        #expect(state.targetWorkspace?.id == WorkspaceID(rawValue: 2))

        #expect(
            renameTitle(StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false))
                == "Rename “Workspace 2”…")
        #expect(
            renameTitle(StatusMenuModel(state: stateWithFiveWorkspaces, trust: .trusted, isNativeTilingOn: false))
                == "Rename “Code”…")
    }

    @Test(arguments: [false, true])
    func `on two displays Rename… names the workspace of the focused display`(isTheExternalFocused: Bool) {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        _ = state.handle(.rename(state.shownID(on: Fixtures.externalID), to: "Mail"))
        if isTheExternalFocused { _ = state.handle(.pointer(.down(location: CGPoint(x: 1500, y: -100), window: nil))) }
        expectInvariantsHold(state)
        #expect(state.targetDisplay == (isTheExternalFocused ? Fixtures.externalID : Fixtures.macBookID))

        #expect(
            renameTitle(StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false))
                == (isTheExternalFocused ? "Rename “Mail”…" : "Rename “Workspace 1”…"))
    }

    @Test func `with no workspace shown, before the first launch while untrusted, Rename… names none`() {
        let state = WorkspaceState()
        #expect(state.targetWorkspace == nil)

        #expect(renameTitle(StatusMenuModel(state: state, trust: .untrusted, isNativeTilingOn: false)) == "Rename…")
    }

    @Test func `the Delete submenu is enabled only while more than one workspace is left`() {
        var state = Fixtures.launchedState()
        let one = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)
        for step: Event in [.newWorkspace, .rename(WorkspaceID(rawValue: 2), to: "Workspace 2"), .setBuildMode(false)] {
            _ = state.handle(step)
            expectInvariantsHold(state)
        }
        #expect(state.namePrompt == nil)
        let two = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(one.items.contains(onlyDeleteMenu))
        #expect(
            two.items.contains(
                .deleteMenu(
                    rows: [deleteRow(1, "Workspace 1", number: 1), deleteRow(2, "Workspace 2", number: 2)],
                    isEnabled: true)))
    }

    @Test(arguments: [false, true])
    func `on two displays the Delete submenu is refused with two workspaces, and with three every row is enabled`(
        isTheExternalFocused: Bool
    ) {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        if isTheExternalFocused { _ = state.handle(.pointer(.down(location: CGPoint(x: 1500, y: -100), window: nil))) }
        let two = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)
        for step: Event in [.newWorkspace, .rename(WorkspaceID(rawValue: 3), to: "Mail"), .setBuildMode(false)] {
            _ = state.handle(step)
            expectInvariantsHold(state)
        }
        if isTheExternalFocused { _ = state.handle(.pointer(.down(location: CGPoint(x: 1500, y: -100), window: nil))) }
        #expect(state.focusedDisplay == (isTheExternalFocused ? Fixtures.externalID : Fixtures.macBookID))
        let three = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(
            two.items.contains(
                .deleteMenu(
                    rows: [
                        deleteRow(1, "Workspace 1", number: 1, isEnabled: false),
                        deleteRow(2, "Workspace 2", number: 2, isEnabled: false),
                    ], isEnabled: false)))
        #expect(
            three.items.contains(
                .deleteMenu(
                    rows: [
                        deleteRow(1, "Workspace 1", number: 1), deleteRow(2, "Workspace 2", number: 2),
                        deleteRow(3, "Mail", number: 3),
                    ], isEnabled: true)))
    }

    @Test func `while the name prompt is open the Delete row for the workspace it returns to is disabled`() {
        var state = Fixtures.launchedState()
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        #expect(state.namePrompt == WorkspaceID(rawValue: 2))

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(
            model.items.contains(
                .deleteMenu(
                    rows: [
                        deleteRow(1, "Workspace 1", number: 1, isEnabled: false),
                        deleteRow(2, "Workspace 2", number: 2),
                    ], isEnabled: true)))
    }

    @Test func `the Delete submenu lists every workspace by number and name, active or not, unnumbered ones last`() {
        let state = stateWithFiveWorkspaces
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        let rows = model.items.compactMap { item in
            if case .deleteMenu(let rows, _) = item { rows } else { nil }
        }
        #expect(rows.count == 1)
        #expect(rows.first?.map(\.title) == ["Workspace 1", "2 · Code", "3 · Music", "Scratch", "Later"])
        #expect(rows.first?.map(\.id) == [1, 4, 2, 3, 5].map(WorkspaceID.init(rawValue:)))
    }

    @Test func `during show all the label reads "All windows" and the active workspace keeps its checkmark`() {
        var state = Fixtures.launchedState()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(model.label == "All windows")
        #expect(model.items.first == row(1, "Workspace 1 · 0 windows", number: 1, isChecked: true))
    }

    @Test(arguments: [
        (AccessibilityTrust.untrusted, false), (.revoked, false), (.trusted, true),
    ])
    func `the workspace rows and New workspace switch only while trusted`(trust: AccessibilityTrust, canSwitch: Bool) {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: trust, isNativeTilingOn: false)

        #expect(model.canSwitch == canSwitch)
    }

    @Test func `the other items carry no event`() {
        let items: [StatusMenuModel.Item] = [
            .accessibilityNeeded(detail: nil), .nativeTilingOn, renameWorkspace1, fiveDeleteMenu,
            .settings, .debug, .quit,
        ]

        #expect(items.map(\.action) == [nil, nil, nil, nil, nil, nil, nil])
    }

    @Test func `hotkeys that failed to register show as one row counting them, after Profiles…`() {
        let refused = [
            KeyCombination("3", modifiers: [.control, .option, .command, .shift]),
            KeyCombination("0", modifiers: [.control, .option, .command]),
        ]

        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false,
            unavailableHotkeys: refused)

        #expect(
            model.items == [
                row(1, "Workspace 1 · 0 windows", number: 1, isChecked: true), .newWorkspace, renameWorkspace1,
                onlyDeleteMenu, .arrangeWorkspace, .showAll,
            ] + noProfileItems + [.unavailableHotkeys(count: 2), .settings, .quit])
        #expect(StatusMenuModel.Item.unavailableHotkeys(count: 2).action == nil)
    }

    @Test(arguments: [(1, "1 Hotkey Unavailable…"), (2, "2 Hotkeys Unavailable…")])
    func `the unavailable hotkeys row counts them`(count: Int, title: String) {
        #expect(StatusMenuModel.unavailableHotkeysTitle(count: count) == title)
    }

    @Test func `with every hotkey registered there is no unavailable hotkeys row`() {
        let model = StatusMenuModel(state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(!model.items.contains { if case .unavailableHotkeys = $0 { true } else { false } })
    }

    @Test func `VoiceOver reads the menu bar item as koko.spaces and the workspaces shown`() {
        let model = StatusMenuModel(state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(model.accessibilityLabel == "koko.spaces, Workspace 1")
    }

    @Test(arguments: [AccessibilityTrust.untrusted, .revoked])
    func `VoiceOver hears that permission is needed while the warning glyph shows`(trust: AccessibilityTrust) {
        let model = StatusMenuModel(state: Fixtures.launchedState(), trust: trust, isNativeTilingOn: false)

        #expect(model.accessibilityLabel == "koko.spaces, Accessibility Permission Needed, Workspace 1")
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

    /// The owner's two displays in `displays` (arrangement A or B): workspace
    /// 1 on the MacBook and workspace 2 on the AW2724HF, whatever the main
    /// display, numbered and named as given, plus an empty, hidden workspace 3.
    private func twoDisplays(
        _ displays: [Display], macBook: (number: Int?, name: String), external: (number: Int?, name: String)
    ) throws -> WorkspaceState {
        var state = Fixtures.launchedState(displays: displays)
        state.workspaces.append(
            Workspace(
                id: WorkspaceID(rawValue: 3), number: 3, name: "Spare",
                arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])]))
        state.desk.shown = [
            Fixtures.macBookID: WorkspaceID(rawValue: 1), Fixtures.externalID: WorkspaceID(rawValue: 2),
        ]
        for (id, part) in [(1, macBook), (2, external)] {
            let index = try #require(state.workspaces.firstIndex { $0.id == WorkspaceID(rawValue: id) })
            state.workspaces[index].number = part.number
            state.workspaces[index].name = part.name
        }
        return state
    }

    @Test(
        arguments: [
            (Fixtures.arrangementA, (1, "Dev"), (2, "Ai"), "1 Dev | 2 Ai"),
            (Fixtures.arrangementB, (1, "Dev"), (2, "Ai"), "2 Ai | 1 Dev"),
            (Fixtures.arrangementA, (1, "Code"), (2, "Mail"), "1 | 2"),
            (Fixtures.arrangementB, (1, "Code"), (2, "Mail"), "2 | 1"),
            (Fixtures.arrangementA, (1, "Workspace 1"), (2, "Workspace 2"), "1 | 2"),
        ] as [([Display], (Int?, String), (Int?, String), String)])
    func `with two displays the label lists both workspaces, main display first, as numbers past the limit`(
        displays: [Display], macBook: (Int?, String), external: (Int?, String), label: String
    ) throws {
        let state = try twoDisplays(displays, macBook: macBook, external: external)
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(model.label == label)
        #expect(model.label.count <= StatusMenuModel.labelLimit)
    }

    @Test(
        arguments: [
            (Fixtures.arrangementA, (1, "Code"), (nil, "Overflow box"), "1 | Overflo…"),
            (Fixtures.arrangementB, (1, "Code"), (nil, "Overflow box"), "Overflo… | 1"),
            (Fixtures.arrangementA, (nil, "Scratch pad"), (nil, "Ab"), "Scratc… | Ab"),
        ] as [([Display], (Int?, String), (Int?, String), String)])
    func `past the limit an unnumbered workspace shows its name shortened so the whole label fits`(
        displays: [Display], macBook: (Int?, String), external: (Int?, String), label: String
    ) throws {
        let state = try twoDisplays(displays, macBook: macBook, external: external)
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(model.label == label)
        #expect(model.label.count == StatusMenuModel.labelLimit)
    }

    @Test(arguments: [Fixtures.arrangementA, Fixtures.arrangementB])
    func `with two displays the workspace each display shows is checked`(displays: [Display]) throws {
        let state = try twoDisplays(displays, macBook: (1, "Dev"), external: (2, "Ai"))
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(workspaceRows(model).filter(\.isChecked).map(\.id) == [1, 2].map(WorkspaceID.init(rawValue:)))
    }

    // MARK: The active profile and Save Arrangement

    private let both = "built-in,externo 01"

    /// The launch on `displays` (arrangement A unless given), the MacBook's
    /// panel built in and the AW2724HF `externo 01` in `pessoal`, with
    /// `active` the active profile; `saved` saves the desk for it first.
    /// With none, `pessoal` has no rule, so the displays choose no profile.
    private func profileState(
        active: String?, saved: Bool = false, displays: [Display] = Fixtures.arrangementA
    ) -> WorkspaceState {
        let displays = displays.map { display in
            var display = display
            display.isBuiltIn = display.id == Fixtures.macBookID
            display.name = display.isBuiltIn ? "Built-in Retina Display" : "AW2724HF"
            return display
        }
        var state = Fixtures.launchedState(displays: displays)
        let pessoal = DisplayProfile(
            name: "pessoal", rules: active == nil ? [] : [SlotRule(slot: "externo 01", nameContains: "AW2724HF")])
        _ = state.handle(.displayProfilesChanged(profiles: [pessoal], active: active))
        if saved { _ = state.handle(.saveArrangement(at: Fixtures.savedAt)) }
        expectInvariantsHold(state)
        return state
    }

    /// The items between Show All Windows and Settings….
    private func profileItems(_ state: WorkspaceState) -> [StatusMenuModel.Item] {
        let items = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false).items
        return Array(items.drop { $0 != .showAll }.dropFirst().prefix { $0 != .settings })
    }

    @Test func `with pessoal active and nothing saved the menu names the profile and offers Save Arrangement`() {
        let state = profileState(active: "pessoal")
        #expect(state.combination == both)
        #expect(state.savedArrangement == nil)

        #expect(
            profileItems(state) == [
                .activeProfile(title: "Profile: pessoal (Built-in + externo 01)"),
                .saveArrangement(title: "Save Arrangement", isEnabled: true), .profiles,
            ])
    }

    @Test func `the profile line names the displays in reading order, the main one first`() {
        let state = profileState(active: "pessoal", displays: Fixtures.arrangementB)
        #expect(state.combination == both)

        #expect(profileItems(state).first == .activeProfile(title: "Profile: pessoal (externo 01 + Built-in)"))
    }

    @Test func `with the combination saved the item reads Replace Saved Arrangement`() {
        let state = profileState(active: "pessoal", saved: true)
        #expect(state.savedArrangement != nil)

        #expect(
            profileItems(state) == [
                .activeProfile(title: "Profile: pessoal (Built-in + externo 01)"),
                .saveArrangement(title: "Replace Saved Arrangement", isEnabled: true), .profiles,
            ])
    }

    @Test func `with no active profile the line says so and Save Arrangement is disabled`() {
        let state = profileState(active: nil)
        #expect(state.activeProfile == nil)

        #expect(
            profileItems(state) == [
                .activeProfile(title: "No active profile"),
                .saveArrangement(title: "Save Arrangement", isEnabled: false),
                .profiles,
            ])
    }

    @Test func `the profile items carry no event and Profiles… is titled with an ellipsis`() {
        let items: [StatusMenuModel.Item] = [
            .activeProfile(title: "No active profile"), .saveArrangement(title: "Save Arrangement", isEnabled: true),
            .profiles,
        ]

        #expect(items.map(\.action) == [nil, nil, nil])
        #expect(StatusMenuModel.profilesTitle == "Profiles…")
    }
}
