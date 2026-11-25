import KokoCore
import Testing

struct HotkeyBindingTests {
    private let hyper: KeyCombination.Modifiers = [.control, .option, .command]
    private let table = HotkeySettings().bindings

    @Test func `⌃⌥⌘0 shows all`() throws {
        let binding = try #require(table.first { $0.keys == KeyCombination("0", modifiers: hyper) })

        #expect(binding.event == .showAll)
    }

    @Test func `⌃⌥⌘B switches to the previous workspace`() throws {
        let binding = try #require(table.first { $0.keys == KeyCombination("B", modifiers: hyper) })

        #expect(binding.event == .switchToPrevious)
    }

    @Test func `⌃⌥⌘C cycles the windows stacked in the front window's zone`() throws {
        let binding = try #require(table.first { $0.keys == KeyCombination("C", modifiers: hyper) })

        #expect(binding.event == .cycleZone)
    }

    @Test func `⌃⌥⌘L cycles the variants of the target display's workspace`() throws {
        let binding = try #require(table.first { $0.keys == KeyCombination("L", modifiers: hyper) })

        #expect(binding.event == .cycleVariant)
        #expect(table.dropLast(4).last == binding)
    }

    @Test func `⌃⌥⌘⇧→ and ⌃⌥⌘⇧← move the shown workspace to the next and previous display, after ⌃⌥⌘L`() {
        #expect(
            table.dropLast(2).suffix(2) == [
                HotkeyBinding(
                    keys: KeyCombination("→", modifiers: hyper.union(.shift)), event: .moveShownWorkspace(.next)),
                HotkeyBinding(
                    keys: KeyCombination("←", modifiers: hyper.union(.shift)), event: .moveShownWorkspace(.previous)),
            ])
    }

    @Test func `⌃⌥⌘→ and ⌃⌥⌘← reorder the shown workspace right and left, last in the table`() {
        #expect(
            table.suffix(2) == [
                HotkeyBinding(keys: KeyCombination("→", modifiers: hyper), event: .reorderWorkspace(.right)),
                HotkeyBinding(keys: KeyCombination("←", modifiers: hyper), event: .reorderWorkspace(.left)),
            ])
    }

    @Test func `⌃⌥⌘F1 … ⌃⌥⌘F9 put the front window in zones 1 to 9`() throws {
        for (number, key) in zip(1..., KeyCombination.functionKeys) {
            let binding = try #require(table.first { $0.keys == KeyCombination(key, modifiers: hyper) })

            #expect(binding.event == .putFrontWindowInZone(number))
        }
    }

    @Test func `⌃⌥⌘M toggles build mode`() throws {
        let binding = try #require(table.first { $0.keys == KeyCombination("M", modifiers: hyper) })
        var state = Fixtures.launchedState()

        #expect(state.handle(binding.event) == [])
        expectInvariantsHold(state)
        #expect(state.desk.view == .building)
        #expect(state.handle(binding.event) == [])
        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
    }

    @Test func `while building only Esc is bound, to leave build mode, and Return is not`() {
        #expect(HotkeyBinding.buildMode == [HotkeyBinding(keys: .escape, event: .setBuildMode(false))])
        #expect(HotkeyBinding.buildMode.map(\.keys.name) == ["⎋"])
    }

    @Test func `the bindings are named as the user presses them`() {
        let names = table.map(\.keys.name)

        #expect(
            names == (1...9).map { "⌃⌥⌘\($0)" } + (1...9).map { "⌃⌥⌘⇧\($0)" } + (1...9).map { "⌃⌥⌘F\($0)" } + [
                "⌃⌥⌘N", "⌃⌥⌘M", "⌃⌥⌘0", "⌃⌥⌘B", "⌃⌥⌘C", "⌃⌥⌘L", "⌃⌥⌘⇧→", "⌃⌥⌘⇧←", "⌃⌥⌘→", "⌃⌥⌘←",
            ])
    }

    @Test func `no two bindings share a key combination`() {
        let keys = (table + HotkeyBinding.buildMode).map(\.keys)

        #expect(Set(keys).count == keys.count)
    }
}
