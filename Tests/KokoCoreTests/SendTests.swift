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

        let effects = unlaunched.handle(.switchToNumber(3, display: nil))

        #expect(effects == [])
        #expect(unlaunched == WorkspaceState())
    }

    @Test func `switching to a number no workspace has announces it and changes nothing`() {
        var state = desk()
        let before = state

        let effects = state.handle(.switchToNumber(3, display: nil))

        expectInvariantsHold(state)
        #expect(effects == [.announce("No workspace 3")])
        #expect(state == before)
    }

    @Test func `switching to a number does what switching to its workspace does`() {
        var state = desk(extraWorkspaces: 2)
        var switched = state

        let effects = state.handle(.switchToNumber(3, display: nil))
        let switchEffects = switched.handle(.switchTo(workspace3))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace3)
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
        #expect(state.desk.shown[main] == workspace1)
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

    @Test func `sending the active workspace's last shown member parks it and activates koko`() {
        var state = desk()
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        expectInvariantsHold(state)

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .park(window: key(2), binding: terminal12, position: parkPoint),
                .activateKoko,
            ])
        #expect(state.workspaces.first { $0.id == workspace1 }?.members.isEmpty == true)
    }

    @Test
    func
        `with a Finder window parked in another workspace, the last send activates koko, and koko's own activation changes neither the desk nor any membership`()
        throws
    {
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
        #expect(effects == [.park(window: sent.key, binding: sent.binding, position: parkPoint), .activateKoko])
        let before = state
        // koko tracks none of its own windows, and it shows none here.
        #expect(state.handle(.activated(pid: Fixtures.kokoPID, focusedWindow: nil)) == [])
        expectInvariantsHold(state)
        #expect(state.desk == before.desk)
        #expect(state.workspaces == before.workspaces)
        #expect(state.windows == before.windows)
        #expect(state.focusedWindow == nil)
    }

    @Test(arguments: [(pid: Int32(501), window: UInt32(11)), (pid: Int32(503), window: UInt32(31))])
    func `after the last send, activating a window parked in another workspace, Finder's included, switches to it`(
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
        #expect(state.handle(.sendFrontWindow(toNumber: 2)).last == .activateKoko)
        _ = state.handle(.activated(pid: Fixtures.kokoPID, focusedWindow: nil))

        let effects = state.handle(.activated(pid: activated.pid, focusedWindow: activated.window))

        expectInvariantsHold(state)
        #expect(state.desk.shown[main] == workspace2)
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
            let toTwo = state.handle(.switchToNumber(2, display: nil))
            expectInvariantsHold(state)
            #expect(toTwo.contains(.restore(window: key(1), binding: terminal11, frame: terminalFrame)))
            #expect(state.windows[key(2)]?.visibility == .parked(lastShown: vimFrame))

            let toThree = state.handle(.switchToNumber(3, display: nil))
            expectInvariantsHold(state)
            #expect(toThree.contains(.restore(window: key(2), binding: terminal12, frame: vimFrame)))
            #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
        }
        let members = state.workspaces.map { Set($0.members.values.compactMap(\.window)) }
        #expect(members == [[key(3)], [key(1)], [key(2)]])
    }

    // MARK: Per display (ADR-0010)

    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    /// Notes' frame on the AW2724HF in arrangement A.
    private let notesOnTheExternal = Frame(x: -142, y: -950, width: 960, height: 630)
    /// Where a window parks on the AW2724HF in arrangement A: its bottom-right corner.
    private let externalCorner = CGPoint(x: 1677, y: -1)
    /// What a send of a Terminal window from the MacBook to the AW2724HF's
    /// workspace announces; the fixture's displays have no name.
    private var terminalMoved: Effect { .announce("com.apple.Terminal moved to \(external.key)") }

    /// `frame`, on the MacBook, mapped proportionally from the MacBook's
    /// visible frame into the AW2724HF's, in arrangement A.
    private func onTheExternal(_ frame: Frame) -> Frame {
        Frame(
            x: -242 + (frame.x - 0) * 1920 / 1470, y: -1050 + (frame.y - 33) * 1050 / 857,
            width: frame.width * 1920 / 1470, height: frame.height * 1050 / 857)
    }

    private func twoDisplayApps(terminalAt terminal: Frame? = nil, vimAt vim: Frame? = nil) -> [ObservedApp] {
        [
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [Fixtures.window(11, terminal ?? terminalFrame), Fixtures.window(12, vim ?? vimFrame)]),
            Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, notesOnTheExternal)]),
        ]
    }

    /// Arrangement A: Workspace 1 on the MacBook with Terminal's windows 11
    /// and 12 (keys and members 1 and 2), 11 the front window and 12 the
    /// next one; Workspace 2 on the AW2724HF with Notes' window 21 (key and
    /// member 3); Workspace 3 hidden and empty.
    private func twoDisplays() -> WorkspaceState {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: twoDisplayApps())
        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(workspace3, to: "Mail"))
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.focusedDisplay == macBook)
        return state
    }

    @Test
    func
        `sending the front MacBook window to the workspace shown on the AW2724HF restores it there at the mapped frame and focuses the next MacBook member`()
        throws
    {
        var state = twoDisplays()
        let mapped = onTheExternal(terminalFrame)

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: mapped), terminalMoved,
                .focus(window: key(2), binding: terminal12),
            ])
        let source = try #require(state.workspaces.first { $0.id == workspace1 })
        let target = try #require(state.workspaces.first { $0.id == workspace2 })
        #expect(source.members[member(1)] == nil)
        #expect(target.members[member(1)]?.window == key(1))
        #expect(
            target.arrangements[state.currentConfiguration]?.placements[member(1)]
                == .free(frame: mapped, display: external))
        #expect(state.windows[key(1)]?.display == external)
        #expect(state.windows[key(1)]?.visibility == .shown(frame: mapped))
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.focusedDisplay == macBook)
    }

    @Test
    func
        `sending the last shown MacBook window to the AW2724HF's workspace activates koko and keeps the focus on the MacBook`()
    {
        var state = twoDisplays()
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        expectInvariantsHold(state)

        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(2), binding: terminal12, frame: onTheExternal(vimFrame)), terminalMoved,
                .activateKoko,
            ])
        #expect(state.workspaces.first { $0.id == workspace1 }?.members.isEmpty == true)
        #expect(state.workspaces.first { $0.id == workspace2 }?.members.count == 3)
        #expect(state.focusedDisplay == macBook)
    }

    @Test func `sending a window from the AW2724HF to a hidden workspace parks it at the AW2724HF's corner`() throws {
        var state = twoDisplays()
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        #expect(state.focusedDisplay == external)

        let effects = state.handle(.sendFrontWindow(toNumber: 3))

        expectInvariantsHold(state)
        #expect(effects == [.park(window: key(3), binding: notes21, position: externalCorner), .activateKoko])
        let mail = try #require(state.workspaces.first { $0.id == workspace3 })
        #expect(mail.members[member(3)]?.window == key(3))
        #expect(
            mail.arrangements[state.currentConfiguration]?.placements[member(3)]
                == .free(frame: notesOnTheExternal, display: external))
        #expect(state.windows[key(3)]?.display == external)
        #expect(state.windows[key(3)]?.visibility == .parked(lastShown: notesOnTheExternal))
        #expect(state.focusedDisplay == external)
    }

    @Test func `after a send to the AW2724HF's workspace, an observation of the window there changes nothing`() {
        var state = twoDisplays()
        let mapped = onTheExternal(terminalFrame)
        _ = state.handle(.sendFrontWindow(toNumber: 2))
        var sent = state
        // The observation answers the send's restores.
        for key in sent.windows.keys { sent.windows[key]?.unansweredRestore = nil }

        let effects = state.handle(
            .observed(
                Fixtures.observation(displays: Fixtures.arrangementA, apps: twoDisplayApps(terminalAt: mapped))))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.workspaces == sent.workspaces)
        #expect(state.windows == sent.windows)
    }

    /// Where a Terminal window parks on the MacBook in arrangement A.
    private let macBookCorner = CGPoint(x: 1469, y: 889)

    @Test
    func
        `during show all a send to a hidden workspace parks the window as show all ends, and one to the AW2724HF's workspace restores it there to stay`()
        throws
    {
        var state = twoDisplays()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let toHidden = state.handle(.sendFrontWindow(toNumber: 3))

        expectInvariantsHold(state)
        #expect(
            toHidden == [
                .park(window: key(1), binding: terminal11, position: macBookCorner),
                .focus(window: key(2), binding: terminal12), .announce("Show all ended"),
            ])
        #expect(state.desk.view == .normal)
        #expect(state.workspaces.first { $0.id == workspace3 }?.members[member(1)]?.window == key(1))
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))
        #expect(state.windows[key(1)]?.display == macBook)

        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        let mapped = onTheExternal(vimFrame)
        let toTheExternal = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        #expect(
            toTheExternal == [
                .restore(window: key(2), binding: terminal12, frame: mapped), terminalMoved,
                .park(window: key(1), binding: terminal11, position: macBookCorner), .activateKoko,
                .announce("Show all ended"),
            ])
        #expect(state.desk.view == .normal)
        let notes = try #require(state.workspaces.first { $0.id == workspace2 })
        #expect(notes.members[member(2)]?.window == key(2))
        #expect(state.windows[key(2)]?.display == external)
        #expect(state.windows[key(2)]?.visibility == .shown(frame: mapped))
        #expect(state.focusedDisplay == macBook)
    }

    @Test
    func
        `on fixture A, a click during show all on a hidden workspace's window makes the send hotkey send it, not the MacBook's front window`()
        throws
    {
        var state = twoDisplays()
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        _ = state.handle(.sendFrontWindow(toNumber: 3))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.showAll)
        expectInvariantsHold(state)
        #expect(state.workspaces.first { $0.id == workspace1 }?.lastFocused == member(1))

        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        expectInvariantsHold(state)
        #expect(state.desk.view == .showingAll)
        #expect(state.workspaces.first { $0.id == workspace1 }?.lastFocused == member(1))
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        let effects = state.handle(.sendFrontWindow(toNumber: 2))

        expectInvariantsHold(state)
        let mapped = onTheExternal(vimFrame)
        #expect(
            effects == [
                .restore(window: key(2), binding: terminal12, frame: mapped), terminalMoved,
                .focus(window: key(1), binding: terminal11), .announce("Show all ended"),
            ])
        #expect(state.desk.view == .normal)
        #expect(state.workspaces.first { $0.id == workspace2 }?.members[member(2)]?.window == key(2))
        #expect(state.workspaces.first { $0.id == workspace1 }?.members[member(1)]?.window == key(1))
        #expect(state.workspaces.first { $0.id == workspace3 }?.members.isEmpty == true)
        #expect(state.windows[key(1)]?.visibility == .shown(frame: terminalFrame))
    }

    @Test func `on fixture A, during show all the keyboard on the AW2724HF sends its window from there`() throws {
        var state = twoDisplays()
        _ = state.handle(.showAll)
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        #expect(state.focusedDisplay == external)

        let effects = state.handle(.sendFrontWindow(toNumber: 3))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .park(window: key(3), binding: notes21, position: externalCorner), .activateKoko,
                .announce("Show all ended"),
            ])
        #expect(state.workspaces.first { $0.id == workspace3 }?.members[member(3)]?.window == key(3))
        #expect(state.workspaces.first { $0.id == workspace1 }?.members.count == 2)
        #expect(state.focusedDisplay == external)
    }

    @Test
    func
        `a send that lands the window on another display announces it there, by hotkey and by key, and one that does not stays silent`()
        throws
    {
        var state = twoDisplays()
        let index = try #require(state.displays.firstIndex { $0.id == external })
        state.displays[index].name = "AW2724HF"
        let moved = Effect.announce("com.apple.Terminal moved to AW2724HF")
        func announces(_ effects: [Effect]) -> [Effect] {
            effects.filter { if case .announce = $0 { true } else { false } }
        }

        var byHotkey = state
        #expect(
            byHotkey.handle(.sendFrontWindow(toNumber: 2)) == [
                .restore(window: key(1), binding: terminal11, frame: onTheExternal(terminalFrame)), moved,
                .focus(window: key(2), binding: terminal12),
            ])
        expectInvariantsHold(byHotkey)

        var byKey = state
        #expect(
            byKey.handle(.sendWindow(key(2), to: workspace2)) == [
                .restore(window: key(2), binding: terminal12, frame: onTheExternal(vimFrame)), moved,
            ])
        expectInvariantsHold(byKey)

        // A display with no name is named by its key.
        var fromTheExternal = state
        _ = fromTheExternal.handle(.activated(pid: 502, focusedWindow: 21))
        #expect(
            announces(fromTheExternal.handle(.sendFrontWindow(toNumber: 1)))
                == [.announce("com.apple.Notes moved to \(macBook.key)")])
        expectInvariantsHold(fromTheExternal)

        var toHidden = state
        #expect(announces(toHidden.handle(.sendFrontWindow(toNumber: 3))) == [])
        #expect(announces(toHidden.handle(.sendWindow(key(2), to: workspace3))) == [])
        expectInvariantsHold(toHidden)

        // Notes' window, parked from the AW2724HF, comes back to the workspace
        // the AW2724HF shows: its own display, so nothing is announced.
        var sameDisplay = state
        _ = sameDisplay.handle(.sendWindow(key(3), to: workspace3))
        let back = sameDisplay.handle(.sendWindow(key(3), to: workspace2))
        #expect(back.count == 1)
        #expect(announces(back) == [])
        #expect(sameDisplay.windows[key(3)]?.display == external)
        expectInvariantsHold(sameDisplay)
    }

    // MARK: sendWindow

    @Test func `sendWindow from a shown workspace to a hidden one parks the window and produces no focus`() throws {
        var state = desk()
        let before = state

        let effects = state.handle(.sendWindow(key(2), to: workspace2))

        expectInvariantsHold(state)
        #expect(effects == [.park(window: key(2), binding: terminal12, position: parkPoint)])
        let active = try #require(state.workspaces.first { $0.id == workspace1 })
        let target = try #require(state.workspaces.first { $0.id == workspace2 })
        #expect(Set(active.members.keys) == [member(1), member(3)])
        #expect(active.lastFocused == member(1))
        #expect(target.members[member(2)]?.window == key(2))
        #expect(target.lastFocused == nil)
        #expect(
            target.arrangements[state.currentConfiguration]?.placements
                == [member(2): .free(frame: vimFrame, display: main)])
        #expect(state.windows[key(2)]?.visibility == .parked(lastShown: vimFrame))
        #expect(state.focusHistory == before.focusHistory)
        #expect(state.focusedDisplay == before.focusedDisplay)
        #expect(state.desk == before.desk)
    }

    @Test func `sendWindow on fixture A to the workspace the AW shows restores the window on the AW`() throws {
        var state = twoDisplays()
        let before = state

        let effects = state.handle(.sendWindow(key(2), to: workspace2))

        expectInvariantsHold(state)
        #expect(
            effects == [.restore(window: key(2), binding: terminal12, frame: onTheExternal(vimFrame)), terminalMoved])
        let target = try #require(state.workspaces.first { $0.id == workspace2 })
        #expect(target.members[member(2)]?.window == key(2))
        #expect(
            target.arrangements[state.currentConfiguration]?.placements[member(2)]
                == .free(frame: onTheExternal(vimFrame), display: external))
        #expect(state.windows[key(2)]?.display == external)
        #expect(state.windows[key(2)]?.visibility == .shown(frame: onTheExternal(vimFrame)))
        #expect(state.focusedDisplay == macBook)
        #expect(state.focusHistory == before.focusHistory)

        // A parked window of a hidden workspace comes back on the AW2724HF.
        _ = state.handle(.sendWindow(key(1), to: workspace3))
        expectInvariantsHold(state)
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: terminalFrame))

        let back = state.handle(.sendWindow(key(1), to: workspace2))

        expectInvariantsHold(state)
        #expect(
            back == [.restore(window: key(1), binding: terminal11, frame: onTheExternal(terminalFrame)), terminalMoved])
        #expect(state.workspaces.first { $0.id == workspace2 }?.members[member(1)]?.window == key(1))
        #expect(state.windows[key(1)]?.display == external)
        #expect(state.windows[key(1)]?.visibility == .shown(frame: onTheExternal(terminalFrame)))
        #expect(state.focusedDisplay == macBook)
    }

    @Test(arguments: [false, true])
    func `sendWindow between hidden workspaces keeps the window parked`(isSeated: Bool) throws {
        var state = desk(extraWorkspaces: 2)
        _ = state.handle(.sendWindow(key(2), to: workspace2))
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace3 })
        let configuration = state.currentConfiguration
        let seat = try #require(state.workspaces[index].arrangements[configuration]?.zoneLayout?.zones.last).id
        if isSeated {
            state.workspaces[index].arrangements[configuration]?.seats = [
                seat: [BundleID(rawValue: "com.apple.Terminal")]
            ]
        }
        expectInvariantsHold(state)

        let effects = state.handle(.sendWindow(key(2), to: workspace3))

        expectInvariantsHold(state)
        #expect(effects == (isSeated ? [.announce("com.apple.Terminal went to zone 2 (seat) of Workspace 3")] : []))
        #expect(state.workspaces.first { $0.id == workspace2 }?.members.isEmpty == true)
        #expect(state.workspaces[index].members[member(2)]?.window == key(2))
        #expect(state.windows[key(2)]?.visibility == .parked(lastShown: vimFrame))
        #expect(
            state.workspaces[index].arrangements[configuration]?.placements[member(2)]
                == (isSeated ? .zone(id: seat, display: main) : .free(frame: vimFrame, display: main)))
    }

    enum ShowAllTarget: CaseIterable {
        case hidden, shownOnTheOtherDisplay
    }

    @Test(arguments: ShowAllTarget.allCases, [false, true])
    func `sendWindow during show all parks nothing and still restores on another display`(
        target: ShowAllTarget, isSeated: Bool
    ) throws {
        var state = twoDisplays()
        _ = state.handle(.showAll)
        let targetID = target == .hidden ? workspace3 : workspace2
        let index = try #require(state.workspaces.firstIndex { $0.id == targetID })
        let configuration = state.currentConfiguration
        let zones = try #require(state.workspaces[index].arrangements[configuration]?.zoneLayout?.zones)
        let seat = try #require(zones.last).id
        if isSeated {
            state.workspaces[index].arrangements[configuration]?.seats = [
                seat: [BundleID(rawValue: "com.apple.Terminal")]
            ]
        }
        expectInvariantsHold(state)
        let before = state
        let targetName = target == .hidden ? "Mail" : "Workspace 2"
        let seatLine: [Effect] =
            isSeated ? [.announce("com.apple.Terminal went to zone \(zones.count) (seat) of \(targetName)")] : []

        let effects = state.handle(.sendWindow(key(2), to: targetID))

        expectInvariantsHold(state)
        switch target {
        case .hidden:
            #expect(effects == seatLine)
            #expect(state.workspaces.first { $0.id == workspace3 }?.members[member(2)]?.window == key(2))
            #expect(state.windows[key(2)]?.visibility == .shown(frame: vimFrame))
            #expect(state.windows[key(2)]?.display == macBook)
        case .shownOnTheOtherDisplay:
            var restored = onTheExternal(vimFrame)
            if isSeated, case .shown(let zoned) = state.windows[key(2)]?.visibility {
                restored = zoned
            }
            #expect(
                effects == [.restore(window: key(2), binding: terminal12, frame: restored), terminalMoved] + seatLine)
            #expect(state.workspaces.first { $0.id == workspace2 }?.members[member(2)]?.window == key(2))
            #expect(state.windows[key(2)]?.display == external)
        }
        #expect(state.desk == before.desk)
        #expect(state.focusHistory == before.focusHistory)
        #expect(state.focusedDisplay == before.focusedDisplay)
    }

    @Test func `sendWindow to the window's own workspace, an unknown key or a left-alone window changes nothing`() {
        var leftAlone = desk()
        leftAlone.windows[key(2)]?.isLeftAlone = true

        for (var state, event) in [
            (desk(), Event.sendWindow(key(2), to: workspace1)),
            (desk(), .sendWindow(key(9), to: workspace2)),
            (desk(), .sendWindow(key(2), to: WorkspaceID(rawValue: 9))),
            (leftAlone, .sendWindow(key(2), to: workspace2)),
        ] {
            expectInvariantsHold(state)
            let before = state
            #expect(state.handle(event) == [], "\(event)")
            #expect(state == before, "\(event)")
        }
    }
}
