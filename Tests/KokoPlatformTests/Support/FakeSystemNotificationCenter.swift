import Foundation
import KokoPlatform

/// A private notification centre: only `post(_:)` reaches its observers, so no
/// real system notification reaches a test.
@MainActor
final class FakeSystemNotificationCenter: SystemNotificationCenter {
    private final class Observer {
        let name: Notification.Name
        let handler: @MainActor () -> Void

        init(name: Notification.Name, handler: @escaping @MainActor () -> Void) {
            self.name = name
            self.handler = handler
        }
    }

    private var observers: [Observer] = []

    func addObserver(forName name: Notification.Name, _ handler: @escaping @MainActor () -> Void) -> AnyObject {
        let observer = Observer(name: name, handler: handler)
        observers.append(observer)
        return observer
    }

    func removeObserver(_ observer: AnyObject) {
        observers.removeAll { $0 === observer }
    }

    func post(_ name: Notification.Name) {
        for observer in observers where observer.name == name { observer.handler() }
    }
}
