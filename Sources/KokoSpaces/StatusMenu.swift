import KokoCore
import KokoPlatform
import SwiftUI

/// The menu's rows, drawn from the status menu model.
struct StatusMenu: View {
    let engine: Engine
    let hotkeys: HotkeyService
    let probes: DebugProbes
    /// Whether ⌥ was held as the menu opened, which shows the Debug submenu.
    let optionKey: OptionKeyAtMenuOpen
    let openSetup: () -> Void
    /// Opens the Settings window on a page, or on the page last shown for nil.
    let openSettings: (SettingsWindowModel.Page?) -> Void
    /// The section's Rename…: opens the name prompt for the workspace shown on the target display.
    let rename: () -> Void
    let quit: () -> Void

    var body: some View {
        let model = StatusMenuModel(
            state: engine.state, trust: engine.trust, isNativeTilingOn: engine.isNativeTilingOn,
            hotkeys: engine.settings.hotkeys, unavailableHotkeys: hotkeys.unavailable,
            showsDebug: optionKey.wasHeld)
        // The warning rows come first; a divider sets them apart from the workspaces.
        let warnings = model.items.prefix { Self.isWarning($0) }.count
        ForEach(model.items, id: \.self) { item in
            switch item {
            case .accessibilityNeeded(let detail):
                Button(
                    StatusMenuModel.accessibilityNeededTitle, systemImage: "exclamationmark.triangle", action: openSetup
                )
                if let detail {
                    // A disabled row: the second line of the Accessibility row.
                    Text(detail)
                }
            case .nativeTilingOn:
                Button(StatusMenuModel.nativeTilingTitle, systemImage: "exclamationmark.triangle", action: openSetup)
            case .workspace(let row):
                // The checkmarks follow the state; a click on any row, a checked one
                // too, switches the target display to it (on the workspace that
                // display shows it re-asserts the desk; on one the other display
                // shows it moves the focus there).
                let toggle = Toggle(
                    row.title, isOn: Binding(get: { row.isChecked }, set: { _ in engine.choose(item) }))
                if warnings > 0, item == model.items[warnings] { Divider() }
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
                Divider()
            case .focusedWorkspace(let workspace):
                Section(workspace.title) {
                    ForEach(StatusMenuModel.FocusedWorkspace.rows, id: \.self) { row in
                        switch row {
                        case .arrange:
                            Button(row.title) { engine.choose(StatusMenuModel.Item.arrangeWorkspace) }
                                .keyboardShortcut(Self.keyboardShortcut(model.arrangeWorkspaceShortcut))
                                .disabled(!model.canSwitch)
                        case .rename:
                            Button(row.title, action: rename)
                        case .delete:
                            Button(row.title) { DeleteConfirmation.ask(engine: engine, workspace: workspace.id) }
                                .disabled(!workspace.canDelete || !model.canSwitch)
                        }
                    }
                }
                Divider()
            case .arrangeWorkspace:
                // Drawn as the section's first row.
                EmptyView()
            case .showAll:
                Button(StatusMenuModel.showAllTitle) { engine.choose(item) }
                    .keyboardShortcut(Self.keyboardShortcut(model.showAllShortcut))
                    .disabled(!model.canSwitch)
            case .profile(let profile):
                Menu(profile.title) {
                    // A disabled row: when the combination was saved, not an action.
                    Text(profile.savedLine)
                    Divider()
                    // The outcome, saved or the refusal's text, shows on the HUD.
                    Button(profile.saveTitle) { Task { await engine.saveArrangementFromMenu() } }
                    Button(StatusMenuModel.applyArrangementTitle) { Task { await engine.applyArrangementFromMenu() } }
                        .disabled(!profile.canApply || !model.canSwitch)
                    Divider()
                    Button(StatusMenuModel.displaySettingsTitle) { openSettings(.displays) }
                }
            case .displaySettings:
                Button(StatusMenuModel.displaySettingsTitle) { openSettings(.displays) }
            case .unavailableHotkeys(let count):
                Divider()
                Button(StatusMenuModel.unavailableHotkeysTitle(count: count), systemImage: "exclamationmark.triangle") {
                    openSettings(.hotkeys)
                }
            case .settings:
                Divider()
                Button(StatusMenuModel.settingsTitle) { openSettings(nil) }
                    .keyboardShortcut(Self.keyboardShortcut(StatusMenuModel.settingsShortcut))
            case .debug:
                Divider()
                DebugMenu(engine: engine, probes: probes)
            case .quit:
                Button(StatusMenuModel.quitTitle, action: quit)
                    .keyboardShortcut("q")
            }
        }
    }

    private static func isWarning(_ item: StatusMenuModel.Item) -> Bool {
        switch item {
        case .accessibilityNeeded, .nativeTilingOn: true
        case .workspace, .newWorkspace, .arrangeWorkspace, .focusedWorkspace, .showAll, .profile, .displaySettings,
            .unavailableHotkeys, .settings, .debug, .quit:
            false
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
