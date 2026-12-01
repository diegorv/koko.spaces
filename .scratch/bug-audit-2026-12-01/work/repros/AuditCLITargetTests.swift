import Foundation
import KokoCore
import Testing

struct AuditCLITargetTests {
    @Test func namePrintedByCLISelectsAnotherWorkspaceForDelete() throws {
        var state = Fixtures.launchedState()
        _ = state.handle(.createWorkspace(name: "Old project", display: Fixtures.mainDisplay.id))
        let accepted = CommandParser.parse(["new", "--name", "id:2", "--display", "main"])
        guard case .socket(.new(let name, _, _, _), _) = accepted else { return }
        let created = try CommandResolver.resolveNew(name: name, display: "main", in: state).get()
        for event in created.events { _ = state.handle(event) }
        let named = try #require(state.workspaces.first(where: { $0.name == "id:2" }))
        let deleted = try CommandResolver.resolveDelete(workspace: named.name, into: "1", display: "main",
                                                         rules: [], profiles: [], in: state).get()
        for event in deleted.events { _ = state.handle(event) }
        #expect(state.workspaces.contains(where: { $0.name == "Old project" }))
    }

    @Test func revisionForProfileADoesNotAuthorizeRemovingProfileB() throws {
        var panel = Fixtures.mainDisplay
        panel.isBuiltIn = true
        let app = Fixtures.app(pid: 7, windows: [Fixtures.window(10, Frame(x: 10, y: 60, width: 400, height: 400))])
        var state = Fixtures.launchedState(displays: [panel], apps: [app])
        let profiles = [DisplayProfile(name: "A"), DisplayProfile(name: "B")]
        _ = state.handle(.displayProfilesChanged(profiles: profiles, active: "B"))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        _ = state.handle(.displayProfilesChanged(profiles: profiles, active: "A"))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let seen = ReadModel.revisionKey(of: state)
        let combination = state.combination
        let a = try CommandResolver.resolveArrangement(.remove(combination: combination), in: state, rules: [], at: Fixtures.savedAt).get()
        #expect(a.messages.first?.hasSuffix("profile A") == true)
        _ = state.handle(.displayProfilesChanged(profiles: profiles, active: "B"))
        if seen == ReadModel.revisionKey(of: state) {
            let b = try CommandResolver.resolveArrangement(.remove(combination: combination), in: state, rules: [], at: Fixtures.savedAt).get()
            for event in b.events { _ = state.handle(event) }
        }
        #expect(state.savedArrangements["B"]?[combination] != nil)
    }
}
