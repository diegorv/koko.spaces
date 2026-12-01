import CoreGraphics
import KokoCore
import Testing

/// No tracked window sits over the bar (MVP 03 Issue 24): with
/// `barTopInset` 54, the owner's arrangement A, each display's visible frame
/// cut by the inset as `LiveDisplayProvider` cuts it.
struct BelowTheBarTests {
    static let inset = 54.0
    static let barred = Fixtures.arrangementA.map { display in
        var display = display
        display.visibleFrame = display.visibleFrame.insetTop(by: inset)
        display.barTopInset = inset
        return display
    }
    static var macBook: Display { barred[0] }
    static var external: Display { barred[1] }

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let key1 = WindowKey(rawValue: 1)
    private let member1 = MemberID(rawValue: 1)

    private func terminal(_ frame: Frame, isMinimized: Bool = false, isFullscreen: Bool = false) -> ObservedApp {
        Fixtures.app(
            pid: 501, windows: [Fixtures.window(11, frame, isMinimized: isMinimized, isFullscreen: isFullscreen)])
    }

    private func placement(_ state: WorkspaceState, _ member: MemberID) -> Placement? {
        state.workspaces.lazy.compactMap { $0.arrangements[state.currentConfiguration]?.placements[member] }.first
    }

    /// One display of arrangement A, with the top of macOS's visible frame
    /// there (under the menu bar, over the bar band) and an x on it.
    struct OnDisplay: Sendable, CustomTestStringConvertible {
        let name: String
        let display: Display
        let x: Double
        var macOSVisibleTop: Double { display.visibleFrame.y - BelowTheBarTests.inset }
        var testDescription: String { name }
    }

    static let onEachDisplay = [
        OnDisplay(name: "MacBook", display: macBook, x: 100),
        OnDisplay(name: "AW2724HF", display: external, x: -142),
    ]

