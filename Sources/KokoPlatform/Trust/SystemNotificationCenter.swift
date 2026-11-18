import Foundation

/// Where the system's distributed notifications arrive (SW-15).
@MainActor
package protocol SystemNotificationCenter {
    /// Calls `handler` on the main actor each time `name` is posted. The
    /// caller keeps the returned observer and passes it to `removeObserver(_:)`.
    func addObserver(forName name: Notification.Name, _ handler: @escaping @MainActor () -> Void) -> AnyObject
    func removeObserver(_ observer: AnyObject)
}
