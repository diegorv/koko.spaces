/// What koko remembers to recognise a window once its live binding is gone:
/// the app and the last non-empty title. MVP 02 adds fields.
package struct Fingerprint: Codable, Equatable, Sendable {
    package var app: BundleID
    package var title: String?

    package init(app: BundleID, title: String?) {
        self.app = app
        self.title = title
    }
}