    @Test(arguments: onEachDisplay)
    func `a new window under the menu bar is moved below the bar, keeping its x and width, and only once`(
        on: OnDisplay
    ) {
        var state = Fixtures.launchedState(displays: Self.barred)
        let opened = Frame(x: on.x, y: on.macOSVisibleTop, width: 800, height: 500)
        let moved = Frame(x: on.x, y: on.display.visibleFrame.y, width: 800, height: 500)

        let effects = state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(opened)])))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key1, binding: terminal11, frame: moved)])
        #expect(state.windows[key1]?.visibility == .shown(frame: moved))
        #expect(state.windows[key1]?.display == on.display.id)
        #expect(placement(state, member1) == .free(frame: moved, display: on.display.id))

        // Seen where koko moved it, it stays.
        #expect(state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(moved)]))) == [])
        expectInvariantsHold(state)
    }

    @Test func `a window its app moves back over the bar is not moved again, so koko and the app do not fight`() {
        var state = Fixtures.launchedState(displays: Self.barred)
        let opened = Frame(x: 100, y: 33, width: 800, height: 500)
        _ = state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(opened)])))

        let refused = state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(opened)])))

        expectInvariantsHold(state)
        #expect(refused == [])
        #expect(state.windows[key1]?.visibility == .shown(frame: opened))

        // Moved again by something else to a new frame over the bar, it is moved once more.
        let elsewhere = Frame(x: 300, y: 40, width: 800, height: 500)
        let effects = state.handle(
            .observed(Fixtures.observation(displays: Self.barred, apps: [terminal(elsewhere)])))
        #expect(
            effects == [
                .restore(window: key1, binding: terminal11, frame: Frame(x: 300, y: 87, width: 800, height: 500))
            ])
        expectInvariantsHold(state)
    }

    @Test func `a window its app puts back over the bar after koko restores it is moved once more, then left there`()
        throws
    {
        var state = Fixtures.launchedState(displays: Self.barred)
        let opened = Frame(x: 100, y: 33, width: 800, height: 500)
        let moved = Frame(x: 100, y: 87, width: 800, height: 500)
        _ = state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(opened)])))
        _ = state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(opened)])))
        _ = state.handle(.newWorkspace)
        _ = state.handle(.setBuildMode(false))
        let back = state.handle(.switchToNumber(1, display: Self.macBook.id))
        let restored = try #require(
            back.lazy.compactMap { effect -> Frame? in
                guard case .restore(key1, _, let frame) = effect else { return nil }
                return frame
            }.first)
        expectInvariantsHold(state)

        let putBack = state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(opened)])))
        let again = state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(opened)])))

        expectInvariantsHold(state)
        #expect(restored == moved)
        #expect(putBack == [.restore(window: key1, binding: terminal11, frame: moved)])
        #expect(again == [])
        #expect(state.windows[key1]?.visibility == .shown(frame: opened))
    }

    @Test(arguments: onEachDisplay)
    func `a window taller than the space below the bar is moved down and shortened to the visible frame's bottom`(
        on: OnDisplay
    ) {
        var state = Fixtures.launchedState(displays: Self.barred)
        let visible = on.display.visibleFrame
        let opened = Frame(x: on.x, y: on.macOSVisibleTop, width: 800, height: visible.height + 40)

        let effects = state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(opened)])))

        expectInvariantsHold(state)
        #expect(
            effects == [
                .restore(
                    window: key1, binding: terminal11,
                    frame: Frame(x: on.x, y: visible.y, width: 800, height: visible.height))
            ])
    }

    @Test func `a free placement over the bar restored by a switch lands below it with one move`() throws {
        let frame = Frame(x: 100, y: 200, width: 800, height: 500)
        var state = Fixtures.launchedState(displays: Self.barred, apps: [terminal(frame)])
        _ = state.handle(.newWorkspace)
        _ = state.handle(.setBuildMode(false))
        // A placement from before the rule: over the bar band.
        let workspace1 = try #require(state.workspaces.firstIndex { $0.members[member1] != nil })
        let over = Frame(x: 100, y: 33, width: 800, height: 500)
        state.workspaces[workspace1].arrangements[state.currentConfiguration]?.placements[member1] = .free(
            frame: over, display: Self.macBook.id)
        expectInvariantsHold(state)
        let landed = Frame(x: 100, y: 87, width: 800, height: 500)

        let effects = state.handle(.switchToNumber(1, display: Self.macBook.id))

        expectInvariantsHold(state)
        #expect(effects.contains(.restore(window: key1, binding: terminal11, frame: landed)))
        #expect(state.windows[key1]?.visibility == .shown(frame: landed))
        #expect(state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(landed)]))) == [])
        expectInvariantsHold(state)
    }

    @Test func `at a relaunch a window over the bar is moved below it with one move`() throws {
        let over = Frame(x: 100, y: 33, width: 800, height: 500)
        let persisted = Fixtures.launchedState(displays: Self.barred, apps: [terminal(over)])
        var state = WorkspaceState()
        let landed = Frame(x: 100, y: 87, width: 800, height: 500)

        let effects = state.handle(
            .launched(
                persisted: persisted,
                observation: Fixtures.observation(displays: Self.barred, apps: [terminal(over)]),
                bootSession: Fixtures.bootSession))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key1, binding: terminal11, frame: landed)])
        #expect(placement(state, member1) == .free(frame: landed, display: Self.macBook.id))
        #expect(state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(landed)]))) == [])
        expectInvariantsHold(state)
    }

    @Test func `a free window mapped by a display change lands below the bar with one move`() throws {
        // Notes on the AW2724HF, at the top of macOS's visible frame there
        // (a state from before the rule); the MacBook's workspace is empty.
        let over = Frame(x: -142, y: -1050, width: 960, height: 630)
        let notes = Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, over)])
        var state = Fixtures.launchedState(displays: Self.barred, apps: [notes])
        expectInvariantsHold(state)
        let alone = [Self.macBook]

        let effects = state.handle(.observed(Fixtures.observation(displays: alone, apps: [notes])))

        expectInvariantsHold(state)
        let binding = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        let restored = try #require(
            effects.lazy.compactMap { effect -> Frame? in
                if case .restore(let window, binding, let frame) = effect, window == key1 { frame } else { nil }
            }.first)
        #expect(restored.y == Self.macBook.visibleFrame.y)
        #expect(restored.rect.maxY <= Self.macBook.visibleFrame.rect.maxY)
        #expect(effects.filter { if case .restore = $0 { true } else { false } }.count == 1)
        let seen = Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, restored)])
        #expect(state.handle(.observed(Fixtures.observation(displays: alone, apps: [seen]))) == [])
        expectInvariantsHold(state)
    }

    /// A window over the bar band, or with no inset above the visible
    /// frame (in the menu bar), that koko leaves where it is.
    struct LeftThere: Sendable, CustomTestStringConvertible {
        let name: String
        let displays: [Display]
        let frame: Frame
        let isMinimized: Bool
        let isFullscreen: Bool
        var testDescription: String { name }
    }

    static let leftThere = [
        LeftThere(
            name: "minimized", displays: barred, frame: Frame(x: 100, y: 33, width: 800, height: 500),
            isMinimized: true, isFullscreen: false),
        LeftThere(
            name: "fullscreen", displays: barred, frame: Frame(x: 0, y: 0, width: 1470, height: 956),
            isMinimized: false, isFullscreen: true),
        LeftThere(
            name: "barTopInset 0, MacBook", displays: Fixtures.arrangementA,
            frame: Frame(x: 100, y: 10, width: 800, height: 500), isMinimized: false, isFullscreen: false),
        LeftThere(
            name: "barTopInset 0, AW2724HF", displays: Fixtures.arrangementA,
            frame: Frame(x: -142, y: -1070, width: 800, height: 500), isMinimized: false, isFullscreen: false),
    ]

    @Test(arguments: leftThere)
    func `a window left alone, or any window with no inset, is not moved`(row: LeftThere) {
        // A launch moves nothing; the observation after it sees the window
        // left alone, or on displays with no inset.
        var state = Fixtures.launchedState(displays: row.displays, apps: [terminal(row.frame)])
        let app = terminal(row.frame, isMinimized: row.isMinimized, isFullscreen: row.isFullscreen)

        let effects = state.handle(.observed(Fixtures.observation(displays: row.displays, apps: [app])))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows[key1]?.visibility == .shown(frame: row.frame))
    }

    @Test func `a zoned window at its zone and a parked window are not moved`() throws {
        let frame = Frame(x: 100, y: 200, width: 800, height: 500)
        var state = Fixtures.launchedState(displays: Self.barred, apps: [terminal(frame)])
        let configuration = state.currentConfiguration
        let zone = try #require(state.workspaces[0].arrangements[configuration]?.zoneLayout).zones[0]
        state.workspaces[0].arrangements[configuration]?.placements[member1] = .zone(
            id: zone.id, display: Self.macBook.id)
        let zoned = Frame(ZoneGeometry.frame(for: zone.rect.fraction, in: Self.macBook.visibleFrame.rect))
        state.windows[key1]?.visibility = .shown(frame: zoned)
        expectInvariantsHold(state)

        #expect(state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(zoned)]))) == [])
        expectInvariantsHold(state)

        // Parked, its last shown frame over the bar band: it stays parked where it is.
        _ = state.handle(.newWorkspace)
        _ = state.handle(.setBuildMode(false))
        guard case .parked(let lastShown) = state.windows[key1]?.visibility else {
            Issue.record("window 11 is not parked")
            return
        }
        state.windows[key1]?.visibility = .parked(lastShown: Frame(x: 100, y: 33, width: 800, height: 500))
        let parkPoint = TwoDisplayDesk.parkPoint(on: Self.macBook, app: "com.apple.Terminal", width: lastShown.width)
        let atPark = Frame(x: parkPoint.x, y: parkPoint.y, width: lastShown.width, height: lastShown.height)

        #expect(state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: [terminal(atPark)]))) == [])
        expectInvariantsHold(state)
    }

    /// TextEdit seated in zone 2 on the MacBook: its Open panel closes as its
    /// document window opens under the menu bar, over the bar band, in one
    /// scan or with a scan between. The seat's restore is the only move.
    @Test(arguments: [true, false])
    func `a seated app's window that opens over the bar after its launch panel gets one restore, to its zone`(
        inOneScan: Bool
    ) throws {
        func textEdit(_ windows: [WindowCandidate], pid: Int32) -> ObservedApp {
            Fixtures.app(pid: pid, bundleID: "com.apple.TextEdit", windows: windows)
        }
        func observe(_ state: inout WorkspaceState, _ apps: [ObservedApp], time: Duration = .zero) -> [Effect] {
            let effects = state.handle(.observed(Fixtures.observation(displays: Self.barred, apps: apps, time: time)))
            expectInvariantsHold(state)
            return effects
        }
        // More than 10 min after the quit: its waiting place has expired, so
        // the new process's windows do not fill it.
        let afterPlaceExpired = Duration.seconds(601)
        var state = Fixtures.launchedState(
            displays: Self.barred,
            apps: [textEdit([Fixtures.window(61, Frame(x: 100, y: 200, width: 800, height: 500))], pid: 601)])
        _ = state.handle(.activated(pid: 601, focusedWindow: 61))
        _ = state.handle(.putFrontWindowInZone(2, seats: true))
        expectInvariantsHold(state)
        let zone = try #require(state.workspaces[0].arrangements[state.currentConfiguration]?.zoneLayout).zones[1]
        let zoneFrame = Frame(ZoneGeometry.frame(for: zone.rect.fraction, in: Self.macBook.visibleFrame.rect))
        _ = observe(&state, [])
        let panel = observe(
            &state, [textEdit([Fixtures.window(71, Frame(x: 300, y: 200, width: 800, height: 500))], pid: 602)],
            time: afterPlaceExpired)
        #expect(panel == [.restore(window: WindowKey(rawValue: 2), binding: Self.textEdit(71), frame: zoneFrame)])
        if !inOneScan { _ = observe(&state, [textEdit([], pid: 602)], time: afterPlaceExpired) }
        let document = Frame(x: 146, y: Self.macBook.visibleFrame.y - Self.inset, width: 586, height: 488)

        let effects = observe(&state, [textEdit([Fixtures.window(72, document)], pid: 602)], time: afterPlaceExpired)

        #expect(effects == [.restore(window: WindowKey(rawValue: 3), binding: Self.textEdit(72), frame: zoneFrame)])
        #expect(state.windows[WindowKey(rawValue: 3)]?.visibility == .shown(frame: zoneFrame))
        #expect(
            observe(&state, [textEdit([Fixtures.window(72, zoneFrame)], pid: 602)], time: afterPlaceExpired) == [])
    }

    private static func textEdit(_ windowID: UInt32) -> LiveBinding {
        LiveBinding(pid: 602, processStart: 6_020, windowID: windowID)
    }

    /// The observation during the drag sees the button down, or already up
    /// when it is read after the release but handled before the pointer's up.
    @Test(arguments: [true, false])
    func `nothing moves during koko's drag, and a free drop over the bar band is moved down after the drop`(
        isLeftMouseDown: Bool
    ) {
        let frame = Frame(x: 100, y: 200, width: 800, height: 500)
        var state = Fixtures.launchedState(displays: Self.barred, apps: [terminal(frame)])
        let titleBar = CGPoint(x: 400, y: 210)
        let cursor = CGPoint(x: 400, y: 43)
        let dropped = Frame(x: 100, y: 33, width: 800, height: 500)
        _ = state.handle(
            .pointer(.down(location: titleBar, window: Fixtures.listed(11, pid: 501, bounds: frame))))
        _ = state.handle(.pointer(.dragged(location: cursor, frame: dropped)))
        _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
        expectInvariantsHold(state)

        var held = Fixtures.observation(displays: Self.barred, apps: [terminal(dropped)])
        held.isLeftMouseDown = isLeftMouseDown
        #expect(state.handle(.observed(held)) == [])
        expectInvariantsHold(state)

        let effects = state.handle(.pointer(.up(location: cursor, frame: dropped)))

        expectInvariantsHold(state)
        let landed = Frame(x: 100, y: 87, width: 800, height: 500)
        #expect(effects == [.restore(window: key1, binding: terminal11, frame: landed)])
        #expect(placement(state, member1) == .free(frame: landed, display: Self.macBook.id))
        #expect(state.windows[key1]?.visibility == .shown(frame: landed))
    }
}
