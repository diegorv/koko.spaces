/// What the Settings window shows: a pure projection of the login item
/// status, koko's version, the hotkeys and those that failed to register,
/// with the titles of the border and inset rows, which the view draws from
/// the Engine's settings; a sibling of the status menu model.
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

    /// One hotkey row: its title is the row's, and a click records it.
    package struct HotkeyItem: Hashable, Sendable {
        package let row: HotkeyRow
        /// The combination, as "⌃⌥⌘N"; a family's modifiers with its keys, as "⌃⌥⌘ 1–9" or "⌃⌥⌘ F1–F9".
        package let shortcut: String
        /// True when any of the row's combinations failed to register, as
        /// the menu's unavailable rows show.
        package let isUnavailable: Bool

        package init(row: HotkeyRow, shortcut: String, isUnavailable: Bool) {
            self.row = row
            self.shortcut = shortcut
            self.isUnavailable = isUnavailable
        }
    }

    package static let launchAtLoginTitle = "Launch at login"
    package static let loginItemApprovalTitle = "Waiting for approval in System Settings…"
    /// The border's on/off toggle; off is no colour, so no border.
    package static let focusBorderTitle = "Focus border"
    package static let focusBorderColorTitle = "Color"
    package static let focusBorderWidthTitle = "Width (points)"
    package static let barTopInsetTitle = "Bar top inset (points)"
    /// The accordion padding field; a new value applies at once.
    package static let accordionPaddingTitle = "Accordion padding (points)"
    /// Beside the inset field: the displays keep the inset koko launched with.
    package static let barTopInsetNote = "Applies after koko relaunches."
    /// The colour the toggle turns the border on with: the system blue, `#0A84FF`.
    package static let focusBorderOnColor = FocusBorderSettings.Color(
        red: 10 / 255, green: 132 / 255, blue: 1, alpha: 1)
    /// Shown on a hotkey row whose combination macOS or another app refused.
    package static let unavailableHotkeyNote = "unavailable"
    /// Shown in place of the combination while a row records.
    package static let recordingPrompt = "Press keys…"
    package static let hotkeysNote =
        "Click a hotkey, then press its new keys; Esc cancels. Switch and send keep the digits 1–9, zones keep F1–F9, and each takes the modifiers you press."
    package static let restoreDefaultsTitle = "Restore defaults"
    package static let restoreDefaultsQuestion = "Restore the default settings?"
    package static let restoreDefaultsDetail =
        "The hotkeys, the focus border and the bar top inset go back to their defaults. The inset applies after koko relaunches."

    /// The Launch at login checkbox and, while approval is pending, the approval row.
    package let items: [Item]
    /// One row per `HotkeyRow`, in table order.
    package let hotkeys: [HotkeyItem]
    /// The version and the build, as "Version 0.1.0 (1)".
    package let footer: String

    package init(
        loginItem: LoginItemStatus, version: AppVersion, hotkeys: HotkeySettings = HotkeySettings(),
        unavailableHotkeys: [KeyCombination] = []
    ) {
        items =
            switch loginItem {
            case .enabled: [.launchAtLogin(isChecked: true)]
            case .notRegistered: [.launchAtLogin(isChecked: false)]
            case .requiresApproval: [.launchAtLogin(isChecked: false), .loginItemApproval]
            }
        self.hotkeys = HotkeyRow.allCases.map { row in
            let combinations = row.combinations(in: hotkeys)
            let shortcut =
                switch row {
                case .switchFamily: hotkeys.switchModifiers.symbols + " 1–9"
                case .sendFamily: hotkeys.sendModifiers.symbols + " 1–9"
                case .zoneFamily: hotkeys.zoneModifiers.symbols + " F1–F9"
                case .newWorkspace, .buildMode, .showAll, .back, .cycle, .cycleVariant:
                    combinations.map(\.name).joined()
                }
            return HotkeyItem(
                row: row, shortcut: shortcut, isUnavailable: combinations.contains(where: unavailableHotkeys.contains))
        }
        footer = version.text
    }
}
