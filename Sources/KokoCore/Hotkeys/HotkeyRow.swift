/// One row of the Settings window's hotkeys, in bindings-table order: a
/// family, whose modifiers are recorded, or a single binding, whose whole
/// combination is.
package enum HotkeyRow: CaseIterable, Hashable, Sendable {
    case switchFamily, sendFamily, zoneFamily, newWorkspace, buildMode, showAll, back, cycle, cycleVariant,
        moveToNextDisplay, moveToPreviousDisplay, reorderRight, reorderLeft

    package var title: String {
        switch self {
        case .switchFamily: "Switch to workspace"
        case .sendFamily: "Send window to workspace"
        case .zoneFamily: "Put window in zone"
        case .newWorkspace: "New workspace"
        // Names the menu's "Arrange This Workspace" and the glossary's build mode.
        case .buildMode: "Arrange workspace (build mode)"
        case .showAll: "Show all windows"
        case .back: "Previous workspace"
        case .cycle: "Cycle stacked windows"
        case .cycleVariant: "Cycle variants"
        case .moveToNextDisplay: "Move workspace to next display"
        case .moveToPreviousDisplay: "Move workspace to previous display"
        case .reorderRight: "Reorder workspace right"
        case .reorderLeft: "Reorder workspace left"
        }
    }

    /// Under a family's title: its keys, and that a recording takes only
    /// the modifiers; nil for a single binding.
    package var hint: String? {
        switch self {
        case .switchFamily, .sendFamily: "Digits 1–9 · click to change the modifiers"
        case .zoneFamily: "F1–F9 · click to change the modifiers"
        case .newWorkspace, .buildMode, .showAll, .back, .cycle, .cycleVariant, .moveToNextDisplay,
            .moveToPreviousDisplay, .reorderRight, .reorderLeft:
            nil
        }
    }

    /// The combinations the row binds in `hotkeys`: a family's nine, digits
    /// 1 to 9 or, for the zone family, F1 to F9, or a single binding's one.
    package func combinations(in hotkeys: HotkeySettings) -> [KeyCombination] {
        let family = { (modifiers: KeyCombination.Modifiers) in
            "123456789".map { KeyCombination($0, modifiers: modifiers) }
        }
        return switch self {
        case .switchFamily: family(hotkeys.switchModifiers)
        case .sendFamily: family(hotkeys.sendModifiers)
        case .zoneFamily: KeyCombination.functionKeys.map { KeyCombination($0, modifiers: hotkeys.zoneModifiers) }
        case .newWorkspace: [hotkeys.newWorkspace]
        case .buildMode: [hotkeys.buildMode]
        case .showAll: [hotkeys.showAll]
        case .back: [hotkeys.back]
        case .cycle: [hotkeys.cycle]
        case .cycleVariant: [hotkeys.cycleVariant]
        case .moveToNextDisplay: [hotkeys.moveWorkspaceToNextDisplay]
        case .moveToPreviousDisplay: [hotkeys.moveWorkspaceToPreviousDisplay]
        case .reorderRight: [hotkeys.reorderWorkspaceRight]
        case .reorderLeft: [hotkeys.reorderWorkspaceLeft]
        }
    }

    /// `keys` pressed while the row records, nil for a key that prints no
    /// character: Esc alone cancels; a family takes only the modifiers; the
    /// new hotkeys are refused when they cannot all be registered, naming
    /// the row that already holds a combination.
    package func recording(_ keys: KeyCombination?, in hotkeys: HotkeySettings) -> HotkeyRecording {
        guard let keys else { return .refused("That key cannot be a hotkey.") }
        guard keys != .escape else { return .cancelled }
        var recorded = hotkeys
        switch self {
        case .switchFamily: recorded.switchModifiers = keys.modifiers
        case .sendFamily: recorded.sendModifiers = keys.modifiers
        case .zoneFamily: recorded.zoneModifiers = keys.modifiers
        case .newWorkspace: recorded.newWorkspace = keys
        case .buildMode: recorded.buildMode = keys
        case .showAll: recorded.showAll = keys
        case .back: recorded.back = keys
        case .cycle: recorded.cycle = keys
        case .cycleVariant: recorded.cycleVariant = keys
        case .moveToNextDisplay: recorded.moveWorkspaceToNextDisplay = keys
        case .moveToPreviousDisplay: recorded.moveWorkspaceToPreviousDisplay = keys
        case .reorderRight: recorded.reorderWorkspaceRight = keys
        case .reorderLeft: recorded.reorderWorkspaceLeft = keys
        }
        switch recorded.problem {
        case nil:
            return .accepted(recorded)
        case .unbindableKey(let keys):
            return .refused("\(keys.name) cannot be a hotkey.")
        case .noModifier:
            return .refused("A hotkey needs ⌃ or ⌥.")
        case .commandOnly(let keys):
            return .refused("A ⌘-only hotkey would take \(keys.name) from every app. Add ⌃ or ⌥.")
        case .boundTwice(let keys):
            let holder = Self.allCases.first { $0 != self && $0.combinations(in: recorded).contains(keys) }
            return .refused("\(keys.name) is already used\(holder.map { " by \($0.title)" } ?? "").")
        }
    }
}
