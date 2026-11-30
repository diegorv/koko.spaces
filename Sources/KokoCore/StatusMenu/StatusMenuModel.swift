/// What the menu bar label and the menu show: a pure projection of the state,
/// the accessibility trust, the native-tiling state, the hotkeys and those
/// that failed to register, tested like the reducer and rendered by the app.
package struct StatusMenuModel: Equatable, Sendable {
    /// One workspace in the menu.
    package struct WorkspaceRow: Hashable, Sendable {
        package let id: WorkspaceID
        /// The name and the window count, as "Workspace 1 · 3 windows" (story 16).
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

    /// One workspace in the Delete submenu.
    package struct DeleteRow: Hashable, Sendable {
        package let id: WorkspaceID
        package let number: Int?
        package let name: String
        /// False when the core would refuse the delete on the target display
        /// (`deleteDestination(of:on:)` is nil), as for `previous` while the
        /// name prompt is open.
        package let isEnabled: Bool

        package init(id: WorkspaceID, number: Int?, name: String, isEnabled: Bool) {
            self.id = id
            self.number = number
            self.name = name
            self.isEnabled = isEnabled
        }

        /// The number and the name, as "2 · Code"; the name alone when
        /// unnumbered or when it is already "Workspace 2".
        package var title: String { StatusMenuModel.title(number: number, name: name) }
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
        /// "Arrange This Workspace" with the build-mode hotkey, which enters
        /// build mode for the main display's workspace (story 38).
        case arrangeWorkspace
        /// "Show All Windows" with its hotkey, which brings every parked
        /// window back until the next switch (story 61).
        case showAll
        /// A disabled line naming the active profile and the connected
        /// combination, as "Profile: pessoal (Built-in + externo 01)", or
        /// "No active profile".
        case activeProfile(title: String)
        /// "Save Arrangement", or "Replace Saved Arrangement" when the
        /// combination has one: `koko arrangement save`, which replaces it
        /// without asking, since a menu has no room for a dialog. Disabled
        /// with no active profile.
        case saveArrangement(title: String, isEnabled: Bool)
        /// "Profiles…", which opens the Settings window's Profiles page.
        case profiles
        /// "Rename “Code”…", which opens the name prompt for the workspace
        /// shown on the target display (story 73), the one its title names;
        /// "Rename…" while that display shows none.
        case rename(title: String)
        /// The "Delete Workspace" submenu, one row per workspace in the order of the
        /// workspace rows; a row asks to confirm deleting its workspace
        /// (story 74). Disabled while there are no more workspaces than
        /// connected displays (OQ-5).
        case deleteMenu(rows: [DeleteRow], isEnabled: Bool)
        /// "2 Hotkeys Unavailable…", counting the hotkeys that failed to
        /// register (most likely another app holds them); it opens the
        /// Settings window's Hotkeys page, which names each one.
        case unavailableHotkeys(count: Int)
        /// "Settings…" with ⌘,, which opens the Settings window.
        case settings
        /// The Debug submenu, only while ⌥ is held as the menu opens: it lists
        /// every tracked window's title and its probes are developer tools.
        case debug
        case quit

        /// The event choosing the item sends to the core; nil for an item the
        /// app handles itself.
        package var action: Event? {
            switch self {
            case .workspace(let row): .switchTo(row.id, display: nil)
            case .newWorkspace: .newWorkspace
            case .arrangeWorkspace: .setBuildMode(true)
            case .showAll: .showAll
            case .accessibilityNeeded, .nativeTilingOn, .activeProfile, .saveArrangement, .profiles, .rename,
                .deleteMenu, .unavailableHotkeys, .settings, .debug, .quit:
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
    package static let arrangeWorkspaceTitle = "Arrange This Workspace"
    package static let showAllTitle = "Show All Windows"
    /// The Rename… item's title while the target display shows no workspace.
    package static let renameTitle = "Rename…"
    package static let noActiveProfileTitle = "No active profile"
    package static let saveArrangementTitle = "Save Arrangement"
    package static let replaceArrangementTitle = "Replace Saved Arrangement"
    package static let profilesTitle = "Profiles…"
    /// The build-mode panel's button, which deletes the workspace being built.
    package static let deleteWorkspaceTitle = "Delete workspace…"
    package static let deleteMenuTitle = "Delete Workspace"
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
    /// The workspace rows, New workspace, Arrange this workspace, Show all
    /// windows and the Delete submenu are enabled only while trusted: with the
    /// effect dispatcher stopped, a switch would record parks and restores
    /// that never happen, and the state would disagree with the desk (story 10).
    package let canSwitch: Bool
    /// The Accessibility row while not trusted, the tiling row while tiling is
    /// on; then the workspaces by number, then creation, unnumbered ones last;
    /// then New workspace, Rename and the Delete submenu; then Arrange this
    /// workspace and Show all windows; then the active profile's line, Save
    /// Arrangement and Profiles…; then one row counting the unavailable
    /// hotkeys, if any; then Settings…, Debug when `showsDebug`, and Quit
    /// (story 17).
    package let items: [Item]
    /// The shortcut the New workspace row shows: the new-workspace hotkey.
    package let newWorkspaceShortcut: KeyCombination
    /// The shortcut the Arrange this workspace row shows: the hotkey that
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

    /// The Rename… item's title for the workspace named `name`, in the
    /// typographic quotes of the macOS convention, as Finder's Rename “file”….
    package static func renameTitle(name: String) -> String { "Rename “\(name)”…" }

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
        items += ordered.map {
            let count = $0.members.count
            return .workspace(
                WorkspaceRow(
                    id: $0.id, title: "\($0.name) · \(count) \(count == 1 ? "window" : "windows")",
                    isChecked: shown.map(\.id).contains($0.id), number: $0.number,
                    shortcut: $0.number.flatMap { String($0).first }.map {
                        KeyCombination($0, modifiers: hotkeys.switchModifiers)
                    }))
        }
        // `targetWorkspace` is the workspace `Engine.openRename()` opens the
        // prompt for, so the title and the prompt agree.
        let renameTitle = state.targetWorkspace.map { Self.renameTitle(name: $0.name) } ?? Self.renameTitle
        items += [
            .newWorkspace, .rename(title: renameTitle),
            .deleteMenu(
                rows: ordered.map { workspace in
                    DeleteRow(
                        id: workspace.id, number: workspace.number, name: workspace.name,
                        isEnabled: state.targetDisplay.flatMap { state.deleteDestination(of: workspace.id, on: $0) }
                            != nil)
                },
                isEnabled: state.workspaces.count > state.displays.count),
            .arrangeWorkspace, .showAll,
            .activeProfile(
                title: state.activeProfile.map { "Profile: \($0) (\(state.combinationTitle))" }
                    ?? Self.noActiveProfileTitle),
            .saveArrangement(
                title: state.savedArrangement == nil ? Self.saveArrangementTitle : Self.replaceArrangementTitle,
                isEnabled: state.activeProfile != nil),
            .profiles,
        ]
        if !unavailableHotkeys.isEmpty { items.append(.unavailableHotkeys(count: unavailableHotkeys.count)) }
        self.items = items + [.settings] + (showsDebug ? [.debug] : []) + [.quit]
    }
}
