import AppKit
import Observation

/// Whether ⌥ was held as koko's menu opened, which shows the Debug submenu.
/// The `.menu`-style `MenuBarExtra` builds its content again only when
/// something it observes changes, not on each open, so ⌥ is read when a menu
/// starts tracking, the moment `LaunchAtLogin` and `LiveNativeTilingDetector`
/// also use, and the menu observes `wasHeld`.
@MainActor
@Observable
package final class OptionKeyAtMenuOpen {
    /// True from a menu opening with ⌥ held until that menu closes, so
    /// letting ⌥ go keeps Debug while its submenu is reached.
    package private(set) var wasHeld = false

    @ObservationIgnored private let appCenter: NotificationCenter
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []

    /// - Parameters:
    ///   - appCenter: where koko's own menu tracking is posted.
    ///   - isOptionDown: the keyboard's ⌥ state now, read whether or not koko is active.
    package init(
        appCenter: NotificationCenter = .default,
        isOptionDown: @escaping @MainActor () -> Bool = { NSEvent.modifierFlags.contains(.option) }
    ) {
        self.appCenter = appCenter
        // `.main`: the notification is then delivered on the main thread.
        observers = [
            appCenter.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) {
                [weak self] _ in
                MainActor.assumeIsolated { self?.wasHeld = isOptionDown() }
            },
            appCenter.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) {
                [weak self] _ in
                MainActor.assumeIsolated { self?.wasHeld = false }
            },
        ]
    }

    isolated deinit {
        for observer in observers { appCenter.removeObserver(observer) }
    }
}
