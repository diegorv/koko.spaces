import CoreGraphics
import KokoCore
import Testing

/// `putFrontWindowInZone`, the event behind ⌃⌥⌘F1 to ⌃⌥⌘F9.
struct PutInZoneTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    /// Terminal's title bar.
    private let terminalTitleBar = CGPoint(x: 400, y: 70)
    /// The halves of the main display's visible frame.
    private let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    private let main = Fixtures.mainDisplay.id
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }

    /// Workspace 1 in Halves on the main display with Terminal's windows 11
    /// (key and member 1) and 12 (key and member 2), both free. The window
    /// `front` gets focus last, so it is the front window; nil leaves none.
    private func desk(front: UInt32? = 11) -> WorkspaceState {
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])
        ])
        if let front { _ = state.handle(.activated(pid: 501, focusedWindow: front)) }
        expectInvariantsHold(state)
        return state
    }

    private func placement(_ state: WorkspaceState, _ rawValue: Int, on display: DisplayID? = nil) -> Placement? {
        state.shownWorkspace(on: display ?? main)?.arrangements[state.currentConfiguration]?.placements[
            member(rawValue)]
    }

    private func zones(_ state: WorkspaceState, on display: DisplayID? = nil) throws -> [Zone] {
        try #require(
            state.shownWorkspace(on: display ?? main)?.arrangements[state.currentConfiguration]?.zoneLayout
        ).zones
    }

    private func template(_ name: String) throws -> Template {
        try #require(BuiltInTemplates.all.first { $0.name == name })
    }

    @Test
    func
        `⌃⌥⌘F2 puts the front window in zone 2: its placement is that zone on that display, it is restored to the zone's frame and focused`()
        throws
    {
        var state = desk()
        #expect(placement(state, 1) == .free(frame: terminalFrame, display: main))

        let effects = state.handle(.putFrontWindowInZone(2))

        expectInvariantsHold(state)
        #expect(placement(state, 1) == .zone(id: try zones(state)[1].id, display: main))
        #expect(state.windows[key(1)]?.visibility == .shown(frame: rightHalf))
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: rightHalf),
                .focus(window: key(1), binding: terminal11),
            ])
        #expect(state.shownWorkspace(on: main)?.lastFocused == member(1))
        #expect(state.focusHistory.first == member(1))
    }

    @Test func `the hotkey leaves the same placement and frame as a drop on that zone`() {
        var pressed = desk()
        var dropped = pressed

        _ = pressed.handle(.putFrontWindowInZone(1))
        let cursor = CGPoint(x: 300, y: 300)
        let frame = Frame(
            x: terminalFrame.x + cursor.x - terminalTitleBar.x, y: terminalFrame.y + cursor.y - terminalTitleBar.y,
            width: terminalFrame.width, height: terminalFrame.height)
        _ = dropped.handle(
            .pointer(.down(location: terminalTitleBar, window: Fixtures.listed(11, pid: 501, bounds: terminalFrame))))
        _ = dropped.handle(.pointer(.dragged(location: cursor, frame: frame)))
        let drop = dropped.handle(.pointer(.up(location: cursor, frame: frame)))

        expectInvariantsHold(pressed)
        expectInvariantsHold(dropped)
        #expect(drop == [.restore(window: key(1), binding: terminal11, frame: leftHalf)])
        #expect(pressed.workspaces.map(\.arrangements) == dropped.workspaces.map(\.arrangements))
        #expect(pressed.windows[key(1)]?.visibility == dropped.windows[key(1)]?.visibility)
        #expect(pressed.windows[key(1)]?.visibility == .shown(frame: leftHalf))
    }

    @Test func `after the hotkey the focus border outlines the window at the zone's frame`() {
        var state = desk()
        #expect(FocusBorderModel(state).frame == nil)

        _ = state.handle(.putFrontWindowInZone(1))

        expectInvariantsHold(state)
        #expect(FocusBorderModel(state).frame == leftHalf)
    }

    @Test func `a window put in a zone that holds another stacks there and ⌃⌥⌘C then goes to the other`() throws {
        var state = desk(front: 12)
        _ = state.handle(.putFrontWindowInZone(2))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)

        let effects = state.handle(.putFrontWindowInZone(2))

        expectInvariantsHold(state)
        let zone = try zones(state)[1].id
        #expect(placement(state, 1) == .zone(id: zone, display: main))
        #expect(placement(state, 2) == .zone(id: zone, display: main))
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: rightHalf),
                .focus(window: key(1), binding: terminal11),
            ])

        #expect(state.handle(.cycleZone) == [.focus(window: key(2), binding: terminal12)])
        expectInvariantsHold(state)
    }

    /// `desk(front:)` with window 12 put in zone 2, which is then marked
    /// vertical, and window 11 in front.
    private func accordionDesk() throws -> WorkspaceState {
        var state = desk(front: 12)
        _ = state.handle(.putFrontWindowInZone(2))
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.setAccordion(.vertical, zone: try zones(state)[1].id, on: main))
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.windows[key(2)]?.visibility == .shown(frame: rightHalf))
        return state
    }

    /// The right half with two windows offset vertically by 30 points.
    private func stacked(_ index: Int) -> Frame {
        Frame(
            x: rightHalf.x, y: rightHalf.y + 30 * Double(index), width: rightHalf.width,
            height: rightHalf.height - 30)
    }

    @Test
    func
        `⌃⌥⌘F2 into an accordion zone puts the window at its key's place, lays the other out at the new count and focuses last`()
        throws
    {
        var state = try accordionDesk()

        let effects = state.handle(.putFrontWindowInZone(2))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: stacked(0)),
                .restore(window: key(2), binding: terminal12, frame: stacked(1)),
                .focus(window: key(1), binding: terminal11),
            ])
    }

    @Test func `with zone 2 marked the hotkey leaves the same placement and frames as a drop on that zone`() throws {
        var pressed = try accordionDesk()
        var dropped = pressed

        _ = pressed.handle(.putFrontWindowInZone(2))
        let cursor = CGPoint(x: 1_100, y: 300)
        let frame = Frame(
            x: terminalFrame.x + cursor.x - terminalTitleBar.x, y: terminalFrame.y + cursor.y - terminalTitleBar.y,
            width: terminalFrame.width, height: terminalFrame.height)
        _ = dropped.handle(
            .pointer(.down(location: terminalTitleBar, window: Fixtures.listed(11, pid: 501, bounds: terminalFrame))))
        _ = dropped.handle(.pointer(.dragged(location: cursor, frame: frame)))
        let drop = dropped.handle(.pointer(.up(location: cursor, frame: frame)))

        expectInvariantsHold(pressed)
        expectInvariantsHold(dropped)
        #expect(
            drop == [
                .restore(window: key(1), binding: terminal11, frame: stacked(0)),
                .restore(window: key(2), binding: terminal12, frame: stacked(1)),
            ])
        #expect(pressed.workspaces.map(\.arrangements) == dropped.workspaces.map(\.arrangements))
        #expect(pressed.windows.mapValues(\.visibility) == dropped.windows.mapValues(\.visibility))
    }

    @Test func `zone n is the n-th zone of the layout, the number build mode draws`() throws {
        var state = desk()
        let visible = Fixtures.mainDisplay.visibleFrame.rect
        let zoneFrame = { (rect: ZoneRect) in Frame(ZoneGeometry.frame(for: rect.fraction, in: visible)) }
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.chooseTemplate(try template("Priority"), on: main))
        let overlay = ZoneOverlayModel(state)
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        let bottomRight = try zones(state)[2]
        #expect(bottomRight.rect == ZoneRect(0.6, 0.5, 0.4, 0.5))
        #expect(overlay.numbers[2] == 3)
        #expect(overlay.zones[2] == zoneFrame(bottomRight.rect))

        _ = state.handle(.putFrontWindowInZone(3))

        expectInvariantsHold(state)
        #expect(placement(state, 1) == .zone(id: bottomRight.id, display: main))
        #expect(state.windows[key(1)]?.visibility == .shown(frame: zoneFrame(bottomRight.rect)))

        // A resize of window 11's left edge moves the divider at 60 percent to 70.
        let start = zoneFrame(bottomRight.rect)
        let resized = zoneFrame(ZoneRect(0.7, 0.5, 0.3, 0.5))
        let corner = CGPoint(x: resized.x + 1, y: resized.center.y)
        _ = state.handle(
            .pointer(
                .down(
                    location: CGPoint(x: start.x + 1, y: start.center.y),
                    window: Fixtures.listed(11, pid: 501, bounds: start))))
        _ = state.handle(.pointer(.dragged(location: corner, frame: resized)))
        _ = state.handle(.pointer(.up(location: corner, frame: resized)))
        expectInvariantsHold(state)
        let moved = try zones(state)[2]
        #expect(moved.id == bottomRight.id)
        #expect(moved.rect != bottomRight.rect)
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))

        let effects = state.handle(.putFrontWindowInZone(3))

        expectInvariantsHold(state)
        #expect(placement(state, 2) == .zone(id: bottomRight.id, display: main))
        #expect(
            effects == [
                .restore(window: key(2), binding: terminal12, frame: zoneFrame(moved.rect)),
                .focus(window: key(2), binding: terminal12),
            ])
    }

    @Test func `with no zone n the HUD says No zone n and nothing changes`() {
        var halves = desk()
        let halvesBefore = halves
        #expect(halves.handle(.putFrontWindowInZone(3)) == [.announce("No zone 3")])
        #expect(halves == halvesBefore)

        var noLayout = desk()
        let configuration = noLayout.currentConfiguration
        noLayout.workspaces[0].arrangements[configuration]?.zoneLayout = nil
        expectInvariantsHold(noLayout)
        let noLayoutBefore = noLayout
        #expect(noLayout.handle(.putFrontWindowInZone(1)) == [.announce("No zone 1")])
        #expect(noLayout == noLayoutBefore)

        var noFront = desk(front: nil)
        let noFrontBefore = noFront
        #expect(noFront.handle(.putFrontWindowInZone(3)) == [.announce("No zone 3")])
        #expect(noFront == noFrontBefore)
    }

    @Test func `with no front window, a front window left alone, or during show all, nothing changes`() {
        let noFront = desk(front: nil)
        var leftAlone = desk()
        leftAlone.windows[key(1)]?.isLeftAlone = true
        var showingAll = desk()
        _ = showingAll.handle(.showAll)
        #expect(showingAll.desk.view == .showingAll)

        for var state in [noFront, leftAlone, showingAll] {
            expectInvariantsHold(state)
            let before = state
            #expect(state.handle(.putFrontWindowInZone(1)) == [])
            #expect(state == before)
        }
        // During show all no HUD shows either, even for a zone the layout lacks.
        #expect(showingAll.handle(.putFrontWindowInZone(9)) == [])
    }

    @Test func `before the first launch nothing changes`() {
        var unlaunched = WorkspaceState()

        #expect(unlaunched.handle(.putFrontWindowInZone(1)) == [])
        #expect(unlaunched == WorkspaceState())
    }

    @Test func `in build mode the hotkey snaps as in the normal view`() throws {
        var state = desk()
        _ = state.handle(.setBuildMode(true))
        #expect(state.desk.view == .building)

        let effects = state.handle(.putFrontWindowInZone(2))

        expectInvariantsHold(state)
        #expect(placement(state, 1) == .zone(id: try zones(state)[1].id, display: main))
        #expect(
            effects == [
                .restore(window: key(1), binding: terminal11, frame: rightHalf),
                .focus(window: key(1), binding: terminal11),
            ])
    }

    /// Arrangement A: Terminal's window 11 (key 1) on the MacBook in
    /// Workspace 1 and Notes' window 21 (key 2) on the AW2724HF in
    /// Workspace 2, both free, 11 and then 21 focused.
    @Test
    func
        `on fixture A with focus on the AW2724HF, F1 puts the AW's front window in zone 1 of the AW's visible frame and leaves the MacBook alone`()
        throws
    {
        let onTheExternal = Frame(x: -142, y: -950, width: 960, height: 630)
        let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)]),
                Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, onTheExternal)]),
            ])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == Fixtures.externalID)
        let macBookWorkspace = state.workspaces[0]
        let external = Fixtures.arrangementA[1].visibleFrame
        let externalLeft = Frame(x: external.x, y: external.y, width: external.width / 2, height: external.height)

        let effects = state.handle(.putFrontWindowInZone(1))

        expectInvariantsHold(state)
        #expect(
            placement(state, 2, on: Fixtures.externalID)
                == .zone(id: try zones(state, on: Fixtures.externalID)[0].id, display: Fixtures.externalID))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: externalLeft))
        #expect(external.rect.contains(externalLeft.rect))
        #expect(
            effects == [
                .restore(window: key(2), binding: notes21, frame: externalLeft),
                .focus(window: key(2), binding: notes21),
            ])
        #expect(state.workspaces[0] == macBookWorkspace)

        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        #expect(state.focusedDisplay == Fixtures.macBookID)
        let macBook = Fixtures.arrangementA[0].visibleFrame
        let macBookLeft = Frame(x: macBook.x, y: macBook.y, width: macBook.width / 2, height: macBook.height)

        let back = state.handle(.putFrontWindowInZone(1))

        expectInvariantsHold(state)
        #expect(
            placement(state, 1, on: Fixtures.macBookID)
                == .zone(id: try zones(state, on: Fixtures.macBookID)[0].id, display: Fixtures.macBookID))
        #expect(
            back == [
                .restore(window: key(1), binding: terminal11, frame: macBookLeft),
                .focus(window: key(1), binding: terminal11),
            ])
    }

    // MARK: putWindowInZone

    @Test(arguments: [false, true])
    func `putWindowInZone snaps a window that is not in front, seats its app only with seats, and focuses nothing`(
        seats: Bool
    ) throws {
        var state = desk(front: 11)
        let before = state
        var pressed = desk(front: 12)
        _ = pressed.handle(.putFrontWindowInZone(2, seats: seats))

        let effects = state.handle(.putWindowInZone(key(2), zone: 2, seats: seats))

        expectInvariantsHold(state)
        let zone = try zones(state)[1].id
        #expect(effects == [.restore(window: key(2), binding: terminal12, frame: rightHalf)])
        #expect(placement(state, 2) == .zone(id: zone, display: main))
        #expect(state.workspaces.map(\.arrangements) == pressed.workspaces.map(\.arrangements))
        #expect(
            state.shownWorkspace(on: main)?.arrangements[state.currentConfiguration]?.seats
                == (seats ? [zone: [BundleID(rawValue: "com.apple.Terminal")]] : [:]))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: rightHalf))
        #expect(state.shownWorkspace(on: main)?.lastFocused == member(1))
        #expect(state.focusHistory == before.focusHistory)
        #expect(state.focusedDisplay == before.focusedDisplay)
    }

    enum LeftAsItIs: CaseIterable {
        case leftAlone, unknownKey, hiddenWorkspace, showingAll
    }

    @Test(arguments: LeftAsItIs.allCases)
    func `putWindowInZone leaves a left-alone window, a hidden workspace's window and show all alone`(
        _ situation: LeftAsItIs
    ) {
        var state = desk()
        var key = key(2)
        switch situation {
        case .leftAlone: state.windows[key]?.isLeftAlone = true
        case .unknownKey: key = WindowKey(rawValue: 9)
        case .hiddenWorkspace:
            _ = state.handle(.newWorkspace)
            if let prompt = state.namePrompt { _ = state.handle(.rename(prompt, to: "")) }
            _ = state.handle(.setBuildMode(false))
            _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))
            _ = state.handle(.activated(pid: 501, focusedWindow: 12))
            _ = state.handle(.sendFrontWindow(toNumber: 2))
            #expect(state.windows[key]?.visibility == .parked(lastShown: vimFrame))
        case .showingAll: _ = state.handle(.showAll)
        }
        expectInvariantsHold(state)
        let before = state

        #expect(state.handle(.putWindowInZone(key, zone: 1)) == [])
        #expect(state == before)
    }

    @Test
    func
        `putWindowInZone on fixture A snaps a window of the AW's workspace into the AW's zone while focus stays on the MacBook`()
        throws
    {
        let onTheExternal = Frame(x: -142, y: -950, width: 960, height: 630)
        let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)]),
                Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, onTheExternal)]),
            ])
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == Fixtures.macBookID)
        let before = state
        let external = Fixtures.arrangementA[1].visibleFrame
        let externalLeft = Frame(x: external.x, y: external.y, width: external.width / 2, height: external.height)

        let effects = state.handle(.putWindowInZone(key(2), zone: 1))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key(2), binding: notes21, frame: externalLeft)])
        #expect(
            placement(state, 2, on: Fixtures.externalID)
                == .zone(id: try zones(state, on: Fixtures.externalID)[0].id, display: Fixtures.externalID))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: externalLeft))
        #expect(state.focusedDisplay == Fixtures.macBookID)
        #expect(state.focusHistory == before.focusHistory)
        #expect(state.workspaces[0] == before.workspaces[0])
    }

    @Test func `putWindowInZone past the layout says No zone n`() {
        var state = desk()
        let before = state

        #expect(state.handle(.putWindowInZone(key(2), zone: 3)) == [.announce("No zone 3")])
        #expect(state == before)
    }
}
