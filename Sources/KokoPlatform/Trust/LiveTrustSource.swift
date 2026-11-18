import AppKit
import ApplicationServices

/// Reads `AXIsProcessTrusted` at start, 250 ms after the system's
/// accessibility notification, whenever koko becomes active, and every second
/// while untrusted.
@MainActor
package final class LiveTrustSource: TrustSource {
    /// The distributed notification macOS posts when an app's Accessibility
    /// entry changes.
    package static let systemNotification = Notification.Name("com.apple.accessibility.api")
    /// The notification can arrive before the value changes, so the re-read waits.
    package static let notificationDelay: Duration = .milliseconds(250)
    package static let pollInterval: Duration = .seconds(1)

    private let readTrust: () -> Bool
    private let scheduler: any Scheduler
    private let systemCenter: any SystemNotificationCenter
    private let appCenter: NotificationCenter
    private var onChange: (@MainActor (Bool) -> Void)?
    private var isTrusted = false
    private var poll: (any ScheduledCall)?
    private var pendingReread: (any ScheduledCall)?
    private var systemObserver: AnyObject?
    private var appObserver: (any NSObjectProtocol)?

    /// - Parameters:
    ///   - systemCenter: where the system's accessibility notification arrives.
    ///   - appCenter: where koko's own activation is posted.
    package init(
        readTrust: @escaping () -> Bool = { AXIsProcessTrusted() },
        scheduler: any Scheduler,
        systemCenter: any SystemNotificationCenter = LiveSystemNotificationCenter(),
        appCenter: NotificationCenter = .default
    ) {
        self.readTrust = readTrust
        self.scheduler = scheduler
        self.systemCenter = systemCenter
        self.appCenter = appCenter
    }

    isolated deinit {
        if let systemObserver { systemCenter.removeObserver(systemObserver) }
        if let appObserver { appCenter.removeObserver(appObserver) }
        poll?.cancel()
        pendingReread?.cancel()
    }

    package func start(onChange: @escaping @MainActor (Bool) -> Void) {
        self.onChange = onChange
        systemObserver = systemCenter.addObserver(forName: Self.systemNotification) { [weak self] in
            self?.scheduleReread()
        }
        // `.main`: the notification is then delivered on the main thread.
        appObserver = appCenter.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.read() }
        }
        isTrusted = readTrust()
        onChange(isTrusted)
        updatePoll()
    }

    private func scheduleReread() {
        pendingReread?.cancel()
        pendingReread = scheduler.schedule(after: Self.notificationDelay) { [weak self] in
            self?.pendingReread = nil
            self?.read()
        }
    }

    private func read() {
        let now = readTrust()
        if now != isTrusted {
            isTrusted = now
            onChange?(now)
        }
        updatePoll()
    }

    /// Keeps exactly one poll pending while untrusted, and none while trusted.
    private func updatePoll() {
        if isTrusted {
            poll?.cancel()
            poll = nil
        } else if poll == nil {
            poll = scheduler.schedule(after: Self.pollInterval) { [weak self] in
                self?.poll = nil
                self?.read()
            }
        }
    }
}
