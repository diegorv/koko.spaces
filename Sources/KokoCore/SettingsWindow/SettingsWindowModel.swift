/// What the Settings window shows: a pure projection of the login item
/// status and koko's version, with the titles of the border and inset
/// rows, which the view draws from the Engine's settings; a sibling of the
/// status menu model.
package struct SettingsWindowModel: Equatable, Sendable {
    /// One row of the window, in the order it is drawn.
    package enum Item: Hashable, Sendable {
        /// The "Launch at login" checkbox, ticked only while the login item is
        /// enabled (story 88).
        case launchAtLogin(isChecked: Bool)
        /// "Waiting for approval in System Settings…", which opens the Login
        /// Items pane; shown only while the login item requires approval.
        case loginItemApproval
    }

    package static let launchAtLoginTitle = "Launch at login"
    package static let loginItemApprovalTitle = "Waiting for approval in System Settings…"
    /// The border's on/off toggle; off is no colour, so no border.
    package static let focusBorderTitle = "Focus border"
    package static let focusBorderColorTitle = "Color"
    package static let focusBorderWidthTitle = "Width (points)"
    package static let barTopInsetTitle = "Bar top inset (points)"
    /// Beside the inset field: the displays keep the inset koko launched with.
    package static let barTopInsetNote = "Applies after koko relaunches."
    /// The colour the toggle turns the border on with: the system blue, `#0A84FF`.
    package static let focusBorderOnColor = FocusBorderSettings.Color(
        red: 10 / 255, green: 132 / 255, blue: 1, alpha: 1)

    /// The Launch at login checkbox and, while approval is pending, the approval row.
    package let items: [Item]
    /// The version and the build, as "Version 0.1.0 (1)".
    package let footer: String

    package init(loginItem: LoginItemStatus, version: AppVersion) {
        items =
            switch loginItem {
            case .enabled: [.launchAtLogin(isChecked: true)]
            case .notRegistered: [.launchAtLogin(isChecked: false)]
            case .requiresApproval: [.launchAtLogin(isChecked: false), .loginItemApproval]
            }
        footer = version.text
    }
}
