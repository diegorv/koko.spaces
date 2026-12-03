import ApplicationServices
import KokoPlatform
import Testing

/// When the Accessibility side of one app writes a line: an observer that
/// macOS refused once per run, dropped windows when their counts change.
struct AccessibilityReportsTests {
    @Test func `an app's first registration failure in a run writes one line, a later one none`() {
        var reports = AccessibilityReports()

        let first = reports.registrationFailed(
            pid: 502, notification: kAXWindowCreatedNotification, error: .cannotComplete)
        let later = reports.registrationFailed(pid: 502, notification: kAXMovedNotification, error: .failure)

        #expect(first == "observer for pid 502 failed: AXWindowCreated -25204")
        #expect(later == nil)
    }

    @Test func `a notification already registered is no failure and does not use up the app's line`() {
        var reports = AccessibilityReports()

        let registered = reports.registrationFailed(
            pid: 502, notification: kAXMovedNotification, error: .notificationAlreadyRegistered)
        let refused = reports.registrationFailed(pid: 502, notification: "create", error: .failure)

        #expect(registered == nil)
        #expect(refused == "observer for pid 502 failed: create -25200")
    }

    @Test func `dropped windows are written when their counts change, not on every scan`() {
        var reports = AccessibilityReports()

        let lines = [
            DroppedWindows(unlisted: 0, noFrame: 0), DroppedWindows(unlisted: 1, noFrame: 0),
            DroppedWindows(unlisted: 1, noFrame: 0), DroppedWindows(unlisted: 1, noFrame: 2),
            DroppedWindows(unlisted: 0, noFrame: 0), DroppedWindows(unlisted: 0, noFrame: 0),
        ].map { reports.scanned(pid: 502, dropped: $0) }

        #expect(
            lines == [
                nil, "pid 502 dropped windows: id0 or unlisted 1, no frame 0", nil,
                "pid 502 dropped windows: id0 or unlisted 1, no frame 2",
                "pid 502 dropped windows: id0 or unlisted 0, no frame 0", nil,
            ])
    }
}
