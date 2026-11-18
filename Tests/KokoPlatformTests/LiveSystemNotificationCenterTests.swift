import Foundation
import KokoPlatform
import Testing

@MainActor
struct LiveSystemNotificationCenterTests {
    @Test func `a distributed notification reaches the observer on the main actor`() async {
        let center = LiveSystemNotificationCenter()
        // A unique name, so nothing else on the Mac posts or observes it.
        let name = Notification.Name("dev.diegorv.koko-spaces.tests.\(UUID().uuidString)")
        var deliveries = 0
        let observer = center.addObserver(forName: name) { deliveries += 1 }
        defer { center.removeObserver(observer) }

        DistributedNotificationCenter.default().postNotificationName(
            name, object: nil, userInfo: nil, deliverImmediately: true)
        let deadline = Date().addingTimeInterval(5)
        while deliveries == 0 && Date() < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }

        #expect(deliveries == 1)
    }
}
