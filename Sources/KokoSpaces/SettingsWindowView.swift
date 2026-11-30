import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// The Settings window's content, drawn from the Settings window model and
/// the Engine's settings: a sidebar of pages with the version under it, and
/// the page picked in it, whose title is the window's. General has the Launch at login checkbox, the
/// approval row while one is pending, and the bar top inset (applied after
/// a relaunch); Hotkeys the hotkeys (recorded and applied at once) and
/// Restore Default Hotkeys…; Apps the app rules and Displays
/// the connected displays (following the Engine's state live, an
/// unclassified one named as `koko display-rule add` does), each
/// workspace's preferred display (set as `koko prefer` does);
/// Profiles the active profile's picker, the profiles (added and removed as
/// `koko profile` does) and the active profile's slot rules (added and
/// removed as `koko display-rule` does), following the Engine's settings
/// live, and the saved arrangements (saved, applied and removed as `koko
/// arrangement` does), following the Engine's state live; Appearance the
/// focus border (applied at once), the accordion padding and Restore
/// Defaults…. Each Restore asks first.
struct SettingsWindowView: View {
    let engine: Engine
    let hotkeys: HotkeyService
    let launchAtLogin: LaunchAtLogin
    let version: AppVersion
    /// The page shown, kept while koko runs (the controller keeps it).
    let navigation: SettingsNavigation

    private var page: SettingsWindowModel.Page { navigation.page }

