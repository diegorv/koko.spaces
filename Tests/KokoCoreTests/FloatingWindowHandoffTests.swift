import CoreGraphics
import KokoCore
import Testing

/// Terminal (pid 501) has window 11 parked in
/// workspace 1, window 12 shown and focused in workspace 2, and a layer-3
/// floating window 19 refused for good. Window 12 closes or is minimized and
/// macOS focuses 19.
struct FloatingWindowHandoffTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    private let mailFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let pipFrame = Frame(x: 1100, y: 500, width: 300, height: 390)
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let main = Fixtures.mainDisplay.id
    private let workspace2 = WorkspaceID(rawValue: 2)

    private func terminal(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows)
    }
    private func mail(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: windows)
    }
    private func parked(_ frame: Frame) -> Frame {
        Frame(x: parkPoint.x, y: parkPoint.y, width: frame.width, height: frame.height)
    }
    private var pip: WindowCandidate {
        WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 19, layer: 3, frame: pipFrame)
    }

    private func setUp(building: Bool) -> WorkspaceState {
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
        for time in [Duration.seconds(1), .seconds(8)] {
            _ = state.handle(
                .observed(
                    Fixtures.observation(
                        apps: [
                            terminal([
                                Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame), pip,
                            ]),
                            mail([Fixtures.window(31, parked(mailFrame))]),
                        ], time: time)))
        }
        _ = state.handle(.activated(pid: 501, focusedWindow: 12))
        _ = state.handle(.setBuildMode(building))
        #expect(state.desk.shown[main] == workspace2)
        #expect(state.focusedWindow == WindowKey(rawValue: 3))
        return state
    }

    private func after(minimized: Bool) -> Event {
        let terminalWindows =
            minimized
            ? [Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, vimFrame, isMinimized: true), pip]
            : [Fixtures.window(11, parked(terminalFrame)), pip]
        return .observed(
            Fixtures.observation(
                apps: [terminal(terminalWindows), mail([Fixtures.window(31, parked(mailFrame))])],
                time: .seconds(10)))
    }

    /// Immediate focusChanged activation, then the scan, then the after-scan activation.
    @Test(arguments: [(false, false), (true, false), (false, true), (true, true)])
    func
        `a close or minimize that hands the focus to a refused floating window, reported before the scan, switches nothing`(
            minimized: Bool, building: Bool
        )
    {
        var state = setUp(building: building)
        _ = state.handle(.activated(pid: 501, focusedWindow: 19))
        _ = state.handle(after(minimized: minimized))
        let e2 = state.handle(.activated(pid: 501, focusedWindow: 19))
        #expect(state.desk.shown[main] == workspace2)
        #expect(e2.isEmpty)
    }

    /// The scan that sees the close or minimize lands before the focus change.
    @Test(arguments: [(false, false), (true, false), (false, true), (true, true)])
    func
        `a close or minimize that hands the focus to a refused floating window, reported after the scan, switches nothing`(
            minimized: Bool, building: Bool
        )
    {
        var state = setUp(building: building)
        _ = state.handle(after(minimized: minimized))
        let e2 = state.handle(.activated(pid: 501, focusedWindow: 19))
        #expect(state.desk.shown[main] == workspace2)
        #expect(e2 == [.activateKoko])
        #expect(state.handle(.activated(pid: 501, focusedWindow: 19)) == [.activateKoko])
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .parked(lastShown: terminalFrame))
    }
}
