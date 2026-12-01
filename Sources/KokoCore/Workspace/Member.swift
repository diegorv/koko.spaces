/// A workspace's entry for one window. Shared windows (MVP 04) are several
/// members pointing at one window.
package struct Member: Codable, Equatable, Sendable {
    package let id: MemberID
    package var app: BundleID
    package var window: WindowKey

    package init(id: MemberID, app: BundleID, window: WindowKey) {
        self.id = id
        self.app = app
        self.window = window
    }
}
