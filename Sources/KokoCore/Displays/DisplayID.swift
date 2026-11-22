/// A display's identity: its CoreGraphics UUID, which survives replugs, plus
/// its index among the connected displays that report the same UUID, ordered
/// by position, so two identical monitors stay apart.
package struct DisplayID: Codable, Hashable, Sendable {
    package let uuid: String
    package let index: Int

    package init(uuid: String, index: Int) {
        self.uuid = uuid
        self.index = index
    }

    /// The canonical string form, `<uuid>#<index>`.
    package var key: String { "\(uuid)#\(index)" }

    /// The id whose `key` is `key`: the text after the last `#` is the
    /// index. Nil when there is no `#` or no integer after it.
    package init?(key: String) {
        guard let separator = key.lastIndex(of: "#"),
            let index = Int(key[key.index(after: separator)...])
        else { return nil }
        self.init(uuid: String(key[..<separator]), index: index)
    }

    /// The ids of the connected displays, in the order given. Displays that
    /// report the same UUID are told apart by position: left to right, then
    /// top to bottom.
    package static func identify(_ displays: [(uuid: String, frame: Frame)]) -> [DisplayID] {
        displays.map { display in
            let index = displays.count {
                $0.uuid == display.uuid
                    && ($0.frame.x, $0.frame.y) < (display.frame.x, display.frame.y)
            }
            return DisplayID(uuid: display.uuid, index: index)
        }
    }
}

extension DisplayID: CodingKeyRepresentable {
    package var codingKey: any CodingKey { IdentifierCodingKey(key) }

    package init?<T: CodingKey>(codingKey: T) {
        self.init(key: codingKey.stringValue)
    }
}
