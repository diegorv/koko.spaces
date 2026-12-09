import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// The Settings window's Displays page, drawn from the Settings window
/// model and scoped by the active profile: its picker and why it is active;
/// the connected displays drawn where macOS places them, with the selected
/// one's name field (or Name This Display…), model and UUID behind an info
/// button; the connected combination's saved arrangement; the other saved
/// arrangements; a pointer to the Workspaces page for preferred displays;
/// and the profiles. Each change goes through the Engine on the path its
/// `koko` command takes (`profile`, `display-rule`, `arrangement`), so a
/// refusal reads as the CLI's, in red under the control that made it until
/// the next change. The page follows the Engine's state and settings live.
struct DisplaysPageView: View {
    let engine: Engine
    let model: SettingsWindowModel
    let navigation: SettingsNavigation

    /// The display picked in the drawing; nil until one is picked, or once
    /// it is gone, when the page shows the first in reading order.
    @State private var selection: DisplayID?
    @State private var refusal: Refusal?
    @State private var isAddingProfile = false
    @State private var newProfileName = ""
    /// The profile whose removal waits for its confirmation.
    @State private var removingProfile: String?
    /// The slot rule whose removal waits for its confirmation, with the
    /// profile that was active when Remove Name… was clicked and the display
    /// a refusal shows under.
    @State private var removingName: (profile: String, slot: String, display: DisplayID)?
    @State private var confirmingArrangement: ArrangementConfirmation?
    @State private var ruleDraft = RuleDraft()
    @State private var isEditingRule = false
    @State private var showsOtherArrangements = false
    @State private var showsProfiles = false

    /// A control whose change can be refused.
    private enum Control: Equatable {
        case picker
        case add
        case remove(String)
        /// A connected display's name field, Remove Name… or Name This Display….
        case name(DisplayID)
        /// The connected combination's Save, Apply, Replace and Remove.
        case arrangement
        /// Another saved arrangement's remove button, by its combination.
        case removeArrangement(String)
    }

    private struct Refusal: Equatable {
        let control: Control
        let message: String
    }

    /// The name field's identity: a draft belongs to the profile and display
    /// it was typed for, so switching profile drops it.
    private struct NameFieldKey: Hashable {
        let profile: String?
        let display: DisplayID
    }

    var body: some View {
        profileSection
        connectedSection
        arrangementSection
        otherArrangementsSection
        Section {
            LabeledContent {
                Button(SettingsWindowModel.showWorkspacesTitle) { navigation.page = .workspaces }
                    // Else the row's label ("Preferred displays") names the button.
                    .accessibilityLabel(SettingsWindowModel.showWorkspacesTitle)
            } label: {
                Text(SettingsWindowModel.preferredDisplaysTitle)
                Text(SettingsWindowModel.preferredDisplaysNote)
            }
        }
        profilesSection
    }

    // MARK: Profile

    /// The picker, which offers no way back to none (only removing the
    /// active profile leaves none active), and why the active one is.
    private var profileSection: some View {
        Section {
            Picker(
                selection: Binding(
                    get: { model.activeProfile },
                    set: { picked in picked.map { changeProfile(.use(name: $0), from: .picker) } })
            ) {
                if model.activeProfile == nil {
                    Text(SettingsWindowModel.noActiveProfilePickerTitle).tag(String?.none)
                }
                ForEach(model.profiles, id: \.name) { item in
                    Text(item.name).tag(Optional(item.name))
                }
            } label: {
                Text(SettingsWindowModel.profilePickerTitle)
                if let reason = model.profileReason { Text(reason) }
            }
            refusalText(for: .picker)
        } footer: {
            Text(model.profileFooter)
        }
        .sheet(isPresented: $isEditingRule) { ruleSheet }
    }

    // MARK: Connected now

