import AppKit
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct LaunchAtLoginTests {
    private let appCenter = NotificationCenter()

    private func launchAtLogin(_ service: FakeLoginItemService) -> LaunchAtLogin {
        LaunchAtLogin(service: service, appCenter: appCenter)
    }

    @Test(arguments: [LoginItemStatus.enabled, .notRegistered, .requiresApproval])
    func `a fresh launch shows the status macOS reports and calls neither register nor unregister`(
        status: LoginItemStatus
    ) {
        let service = FakeLoginItemService(status: status)

        let launchAtLogin = launchAtLogin(service)

        #expect(launchAtLogin.status == status)
        #expect(service.registers == 0)
        #expect(service.unregisters == 0)
    }

    @Test(arguments: [
        (LoginItemStatus.enabled, [SettingsWindowModel.Item.launchAtLogin(isChecked: true), .barTopInset]),
        (.notRegistered, [.launchAtLogin(isChecked: false), .barTopInset]),
        (.requiresApproval, [.launchAtLogin(isChecked: false), .loginItemApproval, .barTopInset]),
    ])
    func `the Settings window mirrors each status the service reports`(
        status: LoginItemStatus, rows: [SettingsWindowModel.Item]
    ) {
        let launchAtLogin = launchAtLogin(FakeLoginItemService(status: status))

        let model = SettingsWindowModel(
            loginItem: launchAtLogin.status, version: AppVersion(shortVersion: "0.1.0", build: "1"))

        #expect(model.items == rows)
    }

    @Test(arguments: [LoginItemStatus.enabled, .requiresApproval])
    func `ticking calls register once and shows what macOS settled on`(settled: LoginItemStatus) {
        let service = FakeLoginItemService(status: .notRegistered)
        service.statusAfterRegister = settled
        let launchAtLogin = launchAtLogin(service)

        launchAtLogin.setEnabled(true)

        #expect(service.registers == 1)
        #expect(service.unregisters == 0)
        #expect(launchAtLogin.status == settled)
    }

    @Test func `unticking calls unregister once and shows not registered`() {
        let service = FakeLoginItemService(status: .enabled)
        let launchAtLogin = launchAtLogin(service)

        launchAtLogin.setEnabled(false)

        #expect(service.unregisters == 1)
        #expect(service.registers == 0)
        #expect(launchAtLogin.status == .notRegistered)
    }

    @Test func `a refused register leaves the checkbox showing what macOS reports`() {
        let service = FakeLoginItemService(status: .notRegistered)
        service.refuses = true
        let launchAtLogin = launchAtLogin(service)

        launchAtLogin.setEnabled(true)

        #expect(service.registers == 1)
        #expect(launchAtLogin.status == .notRegistered)
    }

    @Test func `becoming active re-reads a status changed in System Settings`() {
        let service = FakeLoginItemService(status: .requiresApproval)
        let launchAtLogin = launchAtLogin(service)

        service.status = .enabled
        appCenter.post(name: NSApplication.didBecomeActiveNotification, object: nil)

        #expect(launchAtLogin.status == .enabled)
        #expect(service.registers == 0)
        #expect(service.unregisters == 0)
    }

    @Test func `opening a menu re-reads a status changed in System Settings`() {
        let service = FakeLoginItemService(status: .requiresApproval)
        let launchAtLogin = launchAtLogin(service)

        service.status = .enabled
        appCenter.post(name: NSMenu.didBeginTrackingNotification, object: nil)

        #expect(launchAtLogin.status == .enabled)
        #expect(service.registers == 0)
        #expect(service.unregisters == 0)
    }

    @Test func `the approval row opens the Login Items pane`() {
        let service = FakeLoginItemService(status: .requiresApproval)

        launchAtLogin(service).openLoginItemsSettings()

        #expect(service.settingsOpened == 1)
    }
}
