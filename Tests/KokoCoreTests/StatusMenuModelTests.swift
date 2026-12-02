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

    /// What a shown workspace's row and the section say after the name and
    /// the count: `Fixtures.mainDisplay` has neither a slot nor a name.
    private let onMain = "    on Unnamed display"

    /// The section for the target display's workspace on `Fixtures.mainDisplay`.
    private func section(_ id: Int, _ name: String, canDelete: Bool) -> StatusMenuModel.Item {
        .focusedWorkspace(
            StatusMenuModel.FocusedWorkspace(
                id: WorkspaceID(rawValue: id), title: "\(name) · on Unnamed display", canDelete: canDelete))
    }

    /// The section of a desk with only Workspace 1, whose Delete… is refused (OQ-5).
    private var onlySection: StatusMenuModel.Item { section(1, "Workspace 1", canDelete: false) }

    private func focusedWorkspace(_ model: StatusMenuModel) -> StatusMenuModel.FocusedWorkspace? {
        model.items.lazy.compactMap { item in if case .focusedWorkspace(let section) = item { section } else { nil } }
            .first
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

    @Test
    func
        `the menu lists Workspace 1 checked with its shortcut and display, then New workspace, its section, Show all, Display Settings…, Settings… and Quit`()
    {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(
            model.items == [
                row(1, "Workspace 1 · empty" + onMain, number: 1, isChecked: true), .newWorkspace, onlySection,
                .showAll, .displaySettings, .settings, .quit,
            ])
    }

    @Test func `rows are ordered by number with a checkmark on the active one and unnumbered workspaces last`() {
        let state = stateWithFiveWorkspaces
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(
            model.items == [
                row(1, "Workspace 1 · empty", number: 1),
                row(4, "Code · empty" + onMain, number: 2, isChecked: true),
                row(2, "Music · empty", number: 3),
                row(3, "Scratch · empty", number: nil),
                row(5, "Later · empty", number: nil),
                .newWorkspace, section(4, "Code", canDelete: true), .showAll, .displaySettings, .settings, .quit,
            ])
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
                .accessibilityNeeded(detail: nil), row(1, "Workspace 1 · empty" + onMain, number: 1, isChecked: true),
                .newWorkspace, onlySection, .showAll, .displaySettings, .settings, .quit,
            ])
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
                row(1, "Workspace 1 · empty" + onMain, number: 1, isChecked: true),
                .newWorkspace, onlySection, .showAll, .displaySettings, .settings, .quit,
            ])
    }

    @Test func `after Display Settings… comes Settings… with ⌘, and launch at login is not in the menu`() {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(Array(model.items.drop { $0 != .showAll }.dropFirst()) == [.displaySettings, .settings, .quit])
        #expect(StatusMenuModel.quitTitle == "Quit koko.spaces")
        #expect(StatusMenuModel.settingsTitle == "Settings…")
        #expect(StatusMenuModel.settingsShortcut.name == "⌘,")
        #expect(StatusMenuModel.settingsShortcut.keyEquivalent == ",")
    }

    @Test(arguments: [false, true])
    func `the Debug submenu shows only while ⌥ is held as the menu opens, with the tracked windows`(showsDebug: Bool) {
        let state = launchedState(windows: 2)
        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false, showsDebug: showsDebug)
        let debug: [StatusMenuModel.Item] = showsDebug ? [.debug(DebugWindowList(state: state))] : []
        #expect(DebugWindowList(state: state).rows.count == 2)

        #expect(Array(model.items.suffix(debug.count + 2)) == [.settings] + debug + [.quit])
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

    @Test func `the section's Arrange on Screen… enters build mode and shows ⌃⌥⌘M`() {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(model.items.contains(onlySection))
        #expect(!model.items.contains(.arrangeWorkspace))
        #expect(StatusMenuModel.Item.arrangeWorkspace.action == .setBuildMode(true))
        #expect(StatusMenuModel.arrangeWorkspaceTitle == "Arrange on Screen…")
        #expect(StatusMenuModel.arrangeWorkspaceTitle == SettingsWindowModel.arrangeOnScreenTitle)
        #expect(model.arrangeWorkspaceShortcut.name == "⌃⌥⌘M")
        #expect(model.arrangeWorkspaceShortcut.keyEquivalent == "m")
    }

    @Test
    func
        `Show all windows shows all with ⌃⌥⌘0, and Rename, Delete and the panel's Delete workspace are named with an ellipsis`()
    {
        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false)

        #expect(StatusMenuModel.Item.showAll.action == .showAll)
        #expect(StatusMenuModel.showAllTitle == "Show All Windows")
        #expect(model.showAllShortcut.name == "⌃⌥⌘0")
        #expect(model.showAllShortcut.keyEquivalent == "0")
        #expect(StatusMenuModel.renameTitle == "Rename…")
        #expect(StatusMenuModel.deleteTitle == "Delete…")
        #expect(StatusMenuModel.deleteWorkspaceTitle == "Delete workspace…")
    }

    @Test func `the section is headed by the workspace the target display shows and that display`() {
        var state = Fixtures.launchedState()
        for step: Event in [.newWorkspace, .rename(WorkspaceID(rawValue: 2), to: "Workspace 2"), .setBuildMode(false)] {
            _ = state.handle(step)
            expectInvariantsHold(state)
        }
        #expect(state.targetWorkspace?.id == WorkspaceID(rawValue: 2))

        #expect(
            focusedWorkspace(StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false))?.title
                == "Workspace 2 · on Unnamed display")
        #expect(
            focusedWorkspace(StatusMenuModel(state: stateWithFiveWorkspaces, trust: .trusted, isNativeTilingOn: false))?
                .title == "Code · on Unnamed display")
    }

    @Test(arguments: [false, true])
    func `on two displays the section is the focused display's workspace`(isTheExternalFocused: Bool) {
        var state = profileState(active: "pessoal")
        _ = state.handle(.rename(state.shownID(on: Fixtures.externalID), to: "Mail"))
        if isTheExternalFocused { _ = state.handle(.pointer(.down(location: CGPoint(x: 1500, y: -100), window: nil))) }
        expectInvariantsHold(state)
        #expect(state.targetDisplay == (isTheExternalFocused ? Fixtures.externalID : Fixtures.macBookID))

        let section = focusedWorkspace(StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false))

        #expect(section?.id == state.targetWorkspace?.id)
        #expect(section?.title == (isTheExternalFocused ? "Mail · on externo 01" : "Workspace 1 · on Built-in"))
    }

    @Test func `with no workspace shown, before the first launch while untrusted, there is no section`() {
        let state = WorkspaceState()
        #expect(state.targetWorkspace == nil)

        let model = StatusMenuModel(state: state, trust: .untrusted, isNativeTilingOn: false)

        #expect(focusedWorkspace(model) == nil)
        #expect(Array(model.items.drop { $0 != .newWorkspace }.prefix(2)) == [.newWorkspace, .showAll])
    }

    @Test func `the section's Delete… is enabled only while more than one workspace is left`() {
        var state = Fixtures.launchedState()
        let one = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)
        for step: Event in [.newWorkspace, .rename(WorkspaceID(rawValue: 2), to: "Workspace 2"), .setBuildMode(false)] {
            _ = state.handle(step)
            expectInvariantsHold(state)
        }
        #expect(state.namePrompt == nil)
        let two = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(one.items.contains(onlySection))
        #expect(two.items.contains(section(2, "Workspace 2", canDelete: true)))
    }

    @Test(arguments: [false, true])
    func `on two displays the section's Delete… is refused with two workspaces, and enabled with three`(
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

        #expect(focusedWorkspace(two)?.canDelete == false)
        #expect(focusedWorkspace(three)?.canDelete == true)
    }

    @Test func `while the name prompt is open the section is the workspace being named, and its Delete… is enabled`() {
        var state = Fixtures.launchedState()
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        #expect(state.namePrompt == WorkspaceID(rawValue: 2))

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(model.items.contains(section(2, "Workspace 2", canDelete: true)))
    }

    @Test func `during show all the label reads "All windows" and the active workspace keeps its checkmark`() {
        var state = Fixtures.launchedState()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(model.label == "All windows")
        #expect(model.items.first == row(1, "Workspace 1 · empty" + onMain, number: 1, isChecked: true))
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
            .accessibilityNeeded(detail: nil), .nativeTilingOn, onlySection, .displaySettings,
            .settings, .debug(DebugWindowList(state: Fixtures.launchedState())), .quit,
        ]

        #expect(items.map(\.action) == [nil, nil, nil, nil, nil, nil, nil])
    }

    @Test func `hotkeys that failed to register show as one row counting them, after Display Settings…`() {
        let refused = [
            KeyCombination("3", modifiers: [.control, .option, .command, .shift]),
            KeyCombination("0", modifiers: [.control, .option, .command]),
        ]

        let model = StatusMenuModel(
            state: Fixtures.launchedState(), trust: .trusted, isNativeTilingOn: false,
            unavailableHotkeys: refused)

        #expect(
            model.items == [
                row(1, "Workspace 1 · empty" + onMain, number: 1, isChecked: true), .newWorkspace, onlySection,
                .showAll, .displaySettings, .unavailableHotkeys(count: 2), .settings, .quit,
            ])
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

    @Test func `a workspace with three members reads "Workspace 1 · 3 windows" before its display`() {
        let state = launchedState(windows: 3)
        expectInvariantsHold(state)
        #expect(state.workspaces.first?.members.count == 3)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(workspaceRows(model).map(\.title) == ["Workspace 1 · 3 windows" + onMain])
        #expect(model.label == "Workspace 1")
    }

    @Test func `a workspace with one member reads "1 window"`() {
        let state = launchedState(windows: 1)
        expectInvariantsHold(state)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(workspaceRows(model).map(\.title) == ["Workspace 1 · 1 window" + onMain])
    }

    @Test func `a workspace whose windows all left places still reads "empty"`() {
        var state = launchedState(windows: 2)
        // The app quits: each window leaves a waiting place (ADR-0015).
        _ = state.handle(.observed(Fixtures.observation(apps: [])))
        expectInvariantsHold(state)
        #expect(state.workspaces.first?.members.isEmpty == true)
        #expect(state.waitingPlaces.count == 2)

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(workspaceRows(model).map(\.title) == ["Workspace 1 · empty" + onMain])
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

    // MARK: Where each workspace is, and the profile submenu

    /// The owner's desk in arrangement B, the AW2724HF main and focused:
    /// Workspace 2 on it with two windows, Workspace 5 on the MacBook's
    /// panel with one, and Workspaces 1, 3 and 4 empty and hidden. The
    /// profile `home` names the AW2724HF `Alienware` and is active; with
    /// `active` false it has no rule, so the displays choose no profile.
    /// `saved` saves the desk for it first.
    private func ownerDesk(active: Bool = true, saved: Bool = false) throws -> WorkspaceState {
        let displays = Fixtures.arrangementB.map { display in
            var display = display
            display.isBuiltIn = display.id == Fixtures.macBookID
            display.name = display.isBuiltIn ? "Built-in Retina Display" : "AW2724HF"
            return display
        }
        let windows = [
            Fixtures.window(1, Frame(x: 40, y: 60, width: 800, height: 500)),
            Fixtures.window(2, Frame(x: 900, y: 60, width: 800, height: 500)),
            Fixtures.window(3, Frame(x: 300, y: 1200, width: 800, height: 500)),
        ]
        var state = Fixtures.launchedState(displays: displays, apps: [Fixtures.app(pid: 501, windows: windows)])
        for (id, number) in [(3, 1), (4, 3), (5, 4)] {
            state.workspaces.append(
                Workspace(
                    id: WorkspaceID(rawValue: id), number: number, name: "Workspace \(number)",
                    arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])]))
        }
        for (display, number) in [(Fixtures.externalID, 2), (Fixtures.macBookID, 5)] {
            let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[display] })
            state.workspaces[index].number = number
            state.workspaces[index].name = "Workspace \(number)"
        }
        let home = DisplayProfile(
            name: "home", rules: active ? [SlotRule(slot: "Alienware", nameContains: "AW2724HF")] : [])
        _ = state.handle(.displayProfilesChanged(profiles: [home], active: active ? "home" : nil))
        if saved { _ = state.handle(.saveArrangement(at: Fixtures.savedAt)) }
        expectInvariantsHold(state)
        #expect(state.targetDisplay == Fixtures.externalID)
        return state
    }

    /// The items between Show All Windows and Settings….
    private func profileItems(_ state: WorkspaceState) -> [StatusMenuModel.Item] {
        let items = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false).items
        return Array(items.drop { $0 != .showAll }.dropFirst().prefix { $0 != .settings })
    }

    @Test func `each shown workspace's row ends with its display and an empty one reads empty`() throws {
        let state = try ownerDesk()

        let rows = workspaceRows(StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false))

        #expect(
            rows.map(\.title) == [
                "Workspace 1 · empty", "Workspace 2 · 2 windows    on Alienware", "Workspace 3 · empty",
                "Workspace 4 · empty", "Workspace 5 · 1 window    on Built-in",
            ])
        #expect(rows.map(\.isChecked) == [false, true, false, false, true])
    }

    @Test func `the section is headed by the focused display's workspace and there is no Delete Workspace submenu`()
        throws
    {
        let state = try ownerDesk()
        let workspace2 = try #require(state.desk.shown[Fixtures.externalID])

        let model = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)

        #expect(
            Array(model.items.drop { $0 != .newWorkspace }.prefix(3)) == [
                .newWorkspace,
                .focusedWorkspace(
                    StatusMenuModel.FocusedWorkspace(
                        id: workspace2, title: "Workspace 2 · on Alienware", canDelete: true)),
                .showAll,
            ])
        #expect(StatusMenuModel.FocusedWorkspace.rows.map(\.title) == ["Arrange on Screen…", "Rename…", "Delete…"])
    }

    @Test func `with home active and its arrangement saved the submenu offers Replace and Apply`() throws {
        let state = try ownerDesk(saved: true)
        #expect(state.combination == "Alienware,built-in")
        let savedAt = try #require(state.savedArrangement?.savedAt)

        #expect(
            profileItems(state) == [
                .profile(
                    StatusMenuModel.ProfileMenu(
                        title: "Profile home · Alienware + Built-in",
                        savedLine: SavedArrangement.savedTimeText(savedAt), isSaved: true))
            ])
        let menu = StatusMenuModel.ProfileMenu(title: "", savedLine: "", isSaved: true)
        #expect(menu.saveTitle == "Replace Saved Arrangement")
        #expect(menu.canApply)
    }

    @Test func `with home active and nothing saved the submenu offers Save, and Apply is disabled`() throws {
        let state = try ownerDesk()
        #expect(state.savedArrangement == nil)

        let menu = StatusMenuModel.ProfileMenu(
            title: "Profile home · Alienware + Built-in", savedLine: "No saved arrangement for these displays",
            isSaved: false)
        #expect(profileItems(state) == [.profile(menu)])
        #expect(menu.saveTitle == "Save Arrangement")
        #expect(!menu.canApply)
    }

    @Test func `with no active profile a single Display Settings… row`() throws {
        let state = try ownerDesk(active: false)
        #expect(state.activeProfile == nil)

        #expect(profileItems(state) == [.displaySettings])
        #expect(StatusMenuModel.displaySettingsTitle == "Display Settings…")
        #expect(StatusMenuModel.applyArrangementTitle == "Apply Saved Arrangement")
    }

    @Test func `the section, the submenu and Display Settings… carry no event`() throws {
        let items: [StatusMenuModel.Item] = [
            onlySection, .profile(StatusMenuModel.ProfileMenu(title: "", savedLine: "", isSaved: true)),
            .displaySettings,
        ]

        #expect(items.map(\.action) == [nil, nil, nil])
    }

    // MARK: The two-display desk with a profile

    /// The launch on arrangement A, the MacBook's panel built in and the
    /// AW2724HF `externo 01` in `pessoal`, with `active` the active profile.
    private func profileState(active: String?) -> WorkspaceState {
        let displays = Fixtures.arrangementA.map { display in
            var display = display
            display.isBuiltIn = display.id == Fixtures.macBookID
            display.name = display.isBuiltIn ? "Built-in Retina Display" : "AW2724HF"
            return display
        }
        var state = Fixtures.launchedState(displays: displays)
        let pessoal = DisplayProfile(
            name: "pessoal", rules: active == nil ? [] : [SlotRule(slot: "externo 01", nameContains: "AW2724HF")])
        _ = state.handle(.displayProfilesChanged(profiles: [pessoal], active: active))
        expectInvariantsHold(state)
        return state
    }
}
