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

    @Test func `turning the border on starts from the system blue`() {
        #expect(SettingsWindowModel.focusBorderOnColor == FocusBorderSettings.color(fromDefaultsValue: "#0A84FF"))
    }

    @Test func `the footer shows the version and the build`() {
        #expect(SettingsWindowModel(loginItem: .notRegistered, version: version).footer == "Version 0.1.0 (1)")
    }
}
