import KokoCore
import Testing

struct AuditGiveBackTests {
    private let originalFrame = Frame(x: 60, y: 80, width: 890, height: 690)
    private let pickerFrame = Frame(x: 100, y: 80, width: 1024, height: 822)

    private func app(_ pid: Int32, _ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: pid, bundleID: "com.google.Chrome", windows: windows)
    }

    private func scan(_ state: inout WorkspaceState, _ windows: [WindowCandidate], _ time: Int, down: Bool = false) {
        var observation = Fixtures.observation(apps: [app(701, windows)], time: .seconds(time))
        observation.isLeftMouseDown = down
        _ = state.handle(.observed(observation))
    }

    @Test(arguments: [false, true])
    func userGestureDoesNotMisrouteAChromeWindow(tornOff: Bool) throws {
        let original = Fixtures.window(61, originalFrame)
        let picker = Fixtures.window(71, pickerFrame)
        let returning = Fixtures.window(72, originalFrame)
        var state = Fixtures.launchedState(apps: [app(601, [original])])
        let home = state.workspaces[0].id
        let member = try #require(state.workspaces[0].members.keys.first)
        _ = state.handle(.createWorkspace(name: "Desk", display: nil))
        let desk = try #require(state.desk.shown[Fixtures.mainDisplay.id])
        _ = state.handle(.observed(Fixtures.observation(apps: [], time: .seconds(100))))
        scan(&state, [picker], 101)
        let pickerKey = try #require(state.workspaces[0].members[member]?.window)
        #expect(state.windows[pickerKey]?.binding.windowID == 71)
        if tornOff { scan(&state, [picker, returning], 102, down: true) }
        scan(&state, [picker, returning], 103)
        let newKey = try #require(state.windows.values.first { $0.binding.windowID == 72 }?.key)
        #expect(state.workspaces.first { $0.id == desk }?.members.values.contains { $0.window == newKey } == true)
        scan(&state, [returning], 104, down: !tornOff)
        scan(&state, [returning], 105)
        let expected = tornOff ? desk : home
        let actual = try #require(state.workspaces.first { $0.members.values.contains { $0.window == newKey } }?.id)
        #expect(actual == expected)
    }
}
