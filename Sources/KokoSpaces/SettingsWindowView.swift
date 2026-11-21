import KokoCore
import KokoPlatform
import SwiftUI

/// The Settings window's content, drawn from the Settings window model: the
/// Launch at login checkbox, the approval row while one is pending, and the
/// version in the footer.
struct SettingsWindowView: View {
    let launchAtLogin: LaunchAtLogin
    let version: AppVersion

    var body: some View {
        let model = SettingsWindowModel(loginItem: launchAtLogin.status, version: version)
        VStack(spacing: 0) {
            Form {
                ForEach(model.items, id: \.self) { item in
                    switch item {
                    case .launchAtLogin(let isChecked):
                        // The box shows what macOS reports, not what was clicked.
                        Toggle(
                            SettingsWindowModel.launchAtLoginTitle,
                            isOn: Binding(get: { isChecked }, set: { launchAtLogin.setEnabled($0) }))
                    case .loginItemApproval:
                        Button(SettingsWindowModel.loginItemApprovalTitle) { launchAtLogin.openLoginItemsSettings() }
                    }
                }
            }
            .formStyle(.grouped)
            Text(model.footer)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .padding(.bottom, 12)
        }
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
    }
}
