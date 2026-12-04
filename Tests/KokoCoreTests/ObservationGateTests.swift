import KokoCore
import Testing

/// Why the observed rules ignore an observation or hold part of it back:
/// what `handle` does with each kind of observation, and the gate it asks.
struct ObservationGateTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    /// At the main display's park point: a new window there lies on no display, a stray.
    private let strayFrame = Frame(x: 1511, y: 981, width: 600, height: 400)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

    private func terminal(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
    }

    private func notes(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows)
    }

    /// Terminal's window 11 (key 1) on the main display.
    private func oneTerminalWindow(displays: [Display] = [Fixtures.mainDisplay]) -> WorkspaceState {
        Fixtures.launchedState(displays: displays, apps: [terminal([Fixtures.window(11, terminalFrame)])])
    }

    // MARK: What the rules do

    /// How an observation is ignored.
    enum Ignore: String, CaseIterable, Sendable {
        case locked = "locked"
        case noDisplays = "with no displays"
    }

    @Test(arguments: Ignore.allCases)
    func `an ignored observation returns no effect, not even a stray's rescue`(ignore: Ignore) {
        var state = oneTerminalWindow()

        let effects = state.handle(
            .observed(
                Fixtures.observation(
                    displays: ignore == .noDisplays ? [] : [Fixtures.mainDisplay],
                    apps: [terminal([Fixtures.window(11, terminalFrame)]), notes([Fixtures.window(21, strayFrame)])],
                    isSessionLocked: ignore == .locked)))

        expectInvariantsHold(state)
        #expect(effects == [])
    }

    @Test func `with no main display an observation adopts the displays and returns no effect`() {
        var state = Fixtures.launchedState(displays: [Fixtures.sideDisplay])
        #expect(state.mainDisplay == nil)
        #expect(state.activeProfile == nil)
        var side = Fixtures.sideDisplay
        side.visibleFrame = Frame(x: 1512, y: 25, width: 2560, height: 1390)
        let before = state

        let effects = state.handle(
            .observed(Fixtures.observation(displays: [side], apps: [notes([Fixtures.window(21, strayFrame)])])))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.displays == [side])
        #expect(state.windows == before.windows)
    }

    @Test func `no newcomer joins while the button is down, and it joins once the button is up`() {
        var state = oneTerminalWindow()
        let apps = [
            terminal([Fixtures.window(11, terminalFrame)]),
            notes([Fixtures.window(21, Frame(x: 300, y: 200, width: 600, height: 400))]),
        ]
        var held = Fixtures.observation(apps: apps)
        held.isLeftMouseDown = true

        let whileDown = state.handle(.observed(held))

        expectInvariantsHold(state)
        #expect(whileDown == [])
        #expect(state.windows.count == 1)

        _ = state.handle(.observed(Fixtures.observation(apps: apps)))

        expectInvariantsHold(state)
        #expect(state.windows.count == 2)
    }

    /// Asked after `decide` adopted the displays, the gate would read the
    /// observation as settled and the stray would be rescued in it.
    @Test func `a display change with the button up re-asserts the desk and rescues no stray in that observation`() {
        var state = oneTerminalWindow(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)

        let effects = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal([Fixtures.window(11, terminalFrame)]), notes([Fixtures.window(21, strayFrame)]),
                ])))

        expectInvariantsHold(state)
        #expect(effects.contains(.restore(window: WindowKey(rawValue: 1), binding: terminal11, frame: terminalFrame)))
        #expect(!effects.contains { if case .restore(_, notes21, _) = $0 { true } else { false } })
        #expect(state.windows.count == 1)
    }

    // MARK: What the rules take as a display change

    /// A third display, left of the main one.
    private let leftDisplay = Display(
        id: DisplayID(uuid: "5E7B2D41-0C3A-4F68-9D1E-3A2B4C5D6E7F", index: 0),
        frame: Frame(x: -1920, y: 0, width: 1920, height: 1080),
        visibleFrame: Frame(x: -1920, y: 0, width: 1920, height: 1080), isMain: false)

    /// `state` after an observation of `displays` with the left button down,
    /// where a display change shows as a pending desk re-assert.
    private func handledWithButtonDown(_ state: WorkspaceState, displays: [Display]) -> WorkspaceState {
        var state = state
        var observation = Fixtures.observation(
            displays: displays, apps: [terminal([Fixtures.window(11, terminalFrame)])])
        observation.isLeftMouseDown = true
        _ = state.handle(.observed(observation))
        expectInvariantsHold(state)
        return state
    }

    @Test func `a known display's frame changing alone is a display change`() {
        var smaller = Fixtures.mainDisplay
        smaller.frame = Frame(x: 0, y: 0, width: 1024, height: 768)

        let state = handledWithButtonDown(oneTerminalWindow(), displays: [smaller])

        #expect(state.displays == [smaller])
        #expect(state.isDeskReassertPending)
    }

    @Test func `the same three displays listed in another order are no display change, and the state takes the order`()
    {
        let main = Fixtures.mainDisplay
        let side = Fixtures.sideDisplay

        let state = handledWithButtonDown(
            oneTerminalWindow(displays: [main, side, leftDisplay]), displays: [main, leftDisplay, side])

        #expect(state.displays == [main, leftDisplay, side])
        #expect(!state.isDeskReassertPending)
    }

    @Test func `a visible frame changing alone is no display change, and the state takes it`() {
        var docked = Fixtures.mainDisplay
        docked.visibleFrame = Frame(x: 0, y: 33, width: 1512, height: 880)

        let state = handledWithButtonDown(oneTerminalWindow(), displays: [docked])

        #expect(state.displays == [docked])
        #expect(!state.isDeskReassertPending)
    }

    @Test func `a changed frame with no main display is a display change whose displays the state does not take`() {
        let before = oneTerminalWindow(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        var notMain = Fixtures.mainDisplay
        notMain.isMain = false
        var moved = Fixtures.sideDisplay
        moved.frame = Frame(x: 1512, y: 100, width: 2560, height: 1440)

        let state = handledWithButtonDown(before, displays: [notMain, moved])

        #expect(state.displays == before.displays)
        #expect(state.isDeskReassertPending)
    }

    // MARK: The gate

    /// An observation of the main display alone with no apps, edited.
    private func observation(_ edit: (inout Observation) -> Void = { _ in }) -> Observation {
        var observation = Fixtures.observation(apps: [])
        edit(&observation)
        return observation
    }

    @Test func `a locked observation and one with no displays are ignored, locked first`() {
        let state = oneTerminalWindow()

        #expect(state.observationGate(for: observation { $0.isSessionLocked = true }).ignored == .locked)
        #expect(state.observationGate(for: observation { $0.displays = [] }).ignored == .noDisplays)
        #expect(
            state.observationGate(
                for: observation {
                    $0.isSessionLocked = true
                    $0.displays = []
                }
            ).ignored == .locked)
        #expect(state.observationGate(for: observation()).ignored == nil)
    }

    @Test func `the displays are unsettled after a display change or with a re-assert pending, the change first`() {
        let state = oneTerminalWindow(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        var pending = state
        pending.isDeskReassertPending = true
        let sameDisplays = observation { $0.displays = [Fixtures.mainDisplay, Fixtures.sideDisplay] }

        #expect(state.observationGate(for: observation()).unsettled == .displaysUnsettled)
        #expect(pending.observationGate(for: sameDisplays).unsettled == .reassertPending)
        #expect(pending.observationGate(for: observation()).unsettled == .displaysUnsettled)
        #expect(!pending.observationGate(for: sameDisplays).isSettled)

        let settled = state.observationGate(for: sameDisplays)
        #expect(settled.unsettled == nil)
        #expect(settled.isSettled)
        #expect(settled == ObservationGate(ignored: nil, unsettled: nil, waitsForButtonUp: false))
    }

    @Test func `the work waits for the button only while it is down`() {
        let state = oneTerminalWindow()

        #expect(state.observationGate(for: observation { $0.isLeftMouseDown = true }).waitsForButtonUp)
        #expect(!state.observationGate(for: observation()).waitsForButtonUp)
    }

    @Test func `a locked observation of changed displays is still read as unsettled`() {
        let state = oneTerminalWindow(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])

        let gate = state.observationGate(
            for: observation {
                $0.isSessionLocked = true
                $0.isLeftMouseDown = true
            })

        #expect(gate == ObservationGate(ignored: .locked, unsettled: .displaysUnsettled, waitsForButtonUp: true))
        #expect(!gate.isSettled)
        #expect(gate.isDisplayChange)
    }

    @Test func `a display change is another configuration, another main display or a known display's frame`() {
        let main = Fixtures.mainDisplay
        let side = Fixtures.sideDisplay
        let state = oneTerminalWindow(displays: [main, side, leftDisplay])
        func isDisplayChange(_ displays: [Display]) -> Bool {
            state.observationGate(for: observation { $0.displays = displays }).isDisplayChange
        }
        var sideMain = side
        sideMain.isMain = true
        var notMain = main
        notMain.isMain = false
        var smaller = main
        smaller.frame = Frame(x: 0, y: 0, width: 1024, height: 768)
        var docked = main
        docked.visibleFrame = Frame(x: 0, y: 33, width: 1512, height: 880)

        #expect(isDisplayChange([main, side]))
        #expect(isDisplayChange([notMain, sideMain, leftDisplay]))
        #expect(isDisplayChange([smaller, side, leftDisplay]))
        #expect(!isDisplayChange([main, leftDisplay, side]))
        #expect(!isDisplayChange([docked, side, leftDisplay]))
    }

    @Test func `a re-assert pending alone is no display change`() {
        var pending = oneTerminalWindow()
        pending.isDeskReassertPending = true

        #expect(!pending.observationGate(for: observation()).isDisplayChange)
    }
}
