import KokoCore
import KokoPlatform
import SwiftUI

/// The menu's rows, drawn from the status menu model.
struct StatusMenu: View {
    let engine: Engine
    let hotkeys: HotkeyService
    let probes: DebugProbes
    let openSetup: () -> Void
    /// Settings…: opens the Settings window.
    let openSettings: () -> Void
    /// Rename…: opens the name prompt for the workspace shown on the target display.
    let rename: () -> Void
    let quit: () -> Void

    var body: some View {
        let model = StatusMenuModel(
            state: engine.state, trust: engine.trust, isNativeTilingOn: engine.isNativeTilingOn,
            hotkeys: engine.settings.hotkeys, unavailableHotkeys: hotkeys.unavailable)
        ForEach(model.items, id: \.self) { item in
            switch item {
            case .accessibilityNeeded(let detail):
                Button(StatusMenuModel.accessibilityNeededTitle, action: openSetup)
                if let detail {
                    // A disabled row: the second line of the Accessibility row.
                    Text(detail)
                }
            case .nativeTilingOn:
                Button(StatusMenuModel.nativeTilingTitle, action: openSetup)
            case .workspace(let row):
                // The checkmarks follow the state; a click on any row, a checked one
                // too, switches the target display to it (on the workspace that
                // display shows it re-asserts the desk; on one the other display
                // shows it moves the focus there).
                let toggle = Toggle(
                    row.title, isOn: Binding(get: { row.isChecked }, set: { _ in engine.choose(item) }))
                Group {
                    if let shortcut = row.shortcut {
                        toggle.keyboardShortcut(Self.keyboardShortcut(shortcut))
                    } else {
                        toggle
                    }
                }
                .disabled(!model.canSwitch)
            case .newWorkspace:
                Divider()
                Button(StatusMenuModel.newWorkspaceTitle) { engine.choose(item) }
                    .keyboardShortcut(Self.keyboardShortcut(model.newWorkspaceShortcut))
                    .disabled(!model.canSwitch)
            case .arrangeWorkspace:
                Button(StatusMenuModel.arrangeWorkspaceTitle) { engine.choose(item) }
                    .keyboardShortcut(Self.keyboardShortcut(model.arrangeWorkspaceShortcut))
                    .disabled(!model.canSwitch)
            case .showAll:
                Button(StatusMenuModel.showAllTitle) { engine.choose(item) }
                    .keyboardShortcut(Self.keyboardShortcut(model.showAllShortcut))
                    .disabled(!model.canSwitch)
            case .rename:
                Button(StatusMenuModel.renameTitle, action: rename)
            case .deleteMenu(let rows, let isEnabled):
                Menu(StatusMenuModel.deleteMenuTitle) {
                    ForEach(rows, id: \.id) { row in
                        Button(row.title) { DeleteConfirmation.ask(engine: engine, workspace: row.id) }
                            .disabled(!row.isEnabled)
                    }
                }
                .disabled(!isEnabled || !model.canSwitch)
            case .unavailableHotkey(let keys):
                // A disabled row, like the Accessibility row's second line.
                Text(StatusMenuModel.unavailableHotkeyTitle(keys))
            case .settings:
                Divider()
                Button(StatusMenuModel.settingsTitle, action: openSettings)
                    .keyboardShortcut(Self.keyboardShortcut(StatusMenuModel.settingsShortcut))
            case .debug:
                Divider()
                DebugMenu(engine: engine, probes: probes)
            case .quit:
                Button("Quit", action: quit)
                    .keyboardShortcut("q")
            }
        }
    }

    /// A hotkey as a menu row's shortcut.
    private static func keyboardShortcut(_ keys: KeyCombination) -> KeyboardShortcut {
        let pairs: [(KeyCombination.Modifiers, EventModifiers)] = [
            (.control, .control), (.option, .option), (.command, .command), (.shift, .shift),
        ]
        return KeyboardShortcut(
            KeyEquivalent(keys.keyEquivalent),
            modifiers: EventModifiers(pairs.filter { keys.modifiers.contains($0.0) }.map(\.1)))
    }
}
