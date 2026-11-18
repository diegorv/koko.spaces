/// A member's id inside the state, minted from a counter (SW-43).
package struct MemberID: Hashable, Sendable {
    package let rawValue: Int

    package init(rawValue: Int) {
        self.rawValue = rawValue
    }
}

extension MemberID: CodingKeyRepresentable {
    package var codingKey: any CodingKey { IdentifierCodingKey(String(rawValue)) }

    package init?<T: CodingKey>(codingKey: T) {
        guard let rawValue = Int(codingKey.stringValue) else { return nil }
        self.init(rawValue: rawValue)
    }
}