    private var connectedSection: some View {
        let selected = model.connectedDisplays.first { $0.id == selection } ?? model.connectedDisplays.first
        return Section(SettingsWindowModel.connectedDisplaysTitle) {
            DisplayMap(displays: model.connectedDisplays, selected: selected?.id) { picked in
                refusal = nil
                selection = picked
            }
            .frame(height: 170)
            if let selected {
                displayDetail(selected)
            }
        }
        .alert(
            removingName.map { SettingsWindowModel.removeRuleQuestion($0.slot) } ?? "",
            isPresented: Binding(get: { removingName != nil }, set: { if !$0 { removingName = nil } }),
            presenting: removingName
        ) { rule in
            Button(SettingsWindowModel.removeRuleButtonTitle, role: .destructive) {
                changeProfile(.removeRule(profile: rule.profile, slot: rule.slot), from: .name(rule.display))
            }
            Button("Cancel", role: .cancel) {}
        } message: { rule in
            Text(SettingsWindowModel.removeRuleDetail(rule.slot))
        }
    }

    /// The built-in panel's fixed name; a named display's name field, which
    /// renames its rule as `koko display-rule rename` does, with Remove
    /// Name…; an unnamed one's Name This Display…, which opens the slot rule
    /// dialog prefilled for the active profile.
    @ViewBuilder private func displayDetail(_ item: SettingsWindowModel.ConnectedDisplayItem) -> some View {
        switch item.kind {
        case .builtIn:
            LabeledContent(SettingsWindowModel.nameFieldTitle) { Text(item.name) }
            Text(SettingsWindowModel.builtInNote)
                .font(.callout)
                .foregroundStyle(.secondary)
        case .named(let slot):
            // The draft belongs to the profile it was typed in: a profile
            // switch discards it, and a commit from the old field renames the
            // old profile, never the new active one.
            let profile = model.activeProfile
            HStack {
                NameField(name: slot) { name in
                    guard let profile else { return }
                    changeProfile(.renameRule(profile: profile, slot: slot, to: name), from: .name(item.id))
                }
                .id(NameFieldKey(profile: profile, display: item.id))
                Button(SettingsWindowModel.removeNameTitle) {
                    guard let profile = model.activeProfile else { return }
                    removingName = (profile, slot, item.id)
                }
            }
            refusalText(for: .name(item.id))
            identity(item)
        case .unnamed(let action):
            LabeledContent {
                Button(SettingsWindowModel.nameDisplayTitle) {
                    guard let profile = model.activeProfile else { return }
                    refusal = nil
                    ruleDraft = RuleDraft(
                        profile: profile, control: .name(item.id), slot: action.suggestedSlot,
                        isUUID: action.nameText == nil, nameText: action.nameText ?? "", uuidText: item.uuid ?? "")
                    isEditingRule = true
                }
                .disabled(action.disabledReason != nil)
                .help(action.disabledReason ?? "")
            } label: {
                Text(SettingsWindowModel.notNamedTitle)
            }
            refusalText(for: .name(item.id))
            identity(item)
        }
    }

