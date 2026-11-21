/// A key pressed together with modifier keys, as a hotkey binding names it.
/// The platform turns it into the system's key code.
package struct KeyCombination: Hashable, Sendable {
    /// The modifier keys held with the key.
    package struct Modifiers: OptionSet, Hashable, Sendable {
        package let rawValue: Int

        package init(rawValue: Int) {
            self.rawValue = rawValue
        }

        package static let control = Modifiers(rawValue: 1 << 0)
        package static let option = Modifiers(rawValue: 1 << 1)
        package static let command = Modifiers(rawValue: 1 << 2)
        package static let shift = Modifiers(rawValue: 1 << 3)

        /// The modifier symbols in ⌃⌥⌘⇧ order, as "⌃⌥⌘⇧".
        package var symbols: String {
            let symbols: [(Modifiers, String)] = [(.control, "⌃"), (.option, "⌥"), (.command, "⌘"), (.shift, "⇧")]
            return symbols.filter { contains($0.0) }.map(\.1).joined()
        }
    }

    /// The character printed on the key: a digit, an uppercase letter, or ⎋ for Esc.
    package let key: Character
    package let modifiers: Modifiers

    package init(_ key: Character, modifiers: Modifiers) {
        self.key = key
        self.modifiers = modifiers
    }

    /// Esc with no modifier.
    package static let escape = KeyCombination("⎋", modifiers: [])

    /// The keys a hotkey in the settings can use: the uppercase letters, the
    /// digits and the US punctuation keys, the keys that print one character
    /// on a US layout. The platform has a key code for each.
    package static let bindableKeys = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-=[];',./\\`")

    /// The key as a menu's key equivalent takes it: a letter in lowercase,
    /// since an uppercase one adds ⇧.
    package var keyEquivalent: Character { key.lowercased().first ?? key }

    /// The modifier symbols in ⌃⌥⌘⇧ order, then the key, as "⌃⌥⌘⇧3".
    package var name: String { modifiers.symbols + String(key) }
}
