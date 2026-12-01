import CoreGraphics
import KokoCore
import Testing

/// A window on any display is a member of the workspace shown there, with a
/// free placement on that display, and a hidden window parks at its own
/// display's corner (ADR-0010). A window moved to another display moves to
/// the workspace shown there (`CrossingDisplaysTests`). A display change
/// keeps each display's workspace (`DisplayChangeKeepsWorkspacesTests`).
struct MembersOnEveryDisplayTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    private let terminalKey = WindowKey(rawValue: 1)
    private let notesKey = WindowKey(rawValue: 2)
    private let mailKey = WindowKey(rawValue: 3)

    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    /// Notes' and Mail's frames on the AW2724HF in arrangement A.
    private let notesFrame = Frame(x: -142, y: -950, width: 960, height: 630)
    private let mailFrame = Frame(x: 500, y: -700, width: 600, height: 400)
    /// Those frames mapped proportionally from the AW2724HF's visible frame into the MacBook's.
    private let notesOnTheMacBook = Frame(x: 76.5625, y: 114.61904761904762, width: 735, height: 514.2)
    private let mailOnTheMacBook = Frame(
        x: 568.09375, y: 318.6666666666667, width: 459.375, height: 326.4761904761905)

    private let terminalBinding = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let notesBinding = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
    private let mailBinding = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)
    /// Where a window parks on the MacBook in arrangement A.
    private let macBookCorner = CGPoint(x: 1469, y: 889)
    /// Where a window parks on the AW2724HF in arrangement A: its bottom-right corner.
    private let externalCorner = CGPoint(x: 1677, y: -1)
    /// Where macOS leaves a park at the AW2724HF's corner in arrangement A: it
    /// refuses the y, which stays above the MacBook.
    private let externalCornerClamped = CGPoint(x: 1677, y: -32)

    private func terminal(_ frame: Frame? = nil) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, frame ?? terminalFrame)])
    }

    private func notes(_ frame: Frame? = nil, isMinimized: Bool = false, isAppHidden: Bool = false) -> ObservedApp {
        Fixtures.app(
            pid: 502, bundleID: "com.apple.Notes",
            windows: [Fixtures.window(21, frame ?? notesFrame, isMinimized: isMinimized, isAppHidden: isAppHidden)])
    }

    private func mail(_ frame: Frame? = nil) -> ObservedApp {
        Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: [Fixtures.window(31, frame ?? mailFrame)])
    }

    private func observe(_ state: inout WorkspaceState, _ apps: [ObservedApp], isLeftMouseDown: Bool = false)
        -> [Effect]
    {
        var observation = Fixtures.observation(displays: Fixtures.arrangementA, apps: apps)
        observation.isLeftMouseDown = isLeftMouseDown
        let effects = state.handle(.observed(observation))
        expectInvariantsHold(state)
        return effects
    }

    /// Arrangement A after a first launch: Workspace 1 on the MacBook with
    /// Terminal (key and member 1), Workspace 2 on the AW2724HF with Notes
    /// and Mail (keys and members 2 and 3).
    private func desk() -> WorkspaceState {
        let state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: [terminal(), notes(), mail()])
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        return state
    }

    /// `desk()` with Workspace 2 hidden while it holds Notes and Mail, parked,
    /// with free placements on the AW2724HF, and the empty Workspace 3 shown
    /// there; the test puts the desk in it directly.
    private func hiddenOnTheExternalDisplay() -> WorkspaceState {
        var state = desk()
        _ = state.handle(.newWorkspace)
        _ = state.handle(.switchTo(workspace1))
        state.desk.shown[external] = workspace3
        state.windows[notesKey]?.visibility = .parked(lastShown: notesFrame)
        state.windows[mailKey]?.visibility = .parked(lastShown: mailFrame)
        expectInvariantsHold(state)
        #expect(placement(state, of: notesKey) == .free(frame: notesFrame, display: external))
        return state
    }

    private func owner(_ state: WorkspaceState, of key: WindowKey) -> WorkspaceID? {
        state.workspaces.first { $0.members.values.contains { $0.window == key } }?.id
    }

    private func placement(_ state: WorkspaceState, of key: WindowKey) -> Placement? {
        guard let workspace = state.workspaces.first(where: { $0.members.values.contains { $0.window == key } }),
            let member = workspace.members.values.first(where: { $0.window == key })
        else { return nil }
        return workspace.arrangements[state.currentConfiguration]?.placements[member.id]
    }

    private func memberships(_ state: WorkspaceState) -> [WindowKey: WorkspaceID] {
        var memberships: [WindowKey: WorkspaceID] = [:]
        for workspace in state.workspaces {
            for member in workspace.members.values { memberships[member.window] = workspace.id }
        }
        return memberships
    }

    private func isInsideTheMacBook(_ frame: Frame) -> Bool {
        Fixtures.arrangementA[0].visibleFrame.rect.contains(frame.rect)
    }

    // MARK: Joining

    struct Newcomer: Sendable, CustomTestStringConvertible {
        let name: String
        let displays: [Display]
        /// The display the new window opens on, not the main one.
        let display: DisplayID
        let frame: Frame

        var testDescription: String { name }
    }

    static let newcomers = [
        Newcomer(
            name: "on the AW2724HF in arrangement A", displays: Fixtures.arrangementA, display: Fixtures.externalID,
            frame: Frame(x: -142, y: -950, width: 960, height: 630)),
        Newcomer(
            name: "on the MacBook in arrangement B", displays: Fixtures.arrangementB, display: Fixtures.macBookID,
            frame: Frame(x: 400, y: 1200, width: 600, height: 400)),
    ]

    @Test(arguments: newcomers)
    func `a new managed window on a display other than the main one joins the workspace shown there, moving nothing`(
        newcomer: Newcomer
    ) throws {
        var state = Fixtures.launchedState(displays: newcomer.displays, apps: [terminal()])
        let shownThere = try #require(state.desk.shown[newcomer.display])

        let effects = state.handle(
            .observed(Fixtures.observation(displays: newcomer.displays, apps: [terminal(), notes(newcomer.frame)])))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows[notesKey]?.display == newcomer.display)
        #expect(state.windows[notesKey]?.visibility == .shown(frame: newcomer.frame))
        #expect(owner(state, of: notesKey) == shownThere)
        #expect(placement(state, of: notesKey) == .free(frame: newcomer.frame, display: newcomer.display))
    }

    @Test func `a first launch makes the managed windows on each display members of that display's workspace`() {
        let state = desk()

        #expect(memberships(state) == [terminalKey: workspace1, notesKey: workspace2, mailKey: workspace2])
        #expect(state.windows.mapValues(\.display) == [terminalKey: macBook, notesKey: external, mailKey: external])
        #expect(placement(state, of: notesKey) == .free(frame: notesFrame, display: external))
        #expect(placement(state, of: terminalKey) == .free(frame: terminalFrame, display: macBook))
    }

    // MARK: Moving and dragging on the AW2724HF

    @Test func `a shown window moved by hand within the AW2724HF records its new frame and keeps its workspace`() {
        var state = desk()
        let moved = Frame(x: 200, y: -1000, width: 960, height: 630)

        let effects = observe(&state, [terminal(), notes(moved), mail()])

        #expect(effects == [])
        #expect(state.windows[notesKey]?.visibility == .shown(frame: moved))
        #expect(owner(state, of: notesKey) == workspace2)
    }

    /// Holds ⇧ since zones work on every display (MVP 03 Issue 13); without
    /// it the drop snaps into the AW2724HF's zone (`ZoneOverlayModelTests`).
    @Test func `a ⇧ drop that stays on the AW2724HF records the dropped frame there in its workspace`() throws {
        var state = desk()
        let titleBar = CGPoint(x: 300, y: -940)
        let cursor = CGPoint(x: 600, y: -840)
        let dropped = Frame(x: 158, y: -850, width: 960, height: 630)

        _ = state.handle(.pointer(.down(location: titleBar, window: Fixtures.listed(21, pid: 502, bounds: notesFrame))))
        expectInvariantsHold(state)
        #expect(state.drag.grab?.window == notesKey)
        _ = state.handle(.pointer(.dragged(location: cursor, frame: dropped)))
        _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
        expectInvariantsHold(state)
        let effects = state.handle(.pointer(.up(location: cursor, frame: dropped)))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(owner(state, of: notesKey) == workspace2)
        #expect(placement(state, of: notesKey) == .free(frame: dropped, display: external))
        #expect(state.windows[notesKey]?.visibility == .shown(frame: dropped))
    }

    // MARK: Crossing displays

    @Test(arguments: [false, true])
    func
        `a window placed in a zone and dragged from the MacBook to the AW2724HF keeps its member in the AW2724HF's workspace, placed freely, and one another app moved is put back in its zone`(
            byDrag: Bool
        ) throws
    {
        var state = desk()
        let rightHalf = Frame(x: 735, y: 33, width: 735, height: 857)
        let rightZone = try #require(
            state.shownWorkspace(on: macBook)?.arrangements[state.currentConfiguration]?.zoneLayout?.zones[1]
                .id)
        let terminalMember = MemberID(rawValue: 1)
        state.workspaces[0].arrangements[state.currentConfiguration]?.placements[terminalMember] = .zone(
            id: rightZone, display: macBook)
        state.windows[terminalKey]?.visibility = .shown(frame: rightHalf)
        expectInvariantsHold(state)
        let onTheExternal = Frame(x: 300, y: -600, width: 735, height: 857)

        if byDrag {
            let titleBar = CGPoint(x: 1_000, y: 40)
            let cursor = CGPoint(x: 565, y: -593)
            _ = state.handle(
                .pointer(.down(location: titleBar, window: Fixtures.listed(11, pid: 501, bounds: rightHalf))))
            _ = state.handle(.pointer(.dragged(location: cursor, frame: onTheExternal)))
            // Without ⇧ the drop would snap into the AW2724HF's zone (MVP 03 Issue 13).
            _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
            _ = state.handle(.pointer(.up(location: cursor, frame: onTheExternal)))
            expectInvariantsHold(state)
        } else {
            let before = state.workspaces
            let effects = observe(&state, [terminal(onTheExternal), notes(), mail()])

            #expect(effects.first == .restore(window: terminalKey, binding: terminalBinding, frame: rightHalf))
            #expect(state.workspaces == before)
            #expect(state.windows[terminalKey]?.display == macBook)
            #expect(state.windows[terminalKey]?.visibility == .shown(frame: rightHalf))
            return
        }

        #expect(state.workspaces[0].members.isEmpty)
        #expect(state.workspaces[0].arrangements.values.allSatisfy { $0.placements.isEmpty })
        #expect(owner(state, of: terminalKey) == workspace2)
        #expect(state.workspaces[1].members[terminalMember]?.window == terminalKey)
        #expect(placement(state, of: terminalKey) == .free(frame: onTheExternal, display: external))
        #expect(state.windows[terminalKey]?.display == external)

        let after = state
        _ = observe(&state, [terminal(onTheExternal), notes(), mail()])

        #expect(state.workspaces == after.workspaces)
        #expect(state.windows == after.windows)
    }

    // MARK: Switching on the MacBook

    @Test func `a switch on the MacBook restores and parks only MacBook windows`() {
        var state = desk()
        _ = state.handle(.newWorkspace)
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)

        let away = state.handle(.switchTo(workspace3))

        expectInvariantsHold(state)
        #expect(away == [.park(window: terminalKey, binding: terminalBinding, position: macBookCorner), .activateKoko])

        let back = state.handle(.switchTo(workspace1))

        expectInvariantsHold(state)
        #expect(
            back == [
                .restore(window: terminalKey, binding: terminalBinding, frame: terminalFrame),
                .focus(window: terminalKey, binding: terminalBinding),
            ])
    }

    private var restoredOnTheMacBook: [Effect] {
        [
            .restore(window: notesKey, binding: notesBinding, frame: notesOnTheMacBook),
            .restore(window: mailKey, binding: mailBinding, frame: mailOnTheMacBook),
        ]
    }

    @Test(arguments: ["switch", "⌘Tab", "delete", "bring-in"])
    func `windows of a hidden workspace placed on the AW2724HF come back on the MacBook at mapped frames`(how: String)
        throws
    {
        var state = hiddenOnTheExternalDisplay()
        let parkTerminal = Effect.park(window: terminalKey, binding: terminalBinding, position: macBookCorner)
        let focusNotes = Effect.focus(window: notesKey, binding: notesBinding)

        let effects: [Effect]
        switch how {
        case "switch":
            effects = state.handle(.switchTo(workspace2))
            #expect(effects == restoredOnTheMacBook + [parkTerminal, focusNotes])
        case "⌘Tab":
            effects = state.handle(.activated(pid: 502, focusedWindow: 21))
            #expect(effects == restoredOnTheMacBook + [parkTerminal, focusNotes])
        case "delete":
            effects = state.handle(.delete(workspace2, display: nil))
            #expect(effects == restoredOnTheMacBook)
            #expect(placement(state, of: notesKey) == .free(frame: notesFrame, display: external))
            #expect(placement(state, of: mailKey) == .free(frame: mailFrame, display: external))
        default:
            _ = state.handle(.setBuildMode(true))
            expectInvariantsHold(state)
            effects = state.handle(.activated(pid: 502, focusedWindow: 21))
            #expect(effects == [restoredOnTheMacBook[0], .announce("com.apple.Notes brought into Workspace 1")])
            #expect(placement(state, of: notesKey) == .free(frame: notesOnTheMacBook, display: macBook))
            #expect(state.windows[notesKey]?.visibility == .shown(frame: notesOnTheMacBook))
        }

        expectInvariantsHold(state)
        for effect in effects {
            guard case .restore(let key, _, let frame) = effect else { continue }
            #expect(isInsideTheMacBook(frame))
            #expect(state.windows[key]?.display == macBook)
        }
    }

    @Test func `a window whose restore on the MacBook failed is seen left at the AW2724HF's corner it parked at`() {
        var state = hiddenOnTheExternalDisplay()
        _ = state.handle(.switchTo(workspace2))
        let atTheCorner = Frame(
            x: externalCorner.x, y: externalCorner.y, width: notesOnTheMacBook.width,
            height: notesOnTheMacBook.height)

        let observation = Fixtures.observation(displays: Fixtures.arrangementA, apps: [notes(atTheCorner)])

        #expect(state.windowsLeftAtParkPoint(in: observation) == [notesKey])
    }

    @Test
    func
        `after an unplug and a replug a switch to the external display's workspace moves nothing: the AW2724HF shows it again`()
        throws
    {
        var state = desk()
        let elsewhere = Frame(x: 5_000, y: 5_000, width: 100, height: 100)
        let apps = [terminal(), notes(elsewhere), mail(elsewhere)]
        _ = state.handle(.observed(Fixtures.observation(displays: [Fixtures.arrangementA[0]], apps: apps)))
        expectInvariantsHold(state)
        _ = state.handle(.observed(Fixtures.observation(displays: Fixtures.arrangementA, apps: apps)))
        expectInvariantsHold(state)
        #expect(state.desk.shown[external] == workspace2)

        let effects = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        // Only the focus moves, to a window of the AW2724HF's workspace,
        // and the pointer follows it there.
        #expect(effects.count == 2)
        #expect(
            effects.first.map {
                if case .focus(let window, _) = $0 { state.windows[window]?.display == external } else { false }
            } == true)
        #expect(
            effects.last.map {
                if case .movePointer(_, let display) = $0 { display == Fixtures.arrangementA[1].frame } else { false }
            } == true)
        #expect(state.focusedDisplay == external)
        #expect(state.windows[notesKey]?.display == external)
        #expect(state.windows[mailKey]?.display == external)
    }

    // MARK: Show all

    @Test(arguments: ["switch", "build mode", "new workspace"])
    func `ending show all on the MacBook parks the AW2724HF's hidden windows at the AW2724HF's corner`(how: String) {
        var state = hiddenOnTheExternalDisplay()
        let shown = state.handle(.showAll)
        expectInvariantsHold(state)
        #expect(
            shown == [
                .restore(window: notesKey, binding: notesBinding, frame: notesFrame),
                .restore(window: mailKey, binding: mailBinding, frame: mailFrame),
            ])

        let effects: [Effect] =
            switch how {
            case "switch": state.handle(.switchTo(workspace1))
            case "build mode": state.handle(.setBuildMode(true))
            default: state.handle(.newWorkspace)
            }

        expectInvariantsHold(state)
        #expect(effects.contains(.park(window: notesKey, binding: notesBinding, position: externalCorner)))
        #expect(effects.contains(.park(window: mailKey, binding: mailBinding, position: externalCorner)))
        #expect(state.windows[notesKey]?.visibility == .parked(lastShown: notesFrame))
        #expect(state.windows[notesKey]?.display == external)
    }

    @Test
    func
        `a hidden workspace deleted during show all while its windows are on the AW2724HF brings them to the MacBook at once`()
    {
        var state = hiddenOnTheExternalDisplay()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let deleted = state.handle(.delete(workspace2, display: nil))

        expectInvariantsHold(state)
        #expect(deleted == restoredOnTheMacBook)
        #expect(memberships(state)[notesKey] == workspace1)
        #expect(state.windows[notesKey]?.display == macBook)

        let effects = state.handle(.switchTo(workspace1))

        expectInvariantsHold(state)
        #expect(effects == [.announce("Show all ended")])
        #expect(state.windows[notesKey]?.display == macBook)
    }

    // MARK: Escapes and park points on the AW2724HF

    @Test(arguments: [
        Frame(x: 500, y: -700, width: 960, height: 630), Frame(x: 100, y: 100, width: 960, height: 630),
    ])
    func `a parked AW2724HF window seen centred on either display is parked again at the AW2724HF's corner`(
        seenAt: Frame
    ) {
        var state = hiddenOnTheExternalDisplay()
        let parkedAt = Frame(x: externalCornerClamped.x, y: externalCornerClamped.y, width: 600, height: 400)
        let before = memberships(state)

        let effects = observe(&state, [terminal(), notes(seenAt), mail(parkedAt)])

        #expect(effects == [.park(window: notesKey, binding: notesBinding, position: externalCorner)])
        #expect(memberships(state) == before)
        #expect(state.windows[notesKey]?.visibility == .parked(lastShown: notesFrame))
        #expect(state.windows[notesKey]?.display == external)
        #expect(state.windows[notesKey]?.parkedTopLeft == nil)
    }

    @Test func `a parked window seen at the AW2724HF's corner with its y clamped stays parked and records where it is`()
    {
        var state = hiddenOnTheExternalDisplay()
        let notesParked = Frame(x: externalCornerClamped.x, y: externalCornerClamped.y, width: 960, height: 630)
        let mailParked = Frame(x: externalCornerClamped.x, y: externalCornerClamped.y, width: 600, height: 400)
        let before = memberships(state)

        let effects = observe(&state, [terminal(), notes(notesParked), mail(mailParked)])

        #expect(effects == [])
        #expect(memberships(state) == before)
        #expect(state.windows[notesKey]?.parkedTopLeft == externalCornerClamped)
        #expect(state.windows[mailKey]?.parkedTopLeft == externalCornerClamped)
        #expect(state.windows[notesKey]?.visibility == .parked(lastShown: notesFrame))
    }

    @Test func `a park that lands at the AW2724HF's corner with its y clamped records where it landed`() {
        var state = hiddenOnTheExternalDisplay()

        #expect(state.handle(.parkLanded(window: notesKey, topLeft: externalCornerClamped)) == [])
        #expect(state.handle(.parkLanded(window: mailKey, topLeft: CGPoint(x: 500, y: -700))) == [])

        expectInvariantsHold(state)
        #expect(state.windows[notesKey]?.parkedTopLeft == externalCornerClamped)
        #expect(state.windows[mailKey]?.parkedTopLeft == nil)
    }

    @Test func `after arrangement A becomes B no window keeps the park point it was seen at`() {
        var state = hiddenOnTheExternalDisplay()
        let notesParked = Frame(x: externalCornerClamped.x, y: externalCornerClamped.y, width: 960, height: 630)
        let mailParked = Frame(x: externalCornerClamped.x, y: externalCornerClamped.y, width: 600, height: 400)
        let apps = [terminal(), notes(notesParked), mail(mailParked)]
        _ = observe(&state, apps)
        #expect(state.windows[notesKey]?.parkedTopLeft == externalCornerClamped)

        _ = state.handle(.observed(Fixtures.observation(displays: Fixtures.arrangementB, apps: apps)))

        expectInvariantsHold(state)
        #expect(state.windows.values.allSatisfy { $0.parkedTopLeft == nil })
    }

    // MARK: Relaunch

    @Test
    func
        `a relaunch after a quit parks the hidden workspace's windows at the AW2724HF's corner and leaves its shown ones alone`()
        throws
    {
        var state = hiddenOnTheExternalDisplay()
        let previewFrame = Frame(x: 900, y: -800, width: 500, height: 300)
        let preview = Fixtures.app(
            pid: 504, bundleID: "com.apple.Preview", windows: [Fixtures.window(41, previewFrame)])
        let parkedAt = Frame(x: externalCornerClamped.x, y: externalCornerClamped.y, width: 960, height: 630)
        _ = observe(&state, [terminal(), notes(parkedAt), mail(parkedAt), preview])
        let previewKey = WindowKey(rawValue: 4)
        #expect(owner(state, of: previewKey) == workspace3)
        _ = state.handle(.quit(at: Fixtures.savedAt))
        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))

        var relaunched = WorkspaceState()
        let effects = relaunched.handle(
            .launched(
                persisted: saved,
                observation: Fixtures.observation(
                    displays: Fixtures.arrangementA, apps: [terminal(), notes(), mail(), preview]),
                bootSession: Fixtures.bootSession))

        expectInvariantsHold(relaunched)
        #expect(
            effects == [
                .park(window: notesKey, binding: notesBinding, position: externalCorner),
                .park(window: mailKey, binding: mailBinding, position: externalCorner),
            ])
        #expect(relaunched.desk.shown == [macBook: workspace1, external: workspace3])
        #expect(memberships(relaunched) == memberships(state))
    }

    @Test
    func `a MacBook member found on the AW2724HF at a relaunch keeps its workspace and is restored onto the MacBook`()
        throws
    {
        let state = desk()
        let saved = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(state))
        let onTheExternal = Frame(x: 100, y: -600, width: 800, height: 500)
        let apps = [terminal(onTheExternal), notes(), mail()]

        var relaunched = WorkspaceState()
        let effects = relaunched.handle(
            .launched(
                persisted: saved, observation: Fixtures.observation(displays: Fixtures.arrangementA, apps: apps),
                bootSession: Fixtures.bootSession))

        expectInvariantsHold(relaunched)
        #expect(effects == [.restore(window: terminalKey, binding: terminalBinding, frame: terminalFrame)])
        #expect(memberships(relaunched) == memberships(state))
        #expect(relaunched.windows[terminalKey]?.display == macBook)

        _ = observe(&relaunched, [terminal(), notes(), mail()])

        #expect(memberships(relaunched) == memberships(state))
    }

    // MARK: Comebacks and ⌘Tab

    @Test func `un-minimizing a shown member of the AW2724HF's workspace changes nothing`() {
        var state = desk()
        _ = observe(&state, [terminal(), notes(isMinimized: true), mail()])
        let before = state.desk

        let effects = observe(&state, [terminal(), notes(), mail()])

        #expect(effects == [])
        #expect(state.desk == before)
    }

    @Test func `un-hiding a parked member of the MacBook's workspace whose display is the AW2724HF restores it there`()
        throws
    {
        var state = hiddenOnTheExternalDisplay()
        let parkedAt = Frame(x: macBookCorner.x, y: macBookCorner.y, width: 960, height: 630)
        _ = observe(&state, [terminal(), notes(parkedAt, isAppHidden: true), mail(parkedAt)])
        _ = state.handle(.switchTo(workspace2))
        expectInvariantsHold(state)
        #expect(state.windows[notesKey]?.visibility == .parked(lastShown: notesFrame))
        let terminalParkedAt = Frame(x: macBookCorner.x, y: macBookCorner.y, width: 800, height: 500)

        let effects = observe(&state, [terminal(terminalParkedAt), notes(parkedAt), mail(mailOnTheMacBook)])

        #expect(effects == [.restore(window: notesKey, binding: notesBinding, frame: notesOnTheMacBook)])
        #expect(state.windows[notesKey]?.display == macBook)
        #expect(isInsideTheMacBook(notesOnTheMacBook))
    }

    @Test func `⌘Tab to a parked member of the AW2724HF's workspace left alone changes nothing`() {
        var state = desk()
        state.windows[mailKey]?.isLeftAlone = true
        state.windows[mailKey]?.visibility = .parked(lastShown: mailFrame)
        expectInvariantsHold(state)
        let before = state.desk

        let effects = state.handle(.activated(pid: 503, focusedWindow: 31))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk == before)
    }

    @Test func `⌘H, then ⌘Tab to a shown member of the AW2724HF's workspace changes nothing`() {
        var state = desk()
        _ = observe(&state, [terminal(), notes(isAppHidden: true), mail()])
        #expect(state.windows[notesKey]?.isLeftAlone == true)
        #expect(state.windows[notesKey]?.visibility == .shown(frame: notesFrame))
        let before = state.desk

        let effects = state.handle(.activated(pid: 502, focusedWindow: 21))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk == before)
    }

    // MARK: Display changes

    /// Arrangement A with the AW2724HF at a higher resolution: its frame changes alone.
    private static let externalResized = [
        Fixtures.arrangementA[0],
        Display(
            id: Fixtures.externalID, frame: Frame(x: -242, y: -1440, width: 2560, height: 1440),
            visibleFrame: Frame(x: -242, y: -1410, width: 2560, height: 1410), isMain: false),
    ]

    @Test(arguments: ["unplug", "resolution", "lid close"])
    func `a display change keeps every member, and the AW2724HF's workspace unless the AW2724HF goes away`(
        change: String
    ) throws {
        var state = desk()
        let before = memberships(state)
        let displays: [Display] =
            switch change {
            case "unplug": [Fixtures.arrangementA[0]]
            case "resolution": Self.externalResized
            default: Fixtures.lidClosed
            }

        let effects = state.handle(
            .observed(Fixtures.observation(displays: displays, apps: [terminal(), notes(), mail()])))

        expectInvariantsHold(state)
        #expect(memberships(state) == before)
        let parked = effects.compactMap { effect -> WindowKey? in
            guard case .park(let key, _, _) = effect else { return nil }
            return key
        }
        switch change {
        case "unplug":
            #expect(state.desk.shown == [macBook: workspace1])
            #expect(state.desk.returning == [external: workspace2])
            #expect(parked == [notesKey, mailKey])
            #expect(state.windows.values.allSatisfy { $0.display == macBook })
        case "resolution":
            #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
            #expect(parked == [])
            #expect(state.windows[notesKey]?.display == external)
            #expect(state.windows[terminalKey]?.display == macBook)
        default:
            #expect(state.desk.shown == [external: workspace2])
            #expect(state.desk.returning == [macBook: workspace1])
            #expect(parked == [terminalKey])
            #expect(state.windows.values.allSatisfy { $0.display == external })
        }
    }

    @Test func `a minimized AW2724HF window keeps its workspace and its display through a resolution change`() {
        var state = desk()
        let minimized = [terminal(), notes(isMinimized: true), mail()]
        _ = observe(&state, minimized)
        let before = memberships(state)

        let effects = state.handle(.observed(Fixtures.observation(displays: Self.externalResized, apps: minimized)))

        expectInvariantsHold(state)
        #expect(!effects.contains { if case .park(notesKey, _, _) = $0 { true } else { false } })
        _ = state.handle(.observed(Fixtures.observation(displays: Self.externalResized, apps: minimized)))
        expectInvariantsHold(state)
        _ = state.handle(
            .observed(Fixtures.observation(displays: Self.externalResized, apps: [terminal(), notes(), mail()])))

        expectInvariantsHold(state)
        #expect(memberships(state) == before)
        #expect(state.windows[notesKey]?.display == external)
    }

    @Test
    func `a resolution change seen with the button down restores the AW2724HF's windows on it once the button is up`() {
        var state = desk()
        var buttonDown = Fixtures.observation(displays: Self.externalResized, apps: [terminal(), notes(), mail()])
        buttonDown.isLeftMouseDown = true

        let held = state.handle(.observed(buttonDown))

        expectInvariantsHold(state)
        #expect(held == [])
        #expect(state.isDeskReassertPending)

        let effects = state.handle(
            .observed(Fixtures.observation(displays: Self.externalResized, apps: [terminal(), notes(), mail()])))

        expectInvariantsHold(state)
        #expect(!effects.contains { if case .park = $0 { true } else { false } })
        let visible = Self.externalResized[1].visibleFrame.rect
        for key in [notesKey, mailKey] {
            let restored = effects.compactMap { if case .restore(key, _, let frame) = $0 { frame } else { nil } }
            #expect(restored.count == 1, "\(key)")
            #expect(restored.allSatisfy { visible.contains($0.rect) }, "\(key) at \(restored)")
        }
        #expect(state.desk.shown[external] == workspace2)
    }
}
