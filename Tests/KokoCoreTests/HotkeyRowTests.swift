import KokoCore
import Testing

struct HotkeyRowTests {
    private static let hyper: KeyCombination.Modifiers = [.control, .option, .command]

    @Test func `a combination recorded on a single row becomes its binding`() {
        let recorded = KeyCombination("T", modifiers: [.control, .option])

        #expect(
            HotkeyRow.newWorkspace.recording(recorded, in: HotkeySettings())
                == .accepted(HotkeySettings(newWorkspace: recorded)))
        #expect(
            HotkeyRow.cycle.recording(recorded, in: HotkeySettings())
                == .accepted(HotkeySettings(cycle: recorded)))
        #expect(
            HotkeyRow.cycleVariant.recording(recorded, in: HotkeySettings())
                == .accepted(HotkeySettings(cycleVariant: recorded)))
    }

    @Test func `⌃⌥→ recorded on the next display row becomes its binding`() {
        let recorded = KeyCombination("→", modifiers: [.control, .option])

        #expect(
            HotkeyRow.moveToNextDisplay.recording(recorded, in: HotkeySettings())
                == .accepted(HotkeySettings(moveWorkspaceToNextDisplay: recorded)))
        #expect(
            HotkeyRow.moveToPreviousDisplay.recording(recorded, in: HotkeySettings())
                == .accepted(HotkeySettings(moveWorkspaceToPreviousDisplay: recorded)))
    }

    @Test func `⌃⌘] and ⌃⌘[ recorded on the reorder rows become their bindings`() {
        let right = KeyCombination("]", modifiers: [.control, .command])
        let left = KeyCombination("[", modifiers: [.control, .command])

        #expect(
            HotkeyRow.reorderRight.recording(right, in: HotkeySettings())
                == .accepted(HotkeySettings(reorderWorkspaceRight: right)))
        #expect(
            HotkeyRow.reorderLeft.recording(left, in: HotkeySettings())
                == .accepted(HotkeySettings(reorderWorkspaceLeft: left)))
    }

    @Test func `a family keeps only the recorded modifiers and moves all nine bindings`() {
        let recording = HotkeyRow.switchFamily.recording(
            KeyCombination("4", modifiers: [.control, .option]), in: HotkeySettings())

        #expect(recording == .accepted(HotkeySettings(switchModifiers: [.control, .option])))
        guard case .accepted(let hotkeys) = recording else { return }
        #expect(hotkeys.bindings.prefix(9).map(\.keys.name) == (1...9).map { "⌃⌥\($0)" })
        #expect(HotkeyRow.switchFamily.combinations(in: hotkeys) == hotkeys.bindings.prefix(9).map(\.keys))
        #expect(
            HotkeyRow.sendFamily.recording(KeyCombination("Q", modifiers: [.option, .shift]), in: HotkeySettings())
                == .accepted(HotkeySettings(sendModifiers: [.option, .shift])))
        #expect(
            HotkeyRow.switchFamily.recording(
                KeyCombination(KeyCombination.functionKeys[2], modifiers: [.control, .option]), in: HotkeySettings())
                == .accepted(HotkeySettings(switchModifiers: [.control, .option])))
    }

    @Test func `⌃⌥F1 recorded on the zone row moves all nine zone hotkeys to ⌃⌥`() {
        let recording = HotkeyRow.zoneFamily.recording(
            KeyCombination(KeyCombination.functionKeys[0], modifiers: [.control, .option]), in: HotkeySettings())

        #expect(recording == .accepted(HotkeySettings(zoneModifiers: [.control, .option])))
        guard case .accepted(let hotkeys) = recording else { return }
        #expect(HotkeyRow.zoneFamily.combinations(in: hotkeys).map(\.name) == (1...9).map { "⌃⌥F\($0)" })
    }

    @Test func `a function key recorded on a single row is refused`() {
        #expect(
            HotkeyRow.cycle.recording(
                KeyCombination(KeyCombination.functionKeys[4], modifiers: [.control, .option]), in: HotkeySettings())
                == .refused("⌃⌥F5 cannot be a hotkey."))
    }

    /// Combinations another row holds, and the message naming that row.
    static let duplicates: [(HotkeyRow, KeyCombination, String)] = [
        (.newWorkspace, KeyCombination("C", modifiers: hyper), "⌃⌥⌘C is already used by Cycle stacked windows."),
        (.cycle, KeyCombination("L", modifiers: hyper), "⌃⌥⌘L is already used by Cycle variants."),
        (
            .cycleVariant, KeyCombination("M", modifiers: hyper),
            "⌃⌥⌘M is already used by Arrange workspace (build mode)."
        ),
        (
            .showAll, KeyCombination("→", modifiers: hyper.union(.shift)),
            "⌃⌥⌘⇧→ is already used by Move workspace to next display."
        ),
        (
            .moveToNextDisplay, KeyCombination("←", modifiers: hyper.union(.shift)),
            "⌃⌥⌘⇧← is already used by Move workspace to previous display."
        ),
        (.back, KeyCombination("→", modifiers: hyper), "⌃⌥⌘→ is already used by Reorder workspace right."),
        (.reorderRight, KeyCombination("←", modifiers: hyper), "⌃⌥⌘← is already used by Reorder workspace left."),
        (.showAll, KeyCombination("3", modifiers: hyper), "⌃⌥⌘3 is already used by Switch to workspace."),
        (
            .back, KeyCombination("7", modifiers: hyper.union(.shift)),
            "⌃⌥⌘⇧7 is already used by Send window to workspace."
        ),
        (
            .switchFamily, KeyCombination("1", modifiers: hyper.union(.shift)),
            "⌃⌥⌘⇧1 is already used by Send window to workspace."
        ),
        (.sendFamily, KeyCombination("5", modifiers: hyper), "⌃⌥⌘1 is already used by Switch to workspace."),
        (
            .switchFamily, KeyCombination("N", modifiers: hyper.union(.shift)),
            "⌃⌥⌘⇧1 is already used by Send window to workspace."
        ),
    ]

    @Test(arguments: duplicates)
    func `a combination another binding holds is refused with a message naming it`(
        row: HotkeyRow, keys: KeyCombination, message: String
    ) {
        #expect(row.recording(keys, in: HotkeySettings()) == .refused(message))
    }

    @Test func `a family whose digit a single binding holds is refused naming the single`() {
        let hotkeys = HotkeySettings(showAll: KeyCombination("2", modifiers: [.control, .option]))

        #expect(
            HotkeyRow.switchFamily.recording(KeyCombination("1", modifiers: [.control, .option]), in: hotkeys)
                == .refused("⌃⌥2 is already used by Show all windows."))
    }

    @Test(arguments: HotkeyRow.allCases)
    func `recording a row's own combination again is accepted unchanged`(row: HotkeyRow) {
        let own = row.combinations(in: HotkeySettings())[0]

        #expect(row.recording(own, in: HotkeySettings()) == .accepted(HotkeySettings()))
    }

    @Test(arguments: [
        (KeyCombination("N", modifiers: []), "A hotkey needs ⌃ or ⌥."),
        (KeyCombination("N", modifiers: [.shift]), "A hotkey needs ⌃ or ⌥."),
        (KeyCombination("⎋", modifiers: [.control]), "⌃⎋ cannot be a hotkey."),
        (
            KeyCombination("C", modifiers: [.command]),
            "A ⌘-only hotkey would take ⌘C from every app. Add ⌃ or ⌥."
        ),
        (
            KeyCombination("C", modifiers: [.command, .shift]),
            "A ⌘-only hotkey would take ⌘⇧C from every app. Add ⌃ or ⌥."
        ),
    ])
    func `a combination that cannot be registered is refused with why`(keys: KeyCombination, message: String) {
        #expect(HotkeyRow.buildMode.recording(keys, in: HotkeySettings()) == .refused(message))
    }

    @Test func `a family with no modifier is refused`() {
        #expect(
            HotkeyRow.sendFamily.recording(KeyCombination("1", modifiers: [.shift]), in: HotkeySettings())
                == .refused("A hotkey needs ⌃ or ⌥."))
    }

    @Test(arguments: [
        (HotkeyRow.switchFamily, KeyCombination("4", modifiers: [.command])),
        (HotkeyRow.sendFamily, KeyCombination("Q", modifiers: [.command, .shift])),
    ])
    func `a family with command as its only modifier is refused`(row: HotkeyRow, keys: KeyCombination) {
        let digit = KeyCombination("1", modifiers: keys.modifiers)

        #expect(
            row.recording(keys, in: HotkeySettings())
                == .refused("A ⌘-only hotkey would take \(digit.name) from every app. Add ⌃ or ⌥."))
    }

    @Test func `command with option is accepted`() {
        let recorded = KeyCombination("C", modifiers: [.option, .command])

        #expect(
            HotkeyRow.buildMode.recording(recorded, in: HotkeySettings())
                == .accepted(HotkeySettings(buildMode: recorded)))
    }

    @Test func `a key with no character is refused`() {
        #expect(HotkeyRow.showAll.recording(nil, in: HotkeySettings()) == .refused("That key cannot be a hotkey."))
    }

    @Test(arguments: HotkeyRow.allCases)
    func `Esc alone cancels the recording`(row: HotkeyRow) {
        #expect(row.recording(.escape, in: HotkeySettings()) == .cancelled)
    }

    @Test func `the rows are listed in table order with their titles`() {
        #expect(
            HotkeyRow.allCases.map(\.title) == [
                "Switch to workspace", "Send window to workspace", "Put window in zone", "New workspace",
                "Arrange workspace (build mode)",
                "Show all windows", "Previous workspace", "Cycle stacked windows", "Cycle variants",
                "Move workspace to next display", "Move workspace to previous display", "Reorder workspace right",
                "Reorder workspace left",
            ])
    }

    @Test func `the rows' combinations together are the bindings table`() {
        let hotkeys = HotkeySettings(switchModifiers: [.option], back: KeyCombination("Z", modifiers: [.command]))

        #expect(HotkeyRow.allCases.flatMap { $0.combinations(in: hotkeys) } == hotkeys.bindings.map(\.keys))
    }
}
