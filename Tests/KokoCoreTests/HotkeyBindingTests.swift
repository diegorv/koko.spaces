import KokoCore
import Testing

struct HotkeyBindingTests {
    private let hyper: KeyCombination.Modifiers = [.control, .option, .command]

    @Test func `every binding maps its key combination to the expected event`() {
        let digits: [Character] = ["1", "2", "3", "4", "5", "6", "7", "8", "9"]
        let switches = zip(1..., digits).map { number, digit in
            HotkeyBinding(keys: KeyCombination(digit, modifiers: hyper), event: .switchToNumber(number))
        }
        let sends = zip(1..., digits).map { number, digit in
            HotkeyBinding(
                keys: KeyCombination(digit, modifiers: hyper.union(.shift)), event: .sendFrontWindow(toNumber: number))
        }
        let newWorkspace = HotkeyBinding(keys: KeyCombination("N", modifiers: hyper), event: .newWorkspace)

        #expect(HotkeyBinding.table == switches + sends + [newWorkspace])
    }

    @Test func `the bindings are named as the user presses them`() {
        let names = HotkeyBinding.table.map(\.keys.name)

        #expect(names == (1...9).map { "⌃⌥⌘\($0)" } + (1...9).map { "⌃⌥⌘⇧\($0)" } + ["⌃⌥⌘N"])
    }

    @Test func `no two bindings share a key combination`() {
        let keys = HotkeyBinding.table.map(\.keys)

        #expect(Set(keys).count == keys.count)
    }
}
