import CoreGraphics
import KokoCore
import Testing

/// The `observed` rule for windows whose left-alone state ends: restored
/// from the Dock, their app unhidden, out of native fullscreen.
struct LeftAloneComebackTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    private let mailFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    /// The right half of the main display's visible frame.
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let mail31 = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }

    private func terminal(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
    }

    private func mail(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: windows)
    }

    /// Where a window of `frame`'s size sits once parked.
    private func parked(_ frame: Frame) -> Frame {
        Frame(x: parkPoint.x, y: parkPoint.y, width: frame.width, height: frame.height)
    }

    /// The desk with Terminal's window 11 parked, Terminal's window 12
    /// shown, and Mail's window 31 as `mail31`.
    private func observed(_ mail31: WindowCandidate, isLeftMouseDown: Bool = false) -> Event {
        var observation = Fixtures.observation(apps: [
            terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]), mail([mail31]),
        ])
        observation.isLeftMouseDown = isLeftMouseDown
        return .observed(observation)
    }

    /// Workspace 1 with Terminal's window 11 parked and Mail's window 31
    /// (keys 1 and 2, members 1 and 2, window 11 focused last), and
    /// workspace 2 active in `view` with Terminal's window 12 (key 3,
    /// member 3, focused last). Mail's window 31 is minimized before the
    /// switch away when `isMailMinimized`, so it stays shown; otherwise it
    /// is parked.
    private func twoWorkspaces(isMailMinimized: Bool, view: DeskView = .normal) -> WorkspaceState {
        var state = Fixtures.launchedState(
            apps: [terminal([Fixtures.window(11, terminalFrame)]), mail([Fixtures.window(31, mailFrame)])])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        let mail31 = Fixtures.window(31, mailFrame, isMinimized: isMailMinimized)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [terminal([Fixtures.window(11, terminalFrame)]), mail([mail31])])))
        _ = state.handle(.newWorkspace)
        _ = state.handle(observed(isMailMinimized ? mail31 : Fixtures.window(31, parked(mailFrame))))
        if view == .normal { _ = state.handle(.setBuildMode(false)) }
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        expectInvariantsHold(state)
        return state
    }

    @Test(arguments: [DeskView.normal, .building], [false, true])
    func
        `a minimized member of another workspace observed restored switches the desk to its workspace and is focused, not parked`(
            view: DeskView, isLeftMouseDown: Bool
        )
    {
        var state = twoWorkspaces(isMailMinimized: true, view: view)
        #expect(state.windows[key(2)]?.visibility == .shown(frame: mailFrame))
        var switched = state
        let switching = switched.handle(.switchTo(workspace1))

        let effects = state.handle(observed(Fixtures.window(31, mailFrame), isLeftMouseDown: isLeftMouseDown))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: terminalFrame),
                .park(window: key(3), binding: terminal12, position: parkPoint),
                .focus(window: key(2), binding: mail31),
            ])
        #expect(Array(effects.dropLast()) == switching.filter { if case .focus = $0 { false } else { true } })
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace1], previous: [Fixtures.mainDisplay.id: workspace2],
                    view: .normal))
        #expect(state.namePrompt == nil)
        #expect(state.windows[key(2)]?.visibility == .shown(frame: mailFrame))
        #expect(state.windows[key(2)]?.isLeftAlone == false)
        #expect(state.shownWorkspace(on: main)?.lastFocused == member(2))
    }

    @Test func `a minimized member of the active workspace observed restored stops being left alone, nothing moves`() {
        var state = twoWorkspaces(isMailMinimized: false)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([
                        Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame, isMinimized: true),
                    ]),
                    mail([Fixtures.window(31, parked(mailFrame))]),
                ])))
        #expect(state.windows[key(3)]?.isLeftAlone == true)
        let desk = state.desk

        let effects = state.handle(observed(Fixtures.window(31, parked(mailFrame))))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows[key(3)]?.isLeftAlone == false)
        #expect(state.windows[key(3)]?.visibility == .shown(frame: vimFrame))
        #expect(state.desk == desk)
    }

    @Test func `a parked member of the active workspace whose app is unhidden is restored to its placement`() throws {
        var state = twoWorkspaces(isMailMinimized: false)
        let zones = try #require(state.workspaces[0].arrangements[state.currentConfiguration]?.zoneLayouts[main])
        state.workspaces[0].arrangements[state.currentConfiguration]?.placements[member(2)] =
            .zone(id: zones.zones[1].id, display: main)
        _ = state.handle(observed(Fixtures.window(31, parked(mailFrame), isAppHidden: true)))
        _ = state.handle(.switchTo(workspace1))
        #expect(state.windows[key(2)]?.visibility == .parked(lastShown: mailFrame))

        let effects = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, parked(vimFrame))]),
                    mail([Fixtures.window(31, parked(mailFrame))]),
                ])))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key(2), binding: mail31, frame: rightHalf)])
        #expect(state.windows[key(2)]?.visibility == .shown(frame: rightHalf))
        #expect(state.desk.shown[main] == workspace1)
    }

    @Test func `a parked member of another workspace whose app is unhidden stays parked and switches nothing`() {
        var state = twoWorkspaces(isMailMinimized: false)
        _ = state.handle(observed(Fixtures.window(31, parked(mailFrame), isAppHidden: true)))
        let desk = state.desk

        let effects = state.handle(observed(Fixtures.window(31, parked(mailFrame))))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows[key(2)]?.visibility == .parked(lastShown: mailFrame))
        #expect(state.desk == desk)
    }
}
