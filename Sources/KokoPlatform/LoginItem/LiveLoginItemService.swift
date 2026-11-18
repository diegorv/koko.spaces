import ServiceManagement

import enum KokoCore.LoginItemStatus

/// koko's own app bundle as a login item, through `SMAppService.mainApp`.
@MainActor
package final class LiveLoginItemService: LoginItemService {
    private let service = SMAppService.mainApp

    package init() {}

    package var status: LoginItemStatus {
        switch service.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        // `notFound`: macOS knows no login item for this bundle, which for
        // the checkbox is the same as never having registered.
        case .notRegistered, .notFound: .notRegistered
        @unknown default: .notRegistered
        }
    }

    package func register() throws {
        try service.register()
    }

    package func unregister() throws {
        try service.unregister()
    }

    package func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
