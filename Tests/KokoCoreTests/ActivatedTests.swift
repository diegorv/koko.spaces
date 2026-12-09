import CoreGraphics
import KokoCore
import Testing

struct ActivatedTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    private let mailFrame = Frame(x: 100, y: 100, width: 600, height: 400)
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

    /// Workspace 1 with Terminal's windows 11 and 12 (keys 1 and 2, members 1 and 2).
    private func oneWorkspace() -> WorkspaceState {
        Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])])
    }

    /// Workspace 1 parked with Terminal's window 11 and Mail's window 31
    /// (keys 1 and 2, members 1 and 2, window 11 focused last), and
    /// workspace 2 active in the normal view with Terminal's window 12
    /// (key 3, member 3, focused last).
    private func twoWorkspaces() -> WorkspaceState {
        var state = Fixtures.launchedState(
            apps: [terminal([Fixtures.window(11, terminalFrame)]), mail([Fixtures.window(31, mailFrame)])])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.newWorkspace)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]),
                    mail([Fixtures.window(31, parked(mailFrame))]),
                ])))
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        expectInvariantsHold(state)
        return state
    }

    /// `twoWorkspaces()` with Mail's window 32 shown in workspace 2 (key 4,
    /// member 4), focused before Terminal's window 12 took the focus back.
    private func twoWorkspacesWithMail32() -> WorkspaceState {
        var state = twoWorkspaces()
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]),
                    mail([Fixtures.window(31, parked(mailFrame)), Fixtures.window(32, mailFrame)]),
                ])))
        _ = state.handle(.activated(pid: 503, focusedWindow: 32))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        return state
    }

    /// The observation once Terminal's window 12 (key 3, member 3) is closed.
    private func terminal12Closed(withMail32: Bool = false) -> Event {
        .observed(
            Fixtures.observation(apps: [
                terminal([Fixtures.window(11, parked(terminalFrame))]),
                mail([Fixtures.window(31, parked(mailFrame))] + (withMail32 ? [Fixtures.window(32, mailFrame)] : [])),
            ]))
    }

    /// Every workspace's members as in `state`, without the closed window 12's member 3.
    private func membersWithoutTerminal12(_ state: WorkspaceState) -> [[MemberID: Member]] {
        state.workspaces.map { $0.members.filter { $0.key != member(3) } }
    }

    private func memberWindows(of workspace: WorkspaceID, in state: WorkspaceState) -> Set<WindowKey> {
        Set(state.workspaces.first { $0.id == workspace }?.members.values.compactMap(\.window) ?? [])
    }

    // MARK: Shown and untracked windows

    @Test func `activated for a shown member only makes it its workspace's most recently focused member`() {
        var state = oneWorkspace()

        let effects = state.handle(.activated(pid: 501, focusedWindow: 12))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.workspaces.first?.lastFocused == member(2))

        let before = state
        let again = state.handle(.activated(pid: 501, focusedWindow: 11))
        var expected = before
        expected.workspaces[0].lastFocused = member(1)
        expected.focusHistory = [member(1), member(2)]
        expected.focusedWindow = key(1)
        #expect(again == [])
        #expect(state == expected)
    }

    @Test(arguments: [
        (pid: Int32(501), focusedWindow: UInt32?.none),
        (pid: Int32(501), focusedWindow: UInt32?.some(99)),
        (pid: Int32(777), focusedWindow: UInt32?.some(11)),
    ])
    func `activated for a window koko does not track changes nothing but the focused window`(
        pid: Int32, focusedWindow: UInt32?
    ) {
        var state = oneWorkspace()
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        let before = state

        let effects = state.handle(.activated(pid: pid, focusedWindow: focusedWindow))

        expectInvariantsHold(state)
        var expected = before
        expected.focusedWindow = nil
        #expect(effects == [])
        #expect(state == expected)
    }

    @Test func `activated for a shown member makes its window the focused window`() {
        var state = oneWorkspace()

        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        #expect(state.focusedWindow == key(2))

        _ = state.handle(.activated(pid: 501, focusedWindow: 11))

        expectInvariantsHold(state)
        #expect(state.focusedWindow == key(1))
    }

    // MARK: A floating window koko ignores

    /// `twoWorkspaces()` once observations have seen Mail's window 39 at
    /// `seenAt` (none when empty): Mail's only tracked window, 31, is parked
    /// in workspace 1 while workspace 2 is shown. Window 39 is by default a
    /// floating one at layer 3, never managed, as Meet's picture in picture
    /// is Chrome's.
    private func twoWorkspacesWithMailFloating(
        seenAt times: [Duration],
        window floating: WindowCandidate = WindowCandidate(
            role: "AXWindow", subrole: "AXStandardWindow", windowID: 39, layer: 3,
            frame: Frame(x: 1100, y: 500, width: 300, height: 390))
    ) -> WorkspaceState {
        var state = twoWorkspaces()
        for time in times {
            _ = state.handle(
                .observed(
                    Fixtures.observation(
                        apps: [
                            terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]),
                            mail([Fixtures.window(31, parked(mailFrame)), floating]),
                        ], time: time)))
        }
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        return state
    }

    /// The Dock or ⌘Tab brings Mail forward with its floating window focused.
    @Test
    func
        `an activation naming a floating window koko refused, of an app whose windows are all parked, switches to their workspace`()
    {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])

        let effects = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace1)
        #expect(effects.last == .focus(window: key(2), binding: mail31))
        #expect(state.focusedWindow == key(2))
    }

    /// A window not yet seen (a new window opened by a link in another app)
    /// or still settling may become a member of the shown workspace.
    @Test(arguments: [[Duration](), [.zero]])
    func `an activation naming a window koko has not refused for good switches nothing`(seenAt: [Duration]) {
        var state = twoWorkspacesWithMailFloating(seenAt: seenAt)

        let effects = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.shown[main] == workspace2)
    }

    /// A window at the normal layer koko refused (a dialog, one too small to
    /// manage, one it cannot move) is not one the app floats over its parked
    /// windows: ⌘Tab to it keeps the owner where they are.
    @Test(arguments: [
        WindowCandidate(
            role: "AXWindow", subrole: "AXDialog", windowID: 39, frame: Frame(x: 600, y: 300, width: 400, height: 200)),
        WindowCandidate(
            role: "AXWindow", subrole: "AXStandardWindow", windowID: 39,
            frame: Frame(x: 600, y: 300, width: 80, height: 40)),
        WindowCandidate(
            role: "AXWindow", subrole: "AXStandardWindow", windowID: 39,
            frame: Frame(x: 600, y: 300, width: 400, height: 200),
            isPositionSettable: false),
    ])
    func `an activation naming a layer-0 window koko refused switches nothing`(window: WindowCandidate) {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)], window: window)

        let effects = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.shown[main] == workspace2)
    }

    /// Muting in Meet's picture in picture keeps the owner where they are.
    @Test
    func `an activation naming a refused floating window the last mouse-down was on switches nothing`() {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])
        let inside = CGPoint(x: 1200, y: 600)
        _ = state.handle(
            .pointer(
                .down(
                    location: inside, window: Fixtures.listed(12, pid: 501, bounds: vimFrame),
                    windowsUnderCursor: [39, 12])))

        let effects = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.shown[main] == workspace2)
    }

    /// After a click in the floating window, ⌘Tab away and back is deliberate.
    @Test
    func
        `once another window took the focus after a click on the refused floating window, activating it again switches`()
    {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])
        _ = state.handle(
            .pointer(.down(location: CGPoint(x: 1200, y: 600), window: nil, windowsUnderCursor: [39])))
        _ = state.handle(.activated(pid: 503, focusedWindow: 39))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))

        _ = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace1)
    }

    /// Muting in the picture in picture over the window the owner works in,
    /// ⌘Tab back to that window, then ⌘Tab to the app of the floating window.
    @Test
    func `after a click on the refused floating window over another window, ⌘Tab to that window and back switches`() {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])
        _ = state.handle(
            .pointer(
                .down(
                    location: CGPoint(x: 1200, y: 600), window: Fixtures.listed(12, pid: 501, bounds: vimFrame),
                    windowsUnderCursor: [39, 12])))
        _ = state.handle(.activated(pid: 503, focusedWindow: 39))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))

        _ = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace1)
    }

    @Test
    func `after a click on the refused floating window, a Dock click elsewhere then its activation switches`() {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])
        _ = state.handle(
            .pointer(
                .down(
                    location: CGPoint(x: 1200, y: 600), window: Fixtures.listed(12, pid: 501, bounds: vimFrame),
                    windowsUnderCursor: [39, 12])))
        _ = state.handle(.activated(pid: 503, focusedWindow: 39))
        _ = state.handle(.pointer(.down(location: CGPoint(x: 800, y: 1070), window: nil, windowsUnderCursor: [900])))

        _ = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace1)
    }

    /// The activation arrives twice: at once from the app's focus change,
    /// then again after the scan it asks for.
    @Test
    func `the activation of a clicked refused floating window, repeated after the scan, still switches nothing`() {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])
        _ = state.handle(
            .pointer(.down(location: CGPoint(x: 1200, y: 600), window: nil, windowsUnderCursor: [39])))
        _ = state.handle(.activated(pid: 503, focusedWindow: 39))

        let effects = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.shown[main] == workspace2)
    }

    /// Finder with no window open reports an activation naming no window
    /// just after the click takes the keyboard from it; loginwindow does so
    /// when the screen locks.
    @Test(arguments: [Int32(503), 999])
    func `an activation naming no window keeps the click on the refused floating window from switching`(pid: Int32) {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])
        _ = state.handle(
            .pointer(
                .down(
                    location: CGPoint(x: 1200, y: 600), window: Fixtures.listed(12, pid: 501, bounds: vimFrame),
                    windowsUnderCursor: [39, 12])))
        _ = state.handle(.activated(pid: 503, focusedWindow: 39))
        _ = state.handle(.activated(pid: pid, focusedWindow: nil))

        let effects = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.shown[main] == workspace2)
    }

    @Test
    func
        `once another untracked window took the focus after a click on the refused floating window, activating it again switches`()
    {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])
        _ = state.handle(
            .pointer(.down(location: CGPoint(x: 1200, y: 600), window: nil, windowsUnderCursor: [39])))
        _ = state.handle(.activated(pid: 503, focusedWindow: 39))
        _ = state.handle(.activated(pid: 777, focusedWindow: 4242))

        _ = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace1)
    }

    /// A window that leaves full screen or a panel an app lowers keeps its
    /// id and drops to the normal layer.
    @Test
    func `an activation naming a refused window that dropped to the normal layer switches nothing`() {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])
        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [
                        terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]),
                        mail([
                            Fixtures.window(31, parked(mailFrame)),
                            WindowCandidate(
                                role: "AXWindow", subrole: "AXDialog", windowID: 39,
                                frame: Frame(x: 1100, y: 500, width: 300, height: 390)),
                        ]),
                    ], time: .seconds(12))))

        let effects = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.shown[main] == workspace2)
    }

    /// The keyboard is in the floating window, so koko has to move it to the
    /// window it brought in.
    @Test
    func
        `in the building view, an activation naming a refused floating window brings the parked window in and focuses it`()
    {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])
        _ = state.handle(.setBuildMode(true))

        let effects = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace2)
        #expect(state.focusedWindow == key(2))
        #expect(effects.last == .focus(window: key(2), binding: mail31))
    }

    /// Mail's windows 31 and 33 (keys 2 and 3) are parked in workspace 1,
    /// window 33 focused after window 31.
    @Test
    func `an activation naming a refused floating window focuses the parked window focused most recently`() {
        let mail33 = Frame(x: 200, y: 200, width: 600, height: 400)
        let floating = WindowCandidate(
            role: "AXWindow", subrole: "AXStandardWindow", windowID: 39, layer: 3,
            frame: Frame(x: 1100, y: 500, width: 300, height: 390))
        var state = Fixtures.launchedState(
            apps: [
                terminal([Fixtures.window(11, terminalFrame)]),
                mail([Fixtures.window(31, mailFrame), Fixtures.window(33, mail33)]),
            ])
        _ = state.handle(.activated(pid: 503, focusedWindow: 31))
        _ = state.handle(.activated(pid: 503, focusedWindow: 33))
        _ = state.handle(.newWorkspace)
        _ = state.handle(.setBuildMode(false))
        for time in [Duration.zero, .seconds(6)] {
            _ = state.handle(
                .observed(
                    Fixtures.observation(
                        apps: [
                            terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]),
                            mail([
                                Fixtures.window(31, parked(mailFrame)), Fixtures.window(33, parked(mail33)), floating,
                            ]),
                        ], time: time)))
        }
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))

        _ = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace1)
        #expect(state.focusedWindow == key(3))
    }

    /// Mail's only parked window is minimized: there is none to show.
    @Test
    func `an activation naming a refused floating window of an app whose parked window is minimized switches nothing`()
    {
        var state = twoWorkspacesWithMailFloating(seenAt: [.zero, .seconds(6)])
        _ = state.handle(
            .observed(
                Fixtures.observation(
                    apps: [
                        terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]),
                        mail([
                            Fixtures.window(31, parked(mailFrame), isMinimized: true),
                            WindowCandidate(
                                role: "AXWindow", subrole: "AXStandardWindow", windowID: 39, layer: 3,
                                frame: Frame(x: 1100, y: 500, width: 300, height: 390)),
                        ]),
                    ], time: .seconds(12))))
        #expect(state.windows[key(2)]?.isLeftAlone == true)

        let effects = state.handle(.activated(pid: 503, focusedWindow: 39))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.shown[main] == workspace2)
    }

    // MARK: Parked windows

    @Test(arguments: [false, true])
    func `activating a parked window whose app has a shown member here focuses that one and moves nothing`(
        isBuilding: Bool
    ) {
        var state = twoWorkspaces()
        _ = state.handle(.setBuildMode(isBuilding))
        state.workspaces[1].lastFocused = nil
        let membership = state.workspaces.map(\.members)

        let effects = state.handle(.activated(pid: 501, focusedWindow: 11))

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(3), binding: terminal12)])
        #expect(state.desk.shown[main] == workspace2)
        #expect(state.desk.view == (isBuilding ? .building : .normal))
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
        #expect(state.workspaces.map(\.members) == membership)
        #expect(state.shownWorkspace(on: main)?.lastFocused == member(3))
    }

    /// Minimizing the app's focused window makes macOS hand the app's focus
    /// to another of its windows, here window 11, parked in workspace 1.
    @Test
    func `the app's focus handed to a parked window after a minimize goes to the most recent window shown here`() {
        var state = twoWorkspaces()
        let mail32 = LiveBinding(pid: 503, processStart: 5_030, windowID: 32)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]),
                    mail([Fixtures.window(31, parked(mailFrame)), Fixtures.window(32, mailFrame)]),
                ])))
        _ = state.handle(.activated(pid: 503, focusedWindow: 32))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([
                        Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame, isMinimized: true),
                    ]),
                    mail([Fixtures.window(31, parked(mailFrame)), Fixtures.window(32, mailFrame)]),
                ])))

        let effects = state.handle(.activated(pid: 501, focusedWindow: 11))

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(4), binding: mail32)])
        #expect(state.desk.shown[main] == workspace2)
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))

        _ = state.handle(.activated(pid: 503, focusedWindow: 32))
        #expect(state.focusedWindow == key(4))
    }

    @Test
    func `the app's focus handed to a parked window after a minimize activates koko when no window is shown here`() {
        var state = twoWorkspaces()
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([
                        Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame, isMinimized: true),
                    ]),
                    mail([Fixtures.window(31, parked(mailFrame))]),
                ])))

        let effects = state.handle(.activated(pid: 501, focusedWindow: 11))

        expectInvariantsHold(state)
        #expect(effects == [.activateKoko])
        #expect(state.desk.shown[main] == workspace2)
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
    }

    /// Closing the app's focused window makes macOS hand the app's focus to
    /// another of its windows, here window 11, parked in workspace 1.
    @Test(arguments: [false, true])
    func `the app's focus handed to a parked window after its focused window closed switches nothing`(
        isBuilding: Bool
    ) {
        var state = twoWorkspaces()
        _ = state.handle(.setBuildMode(isBuilding))
        let membership = membersWithoutTerminal12(state)
        _ = state.handle(terminal12Closed())

        let effects = state.handle(.activated(pid: 501, focusedWindow: 11))

        expectInvariantsHold(state)
        #expect(effects == [.activateKoko])
        #expect(state.desk.shown[main] == workspace2)
        #expect(state.desk.view == (isBuilding ? .building : .normal))
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
        #expect(state.workspaces.map(\.members) == membership)
    }

    @Test
    func
        `the app's focus handed to a parked window after its focused window closed goes to the most recent window shown here`()
    {
        var state = twoWorkspacesWithMail32()
        let mail32 = LiveBinding(pid: 503, processStart: 5_030, windowID: 32)
        _ = state.handle(terminal12Closed(withMail32: true))

        let effects = state.handle(.activated(pid: 501, focusedWindow: 11))

        expectInvariantsHold(state)
        #expect(effects == [.focus(window: key(4), binding: mail32)])
        #expect(state.desk.shown[main] == workspace2)
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
    }

    /// Mail's windows 32 and 33 (keys 4 and 5) are shown in workspace 2,
    /// window 33 focused after window 32, so the lower key is the less recent.
    @Test
    func
        `the app's focus handed to a parked window after its focused window closed goes to the most recently focused of several windows shown here`()
    {
        var state = twoWorkspaces()
        let mail33 = LiveBinding(pid: 503, processStart: 5_030, windowID: 33)
        let mailWindows = [
            Fixtures.window(31, parked(mailFrame)), Fixtures.window(32, mailFrame), Fixtures.window(33, vimFrame),
        ]
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]),
                    mail(mailWindows),
                ])))
        _ = state.handle(.activated(pid: 503, focusedWindow: 32))
        _ = state.handle(.activated(pid: 503, focusedWindow: 33))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, parked(terminalFrame))]), mail(mailWindows),
                ])))

        let effects = state.handle(.activated(pid: 501, focusedWindow: 11))

        expectInvariantsHold(state)
        #expect(state.windows[key(5)]?.binding == mail33)
        #expect(effects == [.focus(window: key(5), binding: mail33)])
        #expect(state.desk.shown[main] == workspace2)
    }

    /// The platform reports the focus change at once, then again after the
    /// scan that sees the closed window gone.
    @Test
    func
        `the app's focus handed to a parked window around the scan that sees its focused window closed switches nothing`()
    {
        var state = twoWorkspaces()
        let membership = state.workspaces.map(\.members)
        let membershipAfterClose = membersWithoutTerminal12(state)

        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        #expect(state.desk.shown[main] == workspace2)
        #expect(state.workspaces.map(\.members) == membership)

        _ = state.handle(terminal12Closed())
        #expect(state.desk.shown[main] == workspace2)
        #expect(state.workspaces.map(\.members) == membershipAfterClose)

        for _ in 0..<2 {
            _ = state.handle(.activated(pid: 501, focusedWindow: 11))
            expectInvariantsHold(state)
            #expect(state.desk.shown[main] == workspace2)
            #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
            #expect(state.workspaces.map(\.members) == membershipAfterClose)
        }
    }

    /// Once another window or app (koko's own activation is that of an app
    /// with no tracked window) has taken the focus, a ⌘Tab to the app is
    /// deliberate.
    @Test(arguments: [false, true])
    func `after the close handoff, an activation of the app once another window took the focus shows its workspace`(
        withMail32: Bool
    ) {
        var state = withMail32 ? twoWorkspacesWithMail32() : twoWorkspaces()
        _ = state.handle(terminal12Closed(withMail32: withMail32))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.activated(pid: 503, focusedWindow: withMail32 ? 32 : 99))

        let effects = state.handle(.activated(pid: 501, focusedWindow: 11))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace1)
        #expect(effects.last == .focus(window: key(1), binding: terminal11))
    }

    @Test
    func `activating a parked window whose app has a shown member here makes that member's window the focused one`() {
        var state = twoWorkspaces()
        _ = state.handle(.activated(pid: 503, focusedWindow: 99))
        #expect(state.focusedWindow == nil)

        _ = state.handle(.activated(pid: 501, focusedWindow: 11))

        expectInvariantsHold(state)
        #expect(state.focusedWindow == key(3))
    }

    @Test(arguments: [false, true])
    func `activating a parked window of another workspace makes it the focused window`(isBuilding: Bool) {
        var state = twoWorkspaces()
        _ = state.handle(.setBuildMode(isBuilding))

        _ = state.handle(.activated(pid: 503, focusedWindow: 31))

        expectInvariantsHold(state)
        #expect(state.focusedWindow == key(2))
    }

    @Test
    func
        `activating a parked window whose app has no shown window here switches to its workspace, then focuses that window`()
    {
        var state = twoWorkspaces()
        var switched = state
        let switching = switched.handle(.switchTo(workspace1))

        let effects = state.handle(.activated(pid: 503, focusedWindow: 31))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: terminalFrame),
                .restore(window: key(2), binding: mail31, frame: mailFrame),
                .park(window: key(3), binding: terminal12, position: parkPoint),
                .focus(window: key(2), binding: mail31),
            ])
        #expect(Array(effects.dropLast()) == switching.filter { if case .focus = $0 { false } else { true } })
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace1], previous: [Fixtures.mainDisplay.id: workspace2],
                    view: .normal))
        #expect(state.shownWorkspace(on: main)?.lastFocused == member(2))
    }

    @Test
    func
        `in the building view, activating a parked window of another workspace brings it into the active one at its last shown frame`()
    {
        var state = twoWorkspaces()
        _ = state.handle(.setBuildMode(true))

        let effects = state.handle(.activated(pid: 503, focusedWindow: 31))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(2), binding: mail31, frame: mailFrame),
                .announce("com.apple.mail brought into Workspace 2"),
            ])
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace2], previous: [Fixtures.mainDisplay.id: workspace1],
                    view: .building, buildDisplay: main))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: mailFrame))
        #expect(memberWindows(of: workspace2, in: state) == [key(2), key(3)])
        #expect(memberWindows(of: workspace1, in: state) == [key(1)])
        #expect(
            state.shownWorkspace(on: main)?.arrangements[state.currentConfiguration]?.placements[member(2)]
                == .free(frame: mailFrame, display: main))
        let placementsLeft = state.workspaces[0].arrangements.values.map(\.placements)
        #expect(placementsLeft.allSatisfy { $0[member(2)] == nil })
        #expect(state.shownWorkspace(on: main)?.lastFocused == member(2))
    }

    @Test
    func
        `while building on the AW2724HF, ⌘Tab to a window last shown on the MacBook brings it into the AW2724HF's workspace inside its visible frame`()
        throws
    {
        let macBook = Fixtures.macBookID
        let external = Fixtures.externalID
        var state = TwoDisplayDesk.launched()
        TwoDisplayDesk.focus(macBook, in: &state)
        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(WorkspaceID(rawValue: 3), to: "Mail"))
        _ = state.handle(.setBuildMode(false))
        TwoDisplayDesk.focus(external, in: &state)
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: TwoDisplayDesk.terminalFrame))
        #expect(state.desk.buildDisplay == external)

        let effects = state.handle(.activated(pid: 501, focusedWindow: 11))

        expectInvariantsHold(state)
        let restored = try #require(state.windows[key(1)]).visibility
        guard case .shown(let frame) = restored else {
            Issue.record("Terminal is not shown")
            return
        }
        #expect(
            effects == [
                .restore(window: key(1), binding: TwoDisplayDesk.terminal11, frame: frame),
                .announce("com.apple.Terminal brought into Workspace 2"),
            ])
        #expect(TwoDisplayDesk.external.visibleFrame.rect.contains(frame.rect))
        #expect(state.windows[key(1)]?.display == external)
        #expect(memberWindows(of: workspace2, in: state) == [key(1), key(2)])
        #expect(
            state.shownWorkspace(on: external)?.arrangements[state.currentConfiguration]?.placements[member(1)]
                == .free(frame: frame, display: external))
        #expect(state.focusedDisplay == external)

        _ = state.handle(
            .observed(
                Fixtures.observation(
                    displays: Fixtures.arrangementA,
                    apps: [
                        Fixtures.app(pid: 501, windows: [Fixtures.window(11, frame)]),
                        Fixtures.app(
                            pid: 502, bundleID: "com.apple.Notes",
                            windows: [Fixtures.window(21, TwoDisplayDesk.notesFrame)]),
                    ])))

        expectInvariantsHold(state)
        #expect(memberWindows(of: workspace2, in: state) == [key(1), key(2)])
        #expect(state.windows[key(1)]?.display == external)
    }

    @Test
    func `a window brought into the building view is no longer its old workspace's most recently focused member`() {
        var state = twoWorkspaces()
        state.workspaces[0].lastFocused = member(2)
        _ = state.handle(.setBuildMode(true))

        _ = state.handle(.activated(pid: 503, focusedWindow: 31))

        expectInvariantsHold(state)
        #expect(state.workspaces[0].lastFocused == nil)
    }

    @Test
    func `activating a parked member of the active workspace, left alone while its app is hidden, changes nothing`() {
        var state = twoWorkspaces()
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame)]),
                    mail([Fixtures.window(31, parked(mailFrame), isAppHidden: true)]),
                ])))
        _ = state.handle(.switchTo(workspace1))
        #expect(state.windows[key(2)]?.visibility == .parked(lastShown: mailFrame))
        let before = state

        let effects = state.handle(.activated(pid: 503, focusedWindow: 31))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state == before)
    }
}
