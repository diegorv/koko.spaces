import AppKit

/// Finds another koko through NSWorkspace's running applications and asks it
/// to show itself with a distributed notification.
package final class LiveInstanceDetector: InstanceDetector {
    /// The request a second copy posts; the running instance observes it.
    package static let showRequest = Notification.Name("dev.diegorv.koko-spaces.show")

    private let bundleID: String

    package init(bundleID: String) {
        self.bundleID = bundleID
    }

    package func isAnotherInstanceRunning() -> Bool {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains {
            $0.processIdentifier != ownPID
        }
    }

    package func askRunningInstanceToShow() {
        DistributedNotificationCenter.default().postNotificationName(
            Self.showRequest, object: nil, userInfo: nil, deliverImmediately: true)
    }
}
