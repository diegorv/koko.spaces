import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// The Settings window's content, drawn from the Settings window model and
/// the Engine's settings: a sidebar of pages with the version under it, and
/// the page picked in it. General has the Launch at login checkbox, the
/// approval row while one is pending, and Restore defaults; Hotkeys the
/// hotkeys (recorded and applied at once); Apps the app rules and Displays
/// each workspace's preferred display (applied from the next observation);
/// Appearance the focus border (applied at once), the bar top inset (applied
/// after a relaunch) and the accordion padding.
struct SettingsWindowView: View {
    let engine: Engine
    let hotkeys: HotkeyService
    let launchAtLogin: LaunchAtLogin
    let version: AppVersion

    /// The page shown, kept while koko runs (the controller keeps this view).
    @State private var page: SettingsWindowModel.Page = .general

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
            preferredDisplays: settings.preferredDisplays,
            connectedDisplays: engine.state.displaysInReadingOrder.map(\.id), displayNames: LiveDisplayProvider.names())
        HStack(spacing: 0) {
            sidebar(footer: model.footer)
            Divider()
            VStack(alignment: .leading, spacing: 4) {
                Text(page.title)
                    .font(.title2)
                    .fontWeight(.semibold)
                if let note = page.note {
                    Text(note)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // The grouped Form scrolls on its own, so a long page never
                // grows the window past a small laptop screen.
                Form { pageContent(model) }
                    .formStyle(.grouped)
                    .padding(.horizontal, -20)
            }
            .padding(.top, 20)
            .padding(.horizontal, 20)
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
        .onChange(of: page) { stopRecording() }
        .frame(width: 680)
        .frame(minHeight: 520, idealHeight: 560)
    }

    /// One row per page, with its symbol, and the version and build under them.
    private func sidebar(footer: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            List(
                SettingsWindowModel.Page.allCases, id: \.self,
                selection: Binding(get: { page }, set: { picked in picked.map { page = $0 } })
            ) { page in
                Label(page.title, systemImage: page.symbol)
            }
            .listStyle(.sidebar)
            Text(footer)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .padding(12)
        }
        .frame(width: 180)
    }

    @ViewBuilder private func pageContent(_ model: SettingsWindowModel) -> some View {
        switch page {
        case .general: generalSections(model.items)
        case .hotkeys: hotkeysSection(model.hotkeys)
        case .apps: appsSection(model)
        case .displays: workspaceDisplaysSection(model.workspaceDisplays)
        case .appearance:
            focusBorderSection
            layoutSection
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
                    Button(SettingsWindowModel.loginItemApprovalTitle) {
                        launchAtLogin.openLoginItemsSettings()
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
        Section {
            ForEach(items, id: \.self) { item in
                LabeledContent(item.row.title) {
                    HStack {
                        if item.isUnavailable {
                            Text(SettingsWindowModel.unavailableHotkeyNote)
                                .foregroundStyle(.red)
                        }
                        Button(recording == item.row ? SettingsWindowModel.recordingPrompt : item.shortcut) {
                            if recording == item.row { stopRecording() } else { startRecording(item.row) }
                        }
                        .monospaced()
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

    /// The app rule row selected for "−".
    @State private var selectedApp: BundleID?

    /// One row per app rule with a workspace picker from 1 to 9; "+" adds a
    /// rule to workspace 1 for an app chosen in /Applications, or selects its
    /// row when it has one, and "−" removes the selected rule.
    private func appsSection(_ model: SettingsWindowModel) -> some View {
        Section {
            // Rows, not a List: a List inside the grouped form gets a scroll
            // view of its own. A click on a row selects it.
            ForEach(model.appRules, id: \.app) { item in
                Picker(
                    item.name,
                    selection: Binding(
                        get: { item.workspace }, set: { engine.setAppRule(for: item.app, workspace: $0) })
                ) {
                    ForEach(Array(zip(AppRule.numbers, model.workspaceTitles)), id: \.0) { number, title in
                        Text(title).tag(number)
                    }
                }
                .padding(4)
                .background(selectedApp == item.app ? Color.accentColor.opacity(0.2) : .clear)
                .contentShape(Rectangle())
                .onTapGesture { selectedApp = item.app }
            }
            HStack {
                Button("+") { chooseApp(among: model.appRules) }
                Button("−") {
                    guard let app = selectedApp else { return }
                    engine.setAppRule(for: app, workspace: nil)
                    selectedApp = nil
                }
                .disabled(selectedApp == nil)
            }
        }
    }

    /// Opens a panel on /Applications for one app. An app with a rule gets
    /// its row selected, another one a rule to workspace 1; a bundle without
    /// an id changes nothing.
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
        selectedApp = app
    }

    /// One pop-up per workspace number: any display, a connected display, or
    /// the saved one while it is not connected.
    private func workspaceDisplaysSection(_ rows: [SettingsWindowModel.WorkspaceDisplayItem]) -> some View {
        Section {
            ForEach(rows, id: \.number) { row in
                Picker(
                    row.title,
                    selection: Binding(
                        get: { row.selected },
                        set: { engine.setPreferredDisplay($0.display, forWorkspace: row.number) })
                ) {
                    ForEach(row.choices, id: \.self) { choice in
                        Text(choice.title).tag(choice)
                    }
                }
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
        Section {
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
                LabeledContent {
                    TextField(
                        SettingsWindowModel.focusBorderWidthTitle,
                        value: Binding(
                            get: { engine.settings.focusBorderWidth }, set: { engine.setFocusBorderWidth($0) }),
                        format: .number
                    )
                    .labelsHidden()
                    .frame(width: 80)
                } label: {
                    label(SettingsWindowModel.focusBorderWidthTitle, SettingsWindowModel.focusBorderWidthDescription)
                }
            }
        }
    }

    /// The bar top inset and the accordion padding, each a number field
    /// beside its title and description.
    private var layoutSection: some View {
        Section {
            // The Engine refuses a negative or non-finite inset.
            LabeledContent {
                TextField(
                    SettingsWindowModel.barTopInsetTitle,
                    value: Binding(get: { engine.settings.barTopInset }, set: { engine.setBarTopInset($0) }),
                    format: .number
                )
                .labelsHidden()
                .frame(width: 80)
            } label: {
                label(SettingsWindowModel.barTopInsetTitle, SettingsWindowModel.barTopInsetDescription)
            }
            // Applies at once; the Engine refuses a negative or non-finite padding.
            LabeledContent {
                TextField(
                    SettingsWindowModel.accordionPaddingTitle,
                    value: Binding(
                        get: { engine.settings.accordionPadding }, set: { engine.setAccordionPadding($0) }),
                    format: .number
                )
                .labelsHidden()
                .frame(width: 80)
            } label: {
                label(SettingsWindowModel.accordionPaddingTitle, SettingsWindowModel.accordionPaddingDescription)
            }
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
