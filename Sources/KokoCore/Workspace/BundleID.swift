/// An app's bundle identifier, such as `com.apple.Terminal`.
package struct BundleID: Hashable, Sendable {
    package let rawValue: String

    package init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// Finder, which owns the desktop.
    package static let finder = BundleID(rawValue: "com.apple.finder")
}

/// Encoded as the raw value alone, so the runtime state reads `1`, not `{"rawValue": 1}`.
extension BundleID: Codable {
    package init(from decoder: any Decoder) throws {
        try self.init(rawValue: decoder.singleValueContainer().decode(String.self))
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
