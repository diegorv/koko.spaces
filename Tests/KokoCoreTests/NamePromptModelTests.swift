import KokoCore
import Testing

struct NamePromptModelTests {
    /// Workspace 1, with workspace 2 already taken.
    private func launched() -> WorkspaceState {
        var state = Fixtures.launchedState()
        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(WorkspaceID(rawValue: 2), to: "Mail"))
        _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))
        expectInvariantsHold(state)
        return state
    }

    @Test func `the prompt is pre-filled with the new workspace's name`() throws {
        var state = launched()

        _ = state.handle(.newWorkspace)

        expectInvariantsHold(state)
        let model = try #require(NamePromptModel(state))
        #expect(model.workspace == WorkspaceID(rawValue: 3))
        #expect(model.text == "Workspace 3")
        #expect(model.isNewWorkspace)
    }

    @Test func `Rename asks for a new name, pre-filled with the workspace's current name`() throws {
        let state = launched()

        let model = try #require(NamePromptModel(state, renaming: WorkspaceID(rawValue: 2)))

        #expect(model.workspace == WorkspaceID(rawValue: 2))
        #expect(model.text == "Mail")
        #expect(!model.isNewWorkspace)
    }

    @Test func `a new workspace's prompt wins over a rename, and a workspace that is gone has no rename prompt`() throws
    {
        var state = launched()
        #expect(NamePromptModel(state, renaming: WorkspaceID(rawValue: 9)) == nil)

        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)

        let model = try #require(NamePromptModel(state, renaming: WorkspaceID(rawValue: 1)))
        #expect(model.workspace == WorkspaceID(rawValue: 3))
        #expect(model.isNewWorkspace)
    }

    @Test func `there is no prompt once the name is confirmed or cancelled, nor before a new workspace`() {
        var state = launched()
        #expect(NamePromptModel(state) == nil)
        #expect(NamePromptModel(WorkspaceState()) == nil)

        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(WorkspaceID(rawValue: 3), to: "Code"))
        expectInvariantsHold(state)
        #expect(NamePromptModel(state) == nil)

        _ = state.handle(.newWorkspace)
        _ = state.handle(.cancelNewWorkspace)
        expectInvariantsHold(state)
        #expect(NamePromptModel(state) == nil)
    }
}