    /// The model macOS reports, whether it is main, and the UUID one hover
    /// or click away instead of on the page.
    private func identity(_ item: SettingsWindowModel.ConnectedDisplayItem) -> some View {
        LabeledContent {
            if let uuid = item.uuid {
                HStack {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.secondary)
                        .help(uuid)
                        .accessibilityLabel(uuid)
                    Button(SettingsWindowModel.copyUUIDTitle) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(uuid, forType: .string)
                    }
                }
            }
        } label: {
            Text(item.model ?? DisplayNames.unnamed)
            if item.isMain { Text(SettingsWindowModel.mainDisplayTitle) }
        }
    }

    // MARK: Saved arrangements

    /// A saved arrangements change waiting for its confirmation, on the raw
    /// `combination`, asked by its screen `title`.
    private enum ArrangementConfirmation {
        /// A save over the combination's saved arrangement.
        case replace(profile: String, combination: String, title: String)
        /// A remove, whose refusal shows under `control`.
        case remove(profile: String, combination: String, title: String, control: Control)

        var question: String {
            switch self {
            case .replace(_, _, let title): SettingsWindowModel.replaceArrangementQuestion(title)
            case .remove(_, _, let title, _): SettingsWindowModel.removeArrangementQuestion(title)
            }
        }

        var detail: String {
            switch self {
            case .replace(let profile, _, _): SettingsWindowModel.replaceArrangementDetail(profile: profile)
            case .remove(let profile, _, _, _): SettingsWindowModel.removeArrangementDetail(profile: profile)
            }
        }
    }

    /// One row per display with the workspace it shows there; Apply (at
    /// once), Replace… and Remove… (each asking first), or Save
    /// Current Arrangement while nothing is saved. With no active profile
    /// every button is disabled and says why.
    private var arrangementSection: some View {
        let current = model.currentArrangement
        return Section {
            if current.isSaved {
                ForEach(Array(current.shown.enumerated()), id: \.offset) { _, row in
                    LabeledContent(row.display) { Text(row.workspace) }
                }
            } else {
                Text(SettingsWindowModel.nothingSavedNote)
                    .foregroundStyle(.secondary)
            }
            refusalText(for: .arrangement)
        } header: {
            Text(current.heading)
        } footer: {
            HStack {
                if let line = current.savedLine { Text(line) }
                Spacer()
                if current.isSaved {
                    Button(SettingsWindowModel.applyArrangementTitle) {
                        changeArrangement(.apply(combination: current.combination), from: .arrangement)
                    }
                    .disabled(!current.canApply)
                    Button(SettingsWindowModel.replaceRowTitle) {
                        guard let profile = current.profile else { return }
                        confirmingArrangement = .replace(
                            profile: profile, combination: current.combination, title: current.title)
                    }
                    .disabled(!current.canSave)
                    Button(SettingsWindowModel.removeRowTitle) {
                        guard let profile = current.profile else { return }
                        confirmingArrangement = .remove(
                            profile: profile, combination: current.combination, title: current.title,
                            control: .arrangement)
                    }
                    .disabled(!current.canRemove)
                } else {
                    Button(SettingsWindowModel.saveArrangementTitle) { changeArrangement(.save, from: .arrangement) }
                        .disabled(!current.canSave)
                }
            }
            .help(current.disabledReason ?? "")
        }
        .alert(
            confirmingArrangement?.question ?? "",
            isPresented: Binding(
                get: { confirmingArrangement != nil }, set: { if !$0 { confirmingArrangement = nil } }),
            presenting: confirmingArrangement
        ) { confirmation in
            switch confirmation {
            case .replace(let profile, let combination, _):
                Button(SettingsWindowModel.replaceArrangementButtonTitle, role: .destructive) {
                    // `.save` saves the combination connected now; a lid close or a
                    // cable pulled while the alert was open must not overwrite another
                    // combination's saved arrangement without asking.
                    let now = model.currentArrangement
                    guard now.combination == combination, now.profile == profile else { return }
                    changeArrangement(.save, from: .arrangement)
                }
            case .remove(let profile, let combination, _, let control):
                Button(SettingsWindowModel.removeArrangementTitle, role: .destructive) {
                    changeArrangement(.remove(combination: combination), inProfile: profile, from: control)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { confirmation in
            Text(confirmation.detail)
        }
    }

    /// Collapsed: each other combination the active profile saved, with
    /// its display and workspace pairs and Remove…, which asks first.
    private var otherArrangementsSection: some View {
        Section {
            DisclosureGroup(isExpanded: $showsOtherArrangements) {
                ForEach(model.savedArrangements, id: \.combination) { item in
                    LabeledContent {
                        Button(SettingsWindowModel.removeRowTitle) {
                            guard let profile = model.currentArrangement.profile else { return }
                            confirmingArrangement = .remove(
                                profile: profile, combination: item.combination, title: item.title,
                                control: .removeArrangement(item.combination))
                        }
                        .accessibilityLabel(SettingsWindowModel.removeArrangementLabel(item.title))
                    } label: {
                        Text(item.title)
                        Text(item.shown.map { "\($0.display): \($0.workspace)" }.joined(separator: " · "))
                    }
                    refusalText(for: .removeArrangement(item.combination))
                }
            } label: {
                disclosureTitle(model.otherArrangementsTitle, isExpanded: $showsOtherArrangements)
            }
        }
    }

    /// A disclosure group's title that toggles it too: on macOS only the
    /// chevron of a DisclosureGroup does, so a click on the title would
    /// otherwise change nothing.
    private func disclosureTitle(_ title: String, isExpanded: Binding<Bool>) -> some View {
        Text(title)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .onTapGesture { withAnimation { isExpanded.wrappedValue.toggle() } }
    }

    // MARK: Profiles

    /// Collapsed: each profile with its count of named displays and
    /// Remove…, which asks first, then Add Profile…, which asks for a name.
    private var profilesSection: some View {
        Section {
            DisclosureGroup(isExpanded: $showsProfiles) {
                ForEach(model.profiles, id: \.name) { item in
                    LabeledContent {
                        Button(SettingsWindowModel.removeRowTitle) { removingProfile = item.name }
                            .accessibilityLabel(SettingsWindowModel.removeProfileLabel(item.name))
                    } label: {
                        Text(item.name)
                        Text(item.rulesTitle)
                    }
                    refusalText(for: .remove(item.name))
                }
                Button(SettingsWindowModel.addProfileTitle, systemImage: "plus") {
                    newProfileName = ""
                    isAddingProfile = true
                }
                refusalText(for: .add)
            } label: {
                disclosureTitle(model.profilesTitle, isExpanded: $showsProfiles)
            }
        }
        .alert(SettingsWindowModel.newProfileTitle, isPresented: $isAddingProfile) {
            TextField(SettingsWindowModel.profileNamePrompt, text: $newProfileName)
            Button(SettingsWindowModel.addProfileButtonTitle) {
                changeProfile(.add(name: newProfileName), from: .add)
            }
            .disabled(!SettingsWindowModel.canAddProfile(named: newProfileName))
            Button("Cancel", role: .cancel) {}
        }
        .alert(
            removingProfile.map(SettingsWindowModel.removeProfileQuestion) ?? "",
            isPresented: Binding(get: { removingProfile != nil }, set: { if !$0 { removingProfile = nil } }),
            presenting: removingProfile
        ) { name in
            Button(SettingsWindowModel.removeProfileButtonTitle, role: .destructive) {
                changeProfile(.remove(name: name), from: .remove(name))
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text(SettingsWindowModel.removeProfileDetail)
        }
    }

    // MARK: Changes

    @ViewBuilder private func refusalText(for control: Control) -> some View {
        if let refusal, refusal.control == control {
            Text(refusal.message)
                .font(.footnote)
                .foregroundStyle(.red)
        }
    }

    /// Clears the last refusal and makes `change`; a refusal shows under `control`.
    private func changeProfile(_ change: ProfileChange, from control: Control) {
        refusal = nil
        Task {
            if let message = await engine.changeProfile(change) {
                refusal = Refusal(control: control, message: message)
            }
        }
    }

    /// Clears the last refusal and runs `action`, in `profile` when given
    /// (`Engine.changeArrangement`); a refusal shows under `control`.
    private func changeArrangement(_ action: ArrangementAction, inProfile profile: String? = nil, from control: Control)
    {
        refusal = nil
        Task {
            if let message = await engine.changeArrangement(action, inProfile: profile) {
                refusal = Refusal(control: control, message: message)
            }
        }
    }

    // MARK: Slot rule dialog

    /// The slot rule dialog's fields: the profile the rule goes to, the
    /// control a refusal shows under, and both matches, so switching the
    /// picker keeps what each field holds.
    private struct RuleDraft {
        var profile = ""
        var control = Control.picker
        var slot = ""
        var isUUID = false
        var nameText = ""
        var uuidText = ""
    }

    /// The slot, Name contains or UUID, and the match; Add makes the rule as
    /// `koko display-rule add` does, and a refusal shows under the control
    /// that opened the dialog.
    private var ruleSheet: some View {
        VStack(alignment: .leading) {
            Text(SettingsWindowModel.newRuleTitle)
                .font(.headline)
            Form {
                TextField(SettingsWindowModel.slotPrompt, text: $ruleDraft.slot)
                Picker(SettingsWindowModel.matchByTitle, selection: $ruleDraft.isUUID) {
                    Text(SettingsWindowModel.matchByNameTitle).tag(false)
                    Text(SettingsWindowModel.matchByUUIDTitle).tag(true)
                }
                .pickerStyle(.segmented)
                if ruleDraft.isUUID {
                    TextField(SettingsWindowModel.matchByUUIDTitle, text: $ruleDraft.uuidText)
                        .monospaced()
                } else {
                    TextField(SettingsWindowModel.matchByNameTitle, text: $ruleDraft.nameText)
                }
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { isEditingRule = false }
                    .keyboardShortcut(.cancelAction)
                Button(SettingsWindowModel.addRuleButtonTitle) {
                    let draft = ruleDraft
                    isEditingRule = false
                    changeProfile(
                        SettingsWindowModel.addRuleChange(
                            profile: draft.profile, slot: draft.slot,
                            match: draft.isUUID ? draft.uuidText : draft.nameText, isUUID: draft.isUUID),
                        from: draft.control)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(
                    !SettingsWindowModel.canAddRule(
                        slot: ruleDraft.slot, match: ruleDraft.isUUID ? ruleDraft.uuidText : ruleDraft.nameText))
            }
        }
        .padding()
        .frame(width: 420)
    }
}

/// The connected displays drawn to scale where macOS places them (their
/// frames, top-left with y down, as SwiftUI draws), each with its name and
/// the workspace it shows; a click selects one. Layout from the
/// `prototype/settings-ux-redesign` branch's `DisplayMap`.
private struct DisplayMap: View {
    let displays: [SettingsWindowModel.ConnectedDisplayItem]
    let selected: DisplayID?
    let select: (DisplayID) -> Void

    var body: some View {
        GeometryReader { geometry in
            let frames = displays.map(\.frame)
            let minX = frames.map(\.x).min() ?? 0
            let minY = frames.map(\.y).min() ?? 0
            let width = max((frames.map { $0.x + $0.width }.max() ?? 1) - minX, 1)
            let height = max((frames.map { $0.y + $0.height }.max() ?? 1) - minY, 1)
            let scale = max(min((geometry.size.width - 24) / width, (geometry.size.height - 16) / height), 0)
            let left = (geometry.size.width - width * scale) / 2
            let top = (geometry.size.height - height * scale) / 2
            ZStack(alignment: .topLeading) {
                ForEach(displays, id: \.id) { display in
                    let isSelected = display.id == selected
                    Button {
                        select(display.id)
                    } label: {
                        VStack(spacing: 2) {
                            Text(display.name)
                                .font(.headline)
                                .lineLimit(1)
                            if let workspace = display.workspace {
                                Text(workspace)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 4)
                        .frame(
                            width: max(display.frame.width * scale - 6, 0),
                            height: max(display.frame.height * scale - 6, 0)
                        )
                        .background(Color.accentColor.opacity(0.08), in: .rect(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(
                                    isSelected ? Color.accentColor : Color.secondary.opacity(0.4),
                                    lineWidth: isSelected ? 2.5 : 1)
                        )
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel([display.name, display.workspace].compactMap { $0 }.joined(separator: ", "))
                    .offset(
                        x: left + (display.frame.x - minX) * scale + 3,
                        y: top + (display.frame.y - minY) * scale + 3)
                }
            }
        }
    }
}
