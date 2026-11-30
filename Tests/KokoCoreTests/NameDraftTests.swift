import KokoCore
import Testing

/// A Settings name field's text against the name it renames (the Workspaces
/// page's workspace name, the Displays page's slot).
struct NameDraftTests {
    @Test func `Return after typing sends the text once`() {
        var draft = NameDraft(name: "Workspace 3")
        draft.edit("Check05", name: "Workspace 3")

        #expect(draft.commit(name: "Workspace 3") == "Check05")
        #expect(draft.commit(name: "Workspace 3") == nil)
    }

    @Test func `leaving the field without typing sends nothing`() {
        var draft = NameDraft(name: "Workspace 3")

        #expect(draft.commit(name: "Workspace 3") == nil)
    }

    @Test func `typing the name back sends nothing`() {
        var draft = NameDraft(name: "Workspace 3")
        draft.edit("Workspace 33", name: "Workspace 3")
        draft.edit("Workspace 3", name: "Workspace 3")

        #expect(draft.commit(name: "Workspace 3") == nil)
    }

    @Test func `a rename from elsewhere after a commit is shown and never undone`() {
        var draft = NameDraft(name: "Workspace 3")
        draft.edit("Check05", name: "Workspace 3")
        _ = draft.commit(name: "Workspace 3")
        draft.nameChanged(to: "Check05")

        // `koko rename id:4 "Workspace 3"` while the field still has focus.
        draft.nameChanged(to: "Workspace 3")

        #expect(draft.text == "Workspace 3")
        #expect(draft.commit(name: "Workspace 3") == nil)
    }

    @Test func `a rename from elsewhere refills a field nobody typed in`() {
        var draft = NameDraft(name: "Alienware")
        draft.nameChanged(to: "Mesa")

        #expect(draft.text == "Mesa")
        #expect(draft.commit(name: "Mesa") == nil)
    }

    @Test func `typing in progress survives a rename from elsewhere and is sent`() {
        var draft = NameDraft(name: "Alienware")
        draft.edit("Desk", name: "Alienware")
        draft.nameChanged(to: "Mesa")

        #expect(draft.text == "Desk")
        #expect(draft.commit(name: "Mesa") == "Desk")
    }

    @Test func `a refused rename is not sent again when the field loses focus`() {
        var draft = NameDraft(name: "Alienware")
        draft.edit("built-in", name: "Alienware")
        #expect(draft.commit(name: "Alienware") == "built-in")

        #expect(draft.commit(name: "Alienware") == nil)
        #expect(draft.text == "built-in")
    }
}
