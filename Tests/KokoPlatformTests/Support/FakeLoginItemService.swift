import KokoCore
import KokoPlatform

/// A login item that lives in memory: it records each call and reports the
/// status a test sets, or the one the last call settled on.
@MainActor
final class FakeLoginItemService: LoginItemService {
    struct Refused: Error {}

    var status: LoginItemStatus
    /// What a register settles on; `.requiresApproval` plays a user who has
    /// not allowed koko in System Settings yet.
    var statusAfterRegister = LoginItemStatus.enabled
    /// When true, register and unregister throw and leave the status as it is.
    var refuses = false
    private(set) var registers = 0
    private(set) var unregisters = 0
    private(set) var settingsOpened = 0

    init(status: LoginItemStatus) {
        self.status = status
    }

    func register() throws {
        registers += 1
        if refuses { throw Refused() }
        status = statusAfterRegister
    }

    func unregister() throws {
        unregisters += 1
        if refuses { throw Refused() }
        status = .notRegistered
    }

    func openLoginItemsSettings() {
        settingsOpened += 1
    }
}
