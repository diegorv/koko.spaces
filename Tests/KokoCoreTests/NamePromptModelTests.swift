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
        #expect(model.kind == .newWorkspace)
    }

    @Test func `Rename asks for a new name, pre-filled with the workspace's current name`() throws {
        let state = launched()

        let model = try #require(NamePromptModel(state, renaming: WorkspaceID(rawValue: 2)))

        #expect(model.workspace == WorkspaceID(rawValue: 2))
        #expect(model.text == "Mail")
        #expect(!model.isNewWorkspace)
        #expect(model.kind == .rename)
    }

    @Test func `Save as template asks for the template's name, pre-filled with the active workspace's name`() throws {
        let state = launched()

        let model = try #require(NamePromptModel(state, isNamingTemplate: true))

        #expect(model.workspace == WorkspaceID(rawValue: 1))
        #expect(model.text == "Workspace 1")
        #expect(model.kind == .saveTemplate)
        #expect(!model.isNewWorkspace)
    }

    @Test func `a new workspace's prompt wins over the template's, and a rename wins over it too`() throws {
        var state = launched()
        #expect(NamePromptModel(state, renaming: WorkspaceID(rawValue: 2), isNamingTemplate: true)?.kind == .rename)

        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)

        #expect(NamePromptModel(state, isNamingTemplate: true)?.kind == .newWorkspace)
        #expect(NamePromptModel(WorkspaceState(), isNamingTemplate: true) == nil)
    }

    @Test func `renaming a template asks for its new name, pre-filled with its current name`() throws {
        let state = launched()

        let model = try #require(NamePromptModel(state, renamingTemplate: "Wide"))

        #expect(model.workspace == WorkspaceID(rawValue: 1))
        #expect(model.text == "Wide")
        #expect(model.kind == .renameTemplate)
        #expect(!model.isNewWorkspace)
    }

    @Test func `a new workspace's prompt, a rename and saving a template each win over renaming a template`() {
        var state = launched()
        #expect(NamePromptModel(state, renaming: WorkspaceID(rawValue: 2), renamingTemplate: "Wide")?.kind == .rename)
        #expect(NamePromptModel(state, isNamingTemplate: true, renamingTemplate: "Wide")?.kind == .saveTemplate)

        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)

        #expect(NamePromptModel(state, renamingTemplate: "Wide")?.kind == .newWorkspace)
        #expect(NamePromptModel(WorkspaceState(), renamingTemplate: "Wide") == nil)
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

    @Test func `New variant is pre-filled with the lowest free "Variant n" and Rename with the variant's name`() throws
    {
        var state = launched()
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.addVariant(named: "Variant 3", on: Fixtures.mainDisplay.id))
        _ = state.handle(.addVariant(named: "stacked", on: Fixtures.mainDisplay.id))
        expectInvariantsHold(state)

        let adding = try #require(NamePromptModel(state, isNamingVariant: true))
        #expect(adding.kind == .newVariant)
        #expect(adding.text == "Variant 2")
        #expect(adding.workspace == WorkspaceID(rawValue: 1))
        #expect(adding.display == Fixtures.mainDisplay.id)
        let renaming = try #require(NamePromptModel(state, renamingVariant: 2))
        #expect(renaming.kind == .renameVariant)
        #expect(renaming.text == "stacked")
        #expect(NamePromptModel(state, renamingVariant: 7) == nil)
    }

    @Test func `a new workspace's prompt, a rename and the template prompts each win over the variant prompts`() {
        var state = launched()
        _ = state.handle(.setBuildMode(true))

        #expect(NamePromptModel(state, renaming: WorkspaceID(rawValue: 2), isNamingVariant: true)?.kind == .rename)
        #expect(NamePromptModel(state, isNamingTemplate: true, renamingVariant: 0)?.kind == .saveTemplate)
        #expect(NamePromptModel(state, renamingTemplate: "Wide", isNamingVariant: true)?.kind == .renameTemplate)
        #expect(NamePromptModel(state, isNamingVariant: true, renamingVariant: 0)?.kind == .newVariant)

        _ = state.handle(.newWorkspace)
        #expect(NamePromptModel(state, isNamingVariant: true, renamingVariant: 0)?.kind == .newWorkspace)
    }

    @Test
    func
        `on arrangement A a new workspace and the template prompts name the build display, and a rename the target display`()
        throws
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let macBook = TwoDisplayDesk.macBook.id
        let external = TwoDisplayDesk.external.id
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)

        let created = try #require(NamePromptModel(state))
        #expect(created.kind == .newWorkspace)
        #expect(created.display == external)

        _ = state.handle(.rename(WorkspaceID(rawValue: 3), to: "Code"))
        TwoDisplayDesk.focus(macBook, in: &state)
        expectInvariantsHold(state)
        #expect(state.desk.buildDisplay == external)

        let saving = try #require(NamePromptModel(state, isNamingTemplate: true))
        #expect(saving.kind == .saveTemplate)
        #expect(saving.display == external)
        #expect(saving.workspace == WorkspaceID(rawValue: 3))
        let renamingTemplate = try #require(NamePromptModel(state, renamingTemplate: "Wide"))
        #expect(renamingTemplate.kind == .renameTemplate)
        #expect(renamingTemplate.display == external)
        #expect(renamingTemplate.workspace == WorkspaceID(rawValue: 3))
        for variantPrompt in [
            NamePromptModel(state, isNamingVariant: true), NamePromptModel(state, renamingVariant: 0),
        ] {
            #expect(variantPrompt?.display == external)
            #expect(variantPrompt?.workspace == WorkspaceID(rawValue: 3))
        }
        let renaming = try #require(NamePromptModel(state, renaming: WorkspaceID(rawValue: 1)))
        #expect(renaming.kind == .rename)
        #expect(renaming.display == macBook)
    }
}
