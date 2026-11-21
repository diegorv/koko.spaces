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
}
