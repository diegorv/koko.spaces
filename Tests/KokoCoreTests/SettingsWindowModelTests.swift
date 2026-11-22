import KokoCore
import Testing

struct SettingsWindowModelTests {
    private let version = AppVersion(shortVersion: "0.1.0", build: "1")

    @Test(arguments: [
        (LoginItemStatus.enabled, [SettingsWindowModel.Item.launchAtLogin(isChecked: true)]),
        (.notRegistered, [.launchAtLogin(isChecked: false)]),
        (.requiresApproval, [.launchAtLogin(isChecked: false), .loginItemApproval]),
    ])
    func `the checkbox mirrors the login item and only a pending approval adds the approval row`(
        status: LoginItemStatus, items: [SettingsWindowModel.Item]
    ) {
        #expect(SettingsWindowModel(loginItem: status, version: version).items == items)
    }

    @Test func `the rows keep the titles they had in the menu`() {
        #expect(SettingsWindowModel.launchAtLoginTitle == "Launch at login")
        #expect(SettingsWindowModel.loginItemApprovalTitle == "Waiting for approval in System Settings…")
    }

    @Test func `the border and inset rows have their titles and the inset says it waits for a relaunch`() {
        #expect(SettingsWindowModel.focusBorderTitle == "Focus border")
        #expect(SettingsWindowModel.focusBorderColorTitle == "Color")
        #expect(SettingsWindowModel.focusBorderWidthTitle == "Width (points)")
        #expect(SettingsWindowModel.barTopInsetTitle == "Bar top inset (points)")
        #expect(SettingsWindowModel.barTopInsetNote == "Applies after koko relaunches.")
    }

    @Test func `the accordion padding row has its title`() {
        #expect(SettingsWindowModel.accordionPaddingTitle == "Accordion padding (points)")
    }

    @Test func `turning the border on starts from the system blue`() {
        #expect(SettingsWindowModel.focusBorderOnColor == FocusBorderSettings.color(fromDefaultsValue: "#0A84FF"))
    }

    @Test func `the footer shows the version and the build`() {
        #expect(SettingsWindowModel(loginItem: .notRegistered, version: version).footer == "Version 0.1.0 (1)")
    }

    @Test func `each hotkey row shows its combination, a family with the digits`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version,
            hotkeys: HotkeySettings(
                switchModifiers: [.control, .option], back: KeyCombination("`", modifiers: [.control])))

        #expect(
            model.hotkeys == [
                .init(row: .switchFamily, shortcut: "⌃⌥ 1–9", isUnavailable: false),
                .init(row: .sendFamily, shortcut: "⌃⌥⌘⇧ 1–9", isUnavailable: false),
                .init(row: .zoneFamily, shortcut: "⌃⌥⌘ F1–F9", isUnavailable: false),
                .init(row: .newWorkspace, shortcut: "⌃⌥⌘N", isUnavailable: false),
                .init(row: .buildMode, shortcut: "⌃⌥⌘M", isUnavailable: false),
                .init(row: .showAll, shortcut: "⌃⌥⌘0", isUnavailable: false),
                .init(row: .back, shortcut: "⌃`", isUnavailable: false),
                .init(row: .cycle, shortcut: "⌃⌥⌘C", isUnavailable: false),
                .init(row: .cycleVariant, shortcut: "⌃⌥⌘L", isUnavailable: false),
            ])
    }

    @Test func `a row is unavailable when any of its combinations failed to register`() {
        let hyper: KeyCombination.Modifiers = [.control, .option, .command]
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, hotkeys: HotkeySettings(),
            unavailableHotkeys: [
                KeyCombination("7", modifiers: hyper.union(.shift)), KeyCombination("0", modifiers: hyper),
            ])

        #expect(model.hotkeys.filter(\.isUnavailable).map(\.row) == [.sendFamily, .showAll])
        #expect(SettingsWindowModel.unavailableHotkeyNote == "unavailable")
    }

    @Test func `the zone row is unavailable when ⌃⌥⌘F4 failed to register`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, hotkeys: HotkeySettings(),
            unavailableHotkeys: [
                KeyCombination(KeyCombination.functionKeys[3], modifiers: [.control, .option, .command])
            ])

        #expect(model.hotkeys.filter(\.isUnavailable).map(\.row) == [.zoneFamily])
    }

    @Test func `the hotkey and restore texts`() {
        #expect(SettingsWindowModel.recordingPrompt == "Press keys…")
        #expect(
            SettingsWindowModel.hotkeysNote
                == "Click a hotkey, then press its new keys; Esc cancels. Switch and send keep the digits 1–9, zones keep F1–F9, and each takes the modifiers you press."
        )
        #expect(SettingsWindowModel.restoreDefaultsTitle == "Restore defaults")
        #expect(SettingsWindowModel.restoreDefaultsQuestion == "Restore the default settings?")
        #expect(
            SettingsWindowModel.restoreDefaultsDetail
                == "The hotkeys, the focus border and the bar top inset go back to their defaults. The inset applies after koko relaunches."
        )
    }
}
