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
        let buildMode = HotkeyBinding(keys: KeyCombination("M", modifiers: hyper), event: .toggleBuildMode)
        let showAll = HotkeyBinding(keys: KeyCombination("0", modifiers: hyper), event: .showAll)
        let back = HotkeyBinding(keys: KeyCombination("B", modifiers: hyper), event: .switchToPrevious)
        let cycle = HotkeyBinding(keys: KeyCombination("C", modifiers: hyper), event: .cycleZone)

        #expect(HotkeyBinding.table == switches + sends + [newWorkspace, buildMode, showAll, back, cycle])
    }

    @Test func `⌃⌥⌘0 shows all`() throws {
        let binding = try #require(HotkeyBinding.table.first { $0.keys == KeyCombination("0", modifiers: hyper) })

        #expect(binding.event == .showAll)
    }

    @Test func `⌃⌥⌘B switches to the previous workspace`() throws {
        let binding = try #require(HotkeyBinding.table.first { $0.keys == KeyCombination("B", modifiers: hyper) })

        #expect(binding.event == .switchToPrevious)
    }

    @Test func `⌃⌥⌘C cycles the windows stacked in the front window's zone`() throws {
        let binding = try #require(HotkeyBinding.table.first { $0.keys == KeyCombination("C", modifiers: hyper) })

        #expect(binding.event == .cycleZone)
    }

    @Test func `⌃⌥⌘M toggles build mode`() throws {
        let binding = try #require(HotkeyBinding.table.first { $0.keys == KeyCombination("M", modifiers: hyper) })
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
        let names = HotkeyBinding.table.map(\.keys.name)

        #expect(
            names == (1...9).map { "⌃⌥⌘\($0)" } + (1...9).map { "⌃⌥⌘⇧\($0)" } + [
                "⌃⌥⌘N", "⌃⌥⌘M", "⌃⌥⌘0", "⌃⌥⌘B", "⌃⌥⌘C",
            ])
    }

    @Test func `no two bindings share a key combination`() {
        let keys = (HotkeyBinding.table + HotkeyBinding.buildMode).map(\.keys)

        #expect(Set(keys).count == keys.count)
    }
}
