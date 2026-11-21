import CoreGraphics
import KokoCore
import Testing

/// `switchToNumber` and `sendFrontWindow`, the events behind ⌃⌥⌘1–9 and ⌃⌥⌘⇧1–9.
struct SendTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let notesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }

    /// Workspace 1 active with Terminal's windows 11 and 12 and Notes' window
    /// 21 (keys and members 1, 2 and 3), focused in the order 12, 21, 11, so
    /// 11 is the front window and 21 the next most recently focused one; then
    /// `extraWorkspaces` empty workspaces numbered from 2.
    private func desk(extraWorkspaces: Int = 1) -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)]),
            Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)]),
        ])
        for _ in 0..<extraWorkspaces {
            _ = state.handle(.newWorkspace)
            if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
            expectInvariantsHold(state)
        }
        _ = state.handle(.switchTo(workspace1))
        for (pid, window) in [(Int32(501), UInt32(12)), (502, 21), (501, 11)] {
            _ = state.handle(.activated(pid: pid, focusedWindow: window))
            expectInvariantsHold(state)
        }
        return state
    }

    // MARK: switchToNumber

    @Test func `switching to a number before the first launch announces nothing and changes nothing`() {
        var unlaunched = WorkspaceState()

        let effects = unlaunched.handle(.switchToNumber(3))

        #expect(effects == [])
        #expect(unlaunched == WorkspaceState())
    }

    @Test func `switching to a number no workspace has announces it and changes nothing`() {
        var state = desk()
        let before = state

        let effects = state.handle(.switchToNumber(3))

        expectInvariantsHold(state)
        #expect(effects == [.announce("No workspace 3")])
        #expect(state == before)
    }

    @Test func `switching to a number does what switching to its workspace does`() {
        var state = desk(extraWorkspaces: 2)
        var switched = state

        let effects = state.handle(.switchToNumber(3))
        let switchEffects = switched.handle(.switchTo(workspace3))

        expectInvariantsHold(state)
        #expect(state.desk.active == workspace3)
        #expect(effects == switchEffects)
        #expect(state == switched)
    }

    // MARK: sendFrontWindow

    @Test
    func
        `sending moves the front window to the workspace at its frame, parks it and focuses the next most recently focused member`()
        throws
    {
        var state = desk()

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .park(window: key(1), binding: terminal11, position: parkPoint),
                .focus(window: key(3), binding: notes21),
            ])
        let active = try #require(state.workspaces.first { $0.id == workspace1 })
        let target = try #require(state.workspaces.first { $0.id == workspace2 })
        #expect(Set(active.members.keys) == [member(2), member(3)])
        #expect(active.lastFocused == member(3))
        #expect(target.members[member(1)]?.window == key(1))
        #expect(target.lastFocused == member(1))
        #expect(
            target.arrangements[state.currentConfiguration]?.placements
                == [member(1): .free(frame: terminalFrame, display: main)])
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
        #expect(state.desk.active == workspace1)
    }

    @Test func `after a relaunch, which forgets the focus order, sending focuses the shown member with the lowest key`()
    {
        var state = desk()
        let apps = [
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)]),
            Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesFrame)]),
        ]
        _ = state.handle(
            .launched(
                persisted: state, observation: Fixtures.observation(apps: apps), bootSession: Fixtures.bootSession))
        expectInvariantsHold(state)

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .park(window: key(1), binding: terminal11, position: parkPoint),
                .focus(window: key(2), binding: terminal12),
            ])
    }

    @Test func `sending the active workspace's last shown member parks it and focuses the desktop`() {
        var state = desk()
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        expectInvariantsHold(state)

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .park(window: key(2), binding: terminal12, position: parkPoint),
                .focusDesktop,
            ])
        #expect(state.workspaces.first { $0.id == workspace1 }?.members.isEmpty == true)
    }

    @Test
    func
        `with a Finder window parked in another workspace, the last send focuses the desktop, and Finder's activation naming the desktop focuses and switches to nothing`()
        throws
    {
        let finder31 = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, terminalFrame)]),
            Fixtures.app(pid: 503, bundleID: "com.apple.finder", windows: [Fixtures.window(31, notesFrame)]),
        ])
        _ = state.handle(.newWorkspace)
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(.activated(pid: 503, focusedWindow: 31))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        let sent = try #require(state.windows.values.first { $0.binding.windowID == 11 })

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(effects == [.park(window: sent.key, binding: sent.binding, position: parkPoint), .focusDesktop])
        // The desktop has no CoreGraphics window id: Finder's focused window reads as none.
        #expect(state.handle(.activated(pid: 503, focusedWindow: nil)) == [])
        expectInvariantsHold(state)
        #expect(state.desk.active == workspace1)
        #expect(state.focusedWindow == nil)
        #expect(state.windows.values.first { $0.binding == finder31 }?.visibility == .parked(lastShown: notesFrame))
    }

    @Test
    func
        `the activation that follows Finder's, of a Finder window parked in another workspace, switches nothing and focuses nothing`()
        throws
    {
        let finder31 = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, terminalFrame)]),
            Fixtures.app(pid: 503, bundleID: "com.apple.finder", windows: [Fixtures.window(31, notesFrame)]),
        ])
        _ = state.handle(.newWorkspace)
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(.activated(pid: 503, focusedWindow: 31))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        #expect(state.handle(.sendFrontWindow(toNumber: 2)).last == .focusDesktop)
        expectInvariantsHold(state)

        let effects = state.handle(.activated(pid: 503, focusedWindow: 31))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.active == workspace1)
        #expect(state.focusedWindow == nil)
        #expect(state.windows.values.first { $0.binding == finder31 }?.visibility == .parked(lastShown: notesFrame))

        let later = state.handle(.activated(pid: 503, focusedWindow: 31))

        #expect(state.desk.active == workspace2)
        let focused = try #require(state.focusedWindow)
        #expect(later.contains(.focus(window: focused, binding: finder31)))
    }

    @Test func `another app's activation before Finder's leaves the Finder activation pending`() {
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, terminalFrame)]),
            Fixtures.app(pid: 503, bundleID: "com.apple.finder", windows: [Fixtures.window(31, notesFrame)]),
        ])
        _ = state.handle(.newWorkspace)
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(.activated(pid: 503, focusedWindow: 31))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        // A late activation of Terminal, from before the send.
        _ = state.handle(.activated(pid: 501, focusedWindow: nil))

        let effects = state.handle(.activated(pid: 503, focusedWindow: 31))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.active == workspace1)
    }

    @Test(arguments: [(pid: Int32(501), window: UInt32(11)), (pid: Int32(503), window: UInt32(31))])
    func `sending a Finder window as the last shown member leaves the next activation free to switch`(
        activated: (pid: Int32, window: UInt32)
    ) {
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, terminalFrame)]),
            Fixtures.app(pid: 503, bundleID: "com.apple.finder", windows: [Fixtures.window(31, notesFrame)]),
        ])
        _ = state.handle(.newWorkspace)
        if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        _ = state.handle(.activated(pid: 503, focusedWindow: 31))
        #expect(state.handle(.sendFrontWindow(toNumber: 2)).last == .focusDesktop)

        let effects = state.handle(.activated(pid: activated.pid, focusedWindow: activated.window))

        expectInvariantsHold(state)
        #expect(state.desk.active == workspace2)
        #expect(
            effects.contains {
                if case .focus(_, let binding) = $0 { binding.windowID == activated.window } else { false }
            })
    }

    @Test func `sending to the active workspace changes nothing`() {
        var state = desk()
        let before = state

        let effects = state.handle(.sendFrontWindow(toNumber: 1))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state == before)
    }

    @Test func `sending to a number no workspace has announces it and changes nothing`() {
        var state = desk()
        let before = state

        let effects = state.handle(.sendFrontWindow(toNumber: 4))

        expectInvariantsHold(state)
        #expect(effects == [.announce("No workspace 4")])
        #expect(state == before)
    }

    @Test func `with no tracked front window sending changes nothing`() throws {
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)])
        ])
        _ = state.handle(.newWorkspace)
        _ = state.handle(.switchTo(workspace1))
        // The switch focused window 11; forget it so no front window is known.
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace1 })
        state.workspaces[index].lastFocused = nil
        let before = state

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state == before)
    }

    @Test
    func `two windows of one app sent to different workspaces stay apart and each comes back at its own frame`()
        throws
    {
        var state = desk(extraWorkspaces: 2)
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        expectInvariantsHold(state)
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        _ = state.handle(.sendFrontWindow(toNumber: 3))
        expectInvariantsHold(state)

        for _ in 1...2 {
            let toTwo = state.handle(.switchToNumber(2))
            expectInvariantsHold(state)
            #expect(toTwo.contains(.restore(window: key(1), binding: terminal11, frame: terminalFrame)))
            #expect(state.windows[key(2)]?.visibility == .parked(lastShown: vimFrame))

            let toThree = state.handle(.switchToNumber(3))
            expectInvariantsHold(state)
            #expect(toThree.contains(.restore(window: key(2), binding: terminal12, frame: vimFrame)))
            #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
        }
        let members = state.workspaces.map { Set($0.members.values.compactMap(\.window)) }
        #expect(members == [[key(3)], [key(1)], [key(2)]])
    }
}
