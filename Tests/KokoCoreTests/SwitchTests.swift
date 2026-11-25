import CoreGraphics
import KokoCore
import Testing

struct SwitchTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let groceriesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let recipesFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    /// The right half of the main display's visible frame.
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
    private let notes22 = LiveBinding(pid: 502, processStart: 5_020, windowID: 22)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    private func terminal(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
    }

    private func notes(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows)
    }

    /// Workspace 1 active with Terminal's windows 11 and 12 (keys 1 and 2,
    /// window 11 focused last), and workspace 2 parked with Notes' windows 21
    /// in the right-half zone and 22 at its free frame (keys 3 and 4, window
    /// 22 focused last).
    private func twoWorkspaces() throws -> WorkspaceState {
        let terminalWindows = [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)]
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows)])
        expectInvariantsHold(state)
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal(terminalWindows),
                    notes([Fixtures.window(21, groceriesFrame), Fixtures.window(22, recipesFrame)]),
                ])))
        expectInvariantsHold(state)
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        let rightZone = try #require(
            state.workspaces[index].arrangements[state.currentConfiguration]?.zoneLayout
        )
        .zones[1].id
        state.workspaces[index].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 3)] =
            .zone(id: rightZone, display: main)
        expectInvariantsHold(state)
        _ = state.handle(.activated(pid: 502, focusedWindow: 22))
        expectInvariantsHold(state)
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)
        return state
    }

    @Test
    func
        `switching restores the target's members to their placements, parks every other window, then focuses the target's last focused member`()
        throws
    {
        var state = try twoWorkspaces()

        let effects = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(3), binding: notes21, frame: rightHalf),
                .restore(window: key(4), binding: notes22, frame: recipesFrame),
                .park(window: key(1), binding: terminal11, position: parkPoint),
                .park(window: key(2), binding: terminal12, position: parkPoint),
                .focus(window: key(4), binding: notes22),
            ])
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace2], previous: [Fixtures.mainDisplay.id: workspace1],
                    view: .normal))
        #expect(
            state.windows.mapValues(\.visibility) == [
                key(1): .parked(lastShown: terminalFrame),
                key(2): .parked(lastShown: vimFrame),
                key(3): .shown(frame: rightHalf),
                key(4): .shown(frame: recipesFrame),
            ])
    }

    @Test func `switching to the active workspace with everything in place returns no effects`() throws {
        var state = try twoWorkspaces()
        let before = state

        let effects = state.handle(.switchTo(workspace1))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state == before)
    }

    @Test func `switching to the active workspace with one member wrongly parked returns exactly one restore`() throws {
        var state = try twoWorkspaces()
        state.windows[key(1)]?.visibility = .parked(lastShown: terminalFrame)

        let effects = state.handle(.switchTo(workspace1))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key(1), binding: terminal11, frame: terminalFrame)])
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace1], previous: [Fixtures.mainDisplay.id: workspace2],
                    view: .normal))
    }

    enum LeftAlone: CaseIterable {
        case minimized
        case appHidden
        case fullscreen

        func window(_ windowID: UInt32, _ frame: Frame) -> WindowCandidate {
            Fixtures.window(
                windowID, frame, isMinimized: self == .minimized, isAppHidden: self == .appHidden,
                isFullscreen: self == .fullscreen)
        }
    }

    @Test(arguments: LeftAlone.allCases)
    func `a window left alone is neither parked nor restored by a switch and keeps its membership`(
        leftAlone: LeftAlone
    ) throws {
        var state = try twoWorkspaces()
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([leftAlone.window(11, terminalFrame), Fixtures.window(12, vimFrame)]),
                    notes([leftAlone.window(21, groceriesFrame), Fixtures.window(22, recipesFrame)]),
                ])))
        let members = state.workspaces.map { Set($0.members.values.compactMap(\.window)) }

        let effects = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(4), binding: notes22, frame: recipesFrame),
                .park(window: key(2), binding: terminal12, position: parkPoint),
                .focus(window: key(4), binding: notes22),
            ])
        #expect(state.windows[key(1)]?.visibility == .shown(frame: terminalFrame))
        #expect(state.windows[key(3)]?.visibility == .parked(lastShown: groceriesFrame))
        #expect(state.workspaces.map { Set($0.members.values.compactMap(\.window)) } == members)
    }

    @Test func `a member whose zone is not in the arrangement is restored at its last shown frame`() throws {
        var state = try twoWorkspaces()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        state.workspaces[index].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 3)] =
            .zone(id: ZoneID(rawValue: 99), display: main)

        let effects = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(effects.first == .restore(window: key(3), binding: notes21, frame: groceriesFrame))
    }

    @Test
    func `a switch focuses the target's shown member with the lowest key when its last focused member is left alone`()
        throws
    {
        var state = try twoWorkspaces()
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)]),
                    notes([
                        Fixtures.window(21, groceriesFrame), Fixtures.window(22, recipesFrame, isMinimized: true),
                    ]),
                ])))

        let effects = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(3), binding: notes21, frame: rightHalf),
                .park(window: key(1), binding: terminal11, position: parkPoint),
                .park(window: key(2), binding: terminal12, position: parkPoint),
                .focus(window: key(3), binding: notes21),
            ])
    }

    @Test func `a switch before the first launch or to an unknown workspace changes nothing`() throws {
        var unlaunched = WorkspaceState()
        #expect(unlaunched.handle(.switchTo(workspace1)) == [])
        #expect(unlaunched == WorkspaceState())

        var state = try twoWorkspaces()
        let before = state
        #expect(state.handle(.switchTo(WorkspaceID(rawValue: 99))) == [])
        #expect(state == before)
    }

    @Test func `after two windows are sent to a workspace, a switch to it focuses the last one sent`() {
        var state = Fixtures.launchedState(apps: [
            terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])
        ])
        _ = state.handle(.newWorkspace)
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        expectInvariantsHold(state)
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        expectInvariantsHold(state)

        let effects = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: terminalFrame),
                .restore(window: key(2), binding: terminal12, frame: vimFrame),
                .focus(window: key(2), binding: terminal12),
            ])
    }

    @Test
    func
        `a switch to a workspace with no most recently focused member focuses its shown member with the lowest key, which becomes its most recently focused member`()
        throws
    {
        var state = try twoWorkspaces()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        state.workspaces[index].lastFocused = nil

        let effects = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(effects.last == .focus(window: key(3), binding: notes21))
        #expect(state.workspaces[index].lastFocused == MemberID(rawValue: 3))
    }

    @Test func `a switch to a workspace with no members activates koko`() throws {
        var state = try twoWorkspaces()
        _ = state.handle(.newWorkspace)
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)

        let effects = state.handle(.switchTo(WorkspaceID(rawValue: 3)))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .park(window: key(1), binding: terminal11, position: parkPoint),
                .park(window: key(2), binding: terminal12, position: parkPoint),
                .activateKoko,
            ])
    }

    /// Workspace 1 active with Terminal's window 11 (key 1) in front, a
    /// Finder window 31 (key 2) parked in workspace 2, and workspace 3 empty.
    private func finderParkedInWorkspace2() -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            terminal([Fixtures.window(11, terminalFrame)]),
            Fixtures.app(pid: 503, bundleID: "com.apple.finder", windows: [Fixtures.window(31, groceriesFrame)]),
        ])
        for _ in 0..<2 {
            _ = state.handle(.newWorkspace)
            if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
            _ = state.handle(.switchTo(workspace1))
        }
        _ = state.handle(.activated(pid: 503, focusedWindow: 31))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        return state
    }

    @Test
    func
        `after a switch to an empty workspace, koko's own activation changes neither the desk nor any membership`()
    {
        var state = finderParkedInWorkspace2()
        #expect(state.handle(.switchTo(WorkspaceID(rawValue: 3))).last == .activateKoko)
        let before = state

        // koko tracks none of its own windows, and it shows none here.
        let effects = state.handle(.activated(pid: Fixtures.kokoPID, focusedWindow: nil))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk == before.desk)
        #expect(state.workspaces == before.workspaces)
        #expect(state.windows == before.windows)
        #expect(state.focusedWindow == nil)
    }

    @Test
    func
        `after a switch to an empty workspace, activating a Finder window parked in another workspace switches to it`()
    {
        let finder31 = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)
        var state = finderParkedInWorkspace2()
        _ = state.handle(.switchTo(WorkspaceID(rawValue: 3)))
        _ = state.handle(.activated(pid: Fixtures.kokoPID, focusedWindow: nil))

        let effects = state.handle(.activated(pid: 503, focusedWindow: 31))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace2)
        #expect(effects.contains(.focus(window: key(2), binding: finder31)))
    }

    // MARK: switchToPrevious

    @Test func `switching to the previous workspace does what switching to it does, and a second press comes back`()
        throws
    {
        var state = try twoWorkspaces()
        var switched = state

        let effects = state.handle(.switchToPrevious)
        let switchEffects = switched.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(effects == switchEffects)
        #expect(state == switched)
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace2], previous: [Fixtures.mainDisplay.id: workspace1],
                    view: .normal))

        let backEffects = state.handle(.switchToPrevious)
        let switchBackEffects = switched.handle(.switchTo(workspace1))

        expectInvariantsHold(state)
        #expect(backEffects == switchBackEffects)
        #expect(state == switched)
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace1], previous: [Fixtures.mainDisplay.id: workspace2],
                    view: .normal))
    }

    @Test func `switching to the previous workspace with none, or before the first launch, changes nothing`() throws {
        var unlaunched = WorkspaceState()
        #expect(unlaunched.handle(.switchToPrevious) == [])
        #expect(unlaunched == WorkspaceState())

        var launched = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame)])])
        #expect(launched.desk.previous[main] == nil)
        let beforeLaunched = launched
        #expect(launched.handle(.switchToPrevious) == [])
        #expect(launched == beforeLaunched)

        var deleted = try twoWorkspaces()
        _ = deleted.handle(.delete(workspace2, display: nil))
        expectInvariantsHold(deleted)
        #expect(deleted.desk.previous[main] == nil)
        let beforeDeleted = deleted
        #expect(deleted.handle(.switchToPrevious) == [])
        #expect(deleted == beforeDeleted)
    }

    @Test
    func `switching to the previous workspace while the name prompt is open closes it and keeps the new workspace`() {
        var state = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame)])])
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        #expect(state.namePrompt == workspace2)
        var switched = state

        let effects = state.handle(.switchToPrevious)
        let switchEffects = switched.handle(.switchTo(workspace1))

        expectInvariantsHold(state)
        #expect(effects == switchEffects)
        #expect(state == switched)
        #expect(state.namePrompt == nil)
        #expect(state.workspaces.contains { $0.id == workspace2 })
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace1], previous: [Fixtures.mainDisplay.id: workspace2],
                    view: .normal))
    }

    @Test(arguments: [Event.showAll, .setBuildMode(true)])
    func `switching to the previous workspace during show all or build mode does what switching to it does`(
        entering: Event
    ) throws {
        var state = try twoWorkspaces()
        _ = state.handle(entering)
        expectInvariantsHold(state)
        #expect(state.desk.view != .normal)
        var switched = state

        let effects = state.handle(.switchToPrevious)
        let switchEffects = switched.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(effects == switchEffects)
        #expect(state == switched)
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace2], previous: [Fixtures.mainDisplay.id: workspace1],
                    view: .normal))
    }

    /// Arrangement A: Workspace 1 on the MacBook, Workspace 2 on the
    /// AW2724HF, and Workspace 3 hidden, with the focus on the MacBook. A
    /// display that is gone is in `FocusedDisplaySwitchTests`: it changes nothing.
    @Test(arguments: [
        (Fixtures.externalID as DisplayID?, Fixtures.externalID),
        (nil, Fixtures.macBookID),
    ])
    func `switchTo with a display switches that display, and nil switches the target display`(
        display: DisplayID?, switched: DisplayID
    ) {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        let workspace3 = WorkspaceID(rawValue: 3)
        _ = state.handle(.newWorkspace)
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)
        #expect(state.targetDisplay == Fixtures.macBookID)
        var byNumber = state

        let effects = state.handle(.switchTo(workspace3, display: display))

        expectInvariantsHold(state)
        #expect(state.desk.shown[switched] == workspace3)
        #expect(state.desk.shown.count == 2)
        #expect(state.focusedDisplay == switched)
        // The same rule as a switch by number to that display.
        #expect(effects == byNumber.handle(.switchToNumber(3, display: switched)))
        #expect(state == byNumber)
    }
}
