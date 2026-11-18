/// koko's own id for a window, the only window id the core knows. It survives
/// a native-tab swap that changes the window's CoreGraphics id.
package struct WindowKey: Hashable, Sendable {
    package let rawValue: Int

    package init(rawValue: Int) {
        self.rawValue = rawValue
    }
}

extension WindowKey: CodingKeyRepresentable {
    package var codingKey: any CodingKey { IdentifierCodingKey(String(rawValue)) }

    package init?<T: CodingKey>(codingKey: T) {
        guard let rawValue = Int(codingKey.stringValue) else { return nil }
        self.init(rawValue: rawValue)
    }
}

/// Encoded as the raw value alone, so the runtime state reads `1`, not `{"rawValue": 1}`.
extension WindowKey: Codable {
    package init(from decoder: any Decoder) throws {
        try self.init(rawValue: decoder.singleValueContainer().decode(Int.self))
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
