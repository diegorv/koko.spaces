import KokoCore
import Testing

/// Build mode on the MacBook of fixture A ends only by ⌃⌥⌘M, Esc, Done or
/// a switch on the MacBook itself: a switch, `koko new` or delete on the
/// AW2724HF leaves it, and its name prompt, as they were. Show all and
/// ⌃⌥⌘N on the AW2724HF while building are refused with a HUD line.
struct BuildModeOnAnotherDisplayTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    private let finishFirst = Effect.announce("Finish build mode first (⌃⌥⌘M)")

    /// How build mode was entered on the MacBook.
    enum Mode: CaseIterable, Sendable {
        /// ⌃⌥⌘M: Workspace 1 is the one being built.
        case buildMode
        /// ⌃⌥⌘N: the new Workspace 4 is being built, its name prompt open.
        case namePrompt
    }

    /// Fixture A: Workspace 1 (Terminal) on the MacBook, the focused
    /// display, Workspace 2 (Notes) on the AW2724HF, an empty hidden
    /// Workspace 3 "Mail"; then build mode on the MacBook as `mode` enters it.
    private func building(_ mode: Mode) -> WorkspaceState {
        var state = TwoDisplayDesk.launched()
        TwoDisplayDesk.focus(macBook, in: &state)
        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(workspace3, to: "Mail"))
        _ = state.handle(.switchTo(workspace1))
        switch mode {
        case .buildMode: _ = state.handle(.setBuildMode(true))
        case .namePrompt: _ = state.handle(.newWorkspace)
        }
        expectInvariantsHold(state)
        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == macBook)
        #expect(state.namePrompt == (mode == .namePrompt ? WorkspaceID(rawValue: 4) : nil))
        #expect(state.desk.shown[external] == workspace2)
        return state
    }

    /// The events that act on the AW2724HF alone.
    enum OnTheExternal: CaseIterable, Sendable {
        case switchMenu, switchHotkey, switchPrevious, kokoNew, deleteItsWorkspace, deleteItsWorkspaceFromTheMacBook
    }

    @Test(arguments: Mode.allCases, OnTheExternal.allCases)
    func `an action on the AW2724HF leaves build mode on the MacBook and its name prompt as they were`(
        mode: Mode, action: OnTheExternal
    ) {
        var state = building(mode)
        switch action {
        case .switchHotkey, .switchPrevious:
            TwoDisplayDesk.focus(external, in: &state)
            if action == .switchPrevious { state.desk.previous[external] = workspace3 }
            // ⌃⌥⌘3 shows hidden Workspace 3 on its own display (ADR-0017).
            if action == .switchHotkey { state.prefer([3: external]) }
        default: break
        }
        let before = state

        switch action {
        case .switchMenu: _ = state.handle(.switchTo(workspace3, display: external))
        case .switchHotkey: _ = state.handle(.switchToNumber(3, display: nil))
        case .switchPrevious: _ = state.handle(.switchToPrevious)
        case .kokoNew: _ = state.handle(.createWorkspace(name: "Notes", display: external))
        case .deleteItsWorkspace: _ = state.handle(.delete(workspace2, display: external))
        case .deleteItsWorkspaceFromTheMacBook: _ = state.handle(.delete(workspace2, display: macBook))
        }

        expectInvariantsHold(state)
        #expect(state.desk.shown[external] != workspace2, "the action did not act on the AW2724HF")
        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == macBook)
        #expect(state.namePrompt == before.namePrompt)
        #expect(state.desk.shown[macBook] == before.desk.shown[macBook])
    }

    @Test(arguments: Mode.allCases)
    func `a switch on the MacBook still ends build mode and closes the name prompt`(mode: Mode) {
        var state = building(mode)

        _ = state.handle(.switchTo(workspace3, display: macBook))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
        #expect(state.namePrompt == nil)
        if mode == .namePrompt { #expect(state.workspaces.contains { $0.id == WorkspaceID(rawValue: 4) }) }
    }

    @Test(arguments: Mode.allCases)
    func `with the name prompt kept through a switch on the AW2724HF, Cancel still returns the MacBook`(mode: Mode) {
        var state = building(mode)
        _ = state.handle(.switchTo(workspace3, display: external))

        _ = state.handle(mode == .namePrompt ? .cancelNewWorkspace : .setBuildMode(false))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(state.namePrompt == nil)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
    }

    @Test(arguments: [OnTheExternal.deleteItsWorkspace, .deleteItsWorkspaceFromTheMacBook])
    func `with the name prompt open, a delete on the AW2724HF never takes the MacBook's previous`(
        delete: OnTheExternal
    ) {
        var state = building(.namePrompt)
        #expect(state.desk.previous[macBook] == workspace1)
        let display = delete == .deleteItsWorkspace ? external : macBook

        _ = state.handle(.delete(workspace2, display: display))
        #expect(state.desk.shown[external] == workspace3)
        _ = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(state.namePrompt == nil)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
    }

    @Test func `with the name prompt open and no other hidden workspace, a delete on the AW2724HF is refused`() {
        var state = TwoDisplayDesk.launched()
        TwoDisplayDesk.focus(macBook, in: &state)
        _ = state.handle(.newWorkspace)
        #expect(state.desk.previous[macBook] == workspace1)
        let before = state

        #expect(state.deleteDestination(of: workspace2, on: external) == nil)
        #expect(state.handle(.delete(workspace2, display: external)) == [])
        #expect(state == before)

        _ = state.handle(.cancelNewWorkspace)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
    }

    @Test(arguments: Mode.allCases)
    func `show all while building is refused with a HUD and changes nothing`(mode: Mode) {
        var state = building(mode)
        let before = state

        let effects = state.handle(.showAll)

        #expect(effects == [finishFirst])
        #expect(state == before)
    }

    @Test(arguments: Mode.allCases)
    func `⌃⌥⌘N on the AW2724HF while building on the MacBook is refused with a HUD and changes nothing`(mode: Mode) {
        var state = building(mode)
        TwoDisplayDesk.focus(external, in: &state)
        let before = state

        let effects = state.handle(.newWorkspace)

        #expect(effects == [finishFirst])
        #expect(state == before)
    }

    @Test func `⌃⌥⌘N on the MacBook with its name prompt open still changes nothing`() {
        var state = building(.namePrompt)
        let before = state

        #expect(state.handle(.newWorkspace) == [])
        #expect(state == before)
    }
}
