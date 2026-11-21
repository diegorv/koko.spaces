import AppKit
import KokoCore
import KokoPlatform
import SwiftUI

/// The Settings window's content, drawn from the Settings window model and
/// the Engine's settings: the Launch at login checkbox, the approval row
/// while one is pending, the focus border (applied at once), the bar top
/// inset (applied after a relaunch), and the version in the footer.
struct SettingsWindowView: View {
    let engine: Engine
    let launchAtLogin: LaunchAtLogin
    let version: AppVersion

    var body: some View {
        let model = SettingsWindowModel(loginItem: launchAtLogin.status, version: version)
        VStack(spacing: 0) {
            Form {
                Section {
                    ForEach(model.items, id: \.self) { item in
                        switch item {
                        case .launchAtLogin(let isChecked):
                            // The box shows what macOS reports, not what was clicked.
                            Toggle(
                                SettingsWindowModel.launchAtLoginTitle,
                                isOn: Binding(get: { isChecked }, set: { launchAtLogin.setEnabled($0) }))
                        case .loginItemApproval:
                            Button(SettingsWindowModel.loginItemApprovalTitle) {
                                launchAtLogin.openLoginItemsSettings()
                            }
                        }
                    }
                }
                focusBorderSection
                Section {
                    // The Engine refuses a negative or non-finite inset.
                    TextField(
                        SettingsWindowModel.barTopInsetTitle,
                        value: Binding(get: { engine.settings.barTopInset }, set: { engine.setBarTopInset($0) }),
                        format: .number)
                    Text(SettingsWindowModel.barTopInsetNote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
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

    /// The colour the border had when it was last turned off, so turning it
    /// back on restores it. Off writes no colour to `settings.json`, so it is
    /// kept only until koko quits (the controller keeps this view).
    @State private var colorBeforeOff: FocusBorderSettings.Color?

    /// Off is no colour, so no border; the colour and the width show only while it is on.
    @ViewBuilder private var focusBorderSection: some View {
        Section {
            Toggle(
                SettingsWindowModel.focusBorderTitle,
                isOn: Binding(
                    get: { engine.settings.focusBorderColor != nil },
                    set: { isOn in
                        if isOn {
                            engine.setFocusBorderColor(colorBeforeOff ?? SettingsWindowModel.focusBorderOnColor)
                        } else {
                            colorBeforeOff = engine.settings.focusBorderColor
                            engine.setFocusBorderColor(nil)
                        }
                    }))
            if let color = engine.settings.focusBorderColor {
                ColorPicker(
                    SettingsWindowModel.focusBorderColorTitle,
                    selection: Binding(
                        get: { CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: color.alpha) },
                        // A colour that does not convert is ignored, never taken as "off".
                        set: { picked in Self.color(of: picked).map { engine.setFocusBorderColor($0) } }),
                    supportsOpacity: true)
                // The Engine refuses a width that is not finite and positive.
                TextField(
                    SettingsWindowModel.focusBorderWidthTitle,
                    value: Binding(
                        get: { engine.settings.focusBorderWidth }, set: { engine.setFocusBorderWidth($0) }),
                    format: .number)
            }
        }
    }

    /// The picked colour in sRGB, each component kept within 0 to 1 so it
    /// writes as `#RRGGBBAA`; nil when it does not convert to sRGB.
    private static func color(of picked: CGColor) -> FocusBorderSettings.Color? {
        guard let srgb = NSColor(cgColor: picked)?.usingColorSpace(.sRGB) else { return nil }
        func unit(_ value: CGFloat) -> Double { min(max(Double(value), 0), 1) }
        return FocusBorderSettings.Color(
            red: unit(srgb.redComponent), green: unit(srgb.greenComponent), blue: unit(srgb.blueComponent),
            alpha: unit(srgb.alphaComponent))
    }
}
