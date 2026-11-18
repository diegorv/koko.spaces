import KokoCore
import KokoPlatform
import SwiftUI

/// The menu's rows, drawn from the status menu model.
struct StatusMenu: View {
    let engine: Engine
    let probes: DebugProbes
    let launchAtLogin: LaunchAtLogin
    let openSetup: () -> Void
    let quit: () -> Void

    var body: some View {
        let model = StatusMenuModel(
            state: engine.state, trust: engine.trust, isNativeTilingOn: engine.isNativeTilingOn,
            loginItem: launchAtLogin.status)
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
                // Display-only: the constant binding draws the checkmark and ignores clicks.
                let toggle = Toggle(row.title, isOn: .constant(row.isChecked))
                if let key = row.shortcutKey {
                    toggle.keyboardShortcut(KeyEquivalent(key), modifiers: [.control, .option, .command])
                } else {
                    toggle
                }
            case .launchAtLogin(let isChecked):
                Divider()
                Toggle(
                    StatusMenuModel.launchAtLoginTitle,
                    isOn: Binding(get: { isChecked }, set: { launchAtLogin.setEnabled($0) }))
            case .loginItemApproval:
                Button(StatusMenuModel.loginItemApprovalTitle) { launchAtLogin.openLoginItemsSettings() }
            case .quit:
                Divider()
                // In every MVP 01 build, for the platform check.
                DebugMenu(engine: engine, probes: probes)
                Button("Quit", action: quit)
                    .keyboardShortcut("q")
            }
        }
    }
}
