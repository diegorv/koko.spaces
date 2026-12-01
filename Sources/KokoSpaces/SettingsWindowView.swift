import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// The Settings window's content, drawn from the Settings window model and
/// the Engine's settings: a sidebar of pages with the version under it, and
/// the page picked in it, whose title is the window's. General has the Launch at login checkbox, the
/// approval row while one is pending, and the bar top inset (applied after
/// a relaunch); Workspaces the workspaces (`WorkspacesPageView`); Displays
/// the active profile and what belongs to it (`DisplaysPageView`); Hotkeys
/// the hotkeys (recorded and applied at once) and Restore Default
/// Hotkeys…; Appearance the focus border (applied at once), the accordion
/// padding and Restore Defaults…. Each Restore asks first.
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
            unavailableHotkeys: hotkeys.unavailable, appRules: settings.appRules, state: engine.state,
            workspaces: engine.state.workspaces,
            appNames: Dictionary(
                Set(
                    settings.appRules.map(\.app) + engine.state.workspaces.flatMap { $0.members.values.map(\.app) }
                        + engine.state.waitingPlaces.map(\.bundleID)
                )
                .compactMap { app in AppDisplayName.of(app).map { (app, $0) } },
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
        case .workspaces: WorkspacesPageView(engine: engine, model: model)
        case .displays: DisplaysPageView(engine: engine, model: model, navigation: navigation)
        case .hotkeys: hotkeysSections(model.hotkeySections)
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
