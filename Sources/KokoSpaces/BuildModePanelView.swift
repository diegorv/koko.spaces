import KokoCore
import KokoPlatform
import SwiftUI

/// The build-mode panel's content, drawn from the build-mode panel model:
/// the workspace number and name, the template picker for the main display,
/// "Delete workspace…" and Done. Every control sends its event at once;
/// there is nothing to save.
struct BuildModePanelView: View {
    let engine: Engine
    /// The name being typed; it follows the workspace's name until it is
    /// committed by Return, by leaving the field or by the panel closing.
    @State private var name = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        if let model = BuildModePanelModel(engine.state) {
            content(model)
        }
    }

    private func content(_ model: BuildModePanelModel) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                if let number = model.number {
                    Text("\(number)").font(.title2.bold()).monospacedDigit().foregroundStyle(.secondary)
                }
                TextField("Name", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .focused($isNameFocused)
                    .onSubmit { commitName(model) }
            }
            HStack(spacing: 10) {
                ForEach(Array(model.templates.enumerated()), id: \.offset) { index, template in
                    Button {
                        engine.send(.chooseTemplate(template, on: model.display))
                    } label: {
                        VStack(spacing: 4) {
                            TemplatePreview(zones: template.zones, isCurrent: index == model.current)
                            Text(template.name).font(.caption)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                Button(StatusMenuModel.deleteWorkspaceTitle) {
                    DeleteConfirmation.ask(engine: engine, workspace: model.workspace)
                }
                // As in the menu: a delete waits for trust (`StatusMenuModel.canSwitch`).
                .disabled(!model.canDelete || engine.trust != .trusted)
                Spacer()
                Button("Done") { engine.send(.setBuildMode(false)) }
            }
        }
        .padding(16)
        .onChange(of: model.name, initial: true) { _, current in name = current }
        .onChange(of: isNameFocused) { _, focused in if !focused { commitName(model) } }
        // Done, Esc, ⌃⌥⌘M and a switch all end build mode: the typed name is kept.
        .onDisappear { commitName(model) }
    }

    /// Sends the typed name as a rename. The reducer refuses a blank name and
    /// an unchanged one leaves `model.name` as it is, so in both cases the
    /// field is reset here instead of by the `onChange` above.
    private func commitName(_ model: BuildModePanelModel) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != model.name else {
            name = model.name
            return
        }
        engine.send(.rename(model.workspace, to: trimmed))
    }
}

/// A template's zones drawn small, filled when it is the current one.
private struct TemplatePreview: View {
    let zones: [ZoneRect]
    let isCurrent: Bool

    var body: some View {
        Canvas { context, size in
            for zone in zones {
                // Zone rects are fractions with a top-left origin, as SwiftUI draws.
                let rect = CGRect(
                    x: zone.x * size.width, y: zone.y * size.height, width: zone.w * size.width,
                    height: zone.h * size.height
                )
                .insetBy(dx: 1, dy: 1)
                let path = Path(roundedRect: rect, cornerRadius: 2)
                if isCurrent { context.fill(path, with: .color(.accentColor.opacity(0.25))) }
                context.stroke(path, with: .color(isCurrent ? .accentColor : .secondary), lineWidth: 1.5)
            }
        }
        .frame(width: 56, height: 36)
    }
}
