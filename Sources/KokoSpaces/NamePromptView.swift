import KokoCore
import KokoPlatform
import SwiftUI

/// The name prompt's content, drawn from the name prompt model: the name
/// field, pre-filled and selected, and Cancel. Return confirms the typed
/// name as a rename; for a new workspace it goes on into build mode, and
/// Cancel or Esc discards the new workspace, while for Rename… they only
/// close the prompt.
struct NamePromptView: View {
    let engine: Engine
    let renameRequest: RenameRequest
    @State private var name = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        if let model = NamePromptModel(engine.state, renaming: renameRequest.workspace) {
            content(model)
        }
    }

    private func content(_ model: NamePromptModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.isNewWorkspace ? "Name the new workspace" : "Rename the workspace").font(.headline)
            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 280)
                .focused($isNameFocused)
                .onSubmit { confirm(model) }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { cancel(model) }
                    .keyboardShortcut(.cancelAction)
                Button(model.isNewWorkspace ? "Create" : "Rename") { confirm(model) }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(16)
        // Each new workspace starts from its own pre-filled name; focusing
        // the field selects all of it, so typing replaces it.
        .task(id: model.workspace) {
            name = model.text
            isNameFocused = true
        }
    }

    private func confirm(_ model: NamePromptModel) {
        engine.send(.rename(model.workspace, to: name))
        if !model.isNewWorkspace { renameRequest.workspace = nil }
    }

    private func cancel(_ model: NamePromptModel) {
        if model.isNewWorkspace {
            engine.send(.cancelNewWorkspace)
        } else {
            renameRequest.workspace = nil
        }
    }
}
