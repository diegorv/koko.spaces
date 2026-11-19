import Foundation
import KokoPlatform
import Testing

@MainActor
struct LiveDeskChangeNotifierTests {
    @Test func `a post reaches an observer of the distributed notification`() async {
        // A unique name, so nothing else on the Mac posts or observes it.
        let name = Notification.Name("dev.diegorv.koko-spaces.tests.\(UUID().uuidString)")
        let center = LiveSystemNotificationCenter()
        var deliveries = 0
        let observer = center.addObserver(forName: name) { deliveries += 1 }
        defer { center.removeObserver(observer) }

        LiveDeskChangeNotifier(name: name).post()
        let deadline = Date().addingTimeInterval(5)
        while deliveries == 0 && Date() < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }

        #expect(deliveries == 1)
    }
}
