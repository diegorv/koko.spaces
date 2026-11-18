import KokoPlatform

/// Plays another koko that is running or not, and counts the requests to show it.
@MainActor
final class FakeInstanceDetector: InstanceDetector {
    var isAnotherRunning: Bool
    private(set) var showRequests = 0

    init(isAnotherRunning: Bool) {
        self.isAnotherRunning = isAnotherRunning
    }

    func isAnotherInstanceRunning() -> Bool {
        isAnotherRunning
    }

    func askRunningInstanceToShow() {
        showRequests += 1
    }
}
