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
        (LoginItemStatus.enabled, [StatusMenuModel.Item.launchAtLogin(isChecked: true)]),
        (.notRegistered, [.launchAtLogin(isChecked: false)]),
        (.requiresApproval, [.launchAtLogin(isChecked: false), .loginItemApproval]),
    ])
    func `the menu mirrors each status the service reports`(status: LoginItemStatus, rows: [StatusMenuModel.Item]) {
        let launchAtLogin = launchAtLogin(FakeLoginItemService(status: status))

        let items = StatusMenuModel(
            state: WorkspaceState(), trust: .trusted, isNativeTilingOn: false, loginItem: launchAtLogin.status
        ).items

        let afterWorkspaces = Array(items.drop { if case .workspace = $0 { true } else { false } })
        #expect(
            afterWorkspaces
                == [.newWorkspace, .arrangeWorkspace, .showAll, .rename, .deleteMenu(rows: [], isEnabled: false)]
                + rows
                + [.debug, .quit])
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
