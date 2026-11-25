import CoreGraphics
import KokoCore
import Testing

struct DeleteTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let notesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let safariFrame = Frame(x: 300, y: 200, width: 700, height: 500)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    private var terminal: ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, terminalFrame)])
    }

    private var notes: ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)])
    }

    private var safari: ObservedApp {
        Fixtures.app(pid: 503, bundleID: "com.apple.Safari", windows: [Fixtures.window(31, safariFrame)])
    }

    /// Workspace 1 with Terminal's window 11 (key 1), workspace 2 "Notes"
    /// with Notes' window 21 (key 2) and workspace 3 "Web" with Safari's
    /// window 31 (key 3), each focused in its workspace. Workspace 3 is
    /// active in the normal view, workspace 2 is `previous`, and windows 11
    /// and 21 are parked from where they opened.
    private func threeWorkspaces() -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [terminal])
        let steps: [Event] = [
            .activated(pid: 501, focusedWindow: 11),
            .newWorkspace, .rename(workspace2, to: "Notes"),
            .observed(Fixtures.observation(apps: [terminal, notes])), .activated(pid: 502, focusedWindow: 21),
            .newWorkspace, .rename(workspace3, to: "Web"),
            .observed(Fixtures.observation(apps: [terminal, notes, safari])), .activated(pid: 503, focusedWindow: 31),
            .setBuildMode(false),
        ]
        for step in steps {
            _ = state.handle(step)
            expectInvariantsHold(state)
        }
        return state
    }

    private func workspace(_ id: WorkspaceID, in state: WorkspaceState) throws -> Workspace {
        try #require(state.workspaces.first { $0.id == id })
    }

    @Test
    func
        `deleting another workspace makes its members members of the active one, freely placed at their last shown frames, and restores them`()
        throws
    {
        var state = threeWorkspaces()
        // A zone placement in the deleted workspace does not travel: the last shown frame does.
        let zone = try #require(
            workspace(workspace1, in: state).arrangements[state.currentConfiguration]?.zoneLayout?.zones.first
        )
        state.workspaces[0].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)] = .zone(
            id: zone.id, display: main)
        expectInvariantsHold(state)

        let effects = state.handle(.delete(workspace1, display: nil))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key(1), binding: terminal11, frame: terminalFrame)])
        #expect(state.workspaces.map(\.id) == [workspace2, workspace3])
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace3], previous: [Fixtures.mainDisplay.id: workspace2],
                    view: .normal))
        let web = try workspace(workspace3, in: state)
        #expect(web.members[MemberID(rawValue: 1)]?.window == key(1))
        #expect(
            web.arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 1)]
                == .free(frame: terminalFrame, display: main))
        #expect(state.windows[key(1)]?.visibility == .shown(frame: terminalFrame))
    }

    @Test func `deleting the active workspace switches to previous first and takes its windows along`() throws {
        var state = threeWorkspaces()

        let effects = state.handle(.delete(workspace3, display: nil))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(2), binding: notes21, frame: notesFrame),
                .focus(window: key(2), binding: notes21),
            ])
        #expect(state.workspaces.map(\.id) == [workspace1, workspace2])
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace2], view: .normal))
        let notesWorkspace = try workspace(workspace2, in: state)
        #expect(
            notesWorkspace.arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 3)]
                == .free(frame: safariFrame, display: main))
        #expect(state.windows[key(3)]?.visibility == .shown(frame: safariFrame))
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
    }

    @Test
    func `deleting previous clears it, and then deleting the active workspace switches to the lowest-numbered one`()
        throws
    {
        var state = threeWorkspaces()

        _ = state.handle(.delete(workspace2, display: nil))

        expectInvariantsHold(state)
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace3], view: .normal))

        let effects = state.handle(.delete(workspace3, display: nil))

        expectInvariantsHold(state)
        #expect(state.workspaces.map(\.id) == [workspace1])
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace1], view: .normal))
        #expect(try workspace(workspace1, in: state).members.count == 3)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: terminalFrame),
                .focus(window: key(1), binding: terminal11),
            ])
    }

    @Test func `deleting the only workspace is refused, and so is deleting one that does not exist`() {
        var only = Fixtures.launchedState(apps: [terminal])
        let before = only
        var three = threeWorkspaces()
        let threeBefore = three

        #expect(only.handle(.delete(workspace1, display: nil)) == [])
        #expect(three.handle(.delete(WorkspaceID(rawValue: 9), display: nil)) == [])

        expectInvariantsHold(only)
        expectInvariantsHold(three)
        #expect(only == before)
        #expect(three == threeBefore)
    }

    @Test func `deleting the workspace being built leaves build mode and closes the name prompt`() {
        var state = threeWorkspaces()
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        #expect(state.namePrompt == WorkspaceID(rawValue: 4))

        _ = state.handle(.delete(WorkspaceID(rawValue: 4), display: nil))

        expectInvariantsHold(state)
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace3], view: .normal))
        #expect(state.namePrompt == nil)
        #expect(state.workspaces.map(\.id) == [workspace1, workspace2, workspace3])
    }

    @Test func `deleting previous while the name prompt is open is refused, so Cancel still returns to it`() {
        var state = threeWorkspaces()
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        let prompting = state

        #expect(state.deleteDestination(of: workspace3, on: main) == nil)
        #expect(state.handle(.delete(workspace3, display: nil)) == [])
        #expect(state == prompting)

        _ = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        #expect(state.namePrompt == nil)
        #expect(state.desk == Desk(shown: [Fixtures.mainDisplay.id: workspace3], view: .normal))
    }

    @Test
    func
        `with the name prompt open on the AW2724HF, its previous cannot be deleted and the MacBook's can, and Cancel returns the AW2724HF to its previous`()
        throws
    {
        let macBook = Fixtures.macBookID
        let external = Fixtures.externalID
        var state = TwoDisplayDesk.launched()
        TwoDisplayDesk.focus(macBook, in: &state)
        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(workspace3, to: "Mail"))
        _ = state.handle(.setBuildMode(false))
        TwoDisplayDesk.focus(external, in: &state)
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        let workspace4 = WorkspaceID(rawValue: 4)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace4])
        #expect(state.desk.previous == [macBook: workspace1, external: workspace2])
        #expect(state.namePrompt == workspace4)
        let prompting = state

        #expect(state.deleteDestination(of: workspace2, on: external) == nil)
        #expect(state.handle(.delete(workspace2, display: nil)) == [])
        #expect(state == prompting)
        let menu = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)
        let rows = try #require(
            menu.items.lazy.compactMap { item -> [StatusMenuModel.DeleteRow]? in
                if case .deleteMenu(let rows, _) = item { rows } else { nil }
            }.first)
        #expect(rows.first { $0.id == workspace2 }?.isEnabled == false)
        #expect(rows.first { $0.id == workspace1 }?.isEnabled == true)

        #expect(state.deleteDestination(of: workspace1, on: macBook) == workspace3)
        _ = state.handle(.delete(workspace1, display: macBook))
        expectInvariantsHold(state)
        #expect(!state.workspaces.contains { $0.id == workspace1 })
        #expect(state.namePrompt == workspace4)

        _ = state.handle(.cancelNewWorkspace)

        expectInvariantsHold(state)
        #expect(state.desk == Desk(shown: [macBook: workspace3, external: workspace2], view: .normal))
    }

    @Test func `deleting another workspace during show all keeps show all and moves nothing`() throws {
        var state = threeWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let effects = state.handle(.delete(workspace1, display: nil))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.view == .showingAll)
        #expect(try workspace(workspace3, in: state).members.count == 2)
    }

    @Test func `the windows of a deleted workspace go to the workspace its delete would switch to`() {
        let state = threeWorkspaces()

        #expect(state.deleteDestination(of: workspace1, on: main) == workspace3)
        #expect(state.deleteDestination(of: workspace3, on: main) == workspace2)
        #expect(Fixtures.launchedState().deleteDestination(of: workspace1, on: main) == nil)
    }

    // MARK: Per display (ADR-0010)

    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace4 = WorkspaceID(rawValue: 4)
    private let notesOnTheExternal = Frame(x: -142, y: -950, width: 960, height: 630)
    private let safariOnTheExternal = Frame(x: 500, y: -700, width: 600, height: 400)
    private let mail31 = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)
    private let safari41 = LiveBinding(pid: 504, processStart: 5_040, windowID: 41)
    /// Where a window parks on the MacBook in arrangement A.
    private let macBookCorner = CGPoint(x: 1469, y: 889)

    /// `frame`, on the MacBook, mapped proportionally from the MacBook's
    /// visible frame into the AW2724HF's, in arrangement A.
    private func onTheExternal(_ frame: Frame) -> Frame {
        Frame(
            x: -242 + (frame.x - 0) * 1920 / 1470, y: -1050 + (frame.y - 33) * 1050 / 857,
            width: frame.width * 1920 / 1470, height: frame.height * 1050 / 857)
    }

    /// `frame`, on the AW2724HF, mapped proportionally from the AW2724HF's
    /// visible frame into the MacBook's, in arrangement A.
    private func onTheMacBook(_ frame: Frame) -> Frame {
        Frame(
            x: 0 + (frame.x + 242) * 1470 / 1920, y: 33 + (frame.y + 1050) * 857 / 1050,
            width: frame.width * 1470 / 1920, height: frame.height * 857 / 1050)
    }

    /// Arrangement A: Workspace 1 on the MacBook with Terminal's window 11
    /// (key 1), Workspace 2 on the AW2724HF with Notes' window 21 (key 2),
    /// Workspace 3 "Spare", hidden, with Mail's window 31 (key 3) last shown
    /// on the MacBook and Safari's window 41 (key 4) last shown on the
    /// AW2724HF, each sent there from its own display, and Workspace 4
    /// "Later", hidden and empty. Terminal has the focus, on the MacBook.
    private func twoDisplays() throws -> WorkspaceState {
        let apps = [
            terminal,
            Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesOnTheExternal)]),
            Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: [Fixtures.window(31, notesFrame)]),
            Fixtures.app(pid: 504, bundleID: "com.apple.Safari", windows: [Fixtures.window(41, safariOnTheExternal)]),
        ]
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: apps)
        for (id, name) in [(workspace3, "Spare"), (workspace4, "Later")] {
            _ = state.handle(.newWorkspace)
            _ = state.handle(.rename(id, to: name))
            _ = state.handle(.switchTo(workspace1))
        }
        for (pid, window) in [(Int32(503), UInt32(31)), (504, 41)] {
            _ = state.handle(.activated(pid: pid, focusedWindow: window))
            _ = state.handle(.sendFrontWindow(toNumber: 3))
        }
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.focusedDisplay == macBook)
        #expect(try workspace(workspace3, in: state).members.count == 2)
        #expect(state.windows[key(3)]?.display == macBook)
        #expect(state.windows[key(4)]?.display == external)
        return state
    }

    @Test(arguments: [(previous: Int?.none, destination: 3), (4, 4), (1, 3)])
    func
        `with the focus on the MacBook, deleting the AW2724HF's workspace shows its previous there, else the lowest-numbered hidden one, and leaves the MacBook and the focus alone`(
            previous: Int?, destination: Int
        ) throws
    {
        var state = try twoDisplays()
        state.desk.previous[external] = previous.map(WorkspaceID.init(rawValue:))
        expectInvariantsHold(state)
        let shown = WorkspaceID(rawValue: destination)

        let effects = state.handle(.delete(workspace2, display: nil))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: shown])
        #expect(state.focusedDisplay == macBook)
        // Spare's windows come onto the AW2724HF; Later has none.
        #expect(
            effects
                == (destination == 3
                    ? [
                        .restore(window: key(3), binding: mail31, frame: onTheExternal(notesFrame)),
                        .restore(window: key(4), binding: safari41, frame: safariOnTheExternal),
                    ] : []))
        #expect(try workspace(shown, in: state).members.values.contains { $0.window == key(2) })
        #expect(state.windows[key(2)]?.visibility == .shown(frame: notesOnTheExternal))
        #expect(state.windows[key(2)]?.display == external)
        #expect(!state.workspaces.map(\.id).contains(workspace2))
    }

    @Test(arguments: [false, true])
    func
        `with the focus on the AW2724HF, deleting a hidden workspace last shown on both displays brings its windows onto the AW2724HF`(
            isShowingAll: Bool
        ) throws
    {
        var state = try twoDisplays()
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        #expect(state.focusedDisplay == external)
        if isShowingAll {
            _ = state.handle(.showAll)
            expectInvariantsHold(state)
        }

        let effects = state.handle(.delete(workspace3, display: nil))

        expectInvariantsHold(state)
        let mail = Effect.restore(window: key(3), binding: mail31, frame: onTheExternal(notesFrame))
        let safari = Effect.restore(window: key(4), binding: safari41, frame: safariOnTheExternal)
        // During show all Safari's window is on the AW2724HF already.
        #expect(effects == (isShowingAll ? [mail] : [mail, safari]))
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        let notes = try workspace(workspace2, in: state)
        for window in [key(3), key(4)] {
            #expect(notes.members.values.contains { $0.window == window })
            #expect(state.windows[window]?.display == external)
        }
        #expect(state.windows[key(3)]?.visibility == .shown(frame: onTheExternal(notesFrame)))
        #expect(state.windows[key(4)]?.visibility == .shown(frame: safariOnTheExternal))
        #expect(state.focusedDisplay == external)
    }

    @Test func `the delete destination is never a workspace shown on another display`() throws {
        var state = try twoDisplays()
        state.desk.previous[macBook] = workspace2
        state.desk.previous[external] = workspace1
        expectInvariantsHold(state)

        for display in [macBook, external] {
            #expect(state.deleteDestination(of: workspace1, on: display) == workspace3)
            #expect(state.deleteDestination(of: workspace2, on: display) == workspace3)
            #expect(state.deleteDestination(of: workspace4, on: display) == state.desk.shown[display])
        }
        var deleted = state
        _ = deleted.handle(.delete(workspace1, display: nil))
        expectInvariantsHold(deleted)
        #expect(deleted.desk.shown == [macBook: workspace3, external: workspace2])
        _ = state.handle(.delete(workspace2, display: nil))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
    }

    // MARK: Into a named workspace (koko delete --into)

    @Test func `a hidden workspace deleted into another hidden one moves no window and switches no display`() throws {
        var state = try twoDisplays()
        let desk = state.desk

        let effects = state.handle(.delete(workspace3, display: macBook, into: workspace4))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk == desk)
        #expect(state.focusedDisplay == macBook)
        let later = try workspace(workspace4, in: state)
        for window in [key(3), key(4)] {
            #expect(later.members.values.contains { $0.window == window })
        }
        #expect(state.windows[key(3)]?.visibility == .parked(lastShown: notesFrame))
        #expect(state.windows[key(4)]?.visibility == .parked(lastShown: safariOnTheExternal))
        #expect(!state.workspaces.map(\.id).contains(workspace3))
    }

    @Test(arguments: [false, true])
    func
        `a hidden workspace deleted from the MacBook into the AW2724HF's workspace brings its windows onto the AW2724HF`(
            isShowingAll: Bool
        ) throws
    {
        var state = try twoDisplays()
        if isShowingAll {
            _ = state.handle(.showAll)
            expectInvariantsHold(state)
        }

        let effects = state.handle(.delete(workspace3, display: macBook, into: workspace2))

        expectInvariantsHold(state)
        let mail = Effect.restore(window: key(3), binding: mail31, frame: onTheExternal(notesFrame))
        let safari = Effect.restore(window: key(4), binding: safari41, frame: safariOnTheExternal)
        // During show all Safari's window is on the AW2724HF already.
        #expect(effects == (isShowingAll ? [mail] : [mail, safari]))
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.focusedDisplay == macBook)
        let notes = try workspace(workspace2, in: state)
        for window in [key(3), key(4)] {
            #expect(notes.members.values.contains { $0.window == window })
            #expect(state.windows[window]?.display == external)
        }
    }

    @Test
    func
        `a shown workspace deleted into a hidden one switches its display by today's rule and parks its windows with the destination`()
        throws
    {
        var state = try twoDisplays()
        // Later, the MacBook's previous, is what its delete switches to.
        #expect(state.deleteDestination(of: workspace1, on: macBook) == workspace4)

        let effects = state.handle(.delete(workspace1, display: macBook, into: workspace3))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace4, external: workspace2])
        #expect(state.focusedDisplay == macBook)
        let spare = try workspace(workspace3, in: state)
        #expect(spare.members.values.contains { $0.window == key(1) })
        #expect(try workspace(workspace4, in: state).members.isEmpty)
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
        #expect(state.windows[key(3)]?.visibility == .parked(lastShown: notesFrame))
        #expect(effects == [.park(window: key(1), binding: terminal11, position: macBookCorner), .activateKoko])
    }

    @Test func `a shown workspace deleted into the other display's workspace moves its windows onto that display`()
        throws
    {
        var state = try twoDisplays()

        _ = state.handle(.delete(workspace1, display: macBook, into: workspace2))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace4, external: workspace2])
        #expect(try workspace(workspace2, in: state).members.values.contains { $0.window == key(1) })
        #expect(state.windows[key(1)]?.visibility == .shown(frame: onTheExternal(terminalFrame)))
        #expect(state.windows[key(1)]?.display == external)
    }

    @Test
    func
        `from the MacBook, the AW2724HF's workspace deleted into the MacBook's moves its window there, and the AW2724HF switches by today's rule without the focus`()
        throws
    {
        var state = try twoDisplays()
        state.desk.previous[external] = workspace4
        expectInvariantsHold(state)
        #expect(state.deleteDestination(of: workspace2, on: macBook) == workspace4)

        _ = state.handle(.delete(workspace2, display: macBook, into: workspace1))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace4])
        #expect(state.focusedDisplay == macBook)
        #expect(try workspace(workspace1, in: state).members.values.contains { $0.window == key(2) })
        #expect(state.windows[key(2)]?.display == macBook)
        #expect(state.windows[key(2)]?.visibility == .shown(frame: onTheMacBook(notesOnTheExternal)))
        #expect(state.windows[key(1)]?.visibility == .shown(frame: terminalFrame))
        #expect(!state.workspaces.map(\.id).contains(workspace2))
    }

    @Test
    func
        `from the MacBook, the AW2724HF's workspace deleted into a hidden one other than its switch destination parks its window there, and the focus stays`()
        throws
    {
        var state = try twoDisplays()
        state.desk.previous[external] = workspace4
        expectInvariantsHold(state)

        _ = state.handle(.delete(workspace2, display: macBook, into: workspace3))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace4])
        #expect(state.focusedDisplay == macBook)
        let spare = try workspace(workspace3, in: state)
        for window in [key(2), key(3), key(4)] {
            #expect(spare.members.values.contains { $0.window == window })
        }
        #expect(try workspace(workspace4, in: state).members.isEmpty)
        #expect(state.windows[key(2)]?.visibility == .parked(lastShown: notesOnTheExternal))
        #expect(state.windows[key(2)]?.display == external)
        #expect(state.windows[key(3)]?.visibility == .parked(lastShown: notesFrame))
        #expect(state.windows[key(4)]?.visibility == .parked(lastShown: safariOnTheExternal))
        #expect(state.windows[key(1)]?.visibility == .shown(frame: terminalFrame))
    }

    @Test func `a delete into the deleted workspace itself, or into one that does not exist, changes nothing`() throws {
        var state = try twoDisplays()
        let before = state

        #expect(state.handle(.delete(workspace3, display: macBook, into: workspace3)) == [])
        #expect(state.handle(.delete(workspace3, display: macBook, into: WorkspaceID(rawValue: 9))) == [])

        #expect(state == before)
    }
}
