/// A key with its modifiers, in Carbon's terms, as `RegisterEventHotKey` takes it.
package struct Hotkey: Hashable, Sendable {
    /// The modifier keys held with the key. The raw values are Carbon's
    /// modifier masks (`cmdKey`, `shiftKey`, `optionKey`, `controlKey`).
    package struct Modifiers: OptionSet, Hashable, Sendable {
        package let rawValue: UInt32

        package init(rawValue: UInt32) {
            self.rawValue = rawValue
        }

        package static let command = Modifiers(rawValue: 0x0100)
        package static let shift = Modifiers(rawValue: 0x0200)
        package static let option = Modifiers(rawValue: 0x0800)
        package static let control = Modifiers(rawValue: 0x1000)
    }

    /// The Carbon virtual key code (`kVK_…`).
    package var keyCode: UInt32
    package var modifiers: Modifiers

    package init(keyCode: UInt32, modifiers: Modifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// ⌃⌥⌘1; `kVK_ANSI_1` is 0x12.
    package static let controlOptionCommand1 = Hotkey(keyCode: 0x12, modifiers: [.control, .option, .command])
    /// Esc with no modifier; `kVK_Escape` is 0x35.
    package static let escape = Hotkey(keyCode: 0x35, modifiers: [])
}
