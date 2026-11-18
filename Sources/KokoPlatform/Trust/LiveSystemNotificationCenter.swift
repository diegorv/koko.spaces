import Foundation

/// Observes the system's distributed notification centre with
/// `.deliverImmediately`: AppKit suspends distributed delivery while the app is
/// inactive, and koko, a menu bar agent, is inactive almost all the time.
@MainActor
package final class LiveSystemNotificationCenter: SystemNotificationCenter {
    /// The selector target the centre calls; the centre does not retain it.
    @MainActor
    private final class Relay: NSObject {
        let handler: @MainActor () -> Void

        init(handler: @escaping @MainActor () -> Void) {
            self.handler = handler
        }

        /// The centre calls this on the main thread while the main run loop
        /// runs, as in the app, and on another thread otherwise, as under
        /// `swift test`; so it always hops to the main queue.
        @objc nonisolated func fire(_: Notification) {
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self.handler() }
            }
        }
    }

    private let center = DistributedNotificationCenter.default()

    package init() {}

    package func addObserver(forName name: Notification.Name, _ handler: @escaping @MainActor () -> Void) -> AnyObject {
        let relay = Relay(handler: handler)
        center.addObserver(
            relay, selector: #selector(Relay.fire(_:)), name: name, object: nil,
            suspensionBehavior: .deliverImmediately)
        return relay
    }

    package func removeObserver(_ observer: AnyObject) {
        center.removeObserver(observer)
    }
}
