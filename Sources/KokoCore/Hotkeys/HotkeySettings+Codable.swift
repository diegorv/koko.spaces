import Foundation

/// The families as modifier names, each single binding as a key
/// combination. A missing entry takes its default (SW-35).
extension HotkeySettings: Codable {
    private enum CodingKeys: String, CodingKey {
        case switchModifiers, sendModifiers, zoneModifiers, newWorkspace, buildMode, showAll, back, cycle,
            cycleVariant, moveWorkspaceToNextDisplay, moveWorkspaceToPreviousDisplay, reorderWorkspaceRight,
            reorderWorkspaceLeft
    }

    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let builtIn = HotkeySettings()
        self.init(
            switchModifiers: try container.decodeIfPresent(KeyCombination.Modifiers.self, forKey: .switchModifiers)
                ?? builtIn.switchModifiers,
            sendModifiers: try container.decodeIfPresent(KeyCombination.Modifiers.self, forKey: .sendModifiers)
                ?? builtIn.sendModifiers,
            zoneModifiers: try container.decodeIfPresent(KeyCombination.Modifiers.self, forKey: .zoneModifiers)
                ?? builtIn.zoneModifiers,
            newWorkspace: try container.decodeIfPresent(KeyCombination.self, forKey: .newWorkspace)
                ?? builtIn.newWorkspace,
            buildMode: try container.decodeIfPresent(KeyCombination.self, forKey: .buildMode) ?? builtIn.buildMode,
            showAll: try container.decodeIfPresent(KeyCombination.self, forKey: .showAll) ?? builtIn.showAll,
            back: try container.decodeIfPresent(KeyCombination.self, forKey: .back) ?? builtIn.back,
            cycle: try container.decodeIfPresent(KeyCombination.self, forKey: .cycle) ?? builtIn.cycle,
            cycleVariant: try container.decodeIfPresent(KeyCombination.self, forKey: .cycleVariant)
                ?? builtIn.cycleVariant,
            moveWorkspaceToNextDisplay: try container.decodeIfPresent(
                KeyCombination.self, forKey: .moveWorkspaceToNextDisplay) ?? builtIn.moveWorkspaceToNextDisplay,
            moveWorkspaceToPreviousDisplay: try container.decodeIfPresent(
                KeyCombination.self, forKey: .moveWorkspaceToPreviousDisplay) ?? builtIn.moveWorkspaceToPreviousDisplay,
            reorderWorkspaceRight: try container.decodeIfPresent(KeyCombination.self, forKey: .reorderWorkspaceRight)
                ?? builtIn.reorderWorkspaceRight,
            reorderWorkspaceLeft: try container.decodeIfPresent(KeyCombination.self, forKey: .reorderWorkspaceLeft)
                ?? builtIn.reorderWorkspaceLeft
        )
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(switchModifiers, forKey: .switchModifiers)
        try container.encode(sendModifiers, forKey: .sendModifiers)
        try container.encode(zoneModifiers, forKey: .zoneModifiers)
        try container.encode(newWorkspace, forKey: .newWorkspace)
        try container.encode(buildMode, forKey: .buildMode)
        try container.encode(showAll, forKey: .showAll)
        try container.encode(back, forKey: .back)
        try container.encode(cycle, forKey: .cycle)
        try container.encode(cycleVariant, forKey: .cycleVariant)
        try container.encode(moveWorkspaceToNextDisplay, forKey: .moveWorkspaceToNextDisplay)
        try container.encode(moveWorkspaceToPreviousDisplay, forKey: .moveWorkspaceToPreviousDisplay)
        try container.encode(reorderWorkspaceRight, forKey: .reorderWorkspaceRight)
        try container.encode(reorderWorkspaceLeft, forKey: .reorderWorkspaceLeft)
    }
}
