/// What the menu bar label and the menu show: a pure projection of the state,
/// the accessibility trust, the native-tiling state, the hotkeys and those
/// that failed to register, tested like the reducer and rendered by the app.
package struct StatusMenuModel: Equatable, Sendable {
    /// One workspace in the menu.
    package struct WorkspaceRow: Hashable, Sendable {
        package let id: WorkspaceID
        /// The name and the window count, as "Workspace 1 · 3 windows"
        /// (story 16), or "Workspace 4 · empty"; a shown workspace's title
        /// ends with four spaces and its display, as "    on Alienware",
        /// since a menu row has no second label to right-align.
        package let title: String
        /// Every workspace shown on some display has a checkmark.
        package let isChecked: Bool
        package let number: Int?
        /// The hotkey that switches to this workspace: its number's digit with
        /// the switch family's modifiers; nil for an unnumbered one.
        package let shortcut: KeyCombination?

        package init(id: WorkspaceID, title: String, isChecked: Bool, number: Int?, shortcut: KeyCombination?) {
            self.id = id
            self.title = title
            self.isChecked = isChecked
            self.number = number
            self.shortcut = shortcut
        }
    }

    /// The section for the workspace the target display shows: Arrange on
    /// Screen…, Rename… and Delete….
    package struct FocusedWorkspace: Hashable, Sendable {
        /// One row of the section.
        package enum Row: Hashable, Sendable {
            case arrange, rename, delete

            package var title: String {
                switch self {
                case .arrange: StatusMenuModel.arrangeWorkspaceTitle
                case .rename: StatusMenuModel.renameTitle
                case .delete: StatusMenuModel.deleteTitle
                }
            }
        }

        /// The section's rows, in the order the app draws them.
        package static let rows: [Row] = [.arrange, .rename, .delete]

        package let id: WorkspaceID
        /// The section's header, as "Workspace 2 · on Alienware".
        package let title: String
        /// False when the core would refuse the delete on the target display
        /// (`deleteDestination(of:on:)` is nil), as while there are no more
        /// workspaces than connected displays (OQ-5).
        package let canDelete: Bool

        package init(id: WorkspaceID, title: String, canDelete: Bool) {
            self.id = id
            self.title = title
            self.canDelete = canDelete
        }
    }

    /// The active profile's submenu for the connected combination.
    package struct ProfileMenu: Hashable, Sendable {
        /// "Profile home · Alienware + Built-in" (`combinationTitle`).
        package let title: String
        /// A disabled line: the save time (`SavedArrangement.savedTimeText`),
        /// or "No saved arrangement for these displays".
        package let savedLine: String
        /// Whether the active profile saved the connected combination.
        package let isSaved: Bool

        package init(title: String, savedLine: String, isSaved: Bool) {
            self.title = title
            self.savedLine = savedLine
            self.isSaved = isSaved
        }

        /// `koko arrangement save`, which replaces a saved one without
        /// asking, since a menu has no room for a dialog.
        package var saveTitle: String {
            isSaved ? StatusMenuModel.replaceArrangementTitle : StatusMenuModel.saveArrangementTitle
        }
        /// `koko arrangement apply` needs a saved arrangement to act on.
        package var canApply: Bool { isSaved }
    }

    /// One entry in the menu, in the order it is drawn.
    package enum Item: Hashable, Sendable {
        /// "Accessibility Permission Needed", which opens the setup window
        /// (stories 9, 19). `detail` is a second line, set after a revocation.
        case accessibilityNeeded(detail: String?)
        /// "macOS Window Tiling Is On…", which opens the whole setup window,
        /// the same as the Accessibility row (story 13).
        case nativeTilingOn
        /// Switches to the row's workspace on click (story 50).
        case workspace(WorkspaceRow)
        /// "New Workspace" with its hotkey, which gives an empty desk (story 22).
        case newWorkspace
        /// "Arrange on Screen…" with the build-mode hotkey, which enters
        /// build mode for the target display's workspace (story 38). The
        /// section's first row sends it; it is never a row of its own.
        case arrangeWorkspace
        /// The section for the target display's workspace, after New
        /// Workspace: Arrange on Screen…, Rename…, which opens the name
        /// prompt for it (story 73), and Delete…, which asks to confirm
        /// deleting it (story 74). Absent while the target display shows none.
        case focusedWorkspace(FocusedWorkspace)
        /// "Show All Windows" with its hotkey, which brings every parked
        /// window back until the next switch (story 61).
        case showAll
        /// The active profile's submenu: the save time, Save or Replace,
        /// Apply, and Display Settings….
        case profile(ProfileMenu)
        /// "Display Settings…", which opens the Settings window's Displays
        /// page; the profile submenu holds it instead while a profile is active.
        case displaySettings
        /// "2 Hotkeys Unavailable…", counting the hotkeys that failed to
        /// register (most likely another app holds them); it opens the
        /// Settings window's Hotkeys page, which names each one.
        case unavailableHotkeys(count: Int)
        /// "Settings…" with ⌘,, which opens the Settings window.
        case settings
        /// The Debug submenu, only while ⌥ is held as the menu opens: it lists
        /// every tracked window's title and its probes are developer tools.
        case debug(DebugWindowList)
        case quit

        /// The event choosing the item sends to the core; nil for an item the
        /// app handles itself.
        package var action: Event? {
            switch self {
            case .workspace(let row): .switchTo(row.id, display: nil)
            case .newWorkspace: .newWorkspace
            case .arrangeWorkspace: .setBuildMode(true)
            case .showAll: .showAll
            case .accessibilityNeeded, .nativeTilingOn, .focusedWorkspace, .profile, .displaySettings,
                .unavailableHotkeys, .settings, .debug, .quit:
                nil
            }
        }
    }

    // Menu items are in title case, the macOS convention.
    package static let accessibilityNeededTitle = "Accessibility Permission Needed"
    /// The Accessibility row's second line once the permission was revoked (story 10).
    package static let revokedDetail = "Windows stay parked until the permission is granted again."
    package static let nativeTilingTitle = "macOS Window Tiling Is On…"
    package static let newWorkspaceTitle = "New Workspace"
    /// The section's first row, named as the Workspaces page's button.
    package static let arrangeWorkspaceTitle = SettingsWindowModel.arrangeOnScreenTitle
    package static let showAllTitle = "Show All Windows"
    package static let renameTitle = "Rename…"
    /// The section's last row, which deletes the workspace it names.
    package static let deleteTitle = "Delete…"
    package static let saveArrangementTitle = "Save Arrangement"
    package static let replaceArrangementTitle = "Replace Saved Arrangement"
    package static let applyArrangementTitle = "Apply Saved Arrangement"
    package static let noSavedArrangementTitle = "No saved arrangement for these displays"
    package static let displaySettingsTitle = "Display Settings…"
    /// The build-mode panel's button, which deletes the workspace being built.
    package static let deleteWorkspaceTitle = "Delete workspace…"
    /// The label during show all, a temporary view (story 18).
    package static let showAllLabel = "All windows"
    package static let settingsTitle = "Settings…"
    package static let quitTitle = "Quit koko.spaces"
    /// The Settings… row's shortcut, the macOS convention. A menu-bar agent has
    /// no main menu, so it is meant to work only while the status menu is open.
    package static let settingsShortcut = KeyCombination(",", modifiers: [.command])

    /// The longest label the menu bar shows before shortening it, so the notch
    /// never hides the icon (story 15).
    package static let labelLimit = 12

    /// The workspaces the displays show, main display first: with one
    /// display its name, shortened past `labelLimit` characters; with more,
    /// see `label(for:)`. "All windows" during show all.
    package let label: String
    /// The label carries a warning glyph while koko is not trusted (story 19).
    package let showsWarning: Bool
    /// What VoiceOver reads for the menu bar item: the app's name, the
    /// warning while the glyph shows it, then the label.
    package var accessibilityLabel: String {
        (["koko.spaces"] + (showsWarning ? [Self.accessibilityNeededTitle] : []) + [label]).joined(separator: ", ")
    }
    /// The workspace rows, New workspace, the section's Arrange on Screen…
    /// and Delete…, Show all windows and Apply Saved Arrangement are enabled
    /// only while trusted: with the effect dispatcher stopped, a switch would
    /// record parks and restores that never happen, and the state would
    /// disagree with the desk (story 10).
    package let canSwitch: Bool
    /// The Accessibility row while not trusted, the tiling row while tiling is
    /// on; then the workspaces by number, then creation, unnumbered ones last;
    /// then New workspace; then the target display's workspace section, if
    /// any; then Show all windows; then the profile submenu, or Display
    /// Settings… with no active profile; then one row counting the
    /// unavailable hotkeys, if any; then Settings…, Debug when `showsDebug`,
    /// and Quit (story 17).
    package let items: [Item]
    /// The shortcut the New workspace row shows: the new-workspace hotkey.
    package let newWorkspaceShortcut: KeyCombination
    /// The shortcut the Arrange on Screen… row shows: the hotkey that
    /// toggles build mode; the row only enters it.
    package let arrangeWorkspaceShortcut: KeyCombination
    /// The shortcut the Show all windows row shows: the show-all hotkey.
    package let showAllShortcut: KeyCombination

    /// The label for the workspaces shown, in the displays' reading order
    /// (owner answers 7 and 14). One workspace: its name, shortened past
    /// `labelLimit`. More: "N Name" parts, or "Name" for an unnumbered one,
    /// joined by " | " when the whole fits `labelLimit`, as "1 Dev | 2 Ai";
    /// else each numbered part is its number and the unnumbered ones share
    /// what is left, shorter names first, each shortened with "…", as
    /// "1 | Overflo…".
    private static func label(for shown: [Workspace]) -> String {
        guard shown.count > 1 else { return shortened(shown.first?.name ?? "", to: labelLimit) }
        let separator = " | "
        let joined = shown.map { workspace in workspace.number.map { "\($0) \(workspace.name)" } ?? workspace.name }
            .joined(separator: separator)
        guard joined.count > labelLimit else { return joined }
        let unnumbered = shown.indices.filter { shown[$0].number == nil }
            .sorted { shown[$0].name.count < shown[$1].name.count }
        let numbers = shown.compactMap(\.number).map { String($0).count }.reduce(0, +)
        var left = labelLimit - separator.count * (shown.count - 1) - numbers
        var widths: [Int: Int] = [:]
        for (offset, index) in unnumbered.enumerated() {
            let width = min(shown[index].name.count, left / (unnumbered.count - offset))
            widths[index] = width
            left -= width
        }
        return shown.indices.map { index in
            shown[index].number.map(String.init) ?? shortened(shown[index].name, to: widths[index] ?? 0)
        }.joined(separator: separator)
    }

    /// `name` when it has at most `width` characters, else its first
    /// `width - 1` and "…".
    private static func shortened(_ name: String, to width: Int) -> String {
        name.count > width ? String(name.prefix(max(width - 1, 0))) + "…" : name
    }

    /// The title of the row counting the hotkeys that failed to register.
    package static func unavailableHotkeysTitle(count: Int) -> String {
        "\(count) \(count == 1 ? "Hotkey" : "Hotkeys") Unavailable…"
    }

    /// "2 · Code"; the name alone when unnumbered, or when it is already
    /// "Workspace 2", so the number is not read twice.
    package static func title(number: Int?, name: String) -> String {
        guard let number, name != "Workspace \(number)" else { return name }
        return "\(number) · \(name)"
    }

    package init(
        state: WorkspaceState, trust: AccessibilityTrust, isNativeTilingOn: Bool,
        hotkeys: HotkeySettings = HotkeySettings(), unavailableHotkeys: [KeyCombination] = [],
        showsDebug: Bool = false
    ) {
        let shown = state.displaysInReadingOrder.compactMap { state.shownWorkspace(on: $0.id) }
        label = state.desk.view == .showingAll ? Self.showAllLabel : Self.label(for: shown)
        showsWarning = trust != .trusted
        canSwitch = trust == .trusted
        newWorkspaceShortcut = hotkeys.newWorkspace
        arrangeWorkspaceShortcut = hotkeys.buildMode
        showAllShortcut = hotkeys.showAll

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
        items += ordered.map { workspace in
            let count = workspace.members.count
            let windows = count == 0 ? "empty" : "\(count) \(count == 1 ? "window" : "windows")"
            let display = state.desk.shown.first { $0.value == workspace.id }?.key
            return .workspace(
                WorkspaceRow(
                    id: workspace.id,
                    title: "\(workspace.name) · \(windows)"
                        + (display.map { "    on \(state.displayTitle($0))" } ?? ""),
                    isChecked: shown.map(\.id).contains(workspace.id), number: workspace.number,
                    shortcut: workspace.number.flatMap { String($0).first }.map {
                        KeyCombination($0, modifiers: hotkeys.switchModifiers)
                    }))
        }
        items.append(.newWorkspace)
        // `targetWorkspace` is the workspace `Engine.openRename()` opens the
        // prompt for, so the header and the prompt agree.
        if let display = state.targetDisplay, let workspace = state.targetWorkspace {
            items.append(
                .focusedWorkspace(
                    FocusedWorkspace(
                        id: workspace.id, title: "\(workspace.name) · on \(state.displayTitle(display))",
                        canDelete: state.deleteDestination(of: workspace.id, on: display) != nil)))
        }
        items.append(.showAll)
        if let profile = state.activeProfile {
            let saved = state.savedArrangement
            items.append(
                .profile(
                    ProfileMenu(
                        title: "Profile \(profile) · \(state.combinationTitle)",
                        savedLine: saved.map { SavedArrangement.savedTimeText($0.savedAt) }
                            ?? Self.noSavedArrangementTitle,
                        isSaved: saved != nil)))
        } else {
            items.append(.displaySettings)
        }
        if !unavailableHotkeys.isEmpty { items.append(.unavailableHotkeys(count: unavailableHotkeys.count)) }
        self.items = items + [.settings] + (showsDebug ? [.debug(DebugWindowList(state: state))] : []) + [.quit]
    }
}
