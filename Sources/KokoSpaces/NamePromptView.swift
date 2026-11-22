import KokoCore
import KokoPlatform
import SwiftUI

/// The name prompt's content, drawn from the name prompt model: the name
/// field, pre-filled and selected, and Cancel. Return confirms the typed
/// name as a rename; for a new workspace it goes on into build mode, and
/// Cancel or Esc discards the new workspace, while for Rename… they only
/// close the prompt. For Save as template… Return saves the zones under the
/// typed name, and for Rename… on a template of yours it renames the
/// template; the name must be one no other template has: the prompt says
/// so, and its button stays disabled while the name is blank or taken.
/// "New variant…" and a variant's Rename… work the same way, with a name no
/// other variant of the workspace has.
struct NamePromptView: View {
    let engine: Engine
    @State private var name: String
    @FocusState private var isNameFocused: Bool

    /// `name` is the first prompt's pre-filled text. The first time the panel
    /// becomes key, AppKit gives the field focus on its own, before `.task`
    /// sets the name, and the name then lands unselected; a field that
    /// already holds it is selected whole when it takes focus.
    init(engine: Engine, name: String) {
        self.engine = engine
        _name = State(initialValue: name)
    }

    var body: some View {
        if let model = NamePromptModel(
            engine.state, renaming: engine.renaming, isNamingTemplate: engine.isNamingTemplate,
            renamingTemplate: engine.renamingTemplate, isNamingVariant: engine.isNamingVariant,
            renamingVariant: engine.renamingVariant)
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
            if model.kind == .saveTemplate || model.kind == .renameTemplate {
                let isTaken = refusal(model) == .taken
                Text(isTaken ? "Another template has this name." : "Each template needs a name of its own.")
                    .font(.caption)
                    .foregroundStyle(isTaken ? .red : .secondary)
            }
            if model.kind == .newVariant || model.kind == .renameVariant {
                let isTaken = refusal(model) == .taken
                Text(
                    isTaken
                        ? "Another variant has this name." : "Each variant of this workspace needs a name of its own."
                )
                .font(.caption)
                .foregroundStyle(isTaken ? .red : .secondary)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { cancel(model) }
                    .keyboardShortcut(.cancelAction)
                Button(confirmTitle(model.kind)) { confirm(model) }
                    .buttonStyle(.borderedProminent)
                    .disabled(refusal(model) != nil)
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

    /// Why the typed name cannot be given to the template or the variant,
    /// nil when it can or the prompt names a workspace.
    private func refusal(_ model: NamePromptModel) -> TemplateNameRefusal? {
        let workspace = engine.state.workspaces.first { $0.id == model.workspace }
        switch model.kind {
        case .newWorkspace, .rename: return nil
        case .saveTemplate: return engine.settings.refusal(forTemplateName: name)
        case .renameTemplate: return engine.settings.refusal(forTemplateName: name, renaming: model.text)
        case .newVariant: return workspace?.refusal(forVariantName: name)
        case .renameVariant: return workspace?.refusal(forVariantName: name, renaming: engine.renamingVariant)
        }
    }

    private func headline(_ kind: NamePromptModel.Kind) -> String {
        switch kind {
        case .newWorkspace: "Name the new workspace"
        case .rename: "Rename the workspace"
        case .saveTemplate: "Save the zones as a template"
        case .renameTemplate: "Rename the template"
        case .newVariant: "Name the new variant"
        case .renameVariant: "Rename the variant"
        }
    }

    private func confirmTitle(_ kind: NamePromptModel.Kind) -> String {
        switch kind {
        case .newWorkspace: "Create"
        case .rename, .renameTemplate, .renameVariant: "Rename"
        case .saveTemplate: "Save"
        case .newVariant: "Add"
        }
    }

    private func confirm(_ model: NamePromptModel) {
        switch model.kind {
        case .newWorkspace: engine.send(.rename(model.workspace, to: name))
        case .rename: engine.confirmRename(to: name)
        case .saveTemplate: engine.confirmSaveTemplate(named: name)
        case .renameTemplate: engine.confirmRenameTemplate(to: name)
        case .newVariant: engine.confirmNewVariant(named: name)
        case .renameVariant: engine.confirmRenameVariant(to: name)
        }
    }

    private func cancel(_ model: NamePromptModel) {
        switch model.kind {
        case .newWorkspace: engine.send(.cancelNewWorkspace)
        case .rename: engine.cancelRename()
        case .saveTemplate: engine.cancelSaveTemplate()
        case .renameTemplate: engine.cancelRenameTemplate()
        case .newVariant: engine.cancelNewVariant()
        case .renameVariant: engine.cancelRenameVariant()
        }
    }
}
