/// The string key an id becomes when it keys a dictionary, so the runtime
/// state's dictionaries are JSON objects rather than `[key, value, …]` arrays.
package struct IdentifierCodingKey: CodingKey {
    package let stringValue: String

    package init(_ stringValue: String) {
        self.stringValue = stringValue
    }

    package init?(stringValue: String) {
        self.init(stringValue)
    }

    package var intValue: Int? { nil }

    package init?(intValue: Int) {
        return nil
    }
}
