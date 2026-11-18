/// A zone's stable id inside its zone layout, minted from a counter (SW-43).
package struct ZoneID: Hashable, Sendable {
    package let rawValue: Int

    package init(rawValue: Int) {
        self.rawValue = rawValue
    }
}

extension ZoneID: CodingKeyRepresentable {
    package var codingKey: any CodingKey { IdentifierCodingKey(String(rawValue)) }

    package init?<T: CodingKey>(codingKey: T) {
        guard let rawValue = Int(codingKey.stringValue) else { return nil }
        self.init(rawValue: rawValue)
    }
}

/// Encoded as the raw value alone, so the runtime state reads `1`, not `{"rawValue": 1}`.
extension ZoneID: Codable {
    package init(from decoder: any Decoder) throws {
        try self.init(rawValue: decoder.singleValueContainer().decode(Int.self))
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
