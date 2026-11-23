/// What the Settings window shows: a pure projection of the login item
/// status, koko's version, the hotkeys and those that failed to register,
/// the app rules and the workspaces' preferred displays, with the titles of
/// the border and inset rows, which the view draws from the Engine's
/// settings; a sibling of the status menu model.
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

    /// One row of the Apps section: an app rule, with the app's name.
    package struct AppRuleItem: Hashable, Sendable {
        package let app: BundleID
        /// The name macOS shows for the app, else its bundle id.
        package let name: String
        package let workspace: Int

        package init(app: BundleID, name: String, workspace: Int) {
            self.app = app
            self.name = name
            self.workspace = workspace
        }
    }

    /// One option of a Workspace displays pop-up.
    package struct DisplayChoice: Hashable, Sendable {
        /// Nil for "Any display".
        package let display: DisplayID?
        package let title: String

        package init(display: DisplayID?, title: String) {
            self.display = display
            self.title = title
        }
    }

    /// One row of the Workspace displays section, for a workspace number.
    package struct WorkspaceDisplayItem: Hashable, Sendable {
        package let number: Int
        /// As the Apps section's workspace picker shows the number.
        package let title: String
        /// "Any display", then each connected display, then "Not connected"
        /// when the saved display is not connected.
        package let choices: [DisplayChoice]
        package let selected: DisplayChoice

        package init(number: Int, title: String, choices: [DisplayChoice], selected: DisplayChoice) {
            self.number = number
            self.title = title
            self.choices = choices
            self.selected = selected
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
    package static let appsTitle = "Apps"
    package static let appsNote = "A new window of each app opens in its workspace."
    package static let workspaceDisplaysTitle = "Workspace displays"
    package static let anyDisplayTitle = "Any display"
    /// A saved preferred display that is not connected.
    package static let notConnectedTitle = "Not connected"
    package static let restoreDefaultsTitle = "Restore defaults"
    package static let restoreDefaultsQuestion = "Restore the default settings?"
    package static let restoreDefaultsDetail =
        "The hotkeys, the focus border width and the accordion padding go back to their defaults. The bar top inset and the focus border colour stay."

    /// The Launch at login checkbox and, while approval is pending, the approval row.
    package let items: [Item]
    /// One row per `HotkeyRow`, in table order.
    package let hotkeys: [HotkeyItem]
    /// The version and the build, as "Version 0.1.0 (1)".
    package let footer: String
    /// One row per app rule, in settings order.
    package let appRules: [AppRuleItem]
    /// The title of each workspace number from 1 to 9, in order: "2 · Web"
    /// with the name of the workspace that has the number, else "Workspace 2".
    package let workspaceTitles: [String]
    /// One row per workspace number from 1 to 9.
    package let workspaceDisplays: [WorkspaceDisplayItem]

    /// `workspaceNames` names the workspaces by number, `appNames` the apps
    /// macOS knows, `connectedDisplays` the displays in the order the
    /// pop-ups list them, and `displayNames` their macOS names.
    package init(
        loginItem: LoginItemStatus, version: AppVersion, hotkeys: HotkeySettings = HotkeySettings(),
        unavailableHotkeys: [KeyCombination] = [], appRules: [AppRule] = [], workspaceNames: [Int: String] = [:],
        appNames: [BundleID: String] = [:], preferredDisplays: [Int: DisplayID] = [:],
        connectedDisplays: [DisplayID] = [], displayNames: [DisplayID: String] = [:]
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
                case .newWorkspace, .buildMode, .showAll, .back, .cycle, .cycleVariant, .moveToNextDisplay,
                    .moveToPreviousDisplay:
                    combinations.map(\.name).joined()
                }
            return HotkeyItem(
                row: row, shortcut: shortcut, isUnavailable: combinations.contains(where: unavailableHotkeys.contains))
        }
        footer = version.text
        self.appRules = appRules.map {
            AppRuleItem(app: $0.app, name: appNames[$0.app] ?? $0.app.rawValue, workspace: $0.workspace)
        }
        let titles = AppRule.numbers.map { number in
            workspaceNames[number].map { "\(number) · \($0)" } ?? "Workspace \(number)"
        }
        workspaceTitles = titles
        let any = DisplayChoice(display: nil, title: Self.anyDisplayTitle)
        let connected = connectedDisplays.map { DisplayChoice(display: $0, title: displayNames[$0] ?? $0.key) }
        workspaceDisplays = zip(AppRule.numbers, titles).map { number, title in
            guard let saved = preferredDisplays[number] else {
                return WorkspaceDisplayItem(number: number, title: title, choices: [any] + connected, selected: any)
            }
            if let choice = connected.first(where: { $0.display == saved }) {
                return WorkspaceDisplayItem(number: number, title: title, choices: [any] + connected, selected: choice)
            }
            let notConnected = DisplayChoice(display: saved, title: Self.notConnectedTitle)
            return WorkspaceDisplayItem(
                number: number, title: title, choices: [any] + connected + [notConnected], selected: notConnected)
        }
    }
}
