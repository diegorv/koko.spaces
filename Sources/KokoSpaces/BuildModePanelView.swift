import KokoCore
import KokoPlatform
import SwiftUI

/// The build-mode panel's content, drawn from the build-mode panel model:
/// the workspace number and name, the row of its variants with "New
/// variant…", the lines on seats and on bringing a window in, the Gather
/// line while seated apps have windows in hidden workspaces, the template
/// picker for the build display, "Delete workspace…", "Save as template…"
/// and Done. Each variant has a context menu to rename or delete it, and
/// each of your templates one to rename it or overwrite it with the zones
/// being built. Every control sends its event at once; there is nothing to
/// save.
struct BuildModePanelView: View {
    /// Tiles per row: the built-in templates fill the first row, and yours
    /// wrap onto the rows below, so a long list still fits.
    private static let columns = Array(
        repeating: GridItem(.fixed(56), spacing: 10, alignment: .top), count: BuiltInTemplates.all.count)
    /// Past this many rows the grid scrolls, so Done and "Save as template…"
    /// stay on a laptop screen.
    private static let visibleRows = 4
    /// A tile (36-pt preview, caption) and the spacing below it.
    private static let rowHeight: CGFloat = 64

    let engine: Engine
    /// The name being typed; it follows the workspace's name until it is
    /// committed by Return, by leaving the field or by the panel closing.
    @State private var name = ""
    @FocusState private var isNameFocused: Bool

    var body: some View {
        if let model = BuildModePanelModel(engine.state, userTemplates: engine.settings.templates) {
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
            variantRow(model)
            Text(BuildModePanelModel.seatsLine).font(.caption).foregroundStyle(.secondary)
            Text(BuildModePanelModel.bringInLine).font(.caption).foregroundStyle(.secondary)
            if model.gatherable > 0 {
                HStack {
                    Text(BuildModePanelModel.gatherLine(model.gatherable)).font(.caption)
                    Spacer()
                    Button("Gather") { engine.send(.gather(on: model.display)) }
                }
            }
            if model.templates.count > Self.columns.count * Self.visibleRows {
                ScrollView { templateGrid(model) }
                    .frame(height: CGFloat(Self.visibleRows) * Self.rowHeight)
            } else {
                templateGrid(model)
            }
            accordionSection(model)
            HStack {
                Button(StatusMenuModel.deleteWorkspaceTitle) {
                    DeleteConfirmation.ask(engine: engine, workspace: model.workspace)
                }
                // As in the menu: a delete waits for trust (`StatusMenuModel.canSwitch`).
                .disabled(!model.canDelete || engine.trust != .trusted)
                Spacer()
                Button("Save as template…") { engine.openSaveTemplate() }
                    .disabled(!model.canSaveTemplate)
                Button("Done") { engine.send(.setBuildMode(false)) }
            }
        }
        .padding(16)
        .onChange(of: model.name, initial: true) { _, current in name = current }
        .onChange(of: isNameFocused) { _, focused in if !focused { commitName(model) } }
        // Done, Esc, ⌃⌥⌘M and a switch all end build mode: the typed name is kept.
        .onDisappear { commitName(model) }
    }

    /// One row per zone of the layout, "Zone N" and its accordion mark: Off,
    /// ↔ (edges left and right) or ↕ (edges top and bottom).
    private func accordionSection(_ model: BuildModePanelModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Accordion").font(.headline)
            ForEach(model.zones, id: \.id) { row in
                HStack {
                    Text("Zone \(row.number)").monospacedDigit()
                    Spacer()
                    Picker(
                        "Zone \(row.number)",
                        selection: Binding(
                            get: { row.accordion },
                            set: { engine.send(.setAccordion($0, zone: row.id, on: model.display)) })
                    ) {
                        Text("Off").tag(AccordionDirection?.none)
                        Text("↔").help("Edges left and right").tag(AccordionDirection?.some(.horizontal))
                        Text("↕").help("Edges top and bottom").tag(AccordionDirection?.some(.vertical))
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
    }

    /// One button per variant, the active one filled like the current
    /// template, then "New variant…".
    private func variantRow(_ model: BuildModePanelModel) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(model.variants.enumerated()), id: \.offset) { index, name in
                    let isActive = index == model.activeVariant
                    Button {
                        engine.send(.chooseVariant(index, on: model.display))
                    } label: {
                        Text(name).lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 5).fill(
                                    isActive ? Color.accentColor.opacity(0.25) : Color.clear)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5).stroke(
                                    isActive ? Color.accentColor : Color.secondary, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help("\(name)\nControl-click to rename or delete it.")
                    .contextMenu {
                        Button("Rename…") { engine.openRenameVariant(index) }
                        Button("Delete…") {
                            VariantDeleteConfirmation.ask(
                                engine: engine, variant: index, named: name, on: model.display)
                        }
                        .disabled(!model.canDeleteVariant)
                    }
                }
                Button("New variant…") { engine.openNewVariant() }
                    .disabled(!model.canAddVariant)
            }
        }
    }

    private func templateGrid(_ model: BuildModePanelModel) -> some View {
        LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 10) {
            ForEach(Array(model.templates.enumerated()), id: \.offset) { index, template in
                if model.isYours(index) {
                    tile(model, index: index)
                        .help("\(template.name)\nControl-click to rename or overwrite it.")
                        .contextMenu {
                            Button("Rename…") { engine.openRenameTemplate(named: template.name) }
                            Button("Overwrite with These Zones…") {
                                TemplateOverwriteConfirmation.ask(engine: engine, template: template.name)
                            }
                            .disabled(!model.canSaveTemplate)
                        }
                } else {
                    tile(model, index: index).help(template.name)
                }
            }
        }
    }

    private func tile(_ model: BuildModePanelModel, index: Int) -> some View {
        let template = model.templates[index]
        return Button {
            engine.send(.chooseTemplate(template, on: model.display))
        } label: {
            VStack(spacing: 4) {
                TemplatePreview(zones: template.zones, isCurrent: index == model.current)
                // A long name of yours is cut to the tile; the tooltip has all of it.
                Text(template.name).font(.caption).lineLimit(1).truncationMode(.tail)
            }
        }
        .buttonStyle(.plain)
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