    var body: some View {
        let settings = engine.settings
        let model = SettingsWindowModel(
            loginItem: launchAtLogin.status, version: version, hotkeys: settings.hotkeys,
            unavailableHotkeys: hotkeys.unavailable, appRules: settings.appRules,
            workspaceNames: Dictionary(
                engine.state.workspaces.compactMap { workspace in workspace.number.map { ($0, workspace.name) } },
                uniquingKeysWith: { first, _ in first }),
            workspaces: engine.state.workspaces,
            appNames: Dictionary(
                settings.appRules.compactMap { rule in AppDisplayName.of(rule.app).map { (rule.app, $0) } },
                uniquingKeysWith: { first, _ in first }),
            connectedDisplays: engine.state.displaysInReadingOrder, profiles: settings.profiles,
            activeProfile: settings.activeProfile, arrangements: CommandReply.ArrangementsListing(state: engine.state))
        NavigationSplitView {
            sidebar(footer: model.footer)
        } detail: {
            // The grouped Form scrolls on its own, so a long page never
            // grows the window past a small laptop screen.
            Form { pageContent(model) }
                .formStyle(.grouped)
                .navigationTitle(page.title)
        }
        .sheet(isPresented: $isEditingRule) { ruleSheet }
        // The local monitor sees only the key window's presses, and closing
        // the window resigns it, so koko's hotkeys never stay unregistered.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            stopRecording()
        }
        .onDisappear { stopRecording() }
        // A recording on a page no longer shown would take the next press unseen.
        .onChange(of: navigation.page) { stopRecording() }
        .frame(minWidth: 680, idealWidth: 680, minHeight: 520, idealHeight: 560)
    }

    /// One row per page, with its symbol, and the version and build under them.
    private func sidebar(footer: String) -> some View {
        List(
            SettingsWindowModel.Page.allCases, id: \.self,
            selection: Binding(get: { page }, set: { picked in picked.map { navigation.page = $0 } })
        ) { page in
            Label(page.title, systemImage: page.symbol)
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Text(footer)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
        }
        // A settings window always shows its pages, so the sidebar cannot be hidden.
        .toolbar(removing: .sidebarToggle)
        .navigationSplitViewColumnWidth(180)
    }

    @ViewBuilder private func pageContent(_ model: SettingsWindowModel) -> some View {
        switch page {
        case .general: generalSections(model.items)
        case .hotkeys: hotkeysSections(model.hotkeySections)
        case .apps: appsSection(model)
        case .displays:
            connectedDisplaysSection(model)
            workspaceDisplaysSection(
                model.workspaceDisplays, arrangement: model.workspaceDisplaysArrangement,
                reason: model.activeProfile == nil ? SettingsWindowModel.noActivePreferenceReason : nil,
                hint: model.workspaceDisplaysHint)
        case .profiles:
            profilesSections(model)
            slotRulesSection(model)
            savedArrangementsSection(model)
        case .appearance:
            focusBorderSection
            layoutSection
        }
    }

    /// The page's note on how its rows work, in the header of one of its sections.
    @ViewBuilder private var note: some View {
        if let note = page.note {
            Text(note)
                .font(.callout)
                .fontWeight(.regular)
                .foregroundStyle(.secondary)
                .textCase(nil)
        }
    }

    /// A row's title with its description under it. The two texts stay
    /// direct children of the label, not wrapped in a stack, so the Form
    /// draws the second one smaller and secondary.
    @ViewBuilder private func label(_ title: String, _ description: String) -> some View {
        Text(title)
        Text(description)
    }

    @ViewBuilder private func generalSections(_ items: [SettingsWindowModel.Item]) -> some View {
        Section {
            ForEach(items, id: \.self) { item in
                switch item {
                case .launchAtLogin(let isChecked):
                    // The box shows what macOS reports, not what was clicked.
                    Toggle(isOn: Binding(get: { isChecked }, set: { launchAtLogin.setEnabled($0) })) {
                        label(SettingsWindowModel.launchAtLoginTitle, SettingsWindowModel.launchAtLoginDescription)
                    }
                case .loginItemApproval:
                    LabeledContent {
                        Button(SettingsWindowModel.loginItemApprovalButtonTitle) {
                            launchAtLogin.openLoginItemsSettings()
                        }
                    } label: {
                        label(
                            SettingsWindowModel.loginItemApprovalTitle,
                            SettingsWindowModel.loginItemApprovalDescription)
                    }
                case .barTopInset:
                    // The Engine refuses a negative or non-finite inset.
                    numberRow(
                        SettingsWindowModel.barTopInsetTitle, SettingsWindowModel.barTopInsetDescription,
                        value: Binding(get: { engine.settings.barTopInset }, set: { engine.setBarTopInset($0) }))
                }
            }
        }
    }

    /// A recorded press a row refused, shown under that row until the next recording.
    private struct Refusal: Equatable {
        let row: HotkeyRow
        let message: String
    }

    /// The row recording a press; nil while none is.
    @State private var recording: HotkeyRow?
    @State private var refusal: Refusal?
    @State private var isConfirmingHotkeysRestore = false
    @State private var recorder = HotkeyRecorder()

    /// One titled section per group of hotkey rows, then how to record and
    /// Restore Default Hotkeys…, which asks first. Each row's button shows
    /// its combination; a click records the next press, a second click
    /// stops. A row macOS or another app refused says so beside its button.
    @ViewBuilder private func hotkeysSections(_ sections: [SettingsWindowModel.HotkeySection]) -> some View {
        ForEach(sections, id: \.title) { section in
            Section(section.title) {
                hotkeyRows(section.items)
            }
        }
        Section {
            HStack {
                Text(SettingsWindowModel.recordHotkeyNote)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(SettingsWindowModel.restoreHotkeysButtonTitle) {
                    // A recording keeps the table unregistered, so it ends before the reset lands.
                    stopRecording()
                    isConfirmingHotkeysRestore = true
                }
            }
        }
        .alert(SettingsWindowModel.restoreHotkeysQuestion, isPresented: $isConfirmingHotkeysRestore) {
            Button(SettingsWindowModel.restoreHotkeysConfirmTitle, role: .destructive) {
                refusal = nil
                engine.restoreDefaultHotkeys()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(SettingsWindowModel.restoreHotkeysDetail)
        }
    }

    @ViewBuilder private func hotkeyRows(_ items: [SettingsWindowModel.HotkeyItem]) -> some View {
        ForEach(items, id: \.self) { item in
            LabeledContent {
                HStack {
                    if item.isUnavailable {
                        Label(
                            SettingsWindowModel.unavailableHotkeyNote, systemImage: "exclamationmark.triangle.fill"
                        )
                        .foregroundStyle(.red)
                    }
                    shortcutButton(item)
                }
            } label: {
                Text(item.row.title)
                if let hint = item.row.hint { Text(hint) }
            }
            if let refusal, refusal.row == item.row {
                Text(refusal.message)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }

    /// The combination as a button: a click records the next press, a
    /// second click stops; prominent while it records.
    @ViewBuilder private func shortcutButton(_ item: SettingsWindowModel.HotkeyItem) -> some View {
        let isRecording = recording == item.row
        let button = Button(isRecording ? SettingsWindowModel.recordingPrompt : item.shortcut) {
            if isRecording { stopRecording() } else { startRecording(item.row) }
        }
        .monospaced()
        if isRecording { button.buttonStyle(.borderedProminent) } else { button.buttonStyle(.bordered) }
    }

    /// The app rule whose removal waits for its confirmation.
    @State private var removingAppRule: SettingsWindowModel.AppRuleItem?

    /// One row per app rule, on one line, with a workspace picker from 1 to 9, a "Switch
    /// to its workspace" toggle and a button that removes it after asking, a note while
    /// there is none, and Add App…, which adds a rule to workspace 1 for an
    /// app chosen in /Applications.
    private func appsSection(_ model: SettingsWindowModel) -> some View {
        Section {
            if model.appRules.isEmpty {
                Text(SettingsWindowModel.appsEmptyNote)
                    .foregroundStyle(.secondary)
            }
            // Rows, not a List: a List inside the grouped form gets a scroll
            // view of its own.
            // An HStack, not LabeledContent: the grouped form moves a
            // LabeledContent's controls under its label when they do not fit,
            // so a long name gave its row two lines. Here the controls keep
            // their size (the picker up to its cap) and only the name gives
            // way, truncated.
            ForEach(model.appRules, id: \.app) { item in
                HStack {
                    Text(item.name)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(item.name)
                    Spacer()
                    Picker(
                        SettingsWindowModel.workspacePickerLabel(item.name),
                        selection: Binding(
                            get: { item.workspace }, set: { engine.setAppRule(for: item.app, workspace: $0) })
                    ) {
                        ForEach(Array(zip(AppRule.numbers, model.workspaceTitles)), id: \.0) { number, title in
                            Text(title).tag(number)
                        }
                    }
                    .labelsHidden()
                    // Capped, not fixedSize: workspace names are free text, and a
                    // long one would push the row's controls past its edge. The
                    // priority keeps the picker's width ahead of the name's.
                    .frame(maxWidth: 160)
                    .layoutPriority(1)
                    .accessibilityLabel(SettingsWindowModel.workspacePickerLabel(item.name))
                    Toggle(
                        SettingsWindowModel.switchToggleTitle,
                        isOn: Binding(
                            get: { item.switch },
                            set: { engine.setAppRule(for: item.app, workspace: item.workspace, switch: $0) })
                    )
                    .toggleStyle(.checkbox)
                    .fixedSize()
                    .accessibilityLabel(SettingsWindowModel.switchToggleLabel(item.name))
                    Button {
                        removingAppRule = item
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                    .help(SettingsWindowModel.removeAppLabel(item.name))
                    .accessibilityLabel(SettingsWindowModel.removeAppLabel(item.name))
                }
            }
        } header: {
            note
        } footer: {
            HStack {
                Spacer()
                Button(SettingsWindowModel.addAppTitle, systemImage: "plus") { chooseApp(among: model.appRules) }
            }
        }
        .alert(
            removingAppRule.map { SettingsWindowModel.removeAppQuestion($0.name) } ?? "",
            isPresented: Binding(get: { removingAppRule != nil }, set: { if !$0 { removingAppRule = nil } }),
            presenting: removingAppRule
        ) { item in
            Button(SettingsWindowModel.removeAppButtonTitle, role: .destructive) {
                engine.setAppRule(for: item.app, workspace: nil)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text(SettingsWindowModel.removeAppDetail)
        }
    }

    /// Opens a panel on /Applications for one app. An app without a rule
    /// gets one to workspace 1; an app with a rule, or a bundle without an
    /// id, changes nothing.
    private func chooseApp(among rules: [SettingsWindowModel.AppRuleItem]) {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(filePath: "/Applications", directoryHint: .isDirectory)
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url,
            let id = Bundle(url: url)?.bundleIdentifier
        else { return }
        let app = BundleID(rawValue: id)
        if !rules.contains(where: { $0.app == app }) { engine.setAppRule(for: app, workspace: 1) }
    }

    /// One row per connected display with its name, its slot and whether it
    /// is main; a row with a UUID has a button that copies it, for `koko
    /// display-rule add-uuid`, and an unclassified one "Name This Display…",
    /// which opens the slot rule dialog prefilled for the active profile.
    private func connectedDisplaysSection(_ model: SettingsWindowModel) -> some View {
        Section {
            ForEach(model.connectedDisplays, id: \.id) { row in
                LabeledContent {
                    HStack {
                        Text(DisplayNames.slot(row.slot))
                        if let action = row.nameAction {
                            Button(SettingsWindowModel.nameDisplayTitle) {
                                guard let profile = model.activeProfile else { return }
                                editRule(
                                    RuleDraft(
                                        profile: profile, control: .nameDisplay(row.id), slot: action.suggestedSlot,
                                        isUUID: action.nameText == nil, nameText: action.nameText ?? "",
                                        uuidText: row.uuid ?? ""))
                            }
                            .controlSize(.small)
                            .disabled(action.disabledReason != nil)
                            .help(action.disabledReason ?? "")
                        }
                        if let uuid = row.uuid {
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(uuid, forType: .string)
                            } label: {
                                Image(systemName: "doc.on.doc")
                            }
                            .buttonStyle(.borderless)
                            .help(SettingsWindowModel.copyUUIDTitle)
                            .accessibilityLabel(SettingsWindowModel.copyUUIDTitle)
                        }
                    }
                } label: {
                    Text(row.isMain ? "\(row.name) · \(SettingsWindowModel.mainDisplayTitle)" : row.name)
                    if let uuid = row.uuid {
                        Text(uuid)
                            .monospaced()
                            .textSelection(.enabled)
                    }
                }
                profileRefusalText(for: .nameDisplay(row.id))
            }
        } header: {
            Text(SettingsWindowModel.connectedDisplaysTitle)
        } footer: {
            if let footer = model.connectedDisplaysFooter {
                Text(footer)
            }
        }
    }

    /// The line on the connected combination's saved arrangement, then one
    /// row per listed workspace number (`workspaceDisplays`) with a picker of its preferred slot:
    /// choosing a slot is `koko prefer <number> <slot>`, "None" `--clear`.
    /// With no active profile there is no line, the pickers are disabled and the footer says why.
    private func workspaceDisplaysSection(
        _ rows: [SettingsWindowModel.WorkspaceDisplayItem], arrangement: SettingsWindowModel.DisplaysArrangementItem?,
        reason: String?, hint: String?
    ) -> some View {
        Section {
            if let arrangement {
                VStack(alignment: .leading, spacing: 2) {
                    Text(arrangement.title)
                    ForEach(arrangement.shown, id: \.self) { line in
                        Text(line).foregroundStyle(.secondary)
                    }
                }
            }
            ForEach(rows, id: \.number) { row in
                Picker(
                    row.title,
                    selection: Binding(
                        get: { row.preferredSlot },
                        set: { picked in prefer(picked, for: row.number) })
                ) {
                    ForEach(row.slots, id: \.self) { slot in
                        Text(slot.map(DisplayNames.slot) ?? SettingsWindowModel.noPreferenceTitle).tag(slot)
                    }
                }
                .disabled(row.disabledReason != nil)
                .help(row.disabledReason ?? "")
                profileRefusalText(for: .prefer(row.number))
            }
        } header: {
            note
        } footer: {
            if reason != nil || hint != nil {
                VStack(alignment: .leading) {
                    if let reason {
                        Text(reason)
                    }
                    if let hint {
                        Text(hint)
                    }
                }
            }
        }
    }

    /// Clears the last refusal and sets `number`'s preferred slot; a refusal shows under its row.
    private func prefer(_ slot: String?, for number: Int) {
        profileRefusal = nil
        Task {
            if let message = await engine.setPreferredSlot(slot, for: number) {
                profileRefusal = ProfileRefusal(control: .prefer(number), message: message)
            }
        }
    }

    /// A control of the Profiles or Displays page whose profile change can be refused.
    private enum ProfileControl: Equatable {
        case picker
        case add
        case remove(String)
        /// A connected display's "Name This Display…".
        case nameDisplay(DisplayID)
        case addRule
        /// A slot rule's remove button, by its slot.
        case removeRule(String)
        /// A workspace number's preferred-slot picker.
        case prefer(Int)
        /// The connected combination's Save, Apply and Remove.
        case arrangement
        /// A saved arrangement's remove button, by its combination.
        case removeArrangement(String)
    }

    /// A profile change the Engine refused, shown under the control that
    /// made it until the next change.
    private struct ProfileRefusal: Equatable {
        let control: ProfileControl
        let message: String
    }

    @State private var profileRefusal: ProfileRefusal?
    @State private var isAddingProfile = false
    @State private var newProfileName = ""
    /// The profile whose removal waits for its confirmation.
    @State private var removingProfile: String?

    /// The active profile's picker, which offers no way back to none (only
    /// removing the active profile leaves none active), then one row per
    /// profile with its rule count and a remove button that asks first, and
    /// Add Profile…, which asks for a name. Each change goes through the
    /// Engine as `koko profile` does.
    @ViewBuilder private func profilesSections(_ model: SettingsWindowModel) -> some View {
        Section {
            if model.profiles.isEmpty {
                Text(SettingsWindowModel.profilesEmptyNote)
                    .foregroundStyle(.secondary)
            } else {
                Picker(
                    SettingsWindowModel.activeProfileTitle,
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
                }
                profileRefusalText(for: .picker)
            }
        } header: {
            note
        }
        Section {
            ForEach(model.profiles, id: \.name) { item in
                LabeledContent(item.name) {
                    HStack {
                        Text(item.rulesTitle)
                        Button {
                            removingProfile = item.name
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help(SettingsWindowModel.removeProfileLabel(item.name))
                        .accessibilityLabel(SettingsWindowModel.removeProfileLabel(item.name))
                    }
                }
                profileRefusalText(for: .remove(item.name))
            }
        } footer: {
            VStack(alignment: .trailing) {
                Button(SettingsWindowModel.addProfileTitle, systemImage: "plus") {
                    newProfileName = ""
                    isAddingProfile = true
                }
                profileRefusalText(for: .add)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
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

    @ViewBuilder private func profileRefusalText(for control: ProfileControl) -> some View {
        if let profileRefusal, profileRefusal.control == control {
            Text(profileRefusal.message)
                .font(.footnote)
                .foregroundStyle(.red)
        }
    }

    /// Clears the last refusal and makes `change`; a refusal shows under `control`.
    private func changeProfile(_ change: ProfileChange, from control: ProfileControl) {
        profileRefusal = nil
        Task {
            if let message = await engine.changeProfile(change) {
                profileRefusal = ProfileRefusal(control: control, message: message)
            }
        }
    }

    /// The slot rule whose removal waits for its confirmation, with the
    /// profile that was active when its button was clicked.
    @State private var removingSlotRule: (profile: String, slot: String)?

    /// The active profile's slot rules, each with its match and a remove
    /// button that asks first (`koko display-rule remove`), and "Add Rule…", which opens the
    /// slot rule dialog empty; disabled, with the reason, while no profile is active.
    private func slotRulesSection(_ model: SettingsWindowModel) -> some View {
        Section {
            ForEach(model.slotRules, id: \.self) { rule in
                LabeledContent(rule.slot) {
                    HStack {
                        Text(rule.match)
                        Button {
                            guard let profile = model.activeProfile else { return }
                            removingSlotRule = (profile, rule.slot)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help(SettingsWindowModel.removeRuleLabel(rule.slot))
                        .accessibilityLabel(SettingsWindowModel.removeRuleLabel(rule.slot))
                    }
                }
                profileRefusalText(for: .removeRule(rule.slot))
            }
        } header: {
            Text(model.slotRulesTitle)
        } footer: {
            VStack(alignment: .trailing) {
                Button(SettingsWindowModel.addRuleTitle, systemImage: "plus") {
                    guard let profile = model.activeProfile else { return }
                    editRule(
                        RuleDraft(
                            profile: profile, control: .addRule, slot: "", isUUID: false, nameText: "", uuidText: ""))
                }
                .disabled(model.activeProfile == nil)
                .help(model.activeProfile == nil ? SettingsWindowModel.noActiveProfileReason : "")
                profileRefusalText(for: .addRule)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .alert(
            removingSlotRule.map { SettingsWindowModel.removeRuleQuestion($0.slot) } ?? "",
            isPresented: Binding(get: { removingSlotRule != nil }, set: { if !$0 { removingSlotRule = nil } }),
            presenting: removingSlotRule
        ) { rule in
            Button(SettingsWindowModel.removeRuleButtonTitle, role: .destructive) {
                changeProfile(.removeRule(profile: rule.profile, slot: rule.slot), from: .removeRule(rule.slot))
            }
            Button("Cancel", role: .cancel) {}
        } message: { rule in
            Text(SettingsWindowModel.removeRuleDetail(rule.slot))
        }
    }

    /// A saved arrangements change waiting for its confirmation, on the raw
    /// `combination`, asked by its screen `title`.
    private enum ArrangementConfirmation {
        /// A save over the combination's saved arrangement.
        case replace(profile: String, combination: String, title: String)
        /// A remove, whose refusal shows under `control`.
        case remove(profile: String, combination: String, title: String, control: ProfileControl)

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

    @State private var confirmingArrangement: ArrangementConfirmation?

    /// The connected combination, "Saved" or "Not saved", what it saved, and
    /// Save Current Arrangement (asking first when it replaces one), Apply
    /// and Remove (asking first); then one row per other combination the
    /// active profile saved, each listing the workspace each slot shows, with
    /// a remove button that asks first. Each goes through
    /// the Engine as `koko arrangement` does; with no active profile every
    /// button is disabled and the footer says why.
    private func savedArrangementsSection(_ model: SettingsWindowModel) -> some View {
        let current = model.currentArrangement
        return Section {
            LabeledContent {
                Text(current.status)
            } label: {
                Text(current.title)
                arrangementSubtitle(shown: current.shown, savedLine: current.savedLine)
            }
            HStack {
                Spacer()
                Button(SettingsWindowModel.saveArrangementTitle) {
                    if current.isSaved, let profile = current.profile {
                        confirmingArrangement = .replace(
                            profile: profile, combination: current.combination, title: current.title)
                    } else {
                        changeArrangement(.save, from: .arrangement)
                    }
                }
                .disabled(!current.canSave)
                Button(SettingsWindowModel.applyArrangementTitle) {
                    changeArrangement(.apply(combination: current.combination), from: .arrangement)
                }
                .disabled(!current.canApply)
                Button(SettingsWindowModel.removeArrangementTitle) {
                    guard let profile = current.profile else { return }
                    confirmingArrangement = .remove(
                        profile: profile, combination: current.combination, title: current.title,
                        control: .arrangement)
                }
                .disabled(!current.canRemove)
            }
            .help(current.disabledReason ?? "")
            profileRefusalText(for: .arrangement)
            ForEach(model.savedArrangements, id: \.combination) { item in
                LabeledContent {
                    Button {
                        guard let profile = current.profile else { return }
                        confirmingArrangement = .remove(
                            profile: profile, combination: item.combination, title: item.title,
                            control: .removeArrangement(item.combination))
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                    .help(SettingsWindowModel.removeArrangementLabel(item.title))
                    .accessibilityLabel(SettingsWindowModel.removeArrangementLabel(item.title))
                } label: {
                    Text(item.title)
                    arrangementSubtitle(shown: item.shown, savedLine: item.savedLine)
                }
                profileRefusalText(for: .removeArrangement(item.combination))
            }
        } header: {
            Text(SettingsWindowModel.savedArrangementsTitle)
        } footer: {
            if let reason = current.disabledReason {
                Text(reason)
            }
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
            case .remove(_, let combination, _, let control):
                Button(SettingsWindowModel.removeArrangementTitle, role: .destructive) {
                    changeArrangement(.remove(combination: combination), from: control)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { confirmation in
            Text(confirmation.detail)
        }
    }

    /// One subtitle under a saved arrangement's combination: one line per
    /// slot, then the save time; nothing when both are empty.
    @ViewBuilder private func arrangementSubtitle(shown: [String], savedLine: String?) -> some View {
        let lines = shown + [savedLine].compactMap { $0 }
        if !lines.isEmpty {
            Text(lines.joined(separator: "\n"))
        }
    }

    /// Clears the last refusal and runs `action`; a refusal shows under `control`.
    private func changeArrangement(_ action: ArrangementAction, from control: ProfileControl) {
        profileRefusal = nil
        Task {
            if let message = await engine.changeArrangement(action) {
                profileRefusal = ProfileRefusal(control: control, message: message)
            }
        }
    }

    /// The slot rule dialog's fields: the profile the rule goes to, the
    /// control a refusal shows under, and both matches, so switching the
    /// picker keeps what each field holds.
    private struct RuleDraft {
        var profile = ""
        var control = ProfileControl.addRule
        var slot = ""
        var isUUID = false
        var nameText = ""
        var uuidText = ""
    }

    @State private var ruleDraft = RuleDraft()
    @State private var isEditingRule = false

    private func editRule(_ draft: RuleDraft) {
        ruleDraft = draft
        isEditingRule = true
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

    /// Unregisters koko's hotkeys, so the press reaches the window and
    /// switches nothing, and records the next press on `row`.
    private func startRecording(_ row: HotkeyRow) {
        refusal = nil
        recording = row
        engine.beginHotkeyRecording()
        recorder.start { hotkey in
            switch row.recording(hotkey.keys, in: engine.settings.hotkeys) {
            case .accepted(let hotkeys): engine.setHotkeys(hotkeys)
            case .refused(let message): refusal = Refusal(row: row, message: message)
            case .cancelled: break
            }
            stopRecording()
        }
    }

    /// Ends any recording; the hotkey service registers the table again.
    private func stopRecording() {
        guard recording != nil else { return }
        recorder.stop()
        recording = nil
        engine.endHotkeyRecording()
    }

    /// The colour the border had when it was last turned off, so turning it
    /// back on restores it. Off writes no colour to `settings.json`, so it is
    /// kept only until koko quits (the controller keeps this view).
    @State private var colorBeforeOff: FocusBorderSettings.Color?

    /// Off is no colour, so no border; the colour and the width show only while it is on.
    @ViewBuilder private var focusBorderSection: some View {
        Section(SettingsWindowModel.focusBorderSectionTitle) {
            Toggle(
                isOn: Binding(
                    get: { engine.settings.focusBorderColor != nil },
                    set: { isOn in
                        if isOn {
                            engine.setFocusBorderColor(colorBeforeOff ?? SettingsWindowModel.focusBorderOnColor)
                        } else {
                            colorBeforeOff = engine.settings.focusBorderColor
                            engine.setFocusBorderColor(nil)
                        }
                    })
            ) {
                label(SettingsWindowModel.focusBorderTitle, SettingsWindowModel.focusBorderDescription)
            }
            if let color = engine.settings.focusBorderColor {
                ColorPicker(
                    selection: Binding(
                        get: { CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: color.alpha) },
                        // A colour that does not convert is ignored, never taken as "off".
                        set: { picked in Self.color(of: picked).map { engine.setFocusBorderColor($0) } }),
                    supportsOpacity: true
                ) {
                    label(SettingsWindowModel.focusBorderColorTitle, SettingsWindowModel.focusBorderColorDescription)
                }
                // The Engine refuses a width that is not finite and positive.
                numberRow(
                    SettingsWindowModel.focusBorderWidthTitle, SettingsWindowModel.focusBorderWidthDescription,
                    value: Binding(get: { engine.settings.focusBorderWidth }, set: { engine.setFocusBorderWidth($0) }))
            }
        }
    }

    @State private var isConfirmingAppearanceRestore = false

    /// The accordion padding, then Restore Defaults…, which asks first.
    @ViewBuilder private var layoutSection: some View {
        Section(SettingsWindowModel.layoutSectionTitle) {
            // Applies at once; the Engine refuses a negative or non-finite padding.
            numberRow(
                SettingsWindowModel.accordionPaddingTitle, SettingsWindowModel.accordionPaddingDescription,
                value: Binding(get: { engine.settings.accordionPadding }, set: { engine.setAccordionPadding($0) }))
        }
        Section {
            HStack {
                Spacer()
                Button(SettingsWindowModel.restoreAppearanceButtonTitle) { isConfirmingAppearanceRestore = true }
            }
        } footer: {
            Text(SettingsWindowModel.restoreAppearanceFooter)
        }
        .alert(SettingsWindowModel.restoreAppearanceQuestion, isPresented: $isConfirmingAppearanceRestore) {
            Button(SettingsWindowModel.restoreAppearanceConfirmTitle, role: .destructive) {
                engine.restoreDefaultAppearance()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(SettingsWindowModel.restoreAppearanceDetail)
        }
    }

    /// A bordered number field with a stepper beside its title and
    /// description. A step past what the Engine accepts changes nothing.
    private func numberRow(_ title: String, _ description: String, value: Binding<Double>) -> some View {
        LabeledContent {
            HStack(spacing: 4) {
                TextField(title, value: value, format: .number)
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                Stepper(title, value: value, step: 1)
                    .labelsHidden()
            }
        } label: {
            label(title, description)
        }
    }

    /// The picked colour in sRGB, each component kept within 0 to 1 so it
    /// writes as `#RRGGBBAA`; nil when it does not convert to sRGB.
    private static func color(of picked: CGColor) -> FocusBorderSettings.Color? {
        guard let srgb = NSColor(cgColor: picked)?.usingColorSpace(.sRGB) else { return nil }
        func unit(_ value: CGFloat) -> Double { min(max(Double(value), 0), 1) }
        return FocusBorderSettings.Color(
            red: unit(srgb.redComponent), green: unit(srgb.greenComponent), blue: unit(srgb.blueComponent),
            alpha: unit(srgb.alphaComponent))
    }
}
