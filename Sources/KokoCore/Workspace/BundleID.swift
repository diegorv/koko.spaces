/// An app's bundle identifier, such as `com.apple.Terminal`.
package struct BundleID: Hashable, Sendable {
    package let rawValue: String

    package init(rawValue: String) {
        self.rawValue = rawValue
    }
}
