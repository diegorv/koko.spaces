import KokoCore
import Testing

struct AuditLockedRelaunchTests {
    @Test func lockedScanMustNotDiscardThePersistedMember() throws {
        let app = Fixtures.app(pid: 501, windows: [Fixtures.window(11, Frame(x: 100, y: 100, width: 800, height: 500))])
        var before = Fixtures.launchedState(apps: [app])
        let original = try #require(before.workspaces[0].members.values.first)
        _ = before.handle(.createWorkspace(name: "Other", display: nil))
        let hiddenWorkspace = before.workspaces[0].id
        let lockedApp = Fixtures.app(pid: 501, windows: [])
        // A successful query which lists only another process's window during lock.
        let locked = Fixtures.observation(apps: [lockedApp], alsoListed: [Fixtures.listed(99, pid: 900)], isSessionLocked: true)
        var after = WorkspaceState()
        _ = after.handle(.launched(persisted: before, observation: locked, bootSession: Fixtures.bootSession))
        _ = after.handle(.observed(Fixtures.observation(apps: [app], time: .seconds(1))))
        let owner = try #require(after.workspaces.first { $0.id == hiddenWorkspace })
        #expect(owner.members[original.id] == original)
    }
}
