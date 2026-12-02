import KokoCore
import Testing

struct HotkeySettingsTests {
    private static let hyper: KeyCombination.Modifiers = [.control, .option, .command]

    @Test func `the default bindings are today's table`() {
        let digits: [Character] = ["1", "2", "3", "4", "5", "6", "7", "8", "9"]
        let hyper = Self.hyper
        let switches = zip(1..., digits).map { number, digit in
            HotkeyBinding(keys: KeyCombination(digit, modifiers: hyper), event: .switchToNumber(number, display: nil))
        }
        let sends = zip(1..., digits).map { number, digit in
            HotkeyBinding(
                keys: KeyCombination(digit, modifiers: hyper.union(.shift)), event: .sendFrontWindow(toNumber: number))
        }
        let zones = zip(1..., KeyCombination.functionKeys).map { number, key in
            HotkeyBinding(keys: KeyCombination(key, modifiers: hyper), event: .putFrontWindowInZone(number))
        }

        #expect(
            HotkeySettings().bindings == switches + sends + zones + [
                HotkeyBinding(keys: KeyCombination("N", modifiers: hyper), event: .newWorkspace),
                HotkeyBinding(keys: KeyCombination("M", modifiers: hyper), event: .toggleBuildMode),
                HotkeyBinding(keys: KeyCombination("0", modifiers: hyper), event: .showAll),
                HotkeyBinding(keys: KeyCombination("B", modifiers: hyper), event: .switchToPrevious),
                HotkeyBinding(keys: KeyCombination("C", modifiers: hyper), event: .cycleZone),
                HotkeyBinding(keys: KeyCombination("L", modifiers: hyper), event: .cycleVariant),
                HotkeyBinding(
                    keys: KeyCombination("→", modifiers: hyper.union(.shift)), event: .moveShownWorkspace(.next)),
                HotkeyBinding(
                    keys: KeyCombination("←", modifiers: hyper.union(.shift)), event: .moveShownWorkspace(.previous)),
                HotkeyBinding(keys: KeyCombination("→", modifiers: hyper), event: .reorderWorkspace(.right)),
                HotkeyBinding(keys: KeyCombination("←", modifiers: hyper), event: .reorderWorkspace(.left)),
            ])
        #expect(HotkeySettings().problem == nil)
    }

    @Test func `the defaults bind no combination twice: ⌃⌥⌘→ and ⌃⌥⌘← reorder, ⌃⌥⌘⇧→ and ⌃⌥⌘⇧← move`() {
        let keys = HotkeySettings().bindings.map(\.keys)

        #expect(Set(keys).count == keys.count)
        #expect(keys.filter { $0.modifiers == Self.hyper.union(.shift) }.map(\.key) == Array("123456789→←"))
        #expect(keys.filter { $0.modifiers == Self.hyper }.map(\.key).suffix(2) == ["→", "←"])
        #expect(HotkeySettings().problem == nil)
    }

    @Test func `a family's modifiers apply to all nine digits and each single binding keeps its own combination`() {
        let settings = HotkeySettings(
            switchModifiers: [.control, .option], sendModifiers: [.control, .option, .shift],
            zoneModifiers: [.control, .option],
            newWorkspace: KeyCombination("T", modifiers: [.option, .command, .shift]),
            buildMode: KeyCombination("/", modifiers: [.control, .option]),
            showAll: KeyCombination("A", modifiers: [.control, .option]),
            back: KeyCombination("`", modifiers: [.control]),
            cycle: KeyCombination("]", modifiers: [.option, .command]),
            cycleVariant: KeyCombination("V", modifiers: [.control, .option]),
            moveWorkspaceToNextDisplay: KeyCombination("→", modifiers: [.option, .command]),
            moveWorkspaceToPreviousDisplay: KeyCombination("←", modifiers: [.option, .command]),
            reorderWorkspaceRight: KeyCombination("]", modifiers: [.control, .command]),
            reorderWorkspaceLeft: KeyCombination("[", modifiers: [.control, .command]))

        #expect(
            settings.bindings.map(\.keys.name)
                == (1...9).map { "⌃⌥\($0)" } + (1...9).map { "⌃⌥⇧\($0)" } + (1...9).map { "⌃⌥F\($0)" } + [
                    "⌥⌘⇧T", "⌃⌥/", "⌃⌥A", "⌃`", "⌥⌘]", "⌃⌥V", "⌥⌘→", "⌥⌘←", "⌃⌘]", "⌃⌘[",
                ])
        #expect(
            settings.bindings.map(\.event)
                == (1...9).map { Event.switchToNumber($0, display: nil) }
                + (1...9).map { Event.sendFrontWindow(toNumber: $0) }
                + (1...9).map { Event.putFrontWindowInZone($0) } + [
                    .newWorkspace, .toggleBuildMode, .showAll, .switchToPrevious, .cycleZone, .cycleVariant,
                    .moveShownWorkspace(.next), .moveShownWorkspace(.previous), .reorderWorkspace(.right),
                    .reorderWorkspace(.left),
                ])
        #expect(settings.problem == nil)
    }

    /// Sets that cannot all be registered, and the first combination at fault.
    static let invalidSets: [(HotkeySettings, HotkeySettings.Problem)] = [
        (
            HotkeySettings(switchModifiers: hyper, sendModifiers: hyper),
            .boundTwice(KeyCombination("1", modifiers: hyper))
        ),
        (
            HotkeySettings(showAll: KeyCombination("3", modifiers: hyper)),
            .boundTwice(KeyCombination("3", modifiers: hyper))
        ),
        (
            HotkeySettings(newWorkspace: KeyCombination("7", modifiers: hyper.union(.shift))),
            .boundTwice(KeyCombination("7", modifiers: hyper.union(.shift)))
        ),
        (
            HotkeySettings(back: KeyCombination("C", modifiers: hyper)),
            .boundTwice(KeyCombination("C", modifiers: hyper))
        ),
        (
            HotkeySettings(cycle: KeyCombination("n", modifiers: hyper)),
            .unbindableKey(KeyCombination("n", modifiers: hyper))
        ),
        (
            HotkeySettings(buildMode: KeyCombination("⎋", modifiers: [])),
            .unbindableKey(KeyCombination("⎋", modifiers: []))
        ),
        (
            HotkeySettings(switchModifiers: []),
            .noModifier(KeyCombination("1", modifiers: []))
        ),
        (
            HotkeySettings(cycle: KeyCombination("A", modifiers: [.shift])),
            .noModifier(KeyCombination("A", modifiers: [.shift]))
        ),
        (
            HotkeySettings(cycle: KeyCombination("C", modifiers: [.command])),
            .commandOnly(KeyCombination("C", modifiers: [.command]))
        ),
        (
            HotkeySettings(cycle: KeyCombination("C", modifiers: [.command, .shift])),
            .commandOnly(KeyCombination("C", modifiers: [.command, .shift]))
        ),
        (
            HotkeySettings(switchModifiers: [.command]),
            .commandOnly(KeyCombination("1", modifiers: [.command]))
        ),
        (
            HotkeySettings(sendModifiers: [.command, .shift]),
            .commandOnly(KeyCombination("1", modifiers: [.command, .shift]))
        ),
        (
            HotkeySettings(cycle: KeyCombination(KeyCombination.functionKeys[4], modifiers: [.control, .option])),
            .unbindableKey(KeyCombination(KeyCombination.functionKeys[4], modifiers: [.control, .option]))
        ),
        (
            HotkeySettings(zoneModifiers: [.shift]),
            .noModifier(KeyCombination(KeyCombination.functionKeys[0], modifiers: [.shift]))
        ),
        (
            HotkeySettings(zoneModifiers: [.command]),
            .commandOnly(KeyCombination(KeyCombination.functionKeys[0], modifiers: [.command]))
        ),
    ]

    @Test(arguments: invalidSets)
    func `a combination used twice, an unbindable key, no modifier but shift or only command makes the set invalid`(
        settings: HotkeySettings, problem: HotkeySettings.Problem
    ) {
        #expect(settings.problem == problem)
    }

    @Test(arguments: [
        HotkeySettings(cycle: KeyCombination("C", modifiers: [.option, .command])),
        HotkeySettings(cycle: KeyCombination("C", modifiers: [.control, .command, .shift])),
        HotkeySettings(switchModifiers: [.option, .command]),
    ])
    func `command with control or option is a usable hotkey`(settings: HotkeySettings) {
        #expect(settings.problem == nil)
    }

    @Test func `a family on modifiers no other binding uses leaves the digits free for a single binding`() {
        let settings = HotkeySettings(
            switchModifiers: [.control, .option], showAll: KeyCombination("1", modifiers: Self.hyper))

        #expect(settings.problem == nil)
    }

    @Test func `the function keys are named F1 to F9`() {
        #expect(
            KeyCombination.functionKeys.map { KeyCombination($0, modifiers: [.control]).name }
                == (1...9).map { "⌃F\($0)" })
        #expect(KeyCombination.functionKeys.map(\.unicodeScalars.first?.value) == (0xF704...0xF70C).map { $0 })
    }

    @Test func `the bindable keys are the letters, the digits, the US punctuation keys and the left and right arrows`()
    {
        let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { $0 }
        let digits = "0123456789".map { $0 }
        let punctuation = "-=[];',./\\`".map { $0 }

        #expect(KeyCombination.bindableKeys == Set(letters + digits + punctuation + ["←", "→"]))
    }

    @Test(arguments: [
        (KeyCombination("N", modifiers: [.control]), Character("n")),
        (KeyCombination("0", modifiers: [.control]), Character("0")),
        (KeyCombination("/", modifiers: [.control]), Character("/")),
    ])
    func `a menu takes a letter in lowercase, since an uppercase one adds shift`(
        keys: KeyCombination, keyEquivalent: Character
    ) {
        #expect(keys.keyEquivalent == keyEquivalent)
    }

    @Test(arguments: [(Character("←"), Character("\u{F702}")), ("→", "\u{F703}")])
    func `a menu takes an arrow as AppKit's arrow function key, not the printed arrow`(
        key: Character, keyEquivalent: Character
    ) {
        #expect(KeyCombination(key, modifiers: [.control, .option, .command]).keyEquivalent == keyEquivalent)
    }
}
