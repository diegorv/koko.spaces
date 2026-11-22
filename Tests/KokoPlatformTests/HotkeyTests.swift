import AppKit
import KokoCore
import KokoPlatform
import Testing

struct HotkeyTests {
    @Test func `every key a binding can use has a key code`() {
        let missing = KeyCombination.bindableKeys.filter { Hotkey(KeyCombination($0, modifiers: [.control])) == nil }

        #expect(missing.isEmpty)
    }

    /// Rows from Carbon's Events.h (`kVK_ANSI_…`, `kVK_Escape`).
    @Test(arguments: [
        (Character("A"), UInt32(0x00)), ("Z", 0x06), ("Q", 0x0C), ("L", 0x25), ("N", 0x2D), ("1", 0x12),
        ("0", 0x1D), ("-", 0x1B), ("=", 0x18), ("[", 0x21), ("]", 0x1E), (";", 0x29), ("'", 0x27),
        (",", 0x2B), (".", 0x2F), ("/", 0x2C), ("\\", 0x2A), ("`", 0x32), ("⎋", 0x35),
    ])
    func `a key maps to its US key code`(key: Character, keyCode: UInt32) {
        #expect(Hotkey(KeyCombination(key, modifiers: []))?.keyCode == keyCode)
    }

    @Test func `the modifiers map to Carbon's masks`() {
        let hotkey = Hotkey(KeyCombination("B", modifiers: [.control, .option, .command, .shift]))

        #expect(hotkey == Hotkey(keyCode: 0x0B, modifiers: [.control, .option, .command, .shift]))
        #expect(hotkey?.modifiers.rawValue == UInt32(0x1000 | 0x0800 | 0x0100 | 0x0200))
    }

    @Test func `a key with no key code gives no hotkey`() {
        #expect(Hotkey(KeyCombination("n", modifiers: [.control])) == nil)
        #expect(Hotkey(KeyCombination("é", modifiers: [.control])) == nil)
    }

    @Test func `every key a binding can use and Esc come back from their key code`() {
        let keys = KeyCombination.bindableKeys.union(["⎋"])
        let mismatched = keys.filter { key in
            let keys = KeyCombination(key, modifiers: [.control, .shift])
            return Hotkey(keys)?.keys != keys
        }

        #expect(mismatched.isEmpty)
    }

    @Test func `a key code with no character gives no key combination`() {
        // `kVK_F10` and `kVK_UpArrow`.
        #expect(Hotkey(keyCode: 0x6D, modifiers: [.control]).keys == nil)
        #expect(Hotkey(keyCode: 0x7E, modifiers: [.control]).keys == nil)
    }

    /// `kVK_RightArrow` and `kVK_LeftArrow`, from Carbon's Events.h.
    @Test(arguments: [(Character("→"), UInt32(0x7C)), ("←", 0x7B)])
    func `the right and left arrows map to their key codes`(key: Character, keyCode: UInt32) {
        #expect(Hotkey(KeyCombination(key, modifiers: [.control, .option, .command]))?.keyCode == keyCode)
    }

    @Test func `an arrow key-down, which carries the Fn and numeric pad flags, gives back ⌃⌥⌘→`() {
        let hotkey = Hotkey(keyCode: 0x7C, eventFlags: [.control, .option, .command, .function, .numericPad])

        #expect(hotkey.keys == KeyCombination("→", modifiers: [.control, .option, .command]))
        #expect(hotkey.keys?.name == "⌃⌥⌘→")
    }

    /// `kVK_F1` to `kVK_F9`, from Carbon's Events.h.
    @Test(
        arguments: zip(KeyCombination.functionKeys, [0x7A, 0x78, 0x63, 0x76, 0x60, 0x61, 0x62, 0x64, 0x65] as [UInt32]))
    func `F1 to F9 map to their key codes and come back from them`(key: Character, keyCode: UInt32) {
        let keys = KeyCombination(key, modifiers: [.control, .option, .command])

        #expect(Hotkey(keys)?.keyCode == keyCode)
        #expect(Hotkey(keyCode: keyCode, modifiers: [.control, .option, .command]).keys == keys)
    }

    @Test func `a key event's modifier flags become the hotkey's modifiers and other flags are ignored`() {
        let hotkey = Hotkey(keyCode: 0x2D, eventFlags: [.control, .option, .command, .capsLock, .function])

        #expect(hotkey == Hotkey(keyCode: 0x2D, modifiers: [.control, .option, .command]))
        #expect(hotkey.keys == KeyCombination("N", modifiers: [.control, .option, .command]))
        #expect(Hotkey(keyCode: 0x12, eventFlags: [.shift]).keys == KeyCombination("1", modifiers: [.shift]))
        #expect(Hotkey(keyCode: 0x35, eventFlags: []).keys == .escape)
    }
}
