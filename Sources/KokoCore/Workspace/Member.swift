/// A workspace's entry for one window. Shared windows (MVP 04) are several
/// members pointing at one window.
package struct Member: Codable, Equatable, Sendable {
    package let id: MemberID
    package var app: BundleID
    /// Nil is the one encoding of a missing app (MVP 02); always set in MVP 01.
    package var window: WindowKey?
    /// A snapshot kept only while the member is missing.
    package var fingerprint: Fingerprint?

    package init(id: MemberID, app: BundleID, window: WindowKey?, fingerprint: Fingerprint?) {
        self.id = id
        self.app = app
        self.window = window
        self.fingerprint = fingerprint
    }
}
