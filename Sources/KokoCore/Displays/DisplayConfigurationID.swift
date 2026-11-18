/// The set of displays connected at one moment, as a canonical string of the
/// sorted display ids, so the same displays always give the same id.
package struct DisplayConfigurationID: Hashable, Sendable {
    package let rawValue: String

    package init(displays: [DisplayID]) {
        rawValue = displays.map(\.key).sorted().joined(separator: ",")
    }

    package init(rawValue: String) {
        self.rawValue = rawValue
    }
}

extension DisplayConfigurationID: CodingKeyRepresentable {
    package var codingKey: any CodingKey { IdentifierCodingKey(rawValue) }

    package init?<T: CodingKey>(codingKey: T) {
        self.init(rawValue: codingKey.stringValue)
    }
}

/// Encoded as the raw value alone, so the runtime state reads `1`, not `{"rawValue": 1}`.
extension DisplayConfigurationID: Codable {
    package init(from decoder: any Decoder) throws {
        try self.init(rawValue: decoder.singleValueContainer().decode(String.self))
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
