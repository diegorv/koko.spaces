import Foundation
import KokoCore
import Testing

struct AuditShownAtParkOnQuitTests {
    @Test func quitReleasesAWindowObservedAtItsParkPointAfterAFailedRestore() throws {
        let frame = Frame(x: 100, y: 100, width: 600, height: 400)
        let app = Fixtures.app(pid: 501, windows: [Fixtures.window(11, frame)])
        var state = Fixtures.launchedState(apps: [app])
        let key = try #require(state.windows.keys.first)
        let first = try #require(state.workspaces.first?.id)
        let moves = state.handle(.createWorkspace(name: "Other", display: nil))
        let point = try #require(moves.compactMap { effect in
            if case .park(_, _, let point) = effect { return point }
            return nil
        }.first)
        _ = state.handle(.parkLanded(window: key, topLeft: point))
        _ = state.handle(.switchTo(first))
        let actualFrame = Frame(x: point.x, y: point.y, width: frame.width, height: frame.height)
        let observed = Fixtures.observation(apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, actualFrame)])])
        #expect(state.windowsLeftAtParkPoint(in: observed) == [key])
        _ = state.handle(.observed(observed))
        let onQuit = state.handle(.quit(at: Fixtures.savedAt))
        #expect(onQuit.contains { if case .restore(key, _, frame) = $0 { true } else { false } })
    }
}
