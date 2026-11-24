import CoreGraphics
import KokoCore
import Testing

/// `moveShownWorkspace`, the event behind ⌃⌥⌘→ and ⌃⌥⌘←: the target display
/// and the next (or previous) display swap their shown workspaces, and the
/// keyboard goes with the moved one.
struct MoveWorkspaceTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    private let terminal11 = TwoDisplayDesk.terminal11
    private let notes21 = TwoDisplayDesk.notes21
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let mail31 = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)
    private let mailFrame = Frame(x: 300, y: 200, width: 600, height: 400)

    private var macBookDisplay: Display { Fixtures.arrangementA[0] }
    private var externalDisplay: Display { Fixtures.arrangementA[1] }

    /// A third display to the MacBook's right, for the order and the wrap-around.
    private let rightDisplay = Display(
        id: DisplayID(uuid: "5E7A9C1B-2D4F-4A6E-9B8C-1F3D5E7A9C2B", index: 0),
        frame: Frame(x: 1470, y: 0, width: 1920, height: 1080),
        visibleFrame: Frame(x: 1470, y: 0, width: 1920, height: 1080), isMain: false)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    /// Whether any of `effects` acts on the window `key`.
    private func names(_ effects: [Effect], _ key: WindowKey) -> Bool {
        effects.contains { effect in
            switch effect {
            case .restore(let window, _, _), .park(let window, _, _), .focus(let window, _): window == key
            case .activateKoko, .announce: false
            }
        }
    }

    /// `frame` mapped to the same share of `to`'s visible frame from `from`'s.
    private func mapped(_ frame: Frame, from: Display, to: Display) -> Frame {
        let (from, to) = (from.visibleFrame, to.visibleFrame)
        return Frame(
            x: to.x + (frame.x - from.x) * to.width / from.width,
            y: to.y + (frame.y - from.y) * to.height / from.height,
            width: frame.width * to.width / from.width, height: frame.height * to.height / from.height)
    }

    /// `TwoDisplayDesk` (fixture A) with Terminal's window 11 activated, so
    /// the MacBook is the focused display and window 11 has the keyboard.
    private func desk() -> WorkspaceState {
        var state = TwoDisplayDesk.launched()
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.focusedDisplay == macBook)
        return state
    }

    @Test
    func
        `⌃⌥⌘→ from the MacBook swaps its workspace with the AW's, maps each free frame onto the other display and focuses the moved window there`()
    {
        var state = desk()

        let effects = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace2, external: workspace1])
        #expect(state.focusedDisplay == external)
        let terminalOnTheAW = mapped(TwoDisplayDesk.terminalFrame, from: macBookDisplay, to: externalDisplay)
        let notesOnTheMacBook = mapped(TwoDisplayDesk.notesFrame, from: externalDisplay, to: macBookDisplay)
        #expect(
            effects == [
                .restore(window: key(2), binding: notes21, frame: notesOnTheMacBook),
                .restore(window: key(1), binding: terminal11, frame: terminalOnTheAW),
                .focus(window: key(1), binding: terminal11),
            ])
        #expect(externalDisplay.visibleFrame.rect.contains(terminalOnTheAW.rect))
        #expect(macBookDisplay.visibleFrame.rect.contains(notesOnTheMacBook.rect))
        #expect(state.windows[key(1)]?.display == external)
        #expect(state.windows[key(2)]?.display == macBook)
    }

    @Test(arguments: [DisplayDirection.previous, .next])
    func `a second move puts each workspace back and every window at exactly its frame before the first`(
        direction: DisplayDirection
    ) {
        var state = desk()
        _ = state.handle(.moveShownWorkspace(.next))
        expectInvariantsHold(state)

        let effects = state.handle(.moveShownWorkspace(direction))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.focusedDisplay == macBook)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: TwoDisplayDesk.terminalFrame),
                .restore(window: key(2), binding: notes21, frame: TwoDisplayDesk.notesFrame),
                .focus(window: key(1), binding: terminal11),
            ])
    }

    @Test func `a zoned workspace lands in the halves of the AW's visible frame and comes back to the MacBook's`() {
        let terminal = Fixtures.app(
            pid: 501,
            windows: [
                Fixtures.window(11, Frame(x: 40, y: 60, width: 600, height: 400)),
                Fixtures.window(12, Frame(x: 700, y: 300, width: 600, height: 400)),
            ])
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: [terminal])
        for (window, zone): (UInt32, Int) in [(11, 1), (12, 2)] {
            _ = state.handle(.activated(pid: 501, focusedWindow: window))
            _ = state.handle(.putFrontWindowInZone(zone))
        }
        expectInvariantsHold(state)
        let arrangements = state.workspaces.map(\.arrangements)
        let (aw, mb) = (externalDisplay.visibleFrame, macBookDisplay.visibleFrame)

        let there = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(
            there == [
                .restore(window: key(1), binding: terminal11, frame: Frame(x: aw.x, y: aw.y, width: 960, height: 1050)),
                .restore(
                    window: key(2), binding: terminal12, frame: Frame(x: aw.x + 960, y: aw.y, width: 960, height: 1050)),
                .focus(window: key(2), binding: terminal12),
            ])
        #expect(state.workspaces.map(\.arrangements) == arrangements)

        let back = state.handle(.moveShownWorkspace(.previous))

        expectInvariantsHold(state)
        #expect(
            back == [
                .restore(window: key(1), binding: terminal11, frame: Frame(x: mb.x, y: mb.y, width: 735, height: 857)),
                .restore(window: key(2), binding: terminal12, frame: Frame(x: 735, y: mb.y, width: 735, height: 857)),
                .focus(window: key(2), binding: terminal12),
            ])
        #expect(state.workspaces.map(\.arrangements) == arrangements)
    }

    @Test func `with focus on the AW, ⌃⌥⌘→ moves the AW's workspace to the MacBook and focuses its front window there`()
    {
        var state = desk()
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        #expect(state.focusedDisplay == external)

        let effects = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace2, external: workspace1])
        #expect(state.focusedDisplay == macBook)
        #expect(effects.last == .focus(window: key(2), binding: notes21))
    }

    @Test func `in fixture B, ⌃⌥⌘→ from the AW moves its workspace to the MacBook`() {
        let awFrame = Frame(x: 100, y: 100, width: 600, height: 400)
        let macBookFrame = Frame(x: 400, y: 1200, width: 600, height: 400)
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementB,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, awFrame)]),
                Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, macBookFrame)]),
            ])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        let before = state.desk.shown
        let (aw, mb) = (Fixtures.arrangementB[0], Fixtures.arrangementB[1])

        let effects = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [aw.id: before[mb.id], mb.id: before[aw.id]])
        #expect(state.focusedDisplay == mb.id)
        #expect(
            effects == [
                .restore(window: key(2), binding: notes21, frame: mapped(macBookFrame, from: mb, to: aw)),
                .restore(window: key(1), binding: terminal11, frame: mapped(awFrame, from: aw, to: mb)),
                .focus(window: key(1), binding: terminal11),
            ])
    }

    /// Fixture B with `barTopInset` 54, the owner's setting, each display's
    /// visible frame cut by the inset as `LiveDisplayProvider` cuts it.
    private static let barredB = Fixtures.arrangementB.map { display in
        var display = display
        display.visibleFrame = display.visibleFrame.insetTop(by: 54)
        display.barTopInset = 54
        return display
    }

    /// `barredB` with one free window 1712 pt wide filling the height of the
    /// AW's visible frame at its top-left, (0,84,1712,996) as the owner's T3
    /// Code window was, focused. Its frame mapped onto the MacBook is about
    /// 1311 pt wide.
    private func wideWindowOnTheAW() -> (WorkspaceState, wide: Frame) {
        let aw = Self.barredB[0].visibleFrame
        let wide = Frame(x: aw.x, y: aw.y, width: 1712, height: aw.height)
        var state = Fixtures.launchedState(
            displays: Self.barredB, apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, wide)])])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        return (state, wide)
    }

    /// An observation of `barredB` with window 11 at `frame`.
    private func observed(_ frame: Frame) -> Event {
        .observed(
            Fixtures.observation(
                displays: Self.barredB, apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, frame)])]))
    }

    @Test
    func
        `in fixture B with the bar, a free window wider than the MacBook holds, reported clamped there, comes back at its frame after ⌃⌥⌘→ and ⌃⌥⌘←, three times`()
    {
        var (state, wide) = wideWindowOnTheAW()
        let (aw, mb) = (Self.barredB[0], Self.barredB[1])
        let onTheMacBook = mapped(wide, from: aw, to: mb)
        // The platform answers each restore on the MacBook with the window
        // as wide as the MacBook and its top in the bar band.
        let macOSVisibleTop = mb.visibleFrame.y - 54
        let clamped = Frame(x: mb.frame.x, y: macOSVisibleTop, width: mb.frame.width, height: 923)
        let belowTheBar = Frame(x: mb.frame.x, y: mb.visibleFrame.y, width: mb.frame.width, height: 869)

        for trip in 1...3 {
            let there = state.handle(.moveShownWorkspace(.next))
            #expect(
                there == [
                    .restore(window: key(1), binding: terminal11, frame: onTheMacBook),
                    .focus(window: key(1), binding: terminal11),
                ], "trip \(trip)")
            #expect(
                state.handle(observed(clamped)) == [.restore(window: key(1), binding: terminal11, frame: belowTheBar)],
                "trip \(trip)")
            _ = state.handle(observed(belowTheBar))
            expectInvariantsHold(state)

            let back = state.handle(.moveShownWorkspace(.previous))

            expectInvariantsHold(state)
            #expect(
                back == [
                    .restore(window: key(1), binding: terminal11, frame: wide),
                    .focus(window: key(1), binding: terminal11),
                ], "trip \(trip)")
            _ = state.handle(observed(wide))
        }
    }

    @Test func `a free window the user resizes on the MacBook after ⌃⌥⌘→ comes back at that size mapped onto the AW`() {
        var (state, wide) = wideWindowOnTheAW()
        let (aw, mb) = (Self.barredB[0], Self.barredB[1])
        let onTheMacBook = mapped(wide, from: aw, to: mb)
        _ = state.handle(.moveShownWorkspace(.next))
        _ = state.handle(observed(onTheMacBook))
        let corner = CGPoint(x: onTheMacBook.x + onTheMacBook.width, y: onTheMacBook.y + onTheMacBook.height)
        let resized = Frame(x: onTheMacBook.x, y: onTheMacBook.y, width: 1000, height: 600)
        _ = state.handle(
            .pointer(.down(location: corner, window: Fixtures.listed(11, pid: 501, bounds: onTheMacBook))))
        _ = state.handle(.pointer(.dragged(location: CGPoint(x: 1242, y: 1767), frame: resized)))
        _ = state.handle(.pointer(.up(location: CGPoint(x: 1242, y: 1767), frame: resized)))
        expectInvariantsHold(state)

        let back = state.handle(.moveShownWorkspace(.previous))

        expectInvariantsHold(state)
        #expect(
            back == [
                .restore(window: key(1), binding: terminal11, frame: mapped(resized, from: mb, to: aw)),
                .focus(window: key(1), binding: terminal11),
            ])
    }

    /// Fixture A with a third display to the MacBook's right: Terminal's
    /// window 11 on the MacBook (focused), Notes' window 21 on the AW and
    /// Mail's window 31 on the right display.
    private func threeDisplays() -> WorkspaceState {
        let mailOnTheRight = Frame(x: 1600, y: 100, width: 600, height: 400)
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA + [rightDisplay],
            apps: TwoDisplayDesk.apps + [
                Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: [Fixtures.window(31, mailOnTheRight)])
            ])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == macBook)
        return state
    }

    @Test
    func `with three displays, → swaps with the AW and ← with the right display, and the third display is untouched`()
        throws
    {
        var next = threeDisplays()
        var previous = next
        let shown = next.desk.shown
        let (onMacBook, onAW, onRight) = (
            try #require(shown[macBook]), try #require(shown[external]), try #require(shown[rightDisplay.id])
        )

        let nextEffects = next.handle(.moveShownWorkspace(.next))
        let previousEffects = previous.handle(.moveShownWorkspace(.previous))

        expectInvariantsHold(next)
        expectInvariantsHold(previous)
        #expect(next.desk.shown == [macBook: onAW, external: onMacBook, rightDisplay.id: onRight])
        #expect(!names(nextEffects, key(3)))
        #expect(next.focusedDisplay == external)
        #expect(previous.desk.shown == [macBook: onRight, external: onAW, rightDisplay.id: onMacBook])
        #expect(!names(previousEffects, key(2)))
        #expect(previous.focusedDisplay == rightDisplay.id)
        #expect(previousEffects.last == .focus(window: key(1), binding: terminal11))
    }

    @Test(arguments: [DisplayDirection.next, .previous])
    func `with one display connected, a move announces No other display and changes nothing`(
        direction: DisplayDirection
    ) {
        var state = Fixtures.launchedState(
            displays: Fixtures.lidClosed,
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, TwoDisplayDesk.terminalFrame)])])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        let before = state

        #expect(state.handle(.moveShownWorkspace(direction)) == [.announce("No other display")])
        #expect(state == before)
    }

    @Test func `moving the AW's empty workspace to the MacBook activates koko and focuses no window`() {
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, TwoDisplayDesk.terminalFrame)])])
        TwoDisplayDesk.focus(external, in: &state)
        #expect(state.focusedDisplay == external)

        let effects = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace2, external: workspace1])
        #expect(
            effects == [
                .restore(
                    window: key(1), binding: terminal11,
                    frame: mapped(TwoDisplayDesk.terminalFrame, from: macBookDisplay, to: externalDisplay)),
                .activateKoko,
            ])
    }

    /// `desk()` with Workspace 3, hidden, holding Mail's window 31, parked
    /// at the MacBook's corner, and `previous[MacBook]` Workspace 3.
    private func deskWithHidden() -> WorkspaceState {
        var state = desk()
        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(workspace3, to: "Mail"))
        let apps =
            TwoDisplayDesk.apps + [
                Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: [Fixtures.window(31, mailFrame)])
            ]
        _ = state.handle(.observed(Fixtures.observation(displays: Fixtures.arrangementA, apps: apps)))
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.workspaces.first { $0.id == workspace3 }?.members.count == 1)
        if case .parked = state.windows[key(3)]?.visibility {} else { Issue.record("Mail's window is not parked") }
        return state
    }

    @Test func `from show all a move ends it, parks the hidden workspace's windows and swaps`() {
        var state = deskWithHidden()
        _ = state.handle(.showAll)
        #expect(state.windows[key(3)]?.visibility == .shown(frame: mailFrame))

        let effects = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(state.desk.shown == [macBook: workspace2, external: workspace1])
        #expect(state.windows[key(3)]?.visibility == .parked(lastShown: mailFrame))
        #expect(
            effects.contains {
                if case .park(let window, _, _) = $0 { window == key(3) } else { false }
            })
        #expect(effects.last == .focus(window: key(1), binding: terminal11))
    }

    @Test func `a move in build mode with the name prompt open ends both and keeps the new workspace`() {
        var state = desk()
        _ = state.handle(.newWorkspace)
        #expect(state.desk.buildDisplay == macBook)
        #expect(state.namePrompt == workspace3)

        _ = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
        #expect(state.namePrompt == nil)
        #expect(state.desk.shown == [macBook: workspace2, external: workspace3])
        #expect(state.workspaces.first { $0.id == workspace3 }?.name == "Workspace 3")
    }

    @Test func `a move leaves previous and returning alone, and ⌃⌥⌘B on the AW then goes to the AW's own previous`() {
        var state = deskWithHidden()
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        _ = state.handle(.switchTo(workspace3))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
        #expect(state.desk.previous == [macBook: workspace3, external: workspace2])
        let (previous, returning) = (state.desk.previous, state.desk.returning)

        _ = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace1])
        #expect(state.desk.previous == previous)
        #expect(state.desk.returning == returning)

        _ = state.handle(.switchToPrevious)

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace2])
    }

    @Test func `a member minimized at the move gets no effect and, restored on the MacBook, comes back on the AW`() {
        let terminal12Frame = Frame(x: 700, y: 300, width: 600, height: 400)
        let terminalOnTheAW = mapped(TwoDisplayDesk.terminalFrame, from: macBookDisplay, to: externalDisplay)
        /// Window 11 at `terminal11Frame`, window 12 on the MacBook.
        func observation(terminal11Frame: Frame = TwoDisplayDesk.terminalFrame, minimized: Bool) -> Observation {
            Fixtures.observation(
                displays: Fixtures.arrangementA,
                apps: [
                    Fixtures.app(
                        pid: 501,
                        windows: [
                            Fixtures.window(11, terminal11Frame),
                            Fixtures.window(12, terminal12Frame, isMinimized: minimized),
                        ])
                ])
        }
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: observation(minimized: false).apps)
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.observed(observation(minimized: true)))
        #expect(state.windows[key(2)]?.isLeftAlone == true)
        let workspaces = state.workspaces.map(\.members)

        let move = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(move.first == .restore(window: key(1), binding: terminal11, frame: terminalOnTheAW))
        #expect(!names(move, key(2)))
        #expect(state.windows[key(2)]?.display == macBook)

        let comeback = state.handle(.observed(observation(terminal11Frame: terminalOnTheAW, minimized: false)))

        expectInvariantsHold(state)
        #expect(
            comeback == [
                .restore(
                    window: key(2), binding: terminal12,
                    frame: mapped(terminal12Frame, from: macBookDisplay, to: externalDisplay))
            ])
        #expect(state.windows[key(2)]?.display == external)
        #expect(state.workspaces.map(\.members) == workspaces)
    }

    /// The states the swap is checked against the hotkey on.
    enum SwapSetup: CaseIterable, Sendable {
        case twoDisplays, showAll, namePrompt, threeDisplays
    }

    @Test(arguments: SwapSetup.allCases)
    func `swapping a display with its neighbour gives the same state and effects as the hotkey`(setup: SwapSetup) {
        let (state, hotkey, swap): (WorkspaceState, Event, Event) =
            switch setup {
            case .twoDisplays:
                (desk(), .moveShownWorkspace(.next), .swapShownWorkspaces(from: macBook, to: external))
            case .showAll:
                {
                    var state = deskWithHidden()
                    _ = state.handle(.showAll)
                    return (state, .moveShownWorkspace(.next), .swapShownWorkspaces(from: macBook, to: external))
                }()
            case .namePrompt:
                {
                    var state = desk()
                    _ = state.handle(.newWorkspace)
                    #expect(state.namePrompt != nil)
                    return (state, .moveShownWorkspace(.next), .swapShownWorkspaces(from: macBook, to: external))
                }()
            case .threeDisplays:
                (
                    threeDisplays(), .moveShownWorkspace(.previous),
                    .swapShownWorkspaces(from: macBook, to: rightDisplay.id)
                )
            }
        var (byHotkey, bySwap) = (state, state)

        let hotkeyEffects = byHotkey.handle(hotkey)
        let swapEffects = bySwap.handle(swap)

        expectInvariantsHold(byHotkey)
        expectInvariantsHold(bySwap)
        #expect(bySwap == byHotkey)
        #expect(swapEffects == hotkeyEffects)
        #expect(bySwap.desk.shown != state.desk.shown)
    }

    @Test
    func
        `swapping from the AW to the focused MacBook brings the AW's workspace there and focuses its front window`()
    {
        var state = desk()

        let effects = state.handle(.swapShownWorkspaces(from: external, to: macBook))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace2, external: workspace1])
        #expect(state.focusedDisplay == macBook)
        #expect(
            effects == [
                .restore(
                    window: key(2), binding: notes21,
                    frame: mapped(TwoDisplayDesk.notesFrame, from: externalDisplay, to: macBookDisplay)),
                .restore(
                    window: key(1), binding: terminal11,
                    frame: mapped(TwoDisplayDesk.terminalFrame, from: macBookDisplay, to: externalDisplay)),
                .focus(window: key(2), binding: notes21),
            ])
    }

    /// Fixture A lacks the plain main display, so its id names a display
    /// that is not connected.
    private static let gone = Fixtures.mainDisplay.id

    @Test(arguments: [
        (false, Fixtures.macBookID, Fixtures.macBookID),
        (false, Fixtures.macBookID, gone),
        (false, gone, Fixtures.externalID),
        (true, Fixtures.externalID, Fixtures.externalID),
    ])
    func `swapping a display with itself or with one that is not connected changes nothing`(
        lidClosed: Bool, source: DisplayID, destination: DisplayID
    ) {
        var state =
            lidClosed
            ? Fixtures.launchedState(
                displays: Fixtures.lidClosed,
                apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, TwoDisplayDesk.terminalFrame)])])
            : desk()
        let before = state

        let effects = state.handle(.swapShownWorkspaces(from: source, to: destination))

        expectInvariantsHold(state)
        #expect(state == before)
        #expect(effects == [])
    }
}
