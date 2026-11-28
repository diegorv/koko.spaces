import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// The Settings window's content, drawn from the Settings window model and
/// the Engine's settings: a sidebar of pages with the version under it, and
/// the page picked in it, whose title is the window's. General has the Launch at login checkbox, the
/// approval row while one is pending, and Restore defaults; Hotkeys the
/// hotkeys (recorded and applied at once); Apps the app rules and Displays
/// the connected displays (following the Engine's state live), each
/// workspace's preferred display (applied from the next observation);
/// Profiles the active profile's picker, the profiles (added and removed as
/// `koko profile` does) and the active profile's slot rules, following the
/// Engine's settings live; Appearance the focus border (applied at once), the bar top inset (applied
/// after a relaunch) and the accordion padding.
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
            appNames: Dictionary(
                settings.appRules.compactMap { rule in AppDisplayName.of(rule.app).map { (rule.app, $0) } },
                uniquingKeysWith: { first, _ in first }),
            connectedDisplays: engine.state.displaysInReadingOrder, profiles: settings.profiles,
            activeProfile: settings.activeProfile)
        NavigationSplitView {
            sidebar(footer: model.footer)
        } detail: {
            // The grouped Form scrolls on its own, so a long page never
            // grows the window past a small laptop screen.
            Form { pageContent(model) }
                .formStyle(.grouped)
                .navigationTitle(page.title)
        }
        .alert(SettingsWindowModel.restoreDefaultsQuestion, isPresented: $isConfirmingRestore) {
            Button(SettingsWindowModel.restoreDefaultsTitle, role: .destructive) {
                refusal = nil
                engine.restoreDefaults()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(SettingsWindowModel.restoreDefaultsDetail)
        }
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
        case .hotkeys: hotkeysSection(model.hotkeys)
        case .apps: appsSection(model)
        case .displays:
            connectedDisplaysSection(model)
            workspaceDisplaysSection(model.workspaceDisplays, hint: model.workspaceDisplaysHint)
        case .profiles:
            profilesSections(model)
            slotRulesSection(model)
        case .appearance:
            focusBorderSection
            layoutSection
        }
    }

    /// The page's note on how its rows work, as the header of its one section.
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
                }
            }
        }
        Section {
            LabeledContent {
                Button(SettingsWindowModel.restoreDefaultsButtonTitle) {
                    stopRecording()
                    isConfirmingRestore = true
                }
            } label: {
                label(SettingsWindowModel.restoreDefaultsTitle, SettingsWindowModel.restoreDefaultsDescription)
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
    @State private var isConfirmingRestore = false
    @State private var recorder = HotkeyRecorder()

    /// One button per hotkey row showing its combination; a click records
    /// the next press, a second click stops. A row macOS or another app
    /// refused says so beside its button.
    private func hotkeysSection(_ items: [SettingsWindowModel.HotkeyItem]) -> some View {
        Section(header: note) {
            ForEach(items, id: \.self) { item in
                LabeledContent(item.row.title) {
                    HStack {
                        if item.isUnavailable {
                            Label(
                                SettingsWindowModel.unavailableHotkeyNote, systemImage: "exclamationmark.triangle.fill"
                            )
                            .foregroundStyle(.red)
                        }
                        shortcutButton(item)
                    }
                }
                if let refusal, refusal.row == item.row {
                    Text(refusal.message)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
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

    /// One row per app rule with a workspace picker from 1 to 9, a "Switch
    /// to its workspace" toggle and a button that removes it, a note while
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
            ForEach(model.appRules, id: \.app) { item in
                LabeledContent(item.name) {
                    HStack {
                        Picker(
                            item.name,
                            selection: Binding(
                                get: { item.workspace }, set: { engine.setAppRule(for: item.app, workspace: $0) })
                        ) {
                            ForEach(Array(zip(AppRule.numbers, model.workspaceTitles)), id: \.0) { number, title in
                                Text(title).tag(number)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                        Toggle(
                            SettingsWindowModel.switchToggleTitle,
                            isOn: Binding(
                                get: { item.switch },
                                set: { engine.setAppRule(for: item.app, workspace: item.workspace, switch: $0) }))
                        Button {
                            engine.setAppRule(for: item.app, workspace: nil)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help(SettingsWindowModel.removeAppLabel(item.name))
                        .accessibilityLabel(SettingsWindowModel.removeAppLabel(item.name))
                    }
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
    /// is main, read-only; a row with a UUID has a button that copies it,
    /// for `koko display-rule add-uuid`.
    private func connectedDisplaysSection(_ model: SettingsWindowModel) -> some View {
        Section {
            ForEach(model.connectedDisplays, id: \.id) { row in
                LabeledContent {
                    HStack {
                        Text(row.slot)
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
            }
        } header: {
            Text(SettingsWindowModel.connectedDisplaysTitle)
        } footer: {
            if let footer = model.connectedDisplaysFooter {
                Text(footer)
            }
        }
    }

    /// One row per workspace number with its preferred slot, read-only:
    /// `koko prefer` sets it.
    private func workspaceDisplaysSection(_ rows: [SettingsWindowModel.WorkspaceDisplayItem], hint: String?)
        -> some View
    {
        Section {
            ForEach(rows, id: \.number) { row in
                LabeledContent(row.title, value: row.slot)
            }
        } header: {
            note
        } footer: {
            if let hint {
                Text(hint)
            }
        }
    }

    /// A control of the Profiles page whose change can be refused.
    private enum ProfileControl: Equatable {
        case picker
        case add
        case remove(String)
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

    /// The active profile's slot rules, read-only: `koko display-rule` edits them.
    private func slotRulesSection(_ model: SettingsWindowModel) -> some View {
        Section(model.slotRulesTitle) {
            ForEach(model.slotRules, id: \.self) { rule in
                LabeledContent(rule.slot, value: rule.match)
            }
        }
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

    /// The bar top inset and the accordion padding.
    private var layoutSection: some View {
        Section(SettingsWindowModel.layoutSectionTitle) {
            // The Engine refuses a negative or non-finite inset.
            numberRow(
                SettingsWindowModel.barTopInsetTitle, SettingsWindowModel.barTopInsetDescription,
                value: Binding(get: { engine.settings.barTopInset }, set: { engine.setBarTopInset($0) }))
            // Applies at once; the Engine refuses a negative or non-finite padding.
            numberRow(
                SettingsWindowModel.accordionPaddingTitle, SettingsWindowModel.accordionPaddingDescription,
                value: Binding(get: { engine.settings.accordionPadding }, set: { engine.setAccordionPadding($0) }))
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
