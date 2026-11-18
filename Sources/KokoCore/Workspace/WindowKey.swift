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
