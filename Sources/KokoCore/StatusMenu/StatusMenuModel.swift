/// What the menu bar label and the menu show: a pure projection of the state,
/// the accessibility trust, the native-tiling state, the login item status
/// and the hotkeys that failed to register, tested like the reducer and
/// rendered by the app.
package struct StatusMenuModel: Equatable, Sendable {
    /// One workspace in the menu.
    package struct WorkspaceRow: Hashable, Sendable {
        package let id: WorkspaceID
        /// The name and the window count, as "Workspace 1 · 3 windows" (story 16).
        package let title: String
        /// The active workspace has a checkmark.
        package let isChecked: Bool
        package let number: Int?

        package init(id: WorkspaceID, title: String, isChecked: Bool, number: Int?) {
            self.id = id
            self.title = title
            self.isChecked = isChecked
            self.number = number
        }

        /// The key pressed with ⌃⌥⌘ to switch to this workspace, or nil for an
        /// unnumbered one. Workspace numbers are 1...9, so the key is one digit.
        package var shortcutKey: Character? { number.flatMap { String($0).first } }

        /// The hotkey that switches to this workspace, or nil for an unnumbered one.
        package var shortcut: String? { shortcutKey.map { StatusMenuModel.shortcutSymbols + String($0) } }
    }

    /// One workspace in the Delete submenu.
    package struct DeleteRow: Hashable, Sendable {
        package let id: WorkspaceID
        package let number: Int?
        package let name: String
        /// False when the core would refuse the delete (`deleteDestination(of:)`
        /// is nil), as for `previous` while the name prompt is open.
        package let isEnabled: Bool

        package init(id: WorkspaceID, number: Int?, name: String, isEnabled: Bool) {
            self.id = id
            self.number = number
            self.name = name
            self.isEnabled = isEnabled
        }

        /// The number and the name, as "2 · Code"; the name alone when unnumbered.
        package var title: String { number.map { "\($0) · \(name)" } ?? name }
    }

    /// A modifier key held with a menu shortcut.
    package enum ShortcutModifier: Sendable {
        case control, option, command

        var symbol: String {
            switch self {
            case .control: "⌃"
            case .option: "⌥"
            case .command: "⌘"
            }
        }
    }

    /// One entry in the menu, in the order it is drawn.
    package enum Item: Hashable, Sendable {
        /// "Accessibility permission needed", which opens the setup window
        /// (stories 9, 19). `detail` is a second line, set after a revocation.
        case accessibilityNeeded(detail: String?)
        /// "macOS window tiling is on…", which opens the whole setup window,
        /// the same as the Accessibility row (story 13).
        case nativeTilingOn
        /// Switches to the row's workspace on click (story 50).
        case workspace(WorkspaceRow)
        /// "New workspace" with ⌃⌥⌘N, which gives an empty desk (story 22).
        case newWorkspace
        /// "Arrange this workspace" with ⌃⌥⌘M, which enters build mode for
        /// the active workspace (story 38).
        case arrangeWorkspace
        /// "Show all windows" with ⌃⌥⌘0, which brings every parked window
        /// back until the next switch (story 61).
        case showAll
        /// "Rename…", which opens the name prompt for the active workspace (story 73).
        case rename
        /// The "Delete" submenu, one row per workspace in the order of the
        /// workspace rows; a row asks to confirm deleting its workspace
        /// (story 74). Disabled while only one workspace is left (OQ-5).
        case deleteMenu(rows: [DeleteRow], isEnabled: Bool)
        /// A disabled row naming a hotkey that failed to register, most
        /// likely because another app holds it.
        case unavailableHotkey(KeyCombination)
        /// The "Launch at login" checkbox, ticked only while the login item is
        /// enabled (story 88).
        case launchAtLogin(isChecked: Bool)
        /// "Waiting for approval in System Settings…", which opens the Login
        /// Items pane; shown only while the login item requires approval.
        case loginItemApproval
        /// The Debug submenu, in every MVP 01 build, for the platform check.
        case debug
        case quit

        /// The event choosing the item sends to the core; nil for an item the
        /// app handles itself.
        package var action: Event? {
            switch self {
            case .workspace(let row): .switchTo(row.id)
            case .newWorkspace: .newWorkspace
            case .arrangeWorkspace: .setBuildMode(true)
            case .showAll: .showAll
            case .accessibilityNeeded, .nativeTilingOn, .rename, .deleteMenu, .unavailableHotkey, .launchAtLogin,
                .loginItemApproval, .debug, .quit:
                nil
            }
        }
    }

    package static let accessibilityNeededTitle = "Accessibility permission needed"
    /// The Accessibility row's second line once the permission was revoked (story 10).
    package static let revokedDetail = "Windows stay parked until the permission is granted again."
    package static let nativeTilingTitle = "macOS window tiling is on…"
    package static let newWorkspaceTitle = "New workspace"
    /// The modifiers held with every workspace shortcut, which the menu draws.
    package static let shortcutModifiers: [ShortcutModifier] = [.control, .option, .command]
    private static let shortcutSymbols = shortcutModifiers.map(\.symbol).joined()
    /// The key pressed with the shortcut modifiers for a new workspace.
    package static let newWorkspaceShortcutKey: Character = "n"
    package static let newWorkspaceShortcut = shortcutSymbols + newWorkspaceShortcutKey.uppercased()
    package static let arrangeWorkspaceTitle = "Arrange this workspace"
    /// The key pressed with the shortcut modifiers to toggle build mode;
    /// the menu row only enters it.
    package static let arrangeWorkspaceShortcutKey: Character = "m"
    package static let arrangeWorkspaceShortcut = shortcutSymbols + arrangeWorkspaceShortcutKey.uppercased()
    package static let showAllTitle = "Show all windows"
    /// The key pressed with the shortcut modifiers to show all.
    package static let showAllShortcutKey: Character = "0"
    package static let showAllShortcut = shortcutSymbols + String(showAllShortcutKey)
    package static let renameTitle = "Rename…"
    /// The build-mode panel's button, which deletes the workspace being built.
    package static let deleteWorkspaceTitle = "Delete workspace…"
    package static let deleteMenuTitle = "Delete"
    /// The label during show all, a temporary view (story 18).
    package static let showAllLabel = "All windows"
    package static let launchAtLoginTitle = "Launch at login"
    package static let loginItemApprovalTitle = "Waiting for approval in System Settings…"

    /// The longest label the menu bar shows before shortening it, so the notch
    /// never hides the icon (story 15).
    package static let labelLimit = 12

    /// The active workspace's name, shortened past `labelLimit` characters;
    /// "All windows" during show all.
    package let label: String
    /// The label carries a warning glyph while koko is not trusted (story 19).
    package let showsWarning: Bool
    /// The workspace rows, New workspace, Arrange this workspace, Show all
    /// windows and the Delete submenu are enabled only while trusted: with the
    /// effect dispatcher stopped, a switch would record parks and restores
    /// that never happen, and the state would disagree with the desk (story 10).
    package let canSwitch: Bool
    /// The Accessibility row while not trusted, the tiling row while tiling is
    /// on; then the workspaces by number, then creation, unnumbered ones last;
    /// then New workspace, Arrange this workspace, Show all windows, Rename
    /// and the Delete submenu, and a row for each unavailable hotkey; then the
    /// Launch at login checkbox and, while approval is pending, the approval
    /// row; then Debug and Quit (story 17).
    package let items: [Item]

    /// The title of the row for a hotkey that failed to register.
    package static func unavailableHotkeyTitle(_ keys: KeyCombination) -> String {
        "\(keys.name) is unavailable"
    }

    package init(
        state: WorkspaceState, trust: AccessibilityTrust, isNativeTilingOn: Bool, loginItem: LoginItemStatus,
        unavailableHotkeys: [KeyCombination] = []
    ) {
        let name = state.activeWorkspace?.name ?? ""
        label =
            state.desk.view == .showingAll
            ? Self.showAllLabel : name.count > Self.labelLimit ? name.prefix(Self.labelLimit - 1) + "…" : name
        showsWarning = trust != .trusted
        canSwitch = trust == .trusted

        var items: [Item] = []
        switch trust {
        case .untrusted: items.append(.accessibilityNeeded(detail: nil))
        case .revoked: items.append(.accessibilityNeeded(detail: Self.revokedDetail))
        case .trusted: break
        }
        if isNativeTilingOn { items.append(.nativeTilingOn) }

        let ordered = state.workspaces.sorted {
            ($0.number ?? Int.max, $0.id.rawValue) < ($1.number ?? Int.max, $1.id.rawValue)
        }
        items += ordered.map {
            let count = $0.members.count
            return .workspace(
                WorkspaceRow(
                    id: $0.id, title: "\($0.name) · \(count) \(count == 1 ? "window" : "windows")",
                    isChecked: $0.id == state.desk.active, number: $0.number))
        }
        items += [
            .newWorkspace, .arrangeWorkspace, .showAll, .rename,
            .deleteMenu(
                rows: ordered.map {
                    DeleteRow(
                        id: $0.id, number: $0.number, name: $0.name,
                        isEnabled: state.deleteDestination(of: $0.id) != nil)
                },
                isEnabled: state.workspaces.count > 1),
        ]
        items += unavailableHotkeys.map(Item.unavailableHotkey)
        switch loginItem {
        case .enabled: items.append(.launchAtLogin(isChecked: true))
        case .notRegistered: items.append(.launchAtLogin(isChecked: false))
        case .requiresApproval: items += [.launchAtLogin(isChecked: false), .loginItemApproval]
        }
        self.items = items + [.debug, .quit]
    }
}
