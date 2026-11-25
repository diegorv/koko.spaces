/// The user's hotkeys, kept in `settings.json`: the switch and send families
/// each hold a modifier set, pressed with the digits 1–9, the zone family one
/// pressed with F1–F9, and each single binding holds a whole key
/// combination. Esc while building is not here: it is fixed
/// (`HotkeyBinding.buildMode`).
package struct HotkeySettings: Equatable, Sendable {
    /// Why a set of hotkeys cannot be used as a whole.
    package enum Problem: Equatable, Sendable {
        /// The combination's key is not one of `KeyCombination.bindableKeys`,
        /// or, on a zone binding, of `KeyCombination.functionKeys`.
        case unbindableKey(KeyCombination)
        /// The combination has no modifier but ⇧, so registering it would
        /// take the key from typing in every app.
        case noModifier(KeyCombination)
        /// The combination has no modifier but ⌘ and ⇧, so registering it
        /// would take an app shortcut (⌘C, ⌘Q, the ⌘1–9 tabs) from every app.
        case commandOnly(KeyCombination)
        /// Two bindings use this combination, so only one could register.
        case boundTwice(KeyCombination)
    }

    private static let hyper: KeyCombination.Modifiers = [.control, .option, .command]

    /// Held with a digit n to switch to workspace n.
    package var switchModifiers: KeyCombination.Modifiers
    /// Held with a digit n to send the front window to workspace n.
    package var sendModifiers: KeyCombination.Modifiers
    /// Held with F-n to put the front window in zone n.
    package var zoneModifiers: KeyCombination.Modifiers
    package var newWorkspace: KeyCombination
    /// Toggles build mode.
    package var buildMode: KeyCombination
    package var showAll: KeyCombination
    /// Switches back to the previous workspace.
    package var back: KeyCombination
    /// Cycles the windows stacked in the front window's zone.
    package var cycle: KeyCombination
    /// Cycles the variants of the target display's workspace.
    package var cycleVariant: KeyCombination
    /// Moves the target display's workspace to the next display.
    package var moveWorkspaceToNextDisplay: KeyCombination
    /// Moves the target display's workspace to the previous display.
    package var moveWorkspaceToPreviousDisplay: KeyCombination
    /// Gives the target display's workspace the next number up.
    package var reorderWorkspaceRight: KeyCombination
    /// Gives the target display's workspace the next number down.
    package var reorderWorkspaceLeft: KeyCombination

    /// Today's hotkeys by default: ⌃⌥⌘1–9 switch, ⌃⌥⌘⇧1–9 send, ⌃⌥⌘F1–F9
    /// zone, ⌃⌥⌘N new workspace, ⌃⌥⌘M build mode, ⌃⌥⌘0 show all, ⌃⌥⌘B
    /// back, ⌃⌥⌘C cycle, ⌃⌥⌘L cycle variants, ⌃⌥⌘⇧→ and ⌃⌥⌘⇧← move the
    /// workspace to the next and previous display, ⌃⌥⌘→ and ⌃⌥⌘← reorder it.
    package init(
        switchModifiers: KeyCombination.Modifiers = hyper,
        sendModifiers: KeyCombination.Modifiers = hyper.union(.shift),
        zoneModifiers: KeyCombination.Modifiers = hyper,
        newWorkspace: KeyCombination = KeyCombination("N", modifiers: hyper),
        buildMode: KeyCombination = KeyCombination("M", modifiers: hyper),
        showAll: KeyCombination = KeyCombination("0", modifiers: hyper),
        back: KeyCombination = KeyCombination("B", modifiers: hyper),
        cycle: KeyCombination = KeyCombination("C", modifiers: hyper),
        cycleVariant: KeyCombination = KeyCombination("L", modifiers: hyper),
        moveWorkspaceToNextDisplay: KeyCombination = KeyCombination("→", modifiers: hyper.union(.shift)),
        moveWorkspaceToPreviousDisplay: KeyCombination = KeyCombination("←", modifiers: hyper.union(.shift)),
        reorderWorkspaceRight: KeyCombination = KeyCombination("→", modifiers: hyper),
        reorderWorkspaceLeft: KeyCombination = KeyCombination("←", modifiers: hyper)
    ) {
        self.switchModifiers = switchModifiers
        self.sendModifiers = sendModifiers
        self.zoneModifiers = zoneModifiers
        self.newWorkspace = newWorkspace
        self.buildMode = buildMode
        self.showAll = showAll
        self.back = back
        self.cycle = cycle
        self.cycleVariant = cycleVariant
        self.moveWorkspaceToNextDisplay = moveWorkspaceToNextDisplay
        self.moveWorkspaceToPreviousDisplay = moveWorkspaceToPreviousDisplay
        self.reorderWorkspaceRight = reorderWorkspaceRight
        self.reorderWorkspaceLeft = reorderWorkspaceLeft
    }

    /// The bindings table: the nine switches, the nine sends, the nine zone
    /// puts, then new workspace, build mode, show all, back, cycle, cycle
    /// variants, the moves to the next and previous display, and the reorders
    /// right and left.
    package var bindings: [HotkeyBinding] {
        let digits = (1...9).map { number in (number, Character(String(number))) }
        let switches = digits.map { number, digit in
            HotkeyBinding(
                keys: KeyCombination(digit, modifiers: switchModifiers), event: .switchToNumber(number, display: nil))
        }
        let sends = digits.map { number, digit in
            HotkeyBinding(
                keys: KeyCombination(digit, modifiers: sendModifiers), event: .sendFrontWindow(toNumber: number))
        }
        let zones = zip(1..., KeyCombination.functionKeys).map { number, key in
            HotkeyBinding(keys: KeyCombination(key, modifiers: zoneModifiers), event: .putFrontWindowInZone(number))
        }
        return switches + sends + zones + [
            HotkeyBinding(keys: newWorkspace, event: .newWorkspace),
            HotkeyBinding(keys: buildMode, event: .toggleBuildMode),
            HotkeyBinding(keys: showAll, event: .showAll),
            HotkeyBinding(keys: back, event: .switchToPrevious),
            HotkeyBinding(keys: cycle, event: .cycleZone),
            HotkeyBinding(keys: cycleVariant, event: .cycleVariant),
            HotkeyBinding(keys: moveWorkspaceToNextDisplay, event: .moveShownWorkspace(.next)),
            HotkeyBinding(keys: moveWorkspaceToPreviousDisplay, event: .moveShownWorkspace(.previous)),
            HotkeyBinding(keys: reorderWorkspaceRight, event: .reorderWorkspace(.right)),
            HotkeyBinding(keys: reorderWorkspaceLeft, event: .reorderWorkspace(.left)),
        ]
    }

    /// The first reason, in table order, why these hotkeys cannot be used;
    /// nil when they can. A family that collides with another digit family
    /// or with a single binding shows as one of its digits bound twice. A
    /// function key is bindable only on a zone binding, so the zone family
    /// never collides.
    package var problem: Problem? {
        var seen: Set<KeyCombination> = []
        for binding in bindings {
            let keys = binding.keys
            let isZone = if case .putFrontWindowInZone = binding.event { true } else { false }
            let bindable =
                isZone ? KeyCombination.functionKeys.contains(keys.key) : KeyCombination.bindableKeys.contains(keys.key)
            guard bindable else { return .unbindableKey(keys) }
            guard !keys.modifiers.subtracting(.shift).isEmpty else { return .noModifier(keys) }
            guard keys.modifiers.subtracting(.shift) != .command else { return .commandOnly(keys) }
            guard seen.insert(keys).inserted else { return .boundTwice(keys) }
        }
        return nil
    }
}
