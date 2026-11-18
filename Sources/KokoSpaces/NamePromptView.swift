import KokoCore
import KokoPlatform
import SwiftUI

/// The name prompt's content, drawn from the name prompt model: the name
/// field, pre-filled and selected, and Cancel. Return confirms the typed
/// name as a rename, which goes on into build mode; Cancel or Esc discards
/// the new workspace.
struct NamePromptView: View {
    let engine: Engine
    @State private var name = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        if let model = NamePromptModel(engine.state) {
            content(model)
        }
    }

    private func content(_ model: NamePromptModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Name the new workspace").font(.headline)
            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 280)
                .focused($isNameFocused)
                .onSubmit { engine.send(.rename(model.workspace, to: name)) }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { engine.send(.cancelNewWorkspace) }
                    .keyboardShortcut(.cancelAction)
                Button("Create") { engine.send(.rename(model.workspace, to: name)) }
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
}
