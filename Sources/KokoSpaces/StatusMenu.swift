import KokoCore
import KokoPlatform
import SwiftUI

/// The menu's rows, drawn from the status menu model.
struct StatusMenu: View {
    let engine: Engine
    let hotkeys: HotkeyService
    let probes: DebugProbes
    let launchAtLogin: LaunchAtLogin
    let openSetup: () -> Void
    /// Rename…: opens the name prompt for the active workspace.
    let rename: () -> Void
    let quit: () -> Void

    var body: some View {
        let model = StatusMenuModel(
            state: engine.state, trust: engine.trust, isNativeTilingOn: engine.isNativeTilingOn,
            loginItem: launchAtLogin.status, unavailableHotkeys: hotkeys.unavailable)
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
                // The checkmark follows the state; a click on any row, the checked
                // one too, switches to it (on the active one it re-asserts the desk).
                let toggle = Toggle(
                    row.title, isOn: Binding(get: { row.isChecked }, set: { _ in engine.choose(item) }))
                Group {
                    if let key = row.shortcutKey {
                        toggle.keyboardShortcut(KeyEquivalent(key), modifiers: shortcutModifiers)
                    } else {
                        toggle
                    }
                }
                .disabled(!model.canSwitch)
            case .newWorkspace:
                Divider()
                Button(StatusMenuModel.newWorkspaceTitle) { engine.choose(item) }
                    .keyboardShortcut(
                        KeyEquivalent(StatusMenuModel.newWorkspaceShortcutKey), modifiers: shortcutModifiers
                    )
                    .disabled(!model.canSwitch)
            case .arrangeWorkspace:
                Button(StatusMenuModel.arrangeWorkspaceTitle) { engine.choose(item) }
                    .keyboardShortcut(
                        KeyEquivalent(StatusMenuModel.arrangeWorkspaceShortcutKey), modifiers: shortcutModifiers
                    )
                    .disabled(!model.canSwitch)
            case .showAll:
                Button(StatusMenuModel.showAllTitle) { engine.choose(item) }
                    .keyboardShortcut(
                        KeyEquivalent(StatusMenuModel.showAllShortcutKey), modifiers: shortcutModifiers
                    )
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
            case .launchAtLogin(let isChecked):
                Divider()
                Toggle(
                    StatusMenuModel.launchAtLoginTitle,
                    isOn: Binding(get: { isChecked }, set: { launchAtLogin.setEnabled($0) }))
            case .loginItemApproval:
                Button(StatusMenuModel.loginItemApprovalTitle) { launchAtLogin.openLoginItemsSettings() }
            case .debug:
                Divider()
                DebugMenu(engine: engine, probes: probes)
            case .quit:
                Button("Quit", action: quit)
                    .keyboardShortcut("q")
            }
        }
    }

    private var shortcutModifiers: EventModifiers {
        StatusMenuModel.shortcutModifiers.reduce(into: []) { modifiers, modifier in
            switch modifier {
            case .control: modifiers.insert(.control)
            case .option: modifiers.insert(.option)
            case .command: modifiers.insert(.command)
            }
        }
    }
}
