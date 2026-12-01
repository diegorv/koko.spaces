/// The app and the last non-empty title koko keeps for a tracked window. A
/// window that leaves a waiting place copies them onto it.
package struct Fingerprint: Codable, Equatable, Sendable {
    package var app: BundleID
    package var title: String?

    package init(app: BundleID, title: String?) {
        self.app = app
        self.title = title
    }
}
