import CoreGraphics
import KokoCore
import Testing

/// The rescue while koko runs: an `observed` event with a new managed window
/// centred on no display.
struct RescueTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let main = Fixtures.mainDisplay.id

    private func terminal(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
    }

    private func notes(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows)
    }

    /// A window of `size` centred on the main display's visible frame.
    private func centred(_ size: Frame) -> Frame {
        Frame(x: 756 - size.width / 2, y: 507.5 - size.height / 2, width: size.width, height: size.height)
    }

    /// Where a new window first appears, on which displays.
    struct StrayRow: CustomTestStringConvertible, Sendable {
        let testDescription: String
        let frame: Frame
        let displays: [Display]
    }

    static let strays: [StrayRow] = [
        StrayRow(
            testDescription: "at the main display's park point", frame: Frame(x: 1511, y: 981, width: 600, height: 400),
            displays: [Fixtures.mainDisplay]),
        StrayRow(
            testDescription: "left of the main display", frame: Frame(x: -2000, y: 100, width: 600, height: 400),
            displays: [Fixtures.mainDisplay]),
        StrayRow(
            testDescription: "below both displays", frame: Frame(x: 1200, y: 1600, width: 600, height: 400),
            displays: [Fixtures.mainDisplay, Fixtures.sideDisplay]),
    ]

    @Test(arguments: strays)
    func
        `a new managed window centred on no display is centred on the main display and joins the active workspace free`(
            row: StrayRow
        )
    {
        var state = Fixtures.launchedState(
            displays: row.displays, apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")])])
        let size = Frame(x: 0, y: 0, width: row.frame.width, height: row.frame.height)

        let effects = state.handle(
            .observed(
                Fixtures.observation(
                    displays: row.displays,
                    apps: [
                        terminal([Fixtures.window(11, terminalFrame, title: "~")]),
                        notes([Fixtures.window(21, row.frame, title: "Groceries")]),
                    ])))

        expectInvariantsHold(state)
        let key = WindowKey(rawValue: 2)
        let binding = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        #expect(effects == [.restore(window: key, binding: binding, frame: centred(size))])
        #expect(state.windows[key]?.visibility == .shown(frame: centred(size)))
        let member = MemberID(rawValue: 2)
        #expect(state.shownWorkspace(on: main)?.members[member]?.window == key)
        #expect(
            state.shownWorkspace(on: main)?.arrangements[state.currentConfiguration]?.placements[member]
                == .free(frame: centred(size), display: main))
    }

    @Test func `a new window centred on another display is not rescued but joins the workspace shown there`() throws {
        let displays = [Fixtures.mainDisplay, Fixtures.sideDisplay]
        var state = Fixtures.launchedState(displays: displays)
        let frame = Frame(x: 1800, y: 100, width: 900, height: 700)

        let effects = state.handle(
            .observed(Fixtures.observation(displays: displays, apps: [notes([Fixtures.window(21, frame)])])))

        expectInvariantsHold(state)
        #expect(effects == [])
        let window = try #require(state.windows[WindowKey(rawValue: 1)])
        #expect(window.visibility == .shown(frame: frame))
        #expect(window.display == Fixtures.sideDisplay.id)
    }

    @Test func `a window pushed past the side display's outer edge, partly on it, is neither rescued nor tracked`() {
        let displays = [Fixtures.mainDisplay, Fixtures.sideDisplay]
        var state = Fixtures.launchedState(displays: displays)

        let effects = state.handle(
            .observed(
                Fixtures.observation(
                    displays: displays,
                    apps: [notes([Fixtures.window(21, Frame(x: 3700, y: 100, width: 900, height: 700))])])))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows.isEmpty)
    }

    /// The main display's workspace holds Terminal, so it keeps it and the
    /// side display's workspace hides.
    @Test func `a side window left at its coordinates by an unplug is parked on the main display and never rescued`() {
        let side = Frame(x: 2000, y: 100, width: 900, height: 700)
        let apps = [
            terminal([Fixtures.window(11, terminalFrame)]), notes([Fixtures.window(21, side, title: "Groceries")]),
        ]
        var state = Fixtures.launchedState(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay], apps: apps)
        let key = WindowKey(rawValue: 2)
        let binding = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        #expect(state.windows[key]?.display == Fixtures.sideDisplay.id)

        let onUnplug = state.handle(.observed(Fixtures.observation(apps: apps)))

        expectInvariantsHold(state)
        guard case .parked = state.windows[key]?.visibility else {
            Issue.record("not parked: \(String(describing: state.windows[key]))")
            return
        }
        #expect(
            onUnplug == [
                .restore(
                    window: WindowKey(rawValue: 1), binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    frame: terminalFrame),
                .park(window: key, binding: binding, position: CGPoint(x: 1511, y: 981)),
            ])

        let settled = state.handle(.observed(Fixtures.observation(apps: apps)))

        expectInvariantsHold(state)
        #expect(settled == [])
        #expect(state.windows.count == 2)
    }

    @Test func `a stray waits past the desk re-assert of a display change made while the button was down`() {
        var state = Fixtures.launchedState(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        var unplugged = Fixtures.observation(apps: [])
        unplugged.isLeftMouseDown = true
        _ = state.handle(.observed(unplugged))
        let apps = [notes([Fixtures.window(21, Frame(x: 1511, y: 981, width: 600, height: 400), title: "Groceries")])]
        let binding = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

        let onReassert = state.handle(.observed(Fixtures.observation(apps: apps)))

        expectInvariantsHold(state)
        #expect(!onReassert.contains { if case .restore(_, binding, _) = $0 { true } else { false } })
        #expect(state.windows.isEmpty)

        let settled = state.handle(.observed(Fixtures.observation(apps: apps)))

        expectInvariantsHold(state)
        #expect(
            settled == [
                .restore(
                    window: WindowKey(rawValue: 1), binding: binding,
                    frame: centred(Frame(x: 0, y: 0, width: 600, height: 400)))
            ])
    }

    @Test func `a parked member whose native tab swaps at its park point is re-bound and stays parked`() {
        var state = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")])])
        _ = state.handle(.newWorkspace)
        let before = state
        let key = WindowKey(rawValue: 1)

        let effects = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(12, Frame(x: 1511, y: 981, width: 800, height: 500), title: "~")])
                ])))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows.keys.sorted { $0.rawValue < $1.rawValue } == [key])
        #expect(state.windows[key]?.binding.windowID == 12)
        #expect(state.windows[key]?.visibility == before.windows[key]?.visibility)
        #expect(state.workspaces == before.workspaces)
    }

    /// A parked member's window gone and the app's one new window on a
    /// display: a swap only at the size the member was last shown at.
    @Test(arguments: [true, false])
    func `a parked member's one new window on a display is its tab swap only at its last shown size`(
        atLastShownSize: Bool
    ) {
        var state = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")])])
        _ = state.handle(.newWorkspace)
        let key = WindowKey(rawValue: 1)
        guard case .parked(let lastShown) = state.windows[key]?.visibility else {
            Issue.record("window 11 is not parked")
            return
        }
        let size = atLastShownSize ? lastShown : Frame(x: 0, y: 0, width: 586, height: 488)

        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(12, Frame(x: 300, y: 200, width: size.width, height: size.height))])
                ])))

        expectInvariantsHold(state)
        #expect(state.windows.values.map(\.binding.windowID) == [12])
        #expect((state.windows[key] != nil) == atLastShownSize)
    }

    @Test func `a parked member seen at its park point is not rescued`() {
        var state = Fixtures.launchedState(apps: [terminal([Fixtures.window(11, terminalFrame, title: "~")])])
        _ = state.handle(.newWorkspace)
        let before = state

        let effects = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, Frame(x: 1511, y: 981, width: 800, height: 500), title: "~")])
                ])))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.windows.mapValues(\.visibility) == before.windows.mapValues(\.visibility))
        #expect(state.workspaces == before.workspaces)
    }

    /// Why an observation must not move a new window yet.
    enum Hold: String, CaseIterable, Sendable {
        case leftButtonDown = "the left button is down"
        case sessionLocked = "the session is locked"
    }

    @Test(arguments: Hold.allCases)
    func `a new window centred on no display is rescued only once the observation is not held`(hold: Hold) {
        var state = Fixtures.launchedState()
        let stray = Frame(x: 1511, y: 981, width: 600, height: 400)
        let apps = [notes([Fixtures.window(21, stray, title: "Groceries")])]
        var held = Fixtures.observation(apps: apps, isSessionLocked: hold == .sessionLocked)
        held.isLeftMouseDown = hold == .leftButtonDown

        let whileHeld = state.handle(.observed(held))

        expectInvariantsHold(state)
        #expect(whileHeld == [])
        #expect(state.windows.isEmpty)

        let afterwards = state.handle(.observed(Fixtures.observation(apps: apps)))

        expectInvariantsHold(state)
        let size = Frame(x: 0, y: 0, width: 600, height: 400)
        #expect(
            afterwards == [
                .restore(
                    window: WindowKey(rawValue: 1), binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 21),
                    frame: centred(size))
            ])
    }
}
