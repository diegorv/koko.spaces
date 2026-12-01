import KokoCore
import Testing

struct AuditEngineLockedLaunchTests {
    @Test func incompleteLockedListMustNotEraseHiddenWindowOwnership() throws {
        let process = Fixtures.app(pid: 501, windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500))])
        var original = Fixtures.launchedState(apps: [process])
        _ = original.handle(.createWorkspace(name: "Other", display: nil))
        let key = try #require(original.windows.keys.first)
        let previousOwner = try #require(original.workspaces.first(where: { $0.members.values.contains { $0.window == key } }))
        let lockInfo = Fixtures.observation(apps: [Fixtures.app(pid: 501)], alsoListed: [Fixtures.listed(99, pid: 777)], isSessionLocked: true)
        var normal = original
        _ = normal.handle(.observed(lockInfo))
        #expect(normal.windows[key] != nil)
        var restart = WorkspaceState()
        _ = restart.handle(.launched(persisted: original, observation: lockInfo, bootSession: Fixtures.bootSession))
        _ = restart.handle(.observed(Fixtures.observation(apps: [process])))
        #expect(restart.windows[key] != nil)
        #expect(restart.workspaces.first(where: { $0.id == previousOwner.id })?.members == previousOwner.members)
    }
}
