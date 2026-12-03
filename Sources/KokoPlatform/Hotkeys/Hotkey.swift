import AppKit

import struct KokoCore.KeyCombination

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

    /// The Carbon key codes (`kVK_ANSI_…`, `kVK_LeftArrow`, `kVK_RightArrow`,
    /// `kVK_Escape` and `kVK_F1`…`kVK_F9` in Events.h) of every key in
    /// `KeyCombination.bindableKeys`, of Esc and of
    /// `KeyCombination.functionKeys`. They are key positions on a US layout.
    private static let keyCodes: [Character: UInt32] = [
        "A": 0x00, "S": 0x01, "D": 0x02, "F": 0x03, "H": 0x04, "G": 0x05, "Z": 0x06, "X": 0x07, "C": 0x08,
        "V": 0x09, "B": 0x0B, "Q": 0x0C, "W": 0x0D, "E": 0x0E, "R": 0x0F, "Y": 0x10, "T": 0x11, "O": 0x1F,
        "U": 0x20, "I": 0x22, "P": 0x23, "L": 0x25, "J": 0x26, "K": 0x28, "N": 0x2D, "M": 0x2E,
        "0": 0x1D, "1": 0x12, "2": 0x13, "3": 0x14, "4": 0x15, "5": 0x17, "6": 0x16, "7": 0x1A, "8": 0x1C, "9": 0x19,
        "=": 0x18, "-": 0x1B, "]": 0x1E, "[": 0x21, "'": 0x27, ";": 0x29, "\\": 0x2A, ",": 0x2B, "/": 0x2C,
        ".": 0x2F, "`": 0x32, "←": 0x7B, "→": 0x7C, "⎋": 0x35,
    ].merging(zip(KeyCombination.functionKeys, [0x7A, 0x78, 0x63, 0x76, 0x60, 0x61, 0x62, 0x64, 0x65])) { $1 }

    private static let characters = Dictionary(uniqueKeysWithValues: keyCodes.map { ($1, $0) })

    private static let modifierPairs: [(KeyCombination.Modifiers, Modifiers)] = [
        (.control, .control), (.option, .option), (.command, .command), (.shift, .shift),
    ]

    /// The hotkey for `keys`; nil for a key with no known key code.
    package init?(_ keys: KeyCombination) {
        guard let keyCode = Self.keyCodes[keys.key] else { return nil }
        self.init(
            keyCode: keyCode,
            modifiers: Modifiers(Self.modifierPairs.filter { keys.modifiers.contains($0.0) }.map(\.1)))
    }

    /// The hotkey a key-down event names, from its `keyCode` and
    /// `modifierFlags`; flags other than ⌃⌥⌘⇧ (Caps Lock, Fn) are ignored.
    package init(keyCode: UInt16, eventFlags: NSEvent.ModifierFlags) {
        let pairs: [(NSEvent.ModifierFlags, Modifiers)] = [
            (.control, .control), (.option, .option), (.command, .command), (.shift, .shift),
        ]
        self.init(keyCode: UInt32(keyCode), modifiers: Modifiers(pairs.filter { eventFlags.contains($0.0) }.map(\.1)))
    }

    /// The key combination this hotkey is, the inverse of `init?(_:)`; nil
    /// for a key code outside the table, such as F10 or the up arrow.
    package var keys: KeyCombination? {
        Self.characters[keyCode].map { KeyCombination($0, modifiers: keyModifiers) }
    }

    /// The modifier symbols in ⌃⌥⌘⇧ order, as "⌃⌥⌘⇧"; empty with none.
    package var modifierSymbols: String { keyModifiers.symbols }

    private var keyModifiers: KeyCombination.Modifiers {
        KeyCombination.Modifiers(Self.modifierPairs.filter { modifiers.contains($0.1) }.map(\.0))
    }

    /// ⌃⌥⌘1; `kVK_ANSI_1` is 0x12.
    package static let controlOptionCommand1 = Hotkey(keyCode: 0x12, modifiers: [.control, .option, .command])
    /// Esc with no modifier; `kVK_Escape` is 0x35.
    package static let escape = Hotkey(keyCode: 0x35, modifiers: [])
}
