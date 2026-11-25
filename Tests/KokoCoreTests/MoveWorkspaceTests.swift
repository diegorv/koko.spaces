import CoreGraphics
import KokoCore
import Testing

/// `moveWorkspaceToDisplay`, the body of `koko move-workspace` and of
/// ⌃⌥⌘⇧→ and ⌃⌥⌘⇧← (`moveShownWorkspace`): the workspace goes to the other
/// display, the one shown there is hidden, and the display it left shows a
/// hidden workspace that prefers it, else an empty one, else a new one. And
/// `swapShownWorkspaces`, `koko swap`'s body: two displays swap their shown
/// workspaces, each free frame mapped onto the other display.
struct MoveWorkspaceTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    private let workspace4 = WorkspaceID(rawValue: 4)
    private let workspace5 = WorkspaceID(rawValue: 5)
    private let workspace6 = WorkspaceID(rawValue: 6)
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

    /// Fixture A lacks the plain main display, so its id names a display
    /// that is not connected.
    private static let gone = Fixtures.mainDisplay.id

    /// Arrangement A with the names macOS gives the two displays, so an
    /// announce names them.
    private static let namedA = Fixtures.arrangementA.map { display in
        var display = display
        display.name = display.isMain ? "Built-in Retina Display" : "AW2724HF"
        return display
    }

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    /// The key of the tracked window with that window id.
    private func key(ofWindow windowID: UInt32, in state: WorkspaceState) -> WindowKey {
        state.windows.values.first { $0.binding.windowID == windowID }?.key ?? WindowKey(rawValue: 0)
    }

    /// The frame `key` is shown at, nil when it is parked or not tracked.
    private func shownFrame(_ key: WindowKey, in state: WorkspaceState) -> Frame? {
        if case .shown(let frame)? = state.windows[key]?.visibility { frame } else { nil }
    }

    /// Whether no display of `state` shows `workspace`.
    private func isHidden(_ workspace: WorkspaceID, in state: WorkspaceState) -> Bool {
        !state.desk.shown.values.contains(workspace)
    }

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

    /// The owner's desk of 2026-11-24 on `namedA`, with no preferred
    /// display: the MacBook shows Workspace 3 (Terminal's window 11,
    /// focused), the AW shows Workspace 1 (Mail's window 31), and hidden are
    /// Workspace 2 (Notes' window 21), Workspace 4 (Safari's window 41) and,
    /// from 5 up, `emptyHidden` empty workspaces. With `oneIsEmpty`, Mail's
    /// window is in Workspace 4 too, so the AW's Workspace 1 is empty.
    private func ownerDesk(emptyHidden: Int = 1, oneIsEmpty: Bool = false) -> WorkspaceState {
        let apps = [
            Fixtures.app(pid: 501, windows: [Fixtures.window(11, TwoDisplayDesk.terminalFrame)]),
            Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: [Fixtures.window(31, mailFrame)]),
            Fixtures.app(
                pid: 504, bundleID: "com.apple.Safari",
                windows: [Fixtures.window(41, Frame(x: 500, y: 300, width: 600, height: 400))]),
            Fixtures.app(
                pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, TwoDisplayDesk.notesFrame)]),
        ]
        var state = Fixtures.launchedState(displays: Self.namedA, apps: apps)
        _ = state.handle(.swapShownWorkspaces(from: macBook, to: external))
        _ = state.handle(.createWorkspace(name: nil, display: macBook))
        _ = state.handle(.sendWindow(key(ofWindow: 11, in: state), to: workspace3))
        _ = state.handle(.createWorkspace(name: nil, display: macBook))
        _ = state.handle(.sendWindow(key(ofWindow: 41, in: state), to: workspace4))
        if oneIsEmpty { _ = state.handle(.sendWindow(key(ofWindow: 31, in: state), to: workspace4)) }
        for _ in 0..<emptyHidden { _ = state.handle(.createWorkspace(name: nil, display: macBook)) }
        _ = state.handle(.switchTo(workspace3, display: macBook))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace1])
        #expect(state.focusedDisplay == macBook)
        #expect(state.workspaces.map(\.number) == (1...(4 + emptyHidden)).map { $0 })
        #expect(
            state.workspaces.filter(\.members.isEmpty).map(\.id.rawValue) == (oneIsEmpty ? [1] : [])
                + (5..<(5 + emptyHidden)))
        return state
    }

    /// `state` with `preferences` as its preferred displays, by workspace number.
    private func preferring(_ preferences: [Int: DisplayID], _ state: WorkspaceState) -> WorkspaceState {
        var state = state
        _ = state.handle(.appRulesChanged(rules: [], preferredDisplays: preferences))
        return state
    }

    // MARK: The move

    @Test
    func
        `moving 3 to the AW hides 1 there, gives the MacBook the empty hidden 5, focuses 3's front window on the AW and announces what the MacBook shows`()
    {
        var state = ownerDesk()
        let before = state
        let (terminal, mail) = (key(ofWindow: 11, in: state), key(ofWindow: 31, in: state))
        let mailBefore = shownFrame(mail, in: state)

        let effects = state.handle(.moveWorkspaceToDisplay(from: macBook, to: external))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace5, external: workspace3])
        #expect(state.desk.previous[external] == workspace1)
        #expect(state.desk.previous[macBook] == before.desk.previous[macBook])
        #expect(state.desk.returning == before.desk.returning)
        #expect(state.focusedDisplay == external)
        #expect(state.workspaces.map(\.id) == before.workspaces.map(\.id))
        #expect(state.windows[mail]?.visibility == mailBefore.map { .parked(lastShown: $0) })
        let terminalOnTheAW = shownFrame(terminal, in: state)
        #expect(terminalOnTheAW.map { externalDisplay.frame.rect.contains($0.center) } == true)
        #expect(
            effects == [
                .restore(
                    window: terminal, binding: terminal11,
                    frame: terminalOnTheAW ?? .init(x: 0, y: 0, width: 0, height: 0)),
                .park(
                    window: mail, binding: mail31,
                    position: TwoDisplayDesk.parkPoint(
                        on: externalDisplay, app: "com.apple.mail", width: mailBefore?.width ?? 0)),
                .focus(window: terminal, binding: terminal11),
                .announce("Built-in Retina Display now shows Workspace 5"),
            ])

        _ = state.handle(.switchToPrevious)

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace5, external: workspace1])
    }

    @Test(arguments: [([2], 2), ([2, 4], 2), ([4], 4)])
    func `a hidden workspace that prefers the MacBook fills it, the lowest-numbered first`(
        preferring numbers: [Int], shown: Int
    ) {
        var state = preferring(
            Dictionary(uniqueKeysWithValues: numbers.map { ($0, macBook) }), ownerDesk())

        let effects = state.handle(.moveWorkspaceToDisplay(from: macBook, to: external))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: WorkspaceID(rawValue: shown), external: workspace3])
        #expect(effects.last == .announce("Built-in Retina Display now shows Workspace \(shown)"))
    }

    @Test func `the workspace the move hides is never what fills the MacBook, even when it prefers the MacBook`() {
        var state = preferring([1: macBook], ownerDesk())

        _ = state.handle(.moveWorkspaceToDisplay(from: macBook, to: external))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace5, external: workspace3])
        #expect(isHidden(workspace1, in: state))
    }

    @Test func `an empty workspace 1 the move hides is not picked though it is the lowest empty one, 5 is`() {
        var state = ownerDesk(oneIsEmpty: true)

        _ = state.handle(.moveWorkspaceToDisplay(from: macBook, to: external))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace5, external: workspace3])
    }

    @Test(arguments: [
        (Fixtures.externalID, nil as Int?),
        (gone, 6),
    ])
    func
        `an empty hidden workspace that prefers the other connected display is not picked, and one that prefers a display not connected is`(
            sixPrefers: DisplayID, picked: Int?
        )
    {
        var state = preferring([5: external, 6: sixPrefers], ownerDesk(emptyHidden: 2))
        let count = state.workspaces.count

        let effects = state.handle(.moveWorkspaceToDisplay(from: macBook, to: external))

        expectInvariantsHold(state)
        let shown = picked ?? 7
        #expect(state.desk.shown == [macBook: WorkspaceID(rawValue: shown), external: workspace3])
        #expect(state.workspaces.count == count + (picked == nil ? 1 : 0))
        #expect(
            effects.last
                == .announce("Built-in Retina Display now shows Workspace \(shown)" + (picked == nil ? " (new)" : "")))
    }

    @Test
    func `with no empty hidden workspace the MacBook gets a new one with the lowest free number and no name prompt`()
        throws
    {
        var state = ownerDesk(emptyHidden: 0)

        let effects = state.handle(.moveWorkspaceToDisplay(from: macBook, to: external))

        expectInvariantsHold(state)
        let minted = try #require(state.workspaces.last)
        #expect(minted.number == 5)
        #expect(minted.name == "Workspace 5")
        #expect(minted.members.isEmpty)
        #expect(state.desk.shown == [macBook: minted.id, external: workspace3])
        #expect(state.namePrompt == nil)
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
        #expect(effects.last == .announce("Built-in Retina Display now shows Workspace 5 (new)"))
    }

    @Test func `with all nine numbers taken the new workspace is the unnumbered Workspace 10`() throws {
        let preferences = Dictionary(uniqueKeysWithValues: (5...9).map { ($0, Fixtures.externalID) })
        var state = preferring(preferences, ownerDesk(emptyHidden: 5))

        let effects = state.handle(.moveWorkspaceToDisplay(from: macBook, to: external))

        expectInvariantsHold(state)
        let minted = try #require(state.workspaces.last)
        #expect(minted.number == nil)
        #expect(minted.name == "Workspace 10")
        #expect(state.desk.shown == [macBook: minted.id, external: workspace3])
        #expect(effects.last == .announce("Built-in Retina Display now shows Workspace 10 (new)"))
    }

    @Test
    func
        `a move there and back is no undo, the AW gets a new workspace 6 and ⌃⌥⌘B on the AW brings the first move's hidden 1 back`()
    {
        var state = ownerDesk()

        _ = state.handle(.moveWorkspaceToDisplay(from: macBook, to: external))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace5, external: workspace3])
        #expect(state.desk.previous[external] == workspace1)

        let back = state.handle(.moveWorkspaceToDisplay(from: external, to: macBook))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace6])
        #expect(state.desk.previous[macBook] == workspace5)
        #expect(state.desk.previous[external] == workspace1)
        #expect(state.workspaces.first { $0.id == workspace6 }?.number == 6)
        #expect(back.last == .announce("AW2724HF now shows Workspace 6 (new)"))

        TwoDisplayDesk.focus(external, in: &state)
        #expect(state.focusedDisplay == external)
        _ = state.handle(.switchToPrevious)

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace1])
    }

    @Test func `moving an empty workspace to the AW activates koko, focuses no window and focuses the AW`() {
        var state = ownerDesk()
        _ = state.handle(.switchTo(workspace5, display: macBook))
        #expect(state.desk.shown == [macBook: workspace5, external: workspace1])

        let effects = state.handle(.moveWorkspaceToDisplay(from: macBook, to: external))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace6, external: workspace5])
        #expect(state.focusedDisplay == external)
        #expect(effects.dropLast().last == .activateKoko)
        #expect(!effects.contains { if case .focus = $0 { true } else { false } })
        #expect(effects.last == .announce("Built-in Retina Display now shows Workspace 6 (new)"))
    }

    @Test(arguments: [
        (false, Fixtures.macBookID, Fixtures.macBookID),
        (false, Fixtures.macBookID, gone),
        (false, gone, Fixtures.externalID),
        (true, Fixtures.externalID, Fixtures.externalID),
    ])
    func `moving to the same display, or from or to one that is not connected, changes nothing`(
        lidClosed: Bool, source: DisplayID, destination: DisplayID
    ) {
        var state =
            lidClosed
            ? Fixtures.launchedState(
                displays: Fixtures.lidClosed,
                apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, TwoDisplayDesk.terminalFrame)])])
            : ownerDesk()
        let before = state

        let effects = state.handle(.moveWorkspaceToDisplay(from: source, to: destination))

        expectInvariantsHold(state)
        #expect(state == before)
        #expect(effects == [])
    }

    @Test func `from show all a move ends it and parks the hidden workspaces' windows`() {
        var state = deskWithHidden()
        _ = state.handle(.showAll)
        #expect(state.windows[key(3)]?.visibility == .shown(frame: mailFrame))
        let notesBefore = shownFrame(key(2), in: state)

        let effects = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(state.desk.shown == [macBook: WorkspaceID(rawValue: 4), external: workspace1])
        #expect(state.windows[key(3)]?.visibility == .parked(lastShown: mailFrame))
        #expect(state.windows[key(2)]?.visibility == notesBefore.map { .parked(lastShown: $0) })
        #expect(effects.contains { if case .park(let window, _, _) = $0 { window == key(3) } else { false } })
        #expect(effects.dropLast(2).last == .focus(window: key(1), binding: terminal11))
        #expect(effects.last == .announce("Show all ended"))
    }

    @Test
    func
        `moving 1 to the MacBook with the name prompt open there ends the prompt and build mode, the new workspace keeps its name and is hidden, and the AW gets its pick`()
    {
        var state = ownerDesk()
        _ = state.handle(.newWorkspace)
        #expect(state.desk.shown[macBook] == workspace6)
        #expect(state.namePrompt == workspace6)
        #expect(state.desk.buildDisplay == macBook)

        _ = state.handle(.moveWorkspaceToDisplay(from: external, to: macBook))

        expectInvariantsHold(state)
        #expect(state.namePrompt == nil)
        #expect(state.desk.buildDisplay == nil)
        #expect(state.desk.view == .normal)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace5])
        #expect(state.desk.previous[macBook] == workspace6)
        #expect(isHidden(workspace6, in: state))
        #expect(state.workspaces.first { $0.id == workspace6 }?.name == "Workspace 6")
    }

    /// On two displays a move or swap always changes the build display; a
    /// third display is needed for one that does not.
    @Test(arguments: ["move", "swap", "move with the name prompt", "swap with the name prompt"])
    func `a move or swap between the AW and a third display leaves build mode on the MacBook and its name prompt`(
        how: String
    ) {
        var state = threeDisplays()
        _ = state.handle(how.hasSuffix("name prompt") ? .newWorkspace : .setBuildMode(true))
        let before = state
        #expect(state.desk.buildDisplay == macBook)

        let event: Event =
            how.hasPrefix("move")
            ? .moveWorkspaceToDisplay(from: external, to: rightDisplay.id)
            : .swapShownWorkspaces(from: external, to: rightDisplay.id)
        _ = state.handle(event)

        expectInvariantsHold(state)
        #expect(state.desk.shown[rightDisplay.id] == before.desk.shown[external])
        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == macBook)
        #expect(state.namePrompt == before.namePrompt)
        #expect(state.desk.shown[macBook] == before.desk.shown[macBook])
    }

    @Test
    func `a move sets the destination's previous and leaves the source's previous and returning alone`() {
        var state = deskWithHidden()
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        _ = state.handle(.switchTo(workspace3))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace3])
        #expect(state.desk.previous == [macBook: workspace3, external: workspace2])
        let returning = state.desk.returning

        _ = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace4, external: workspace1])
        #expect(state.desk.previous == [macBook: workspace3, external: workspace3])
        #expect(state.desk.returning == returning)

        _ = state.handle(.switchToPrevious)

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace4, external: workspace3])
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

        let move = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace1])
        #expect(move.first == .restore(window: key(1), binding: terminal11, frame: terminalOnTheAW))
        #expect(!names(move, key(2)))
        #expect(state.windows[key(2)]?.display == macBook)
        let workspaces = state.workspaces.map(\.members)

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
    func
        `with three displays, ⌃⌥⌘⇧→ moves the MacBook's workspace to the AW and ⌃⌥⌘⇧← to the right display, and the display left out is untouched`()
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
        let minted = WorkspaceID(rawValue: 4)
        #expect(next.desk.shown == [macBook: minted, external: onMacBook, rightDisplay.id: onRight])
        #expect(isHidden(onAW, in: next))
        #expect(!names(nextEffects, key(3)))
        #expect(next.focusedDisplay == external)
        #expect(previous.desk.shown == [macBook: minted, external: onAW, rightDisplay.id: onMacBook])
        #expect(isHidden(onRight, in: previous))
        #expect(!names(previousEffects, key(2)))
        #expect(previous.focusedDisplay == rightDisplay.id)
        #expect(previousEffects.dropLast().last == .focus(window: key(1), binding: terminal11))
    }

    @Test
    func
        `with three displays, a hidden empty workspace that prefers the third display is not picked for the MacBook, and a move to the third display works`()
    {
        var state = threeDisplays()
        _ = state.handle(.createWorkspace(name: nil, display: macBook))
        _ = state.handle(.switchTo(workspace1, display: macBook))
        _ = state.handle(.appRulesChanged(rules: [], preferredDisplays: [4: rightDisplay.id]))
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2, rightDisplay.id: workspace3])

        let effects = state.handle(.moveWorkspaceToDisplay(from: macBook, to: external))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace5, external: workspace1, rightDisplay.id: workspace3])
        #expect(!names(effects, key(3)))

        let toTheRight = state.handle(.moveWorkspaceToDisplay(from: external, to: rightDisplay.id))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace5, external: workspace6, rightDisplay.id: workspace1])
        #expect(state.desk.previous[rightDisplay.id] == workspace3)
        #expect(state.focusedDisplay == rightDisplay.id)
        #expect(toTheRight.dropLast().last == .focus(window: key(1), binding: terminal11))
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

    // MARK: The hotkey

    @Test
    func
        `with focus on the AW, ⌃⌥⌘⇧→ moves the AW's workspace to the MacBook and announces the AW by its key when it has no name`()
    {
        var state = desk()
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        #expect(state.focusedDisplay == external)

        let effects = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace2, external: workspace3])
        #expect(isHidden(workspace1, in: state))
        #expect(state.focusedDisplay == macBook)
        #expect(effects.dropLast().last == .focus(window: key(2), binding: notes21))
        #expect(effects.last == .announce("\(external.key) now shows Workspace 3 (new)"))
    }

    @Test func `in fixture B, ⌃⌥⌘⇧→ from the AW moves its workspace to the MacBook and hides the MacBook's`() {
        let awFrame = Frame(x: 100, y: 100, width: 600, height: 400)
        let macBookFrame = Frame(x: 400, y: 1200, width: 600, height: 400)
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementB,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, awFrame)]),
                Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, macBookFrame)]),
            ])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        let (aw, mb) = (Fixtures.arrangementB[0], Fixtures.arrangementB[1])
        #expect(state.desk.shown == [aw.id: workspace1, mb.id: workspace2])

        let effects = state.handle(.moveShownWorkspace(.next))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [aw.id: workspace3, mb.id: workspace1])
        #expect(state.desk.previous[mb.id] == workspace2)
        #expect(state.focusedDisplay == mb.id)
        let notesPark = ParkingGeometry.parkPoint(
            in: mb.visibleFrame, of: mb.frame,
            corner: ParkingGeometry.corner(for: mb.frame, among: Fixtures.arrangementB.map(\.frame)),
            app: BundleID(rawValue: "com.apple.Notes"), width: macBookFrame.width)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: mapped(awFrame, from: aw, to: mb)),
                .park(window: key(2), binding: notes21, position: notesPark),
                .focus(window: key(1), binding: terminal11),
                .announce("\(aw.id.key) now shows Workspace 3 (new)"),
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

    /// The states the move is checked against the hotkey on.
    enum MoveSetup: CaseIterable, Sendable {
        case twoDisplays, showAll, namePrompt, threeDisplays
    }

    @Test(arguments: MoveSetup.allCases)
    func `⌃⌥⌘⇧→ and ⌃⌥⌘⇧← give the same state and effects as a move to the next or previous display`(
        setup: MoveSetup
    ) {
        let (state, hotkey, move): (WorkspaceState, Event, Event) =
            switch setup {
            case .twoDisplays:
                (desk(), .moveShownWorkspace(.next), .moveWorkspaceToDisplay(from: macBook, to: external))
            case .showAll:
                {
                    var state = deskWithHidden()
                    _ = state.handle(.showAll)
                    return (state, .moveShownWorkspace(.next), .moveWorkspaceToDisplay(from: macBook, to: external))
                }()
            case .namePrompt:
                {
                    var state = desk()
                    _ = state.handle(.newWorkspace)
                    #expect(state.namePrompt != nil)
                    return (state, .moveShownWorkspace(.next), .moveWorkspaceToDisplay(from: macBook, to: external))
                }()
            case .threeDisplays:
                (
                    threeDisplays(), .moveShownWorkspace(.previous),
                    .moveWorkspaceToDisplay(from: macBook, to: rightDisplay.id)
                )
            }
        var (byHotkey, byMove) = (state, state)

        let hotkeyEffects = byHotkey.handle(hotkey)
        let moveEffects = byMove.handle(move)

        expectInvariantsHold(byHotkey)
        expectInvariantsHold(byMove)
        #expect(byMove == byHotkey)
        #expect(moveEffects == hotkeyEffects)
        #expect(byMove.desk.shown != state.desk.shown)
    }

    // MARK: The swap

    @Test
    func
        `swapping the MacBook with the AW maps each free frame onto the other display and focuses the moved window there`()
    {
        var state = desk()

        let effects = state.handle(.swapShownWorkspaces(from: macBook, to: external))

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

    @Test func `a second swap puts each workspace back and every window at exactly its frame before the first`() {
        var state = desk()
        _ = state.handle(.swapShownWorkspaces(from: macBook, to: external))
        expectInvariantsHold(state)

        let effects = state.handle(.swapShownWorkspaces(from: external, to: macBook))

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

        let there = state.handle(.swapShownWorkspaces(from: macBook, to: external))

        expectInvariantsHold(state)
        #expect(
            there == [
                .restore(window: key(1), binding: terminal11, frame: Frame(x: aw.x, y: aw.y, width: 960, height: 1050)),
                .restore(
                    window: key(2), binding: terminal12, frame: Frame(x: aw.x + 960, y: aw.y, width: 960, height: 1050)),
                .focus(window: key(2), binding: terminal12),
            ])
        #expect(state.workspaces.map(\.arrangements) == arrangements)

        let back = state.handle(.swapShownWorkspaces(from: external, to: macBook))

        expectInvariantsHold(state)
        #expect(
            back == [
                .restore(window: key(1), binding: terminal11, frame: Frame(x: mb.x, y: mb.y, width: 735, height: 857)),
                .restore(window: key(2), binding: terminal12, frame: Frame(x: 735, y: mb.y, width: 735, height: 857)),
                .focus(window: key(2), binding: terminal12),
            ])
        #expect(state.workspaces.map(\.arrangements) == arrangements)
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
        `in fixture B with the bar, a free window wider than the MacBook holds, reported clamped there, comes back at its frame after a swap there and back, three times`()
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
            let there = state.handle(.swapShownWorkspaces(from: aw.id, to: mb.id))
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

            let back = state.handle(.swapShownWorkspaces(from: mb.id, to: aw.id))

            expectInvariantsHold(state)
            #expect(
                back == [
                    .restore(window: key(1), binding: terminal11, frame: wide),
                    .focus(window: key(1), binding: terminal11),
                ], "trip \(trip)")
            _ = state.handle(observed(wide))
        }
    }

    @Test
    func `a free window the user resizes on the MacBook after a swap comes back at that size mapped onto the AW`() {
        var (state, wide) = wideWindowOnTheAW()
        let (aw, mb) = (Self.barredB[0], Self.barredB[1])
        let onTheMacBook = mapped(wide, from: aw, to: mb)
        _ = state.handle(.swapShownWorkspaces(from: aw.id, to: mb.id))
        _ = state.handle(observed(onTheMacBook))
        let corner = CGPoint(x: onTheMacBook.x + onTheMacBook.width, y: onTheMacBook.y + onTheMacBook.height)
        let resized = Frame(x: onTheMacBook.x, y: onTheMacBook.y, width: 1000, height: 600)
        _ = state.handle(
            .pointer(.down(location: corner, window: Fixtures.listed(11, pid: 501, bounds: onTheMacBook))))
        _ = state.handle(.pointer(.dragged(location: CGPoint(x: 1242, y: 1767), frame: resized)))
        _ = state.handle(.pointer(.up(location: CGPoint(x: 1242, y: 1767), frame: resized)))
        expectInvariantsHold(state)

        let back = state.handle(.swapShownWorkspaces(from: mb.id, to: aw.id))

        expectInvariantsHold(state)
        #expect(
            back == [
                .restore(window: key(1), binding: terminal11, frame: mapped(resized, from: mb, to: aw)),
                .focus(window: key(1), binding: terminal11),
            ])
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
