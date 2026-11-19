import Foundation

/// Posts the distributed notification the bar registers as a sketchybar
/// event, with no payload, delivered at once even while koko is in the
/// background.
package final class LiveDeskChangeNotifier: DeskChangeNotifier {
    /// The name in the bar bridge's Contract (`.scratch/bar-bridge/spec.md`).
    package static let deskChanged = Notification.Name("dev.diegorv.koko-spaces.deskChanged")

    private let name: Notification.Name

    package init(name: Notification.Name = deskChanged) {
        self.name = name
    }

    package func post() {
        DistributedNotificationCenter.default().postNotificationName(
            name, object: nil, userInfo: nil, deliverImmediately: true)
    }
}
