import AppKit
import OSLog
import Observation

// Scoped import: a plain `import KokoCore` brings in the core's `Observation`
// type, which shadows the Observation module that `@Observable` expands into.
import enum KokoCore.LoginItemStatus

/// The Launch at login checkbox's source of truth: the login item status
/// macOS last reported (story 88). koko never registers on its own; only
/// `setEnabled(_:)`, called from the checkbox, does.
@MainActor
@Observable
package final class LaunchAtLogin {
    /// Read at launch, after every tick or untick, whenever koko becomes
    /// active, and whenever a menu opens, so a change made in System Settings
    /// shows up. A menu-bar agent may not activate when its menu opens, hence
    /// the second trigger.
    package private(set) var status: LoginItemStatus

    @ObservationIgnored private let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "login-item")
    @ObservationIgnored private let service: any LoginItemService
    @ObservationIgnored private let appCenter: NotificationCenter
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []

    /// - Parameter appCenter: where koko's own activation and menu tracking are posted.
    package init(service: any LoginItemService, appCenter: NotificationCenter = .default) {
        self.service = service
        self.appCenter = appCenter
        status = service.status
        // `.main`: the notification is then delivered on the main thread.
        observers = [NSApplication.didBecomeActiveNotification, NSMenu.didBeginTrackingNotification].map { name in
            appCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
    }

    isolated deinit {
        for observer in observers { appCenter.removeObserver(observer) }
    }

    /// Registers on a tick and unregisters on an untick, once, then shows what
    /// macOS settled on. A refusal (for example when koko runs outside its
    /// app bundle) is logged and the checkbox keeps the status macOS reports.
    package func setEnabled(_ isEnabled: Bool) {
        do {
            if isEnabled {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            logger.error(
                "\(isEnabled ? "register" : "unregister", privacy: .public) failed: \(error.localizedDescription, privacy: .public)"
            )
        }
        refresh()
    }

    /// Opens the Login Items pane, where a pending approval is given.
    package func openLoginItemsSettings() {
        service.openLoginItemsSettings()
    }

    private func refresh() {
        status = service.status
    }
}
