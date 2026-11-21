import KokoCore
import KokoPlatform
import SwiftUI

/// The name prompt's content, drawn from the name prompt model: the name
/// field, pre-filled and selected, and Cancel. Return confirms the typed
/// name as a rename; for a new workspace it goes on into build mode, and
/// Cancel or Esc discards the new workspace, while for Rename… they only
/// close the prompt. For Save as template… Return saves the zones under the
/// typed name, which must be one no template has: the prompt says so, and
/// Save stays disabled while the name is blank or taken.
struct NamePromptView: View {
    let engine: Engine
    @State private var name = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        if let model = NamePromptModel(
            engine.state, renaming: engine.renaming, isNamingTemplate: engine.isNamingTemplate)
        {
            content(model)
        }
    }

    private func content(_ model: NamePromptModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(headline(model.kind)).font(.headline)
            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 280)
                .focused($isNameFocused)
                .onSubmit { confirm(model) }
            if model.kind == .saveTemplate {
                let isTaken = engine.settings.refusal(forTemplateName: name) == .taken
                Text(isTaken ? "Another template has this name." : "Each template needs a name of its own.")
                    .font(.caption)
                    .foregroundStyle(isTaken ? .red : .secondary)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { cancel(model) }
                    .keyboardShortcut(.cancelAction)
                Button(confirmTitle(model.kind)) { confirm(model) }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.kind == .saveTemplate && engine.settings.refusal(forTemplateName: name) != nil)
            }
        }
        .padding(16)
        // Each prompt starts from its own pre-filled name; focusing the
        // field selects all of it, so typing replaces it.
        .task(id: model) {
            name = model.text
            isNameFocused = true
        }
    }

    private func headline(_ kind: NamePromptModel.Kind) -> String {
        switch kind {
        case .newWorkspace: "Name the new workspace"
        case .rename: "Rename the workspace"
        case .saveTemplate: "Save the zones as a template"
        }
    }

    private func confirmTitle(_ kind: NamePromptModel.Kind) -> String {
        switch kind {
        case .newWorkspace: "Create"
        case .rename: "Rename"
        case .saveTemplate: "Save"
        }
    }

    private func confirm(_ model: NamePromptModel) {
        switch model.kind {
        case .newWorkspace: engine.send(.rename(model.workspace, to: name))
        case .rename: engine.confirmRename(to: name)
        case .saveTemplate: engine.confirmSaveTemplate(named: name)
        }
    }

    private func cancel(_ model: NamePromptModel) {
        switch model.kind {
        case .newWorkspace: engine.send(.cancelNewWorkspace)
        case .rename: engine.cancelRename()
        case .saveTemplate: engine.cancelSaveTemplate()
        }
    }
}
