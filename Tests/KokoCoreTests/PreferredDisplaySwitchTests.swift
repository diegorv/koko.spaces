import CoreGraphics
import KokoCore
import Testing

/// A pill or ⌃⌥⌘N, which name a workspace and no display, shows a hidden
/// workspace on its own display (ADR-0017): its preferred display, else the
/// display its most recently focused window parks on, else the main display.
/// The pointer then goes to the display that shows the workspace.
/// `koko switch` with no `--display` places the same way and never moves
/// the pointer.
struct PreferredDisplaySwitchTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private var macBookDisplay: Display { Fixtures.arrangementA[0] }
    private var externalDisplay: Display { Fixtures.arrangementA[1] }

    /// Points on the bare desktop of each display in arrangement A.
    private let onTheMacBook = CGPoint(x: 1200, y: 700)
    private let onTheExternal = CGPoint(x: 1500, y: -100)

    private static let notesFrame = Frame(x: -142, y: -950, width: 960, height: 630)

    /// Arrangement A, the MacBook main: the AW2724HF shows Workspace 2 with
    /// Notes' window 21, its most recently focused member; the MacBook shows
    /// the empty Workspace 5 and has the focus, after a click on its bare
    /// desktop. Hidden: Workspace 1 with Terminal's window 11, Workspace 3
    /// with Mail's window 31 (its most recently focused member), both parked
    /// on the MacBook, and the empty Workspace 4.
    private func desk(pointerFollowsDisplay: Bool = true) -> WorkspaceState {
        var state = WorkspaceState()
        if !pointerFollowsDisplay { _ = state.handle(.setPointerFollowsDisplay(false)) }
        _ = state.handle(
            Fixtures.firstLaunch(
                displays: Fixtures.arrangementA,
                apps: [
                    Fixtures.app(
                        pid: 501, bundleID: "com.apple.Terminal",
                        windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500))]),
                    Fixtures.app(
                        pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, Self.notesFrame)]),
                    Fixtures.app(
                        pid: 503, bundleID: "com.apple.mail",
                        windows: [Fixtures.window(31, Frame(x: 100, y: 100, width: 600, height: 400))]),
                ]))
        let first = state.shownID(on: macBook)
        _ = state.handle(.createWorkspace(name: "Mail", display: macBook))
        _ = state.handle(.switchTo(first, display: macBook))
        _ = state.handle(.activated(pid: 503, focusedWindow: 31))
        _ = state.handle(.sendFrontWindow(toNumber: 3))
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        _ = state.handle(.createWorkspace(name: nil, display: macBook))
        _ = state.handle(.createWorkspace(name: nil, display: macBook))
        click(&state, macBook)
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: id(5, state), external: id(2, state)])
        #expect(state.windows[key(31, state)]?.display == macBook)
        #expect(state.workspaces.first { $0.number == 3 }?.lastFocused != nil)
        return state
    }

    private func id(_ number: Int, _ state: WorkspaceState) -> WorkspaceID {
        state.workspaces.first { $0.number == number }!.id
    }

    private func key(_ windowID: UInt32, _ state: WorkspaceState) -> WindowKey {
        state.windows.values.first { $0.binding.windowID == windowID }!.key
    }

    private func click(_ state: inout WorkspaceState, _ display: DisplayID) {
        _ = state.handle(.pointer(.down(location: display == external ? onTheExternal : onTheMacBook, window: nil)))
        #expect(state.focusedDisplay == display)
    }

    /// Workspace 2 hidden, its window 21 parked on the AW2724HF, which
    /// shows the empty Workspace 4; the MacBook keeps Workspace 5 and the focus.
    private func workspace2HiddenOnTheExternal() -> WorkspaceState {
        var state = desk()
        _ = state.handle(.switchTo(id(4, state), display: external))
        click(&state, macBook)
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: id(5, state), external: id(4, state)])
        #expect(state.windows[key(21, state)]?.display == external)
        return state
    }

    private static func isPointerMove(_ effect: Effect) -> Bool {
        if case .movePointer = effect { true } else { false }
    }

    private func expectPointerMove(onto display: Display, _ effects: [Effect]) {
        guard case .movePointer(let point, let frame)? = effects.last else {
            Issue.record("no pointer move last: \(effects)")
            return
        }
        #expect(frame == display.frame)
        #expect(display.visibleFrame.rect.contains(point))
    }

    // MARK: A hidden workspace

    @Test func `a hidden workspace that prefers the AW2724HF opens there while the MacBook has the focus`() {
        var state = desk()
        state.prefer([3: external])

        let effects = state.handle(.switchToNumber(3, display: nil))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: id(5, state), external: id(3, state)])
        #expect(state.desk.previous[external] == id(2, state))
        #expect(state.focusedDisplay == external)
        #expect(state.windows[key(31, state)]?.display == external)
        #expect(
            effects.dropLast().last == .focus(window: key(31, state), binding: state.windows[key(31, state)]!.binding))
        expectPointerMove(onto: externalDisplay, effects)
    }

    @Test(arguments: [false, true])
    func
        `with no connected preferred display, a hidden workspace opens where its most recently focused window is parked`(
            prefersAGoneDisplay: Bool
        )
    {
        var state = workspace2HiddenOnTheExternal()
        if prefersAGoneDisplay { state.prefer([2: DisplayID(uuid: "GONE", index: 0)]) }

        let effects = state.handle(.switchToNumber(2, display: nil))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: id(5, state), external: id(2, state)])
        #expect(state.focusedDisplay == external)
        expectPointerMove(onto: externalDisplay, effects)
    }

    enum Unknown: CaseIterable { case empty, neverFocused }

    @Test(arguments: Unknown.allCases)
    func `with no preference and no known most recently focused window, a hidden workspace opens on the main display`(
        unknown: Unknown
    ) {
        var state = workspace2HiddenOnTheExternal()
        let number: Int
        switch unknown {
        case .empty:
            // Workspace 4 is shown on the AW2724HF; hide it behind 2 first.
            _ = state.handle(.switchTo(id(2, state), display: external))
            number = 4
        case .neverFocused:
            let index = state.workspaces.firstIndex { $0.number == 2 }!
            state.workspaces[index].lastFocused = nil
            number = 2
        }
        click(&state, external)
        let externalShows = state.desk.shown[external]

        let effects = state.handle(.switchToNumber(number, display: nil))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: id(number, state), external: externalShows!])
        #expect(state.desk.previous[macBook] == id(5, state))
        #expect(state.focusedDisplay == macBook)
        expectPointerMove(onto: macBookDisplay, effects)
    }

    @Test func `a hidden workspace shown on the AW2724HF's build display ends build mode there`() {
        var state = desk()
        state.prefer([3: external])
        click(&state, external)
        _ = state.handle(.setBuildMode(true))
        #expect(state.desk.buildDisplay == external)
        click(&state, macBook)

        _ = state.handle(.switchToNumber(3, display: nil))

        expectInvariantsHold(state)
        #expect(state.desk.shown[external] == id(3, state))
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
    }

    // MARK: A shown workspace

    @Test func `a switch to the workspace the focused display shows moves the pointer there and changes nothing else`()
    {
        var state = desk()
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        #expect(state.focusedDisplay == external)
        let before = state

        let effects = state.handle(.switchToNumber(2, display: nil))

        expectInvariantsHold(state)
        #expect(effects == [.movePointer(to: Self.notesFrame.center, display: externalDisplay.frame)])
        #expect(state.desk == before.desk)
        #expect(state.windows == before.windows)
        #expect(state.focusedDisplay == external)
    }

    @Test func `a switch to the workspace the other display shows keeps today's focus and pointer move`() {
        var state = desk()
        let before = state

        let effects = state.handle(.switchToNumber(2, display: nil))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .focus(window: key(21, state), binding: state.windows[key(21, state)]!.binding),
                .movePointer(to: Self.notesFrame.center, display: externalDisplay.frame),
            ])
        #expect(state.desk == before.desk)
        #expect(state.focusedDisplay == external)
    }

    // MARK: The pointer setting

    enum Case: CaseIterable { case preferred, parked, main, focusedShows, otherShows }

    @Test(arguments: Case.allCases)
    func `with pointerFollowsDisplay off, no switch moves the pointer and each places as with it on`(form: Case) {
        func run(_ followsDisplay: Bool) -> (WorkspaceState, [Effect]) {
            var state = desk(pointerFollowsDisplay: followsDisplay)
            let number: Int
            switch form {
            case .preferred:
                state.prefer([3: external])
                number = 3
            case .parked:
                number = 3
            case .main:
                number = 4
            case .focusedShows:
                number = 5
            case .otherShows:
                number = 2
            }
            let effects = state.handle(.switchToNumber(number, display: nil))
            expectInvariantsHold(state)
            return (state, effects)
        }
        let (on, onEffects) = run(true)
        let (off, offEffects) = run(false)

        #expect(onEffects.contains(where: Self.isPointerMove))
        #expect(!offEffects.contains(where: Self.isPointerMove))
        #expect(off.desk == on.desk)
        #expect(off.focusedDisplay == on.focusedDisplay)
        #expect(offEffects == onEffects.filter { !Self.isPointerMove($0) })
    }

    @Test(arguments: [false, true])
    func `with one display, a switch moves no pointer, the pointer being on it already`(isShown: Bool) {
        var state = Fixtures.launchedState()
        let first = state.shownID(on: Fixtures.mainDisplay.id)
        _ = state.handle(.createWorkspace(name: nil, display: Fixtures.mainDisplay.id))
        if !isShown { _ = state.handle(.switchTo(first, display: nil)) }

        let effects = state.handle(.switchToNumber(2, display: nil))

        expectInvariantsHold(state)
        #expect(state.desk.shown[Fixtures.mainDisplay.id] == id(2, state))
        #expect(!effects.contains(where: Self.isPointerMove))
    }

    // MARK: What keeps today's rule

    @Test func `a switch naming a display shows the workspace there, whatever it prefers`() {
        var state = desk()
        state.prefer([3: external])
        click(&state, external)

        let effects = state.handle(.switchToNumber(3, display: macBook))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: id(3, state), external: id(2, state)])
        #expect(!effects.contains(where: Self.isPointerMove))
    }

    @Test func `a menu row, ⌃⌥⌘B and an activation keep the focused display and move no pointer`() {
        var row = desk()
        row.prefer([3: external])
        let rowEffects = row.handle(.switchTo(id(3, row), display: nil))

        var back = desk()
        back.prefer([4: external])
        let backEffects = back.handle(.switchToPrevious)

        var activation = desk()
        activation.prefer([3: external])
        let activationEffects = activation.handle(.activated(pid: 503, focusedWindow: 31))

        for state in [row, back, activation] { expectInvariantsHold(state) }
        #expect(row.desk.shown == [macBook: id(3, row), external: id(2, row)])
        #expect(back.desk.shown == [macBook: id(4, back), external: id(2, back)])
        #expect(activation.desk.shown == [macBook: id(3, activation), external: id(2, activation)])
        for effects in [rowEffects, backEffects, activationEffects] {
            #expect(!effects.contains(where: Self.isPointerMove))
        }
    }

    // MARK: koko switch with no --display

    @Test func `koko switch with no display opens a hidden workspace on the AW2724HF it prefers and moves no pointer`()
    {
        var state = desk()
        state.prefer([3: external])

        let effects = state.handle(.switchToOwnDisplay(id(3, state)))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: id(5, state), external: id(3, state)])
        #expect(state.desk.previous[external] == id(2, state))
        #expect(state.focusedDisplay == external)
        #expect(effects.last == .focus(window: key(31, state), binding: state.windows[key(31, state)]!.binding))
        #expect(!effects.contains(where: Self.isPointerMove))
    }

    @Test func `koko switch with no display to the workspace the other display shows moves nothing but the keyboard`() {
        var state = desk()
        let before = state

        let effects = state.handle(.switchToOwnDisplay(id(2, state)))

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(21, state), binding: state.windows[key(21, state)]!.binding)])
        #expect(state.desk == before.desk)
        #expect(state.windows == before.windows)
        #expect(state.focusedDisplay == external)
    }

    @Test(arguments: Case.allCases)
    func `koko switch with no display places as a pill does and never moves the pointer`(form: Case) {
        var pill = desk()
        var cli = desk()
        let number: Int
        switch form {
        case .preferred:
            pill.prefer([3: external])
            cli.prefer([3: external])
            number = 3
        case .parked:
            number = 3
        case .main:
            number = 4
        case .focusedShows:
            number = 5
        case .otherShows:
            number = 2
        }

        let pillEffects = pill.handle(.switchToNumber(number, display: nil))
        let cliEffects = cli.handle(.switchToOwnDisplay(id(number, cli)))

        expectInvariantsHold(cli)
        #expect(cli.pointerFollowsDisplay)
        #expect(pillEffects.contains(where: Self.isPointerMove))
        #expect(!cliEffects.contains(where: Self.isPointerMove))
        #expect(cliEffects == pillEffects.filter { !Self.isPointerMove($0) })
        #expect(cli.desk == pill.desk)
        #expect(cli.focusedDisplay == pill.focusedDisplay)
    }

    /// A workspace with no number has no preferred display: its own display
    /// is where its most recently focused window is parked.
    @Test func `koko switch with no display opens an unnumbered hidden workspace where its window is parked`() {
        var state = workspace2HiddenOnTheExternal()
        state.prefer([2: macBook])
        let index = state.workspaces.firstIndex { $0.number == 2 }!
        state.workspaces[index].number = nil
        let workspace = state.workspaces[index].id

        let effects = state.handle(.switchToOwnDisplay(workspace))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: id(5, state), external: workspace])
        #expect(state.focusedDisplay == external)
        #expect(!effects.contains(where: Self.isPointerMove))
    }
}
