import AppKit

/// The signals that ask the Engine for a fresh observation: each scanned app's
/// Accessibility notifications, NSWorkspace's app launch, terminate,
/// activate, hide, unhide and wake, display reconfiguration, and the screen
/// locking, whose observation flushes a pending runtime-state write. Activations
/// and focus changes also become `activated` events. A service, so it exists
/// only while koko is trusted.
///
/// Every callback, from any thread, goes into one `AsyncStream` consumed by
/// one loop on the main actor, so the signals reach the Engine in the order
/// they came (SW-7).
@MainActor
package final class LiveObservationTriggers: Service {
    private enum Trigger: Sendable {
        case scan
        case windowDestroyed(windowID: UInt32)
        case appActivated(Engine.AppActivationNotice)
        case focusChanged(pid: Int32, windowID: UInt32?)
    }

    /// Set by the composition root once the Engine exists; the Engine owns this service.
    package weak var engine: Engine?
    private let windowSystem: LiveWindowSystem
    private var observers: [(center: NotificationCenter, token: any NSObjectProtocol)] = []
    private let systemCenter = LiveSystemNotificationCenter()
    private var lockObserver: AnyObject?
    private var continuation: AsyncStream<Trigger>.Continuation?
    private var loop: Task<Void, Never>?

    package init(windowSystem: LiveWindowSystem) {
        self.windowSystem = windowSystem
    }

    package func start() {
        guard loop == nil else { return }
        let (triggers, continuation) = AsyncStream.makeStream(of: Trigger.self)
        self.continuation = continuation
        // SW-11, SW-37: stored, cancelled in `stop()`, and holding `self` weakly.
        loop = Task { [weak self] in
            for await trigger in triggers {
                self?.handle(trigger)
            }
        }

        let workspace = NSWorkspace.shared.notificationCenter
        let scanNames = [
            NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didHideApplicationNotification, NSWorkspace.didUnhideApplicationNotification,
            NSWorkspace.didWakeNotification,
        ]
        for name in scanNames {
            observe(name, on: workspace) { _ in continuation.yield(.scan) }
        }
        observe(NSWorkspace.didActivateApplicationNotification, on: workspace) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let pid = app?.processIdentifier else { return }
            // observe registers this callback on the main queue.
            MainActor.assumeIsolated {
                if let notice = self?.engine?.appActivationReceived(pid: pid) {
                    continuation.yield(.appActivated(notice))
                }
            }
        }
        observe(NSApplication.didChangeScreenParametersNotification, on: .default) { _ in
            continuation.yield(.scan)
        }
        lockObserver = systemCenter.addObserver(forName: Self.screenLocked) { continuation.yield(.scan) }
        windowSystem.startWatching { pid, notification in
            switch notification {
            case .windowsChanged: continuation.yield(.scan)
            case .windowDestroyed(let windowID): continuation.yield(.windowDestroyed(windowID: windowID))
            case .focusChanged(let windowID): continuation.yield(.focusChanged(pid: pid, windowID: windowID))
            }
        }
    }

    package func stop() {
        for observer in observers {
            observer.center.removeObserver(observer.token)
        }
        observers = []
        if let lockObserver { systemCenter.removeObserver(lockObserver) }
        lockObserver = nil
        windowSystem.stopWatching()
        continuation?.finish()
        continuation = nil
        loop?.cancel()
        loop = nil
    }

    /// Posted by the system when the screen locks.
    private static let screenLocked = Notification.Name("com.apple.screenIsLocked")

    private func observe(
        _ name: Notification.Name, on center: NotificationCenter, _ action: @escaping @Sendable (Notification) -> Void
    ) {
        observers.append((center, center.addObserver(forName: name, object: nil, queue: .main, using: action)))
    }

    private func handle(_ trigger: Trigger) {
        switch trigger {
        case .scan:
            engine?.requestScan()
        case .windowDestroyed(let windowID):
            // Noted before the scan it asks for, which then carries it.
            windowSystem.noteDestroyed(windowID)
            engine?.requestScan()
        case .focusChanged(let pid, let windowID):
            // At once for a window already tracked, and again after the scan
            // for one that has just opened.
            engine?.send(.activated(pid: pid, focusedWindow: windowID))
            engine?.requestScan(thenActivate: pid)
        case .appActivated(let notice):
            // NSWorkspace names the app, not its window: the scan reads the
            // frontmost window.
            engine?.requestScan(after: notice)
        }
    }
}
