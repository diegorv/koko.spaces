import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// The Settings window's Workspaces page, drawn from the Settings window
/// model: a row of small boxes, one per workspace with the display showing
/// it, and a `+` box that sends the menu's New Workspace; the rules for
/// numbers no workspace has; then the selected workspace's name, number,
/// display, preferred display, windows by app, app rules, variants, Arrange
/// on Screen… and Delete Workspace…. Each change goes through the Engine on
/// the path its `koko` command takes (`rename`, `renumber`, `prefer`,
/// `rule-set`, `rule-remove`, `delete`), so a refusal reads as the CLI's,
/// in red under the control that made it until the next change.
struct WorkspacesPageView: View {
    let engine: Engine
    let model: SettingsWindowModel

    /// The workspace picked in the boxes, by id, since a renumber reorders
    /// them; nil until a box is picked, when the page shows the model's.
    @State private var selection: WorkspaceID?
    @State private var refusal: Refusal?
    /// The app rule whose removal waits for its confirmation.
    @State private var removingRule: SettingsWindowModel.AppRuleItem?

    /// A control whose change can be refused.
    private enum Control: Equatable {
        case name
        case number
        case preferred
        /// A rule's switch or remove button, by its app.
        case rule(BundleID)
        case addApp
        case delete
    }

    private struct Refusal: Equatable {
        let control: Control
        let message: String
    }

