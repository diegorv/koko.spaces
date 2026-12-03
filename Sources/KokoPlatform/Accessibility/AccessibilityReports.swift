import ApplicationServices
import Synchronization

/// The windows an app lists in `kAXWindows` that a scan left out. A window
/// the app does not list at all leaves no trace here.
package struct DroppedWindows: Equatable, Sendable {
    /// With CoreGraphics id 0, or not in the CoreGraphics window list.
    package var unlisted: Int
    /// Without a readable frame.
    package var noFrame: Int

    package init(unlisted: Int = 0, noFrame: Int = 0) {
        self.unlisted = unlisted
        self.noFrame = noFrame
    }
}

/// The lines the Accessibility side of one app writes, each only when it
/// says something new: the app's first refused observer registration of the
/// run, and its dropped windows when their counts change.
package struct AccessibilityReports: Sendable {
    private var hasRegistrationFailure = false
    private var dropped = DroppedWindows()

    package init() {}

    /// The line for a registration of `notification` (or `create`, the observer)
    /// that macOS answered with `error`; nil once the app has had its line,
    /// and for a notification already registered, which is no failure.
    package mutating func registrationFailed(pid: Int32, notification: String, error: AXError) -> String? {
        guard error != .notificationAlreadyRegistered, !hasRegistrationFailure else { return nil }
        hasRegistrationFailure = true
        return "observer for pid \(pid) failed: \(notification) \(error.rawValue)"
    }

    /// The line for a scan that dropped `dropped`; nil when the counts are
    /// those of the app's last scan, or none for its first.
    package mutating func scanned(pid: Int32, dropped: DroppedWindows) -> String? {
        guard dropped != self.dropped else { return nil }
        self.dropped = dropped
        return "pid \(pid) dropped windows: id0 or unlisted \(dropped.unlisted), no frame \(dropped.noFrame)"
    }
}

/// One app's `AccessibilityReports`, kept while the app runs and handed to
/// each worker it gets: an app that stops being scanned and comes back (its
/// activation policy changed) keeps its pid and the lines already written.
/// Locked, since a released worker's thread may still be ending while the
/// next one starts.
package final class AppAccessibilityReports: Sendable {
    private let reports = Mutex(AccessibilityReports())

    package init() {}

    package func update<T: Sendable>(_ body: (inout AccessibilityReports) -> T) -> T {
        reports.withLock { body(&$0) }
    }
}
