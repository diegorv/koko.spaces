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