    var body: some View {
        let selected =
            model.workspaceItems.first { $0.id == selection }
            ?? model.workspaceItems.first { $0.id == model.selectedWorkspace }
        Section {
            boxes(selected: selected?.id)
        }
        // One alert for every rule's remove button, here and in the detail.
        .alert(
            removingRule.map { SettingsWindowModel.removeAppQuestion($0.name) } ?? "",
            isPresented: Binding(get: { removingRule != nil }, set: { if !$0 { removingRule = nil } }),
            presenting: removingRule
        ) { rule in
            Button(SettingsWindowModel.removeAppButtonTitle, role: .destructive) {
                perform(SettingsWindowModel.ruleRemoveRequest(app: rule.app), from: .rule(rule.app))
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text(SettingsWindowModel.removeAppDetail)
        }
        if !model.orphanRules.isEmpty {
            orphanRulesSection
        }
        if let selected {
            detailSections(selected)
        }
    }

    /// The boxes wrap onto as many lines as the window's width needs.
    private func boxes(selected: WorkspaceID?) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110, maximum: 160), spacing: 8)], spacing: 8) {
            ForEach(model.workspaceItems, id: \.id) { item in
                Button {
                    refusal = nil
                    selection = item.id
                } label: {
                    box(item, isSelected: item.id == selected)
                }
                .buttonStyle(.plain)
            }
            Button {
                engine.choose(.newWorkspace)
            } label: {
                Image(systemName: "plus")
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .foregroundStyle(.secondary)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    )
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            // As in the menu: New Workspace waits for trust (`StatusMenuModel.canSwitch`).
            .disabled(engine.trust != .trusted)
            .help(SettingsWindowModel.newWorkspaceTitle)
            .accessibilityLabel(SettingsWindowModel.newWorkspaceTitle)
        }
    }

    /// A workspace's name and where it is shown, outlined while selected.
    private func box(_ item: SettingsWindowModel.WorkspaceItem, isSelected: Bool) -> some View {
        VStack(spacing: 2) {
            Text(item.name)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Text(item.shownOn)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(Color.accentColor.opacity(item.display == nil ? 0.03 : 0.08), in: .rect(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(
                    isSelected ? Color.accentColor : Color.secondary.opacity(0.4), lineWidth: isSelected ? 2.5 : 1)
        )
        .contentShape(.rect)
        .help(item.name)
    }

    /// Rules a hand edit of `settings.json` left for numbers no workspace
    /// has, so none is hidden; each can only be removed.
    private var orphanRulesSection: some View {
        Section(SettingsWindowModel.orphanRulesTitle) {
            ForEach(model.orphanRules, id: \.app) { rule in
                HStack {
                    appIcon(rule.app)
                    Text(rule.name)
                    Spacer()
                    Text(SettingsWindowModel.orphanRuleWorkspace(rule.workspace))
                        .foregroundStyle(.secondary)
                    removeButton(rule)
                }
                refusalText(for: .rule(rule.app))
            }
        }
    }

    @ViewBuilder private func detailSections(_ item: SettingsWindowModel.WorkspaceItem) -> some View {
        Section {
            // Keyed by the workspace alone: the field follows a rename from
            // elsewhere itself, and a new identity per name would let the old
            // field send its stale text when it loses focus.
            NameField(name: item.name) { name in perform(item.renameRequest(to: name), from: .name) }
                .id(item.id)
            refusalText(for: .name)
            numberRow(item)
            refusalText(for: .number)
            LabeledContent(SettingsWindowModel.shownOnTitle) {
                Text(item.shownOn)
            }
            if let preferred = item.preferred {
                Picker(
                    selection: Binding(
                        get: { preferred.preferredSlot }, set: { prefer($0, for: preferred.number) })
                ) {
                    ForEach(preferred.slots, id: \.self) { slot in
                        Text(slot.map(DisplayNames.slot) ?? SettingsWindowModel.noPreferenceTitle).tag(slot)
                    }
                } label: {
                    Text(SettingsWindowModel.preferredDisplayTitle)
                    Text(SettingsWindowModel.preferredDisplayDescription)
                }
                .disabled(preferred.disabledReason != nil)
                .help(preferred.disabledReason ?? "")
                refusalText(for: .preferred)
            }
        }
        Section(SettingsWindowModel.windowsTitle) {
            if item.windows.isEmpty {
                Text(SettingsWindowModel.noWindowsNote)
                    .foregroundStyle(.secondary)
            }
            ForEach(item.windows, id: \.app) { windows in
                HStack {
                    appIcon(windows.app)
                    Text(windows.name)
                    Spacer()
                    if let waiting = windows.waitingTitle {
                        Text(waiting)
                            .foregroundStyle(.orange)
                    }
                    if let count = windows.countTitle {
                        Text(count)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        if item.number != nil {
            rulesSection(item)
        }
        Section(SettingsWindowModel.variantsTitle) {
            ForEach(Array(item.variants.enumerated()), id: \.offset) { _, variant in
                LabeledContent(variant.name) {
                    HStack {
                        if variant.isActive {
                            Text(SettingsWindowModel.activeVariantTitle)
                        }
                        if variant.isDefault {
                            Text(SettingsWindowModel.defaultVariantTitle)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        Section {
            HStack {
                Button(SettingsWindowModel.arrangeOnScreenTitle) { arrange(item) }
                    // As in the menu: Arrange waits for trust (`StatusMenuModel.canSwitch`).
                    .disabled(!item.canArrange || engine.trust != .trusted)
                    .help(item.canArrange ? "" : SettingsWindowModel.arrangeHiddenReason)
                Spacer()
                Button(SettingsWindowModel.deleteWorkspaceTitle, role: .destructive) {
                    refusal = nil
                    DeleteConfirmation.ask(engine: engine, workspace: item.id) { confirmation in
                        perform(SettingsWindowModel.deleteRequest(confirmation), from: .delete)
                    }
                }
                .disabled(!item.canDelete)
            }
            refusalText(for: .delete)
        }
    }

    /// "Number 2" with its hotkey and the move buttons, which renumber to
    /// the number below or above; an unnumbered workspace has no buttons.
    private func numberRow(_ item: SettingsWindowModel.WorkspaceItem) -> some View {
        LabeledContent {
            if let number = item.number {
                HStack {
                    Button(SettingsWindowModel.moveLeftTitle, systemImage: "chevron.left") {
                        perform(item.renumberRequest(to: number - 1), from: .number)
                    }
                    .disabled(!item.canMoveLeft)
                    .help(SettingsWindowModel.moveLeftTitle)
                    // Else the row's label ("Number 2") names both buttons.
                    .accessibilityLabel(SettingsWindowModel.moveLeftTitle)
                    Button(SettingsWindowModel.moveRightTitle, systemImage: "chevron.right") {
                        perform(item.renumberRequest(to: number + 1), from: .number)
                    }
                    .disabled(!item.canMoveRight)
                    .help(SettingsWindowModel.moveRightTitle)
                    .accessibilityLabel(SettingsWindowModel.moveRightTitle)
                }
                .labelStyle(.iconOnly)
            }
        } label: {
            Text(item.numberTitle)
            Text(item.numberDetail)
        }
    }

    /// The rules for the workspace's number, each with its app's icon, its
    /// name in full, a Switch to it switch and a remove button that asks
    /// first; then the note and Add App….
    private func rulesSection(_ item: SettingsWindowModel.WorkspaceItem) -> some View {
        Section {
            if item.rules.isEmpty {
                Text(SettingsWindowModel.workspaceRulesEmptyNote)
                    .foregroundStyle(.secondary)
            }
            // Rows, not a List: a List inside the grouped form gets a scroll
            // view of its own. An HStack, not LabeledContent: the grouped form
            // moves a LabeledContent's controls under its label when they do
            // not fit, while here the switch and button keep their size and a
            // long name wraps. The switch's title is a separate Text and the
            // Toggle draws no label (`SwitchOnlyLabeledContentStyle`): in a
            // grouped form a labelled Toggle spans the whole row, so it
            // squeezes the name to nothing and widens the page past the window.
            ForEach(item.rules, id: \.app) { rule in
                HStack {
                    appIcon(rule.app)
                    Text(rule.name)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Text(SettingsWindowModel.switchToggleTitle)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Toggle(
                        SettingsWindowModel.switchToggleTitle,
                        isOn: Binding(
                            get: { rule.switch },
                            set: { perform(item.ruleSetRequest(app: rule.app, switch: $0), from: .rule(rule.app)) })
                    )
                    .toggleStyle(.switch)
                    .labeledContentStyle(SwitchOnlyLabeledContentStyle())
                    .accessibilityLabel(SettingsWindowModel.switchToggleLabel(rule.name))
                    removeButton(rule)
                }
                refusalText(for: .rule(rule.app))
            }
        } header: {
            Text(SettingsWindowModel.workspaceRulesTitle)
        } footer: {
            VStack(alignment: .trailing) {
                HStack(alignment: .top) {
                    Text(SettingsWindowModel.workspaceRulesNote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button(SettingsWindowModel.addAppTitle, systemImage: "plus") { chooseApp(for: item) }
                }
                refusalText(for: .addApp)
            }
        }
    }

    private func removeButton(_ rule: SettingsWindowModel.AppRuleItem) -> some View {
        Button {
            removingRule = rule
        } label: {
            Image(systemName: "minus.circle")
        }
        .buttonStyle(.borderless)
        .help(SettingsWindowModel.removeAppLabel(rule.name))
        .accessibilityLabel(SettingsWindowModel.removeAppLabel(rule.name))
    }

    /// The app's icon, else a dashed app symbol for an app macOS cannot find.
    @ViewBuilder private func appIcon(_ app: BundleID) -> some View {
        Group {
            if let icon = AppDisplayName.icon(app) {
                Image(nsImage: icon).resizable()
            } else {
                Image(systemName: "app.dashed").resizable()
            }
        }
        .frame(width: 20, height: 20)
    }

    @ViewBuilder private func refusalText(for control: Control) -> some View {
        if let refusal, refusal.control == control {
            Text(refusal.message)
                .font(.footnote)
                .foregroundStyle(.red)
        }
    }

    /// Clears the last refusal and sends `request` as its `koko` command
    /// does; a refusal shows under `control`.
    private func perform(_ request: CommandRequest, from control: Control) {
        refusal = nil
        Task {
            if case .failure(let failure, _, _) = await engine.reply(to: request, app: "").outcome {
                refusal = Refusal(control: control, message: failure.message)
            }
        }
    }

    /// `koko prefer <number> <slot>`, or `--clear` for nil.
    private func prefer(_ slot: String?, for number: Int) {
        refusal = nil
        Task {
            if let message = await engine.setPreferredSlot(slot, for: number) {
                refusal = Refusal(control: .preferred, message: message)
            }
        }
    }

    /// Build mode works on the target display, so the display showing the
    /// workspace is focused first when it is another one.
    private func arrange(_ item: SettingsWindowModel.WorkspaceItem) {
        guard let display = item.display else { return }
        if engine.state.targetDisplay != display { engine.send(.focusDisplay(display)) }
        engine.send(.setBuildMode(true))
    }

    /// Opens a panel on /Applications for one app and rules it to the
    /// workspace's number, as `koko rule-set` does; an app ruled to another
    /// number moves here keeping its switch. An app ruled here already, or
    /// a bundle without an id, changes nothing.
    private func chooseApp(for item: SettingsWindowModel.WorkspaceItem) {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(filePath: "/Applications", directoryHint: .isDirectory)
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url,
            let id = Bundle(url: url)?.bundleIdentifier
        else { return }
        let app = BundleID(rawValue: id)
        let existing = engine.settings.appRules.first { $0.app == app }
        guard existing?.workspace != item.number else { return }
        perform(item.ruleSetRequest(app: app, switch: existing?.switch ?? false), from: .addApp)
    }
}

/// Draws a Toggle's switch alone while its label stays in the view at no
/// size. `.labelsHidden()` would draw the same, but on macOS a Toggle with
/// hidden labels loses its accessibility press action, so VoiceOver could
/// not flip it.
private struct SwitchOnlyLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 0) {
            configuration.label
                .frame(width: 0, height: 0)
                .clipped()
            configuration.content
        }
    }
}

/// A name field, the workspace's or a display's: a rename is sent on
/// Return and when the field loses focus, only of text the owner typed
/// (`NameDraft`); a rename made elsewhere refills a field nobody types in.
struct NameField: View {
    let name: String
    let rename: (String) -> Void

    @State private var draft: NameDraft
    @FocusState private var isFocused: Bool

    init(name: String, rename: @escaping (String) -> Void) {
        self.name = name
        self.rename = rename
        _draft = State(initialValue: NameDraft(name: name))
    }

    var body: some View {
        TextField(
            SettingsWindowModel.nameFieldTitle,
            text: Binding(get: { draft.text }, set: { draft.edit($0, name: name) })
        )
        .focused($isFocused)
        .onSubmit(commit)
        .onChange(of: isFocused) { if !isFocused { commit() } }
        .onChange(of: name) { draft.nameChanged(to: name) }
    }

    private func commit() {
        if let text = draft.commit(name: name) { rename(text) }
    }
}
