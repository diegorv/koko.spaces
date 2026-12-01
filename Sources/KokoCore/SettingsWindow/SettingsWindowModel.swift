import Foundation

/// What the Settings window shows: a pure projection of the login item
/// status, koko's version, the hotkeys and those that failed to register,
/// the workspaces with their app rules and preferred displays, the active
/// profile, the connected displays, the profiles and the saved arrangements, with the
/// window's pages and the titles and descriptions of its setting rows,
/// which the view draws from the Engine's state and settings; a sibling of
/// the status menu model.
package struct SettingsWindowModel: Equatable, Sendable {
    /// A row of the General page, in the order it is drawn.
    package enum Item: Hashable, Sendable {
        /// The "Launch at login" checkbox, ticked only while the login item is
        /// enabled (story 88).
        case launchAtLogin(isChecked: Bool)
        /// "Waiting for approval", with a button that opens the Login Items
        /// pane; shown only while the login item requires approval.
        case loginItemApproval
        /// The bar top inset field, which applies after koko relaunches.
        case barTopInset
    }

    /// A page of the window, listed in the sidebar in this order.
    package enum Page: CaseIterable, Hashable, Sendable {
        /// Launch at login and the bar top inset.
        case general
        /// The workspaces as boxes, and the selected one's name, number,
        /// display, preferred display, windows, app rules and variants.
        case workspaces
        /// The active profile, then what belongs to it: the connected
        /// displays and their names, the saved arrangements, a pointer to the
        /// preferred displays, and the profiles.
        case displays
        case hotkeys
        /// The focus border and the accordion padding.
        case appearance

        package var title: String {
            switch self {
            case .general: "General"
            case .workspaces: "Workspaces"
            case .displays: "Displays"
            case .hotkeys: "Hotkeys"
            case .appearance: "Appearance"
            }
        }

        /// The SF Symbol beside the title in the sidebar.
        package var symbol: String {
            switch self {
            case .general: "gearshape"
            case .workspaces: "rectangle.stack"
            case .displays: "display.2"
            case .hotkeys: "keyboard"
            case .appearance: "paintbrush"
            }
        }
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

    /// One titled section of the Hotkeys page.
    package struct HotkeySection: Hashable, Sendable {
        package let title: String
        package let items: [HotkeyItem]
    }

    /// The Hotkeys page's section titles and the rows each holds. A
    /// `HotkeyRow` missing here is on no section, so the page would not show it.
    static let hotkeyGroups: [(title: String, rows: [HotkeyRow])] = [
        ("Workspaces", [.switchFamily, .newWorkspace, .showAll, .back, .reorderRight, .reorderLeft]),
        ("Windows", [.sendFamily, .zoneFamily, .cycle]),
        ("Layout", [.buildMode, .cycleVariant]),
        ("Displays", [.moveToNextDisplay, .moveToPreviousDisplay]),
    ]

    /// One app rule on the Workspaces page, with the app's name.
    package struct AppRuleItem: Hashable, Sendable {
        package let app: BundleID
        /// The name macOS shows for the app, else its bundle id.
        package let name: String
        package let workspace: Int
        /// The rule's `AppRule.switch`, which its "Switch to it" switch shows.
        package let `switch`: Bool

        package init(app: BundleID, name: String, workspace: Int, switch: Bool) {
            self.app = app
            self.name = name
            self.workspace = workspace
            self.switch = `switch`
        }
    }

    /// One app's windows and waiting places in a workspace on the
    /// Workspaces page.
    package struct WindowsItem: Hashable, Sendable {
        package let app: BundleID
        /// The name macOS shows for the app, else its bundle id.
        package let name: String
        /// The app's members in the workspace.
        package let count: Int
        /// The app's waiting places in the workspace, provisional ones left out.
        package let waiting: Int

        package init(app: BundleID, name: String, count: Int, waiting: Int) {
            self.app = app
            self.name = name
            self.count = count
            self.waiting = waiting
        }

        /// "1 window", "2 windows"; nil for a row with only waiting places.
        package var countTitle: String? { count == 0 ? nil : count == 1 ? "1 window" : "\(count) windows" }
        /// "1 waiting", "2 waiting"; nil with none.
        package var waitingTitle: String? { waiting == 0 ? nil : "\(waiting) waiting" }
    }

    /// One variant of a workspace on the Workspaces page, listed, not managed.
    package struct VariantItem: Hashable, Sendable {
        package let name: String
        /// The first variant, which a new workspace and a relaunch start on.
        package let isDefault: Bool
        /// The one the workspace is arranged by now.
        package let isActive: Bool

        package init(name: String, isDefault: Bool, isActive: Bool) {
            self.name = name
            self.isDefault = isDefault
            self.isActive = isActive
        }
    }

    /// One workspace on the Workspaces page: its box and its detail.
    package struct WorkspaceItem: Hashable, Sendable {
        package let id: WorkspaceID
        package let name: String
        package let number: Int?
        /// The display showing it; nil while it is hidden.
        package let display: DisplayID?
        /// `display` as the screen shows it (`WorkspaceState.displayTitle`), else `hiddenTitle`.
        package let shownOn: String
        /// "Number 2", else "Number".
        package let numberTitle: String
        /// "⌃⌥⌘2 switches to it", by the switch modifiers, else `unnumberedTitle`.
        package let numberDetail: String
        /// The preferred-display picker; nil for an unnumbered workspace,
        /// which `koko prefer` refuses.
        package let preferred: WorkspaceDisplayItem?
        /// By app name, then bundle id.
        package let windows: [WindowsItem]
        /// The app rules for its number, in settings order; none when unnumbered.
        package let rules: [AppRuleItem]
        package let variants: [VariantItem]
        /// False when the core would refuse the delete
        /// (`DeleteConfirmationModel` is nil), so nothing would be asked.
        package let canDelete: Bool

        /// `koko renumber` to the number below.
        package var canMoveLeft: Bool { number.map { $0 > AppRule.numbers.lowerBound } ?? false }
        /// `koko renumber` to the number above.
        package var canMoveRight: Bool { number.map { $0 < AppRule.numbers.upperBound } ?? false }
        /// Build mode works on a shown workspace.
        package var canArrange: Bool { display != nil }

        /// The selector the page's requests name it by, which a renumber does not change.
        private var selector: String { "id:\(id.rawValue)" }

        /// `koko rename id:<id> <name>`.
        package func renameRequest(to name: String) -> CommandRequest {
            .rename(workspace: selector, name: name, isDryRun: false, ifRevision: nil)
        }

        /// `koko renumber id:<id> <number>`.
        package func renumberRequest(to number: Int) -> CommandRequest {
            .renumber(workspace: selector, number: number, isDryRun: false, ifRevision: nil)
        }

        /// `koko rule-set <app> id:<id>`, with `--switch` when `switch`.
        package func ruleSetRequest(app: BundleID, switch: Bool) -> CommandRequest {
            .ruleSet(app: app.rawValue, workspace: selector, switches: `switch`, isDryRun: false, ifRevision: nil)
        }
    }

    /// One profile in the Displays page's Profiles section.
    package struct ProfileItem: Hashable, Sendable {
        package let name: String
        package let ruleCount: Int

        package init(name: String, ruleCount: Int) {
            self.name = name
            self.ruleCount = ruleCount
        }

        /// "No named displays", "1 named display", "2 named displays": a
        /// slot rule names a display.
        package var rulesTitle: String {
            switch ruleCount {
            case 0: "No named displays"
            case 1: "1 named display"
            default: "\(ruleCount) named displays"
            }
        }
    }

    /// "Name This Display…" on an external display no rule of the active
    /// profile matches: the slot rule dialog it opens, prefilled.
    package struct NameDisplayAction: Hashable, Sendable {
        /// The first `externo NN`, from 01, that no rule of the active
        /// profile has.
        package let suggestedSlot: String
        /// The display's name, which a rule by name text matches; nil while
        /// macOS has not named it, when only its UUID can.
        package let nameText: String?
        /// Why the button is disabled, its help text; nil while it is enabled.
        package let disabledReason: String?

        package init(suggestedSlot: String, nameText: String?, disabledReason: String?) {
            self.suggestedSlot = suggestedSlot
            self.nameText = nameText
            self.disabledReason = disabledReason
        }
    }

    /// One connected display on the Displays page: its box in the drawing
    /// and, selected, its detail.
    package struct ConnectedDisplayItem: Hashable, Sendable {
        /// How the display gets its name.
        package enum Kind: Hashable, Sendable {
            /// The Mac's own panel, always `Built-in`.
            case builtIn
            /// Named by a rule of the active profile, whose own slot a rename
            /// or Remove Name… changes: `Alienware` for both monitors that
            /// read `Alienware#0` and `Alienware#1`.
            case named(slot: String)
            /// An external display no rule of the active profile names.
            case unnamed(NameDisplayAction)
        }

        package let id: DisplayID
        /// As the screen shows it (`DisplayNames.display(_:slot:)`).
        package let name: String
        /// The name macOS gives the display (`AW2724HF`); nil while unknown.
        package let model: String?
        package let kind: Kind
        /// The display that carries the menu bar.
        package let isMain: Bool
        /// Where macOS places it, in the core's top-left space.
        package let frame: Frame
        /// The title of the workspace it shows (`StatusMenuModel.title`); nil when none.
        package let workspace: String?
        /// The CoreGraphics UUID, behind the info button and Copy UUID; nil
        /// for the built-in panel, whose name never comes from a rule.
        package let uuid: String?

        package init(
            id: DisplayID, name: String, model: String?, kind: Kind, isMain: Bool, frame: Frame, workspace: String?,
            uuid: String?
        ) {
            self.id = id
            self.name = name
            self.model = model
            self.kind = kind
            self.isMain = isMain
            self.frame = frame
            self.workspace = workspace
            self.uuid = uuid
        }

        /// The unnamed kind's Name This Display…; nil on any other.
        package var nameAction: NameDisplayAction? {
            if case .unnamed(let action) = kind { action } else { nil }
        }
    }

    /// The Workspaces page's preferred-display picker, for a workspace
    /// number: the slot it prefers, which `koko prefer` sets.
    package struct WorkspaceDisplayItem: Hashable, Sendable {
        package let number: Int
        /// The slot the number prefers in the active profile; nil for none.
        package let preferredSlot: String?
        /// The picker's choices, nil (`noPreferenceTitle`) first, then the
        /// slots `koko prefer` accepts (`SlotRule.preferable`), then
        /// `preferredSlot` when it is none of them, so the row still shows it.
        package let slots: [String?]
        /// Why the picker is disabled, its help text; nil while it is enabled.
        package let disabledReason: String?

        package init(number: Int, preferredSlot: String?, slots: [String?], disabledReason: String? = nil) {
            self.number = number
            self.preferredSlot = preferredSlot
            self.slots = slots
            self.disabledReason = disabledReason
        }

        /// `preferredSlot`, else `noPreferenceTitle`.
        package var slot: String { preferredSlot ?? SettingsWindowModel.noPreferenceTitle }
    }

    /// One display of a saved arrangement and the workspace it shows there.
    package struct ShownRow: Hashable, Sendable {
        /// The display as the arrangement's title names it, such as `Built-in`.
        package let display: String
        /// The workspace's title now (`StatusMenuModel.title`), or `deletedWorkspaceTitle`.
        package let workspace: String

        package init(display: String, workspace: String) {
            self.display = display
            self.workspace = workspace
        }
    }

    /// The Displays page's saved arrangement section: the connected
    /// combination, whether the active profile saved it (as `koko state`'s
    /// `arrangement.saved` says) and which of `koko arrangement save`,
    /// `apply` and `remove` its buttons offer. When saved, `savedArrangements`
    /// leaves it out.
    package struct CurrentArrangementItem: Hashable, Sendable {
        /// The active profile, as `koko arrangement` reads it; nil for none.
        package let profile: String?
        /// `WorkspaceState.combination`, such as `built-in,externo 01`.
        package let combination: String
        /// `combination` as the screen shows it (`DisplayNames.combination`),
        /// such as `Built-in + externo 01`.
        package let title: String
        package let isSaved: Bool
        /// The saved arrangement's `SavedArrangementItem.shown`; none when not saved.
        package let shown: [ShownRow]
        /// `Saved <time>. koko also saves it when it quits.`
        /// (`SavedArrangement.savedTimeText`); nil when not saved.
        package let savedLine: String?

        package init(
            profile: String?, combination: String, title: String, isSaved: Bool, shown: [ShownRow] = [],
            savedLine: String? = nil
        ) {
            self.profile = profile
            self.combination = combination
            self.title = title
            self.isSaved = isSaved
            self.shown = shown
            self.savedLine = savedLine
        }

        /// The section's header: `Saved arrangement for <title>`.
        package var heading: String { "Saved arrangement for \(title)" }
        /// Why every button is disabled, their help text; nil while a profile is active.
        package var disabledReason: String? { profile == nil ? SettingsWindowModel.noActiveProfileReason : nil }
        package var canSave: Bool { profile != nil }
        /// `apply` and `remove` need a saved arrangement to act on.
        package var canApply: Bool { profile != nil && isSaved }
        package var canRemove: Bool { canApply }
    }

    /// One saved arrangement of the active profile, which its row removes.
    package struct SavedArrangementItem: Hashable, Sendable {
        package let combination: String
        /// `combination` as the screen shows it (`DisplayNames.combination`),
        /// such as `Alienware + Built-in`.
        package let title: String
        /// One row per slot, in `title`'s order, the slot as `title` names it.
        package let shown: [ShownRow]

        package init(combination: String, title: String, shown: [ShownRow]) {
            self.combination = combination
            self.title = title
            self.shown = shown
        }
    }

    package static let launchAtLoginTitle = "Launch at login"
    package static let launchAtLoginDescription = "Opens koko when you log in."
    package static let loginItemApprovalTitle = "Waiting for approval"
    package static let loginItemApprovalDescription = "Allow koko in System Settings › General › Login Items."
    package static let loginItemApprovalButtonTitle = "Open System Settings…"
    /// The border's on/off toggle; off is no colour, so no border.
    package static let focusBorderTitle = "Show focus border"
    package static let focusBorderDescription = "Draws a border around the focused window in a zone."
    package static let focusBorderColorTitle = "Color"
    package static let focusBorderColorDescription = "The border's color and opacity."
    package static let focusBorderWidthTitle = "Width (points)"
    package static let focusBorderWidthDescription = "How thick the border is."
    package static let barTopInsetTitle = "Bar top inset (points)"
    /// Ends by saying the displays keep the inset koko launched with.
    package static let barTopInsetDescription =
        "Space kept free at the top of each display, for a bar. Applies after koko relaunches."
    /// The accordion padding field; a new value applies at once.
    package static let accordionPaddingTitle = "Accordion padding (points)"
    package static let accordionPaddingDescription = "How far each window of an accordion zone sits from the next."
    /// The colour the toggle turns the border on with.
    package static let focusBorderOnColor = FocusBorderSettings.defaultColor
    /// Shown on a hotkey row whose combination macOS or another app refused.
    package static let unavailableHotkeyNote = "Unavailable"
    /// Shown in place of the combination while a row records.
    package static let recordingPrompt = "Press keys…"
    /// Beside Restore Default Hotkeys…, at the end of the Hotkeys page.
    package static let recordHotkeyNote = "Click a hotkey, then press its new keys. Esc cancels."
    package static let restoreHotkeysButtonTitle = "Restore Default Hotkeys…"
    package static let restoreHotkeysQuestion = "Restore the default hotkeys?"
    package static let restoreHotkeysDetail =
        "Every hotkey goes back to its default. The focus border and the accordion padding stay."
    package static let restoreHotkeysConfirmTitle = "Restore Default Hotkeys"
    package static let hiddenTitle = "Hidden"
    package static let nameFieldTitle = "Name"
    /// The `+` box's help text: it sends the menu's New Workspace.
    package static let newWorkspaceTitle = "New Workspace"
    package static func numberTitle(_ number: Int) -> String { "Number \(number)" }
    package static func switchHint(_ modifiers: KeyCombination.Modifiers, number: Int) -> String {
        "\(modifiers.symbols)\(number) switches to it"
    }
    /// The number row of a workspace without a number: no hotkey reaches it.
    package static let unnumberedTitle = "None, reached from the menu"
    package static let moveLeftTitle = "Move Left"
    package static let moveRightTitle = "Move Right"
    package static let shownOnTitle = "Shown on"
    package static let preferredDisplayTitle = "Preferred display"
    package static let preferredDisplayDescription = "Used when no saved arrangement decides what a display shows."
    package static let windowsTitle = "Windows"
    package static let noWindowsNote = "No windows"
    package static let workspaceRulesTitle = "New windows of these apps open here"
    /// Shown in place of the rules while the workspace has none.
    package static let workspaceRulesEmptyNote = "No app opens here yet."
    /// The save on quit writes no rule, so the last sentence names only the
    /// saves a person makes (menu, Settings window, `koko arrangement save`).
    package static let workspaceRulesNote =
        "A new window of each app opens in this workspace without switching to it. Turn on Switch to it to show this workspace and focus the window. Saving an arrangement updates the rules of the apps on the desk."
    /// The title of a rule's switch for `AppRule.switch`.
    package static let switchToggleTitle = "Switch to it"
    /// What VoiceOver reads for a rule's switch; every rule has one, so each names its app.
    package static func switchToggleLabel(_ name: String) -> String { "\(switchToggleTitle), \(name)" }
    /// The header over the rules whose number no workspace has (left by a hand edit of `settings.json`).
    package static let orphanRulesTitle = "Rules for workspaces that don't exist"
    package static func orphanRuleWorkspace(_ number: Int) -> String { "Workspace \(number)" }
    package static let variantsTitle = "Variants"
    package static let defaultVariantTitle = "default"
    package static let activeVariantTitle = "active"
    /// Enters build mode for the workspace; the status menu's row reads the same.
    package static let arrangeOnScreenTitle = "Arrange on Screen…"
    /// Arrange on Screen…'s help text while no display shows the workspace.
    package static let arrangeHiddenReason = "Show this workspace on a display to arrange it."
    package static let deleteWorkspaceTitle = "Delete Workspace…"
    package static let addAppTitle = "Add App…"
    /// What VoiceOver reads for a rule's remove button.
    package static func removeAppLabel(_ name: String) -> String { "Remove \(name)" }
    package static func removeAppQuestion(_ name: String) -> String { "Remove the rule for \(name)?" }
    package static let removeAppButtonTitle = "Remove"
    /// What `koko rule-remove` changes: a rule only places new windows, so
    /// removing it moves none.
    package static let removeAppDetail =
        "Its new windows open where they appear. Windows already open stay where they are."
    package static let focusBorderSectionTitle = "Focus border"
    /// The header over the accordion padding.
    package static let layoutSectionTitle = "Layout"
    /// A workspace number with no preferred slot.
    package static let noPreferenceTitle = "None"
    /// The help text of the preferred-slot pickers, and their footer, while no profile is active.
    package static let noActivePreferenceReason =
        "No active profile. Choose one on the Displays page to set a preferred display."
    /// The Displays page's profile picker, which `koko profile use` sets.
    package static let profilePickerTitle = "Profile"
    /// The picker's entry while no profile is active; there is no choosing
    /// it, since only removing the active profile leaves none active.
    package static let noActiveProfilePickerTitle = "None"
    /// The profile section's footer, and the help text of the name and
    /// saved arrangement buttons, while no profile is active.
    package static let noActiveProfileReason = "No active profile. Choose one in the Profile picker above."
    /// Each profile's and each other saved arrangement's remove button, which asks first.
    package static let removeRowTitle = "Remove…"
    package static let addProfileTitle = "Add Profile…"
    /// The title of the alert "Add Profile…" opens.
    package static let newProfileTitle = "New Profile"
    /// The placeholder of the alert's name field.
    package static let profileNamePrompt = "Profile name"
    package static let addProfileButtonTitle = "Add"
    /// Whether the alert's Add button is enabled. A blank name never reaches the
    /// Engine, as the CLI's parser refuses one before it reaches the app.
    package static func canAddProfile(named name: String) -> Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    /// What VoiceOver reads for a profile's remove button.
    package static func removeProfileLabel(_ name: String) -> String { "Remove \(name)" }
    package static func removeProfileQuestion(_ name: String) -> String { "Remove the profile \(name)?" }
    package static let removeProfileButtonTitle = "Remove"
    /// What `koko profile remove` takes with it.
    package static let removeProfileDetail =
        "Its slot rules, its workspaces' preferred slots and its saved arrangements are removed. If it is the active profile, none is active afterwards."
    /// The saved arrangement section's text while the connected combination has none.
    package static let nothingSavedNote = "Nothing saved for these displays yet."
    /// A saved arrangement's slot whose workspace was deleted since the save,
    /// which `koko arrangement apply` skips.
    package static let deletedWorkspaceTitle = "deleted workspace"
    /// `koko arrangement save`.
    package static let saveArrangementTitle = "Save Current Arrangement"
    /// `koko arrangement apply`.
    package static let applyArrangementTitle = "Apply"
    /// `koko arrangement save` over the connected combination's saved arrangement, which asks first.
    package static let replaceRowTitle = "Replace…"
    /// The confirm button of a saved arrangement's remove alert (`koko arrangement remove`).
    package static let removeArrangementTitle = "Remove"
    /// What VoiceOver reads for a saved arrangement's remove button.
    package static func removeArrangementLabel(_ combination: String) -> String { "Remove \(combination)" }
    /// Asked before a save that replaces what the combination has saved.
    package static func replaceArrangementQuestion(_ combination: String) -> String {
        "Replace the saved arrangement of \(combination)?"
    }
    package static func replaceArrangementDetail(profile: String) -> String {
        "The desk as it is now replaces what profile \(profile) saved for this combination, and the rules of the "
            + "apps on the desk are updated."
    }
    package static let replaceArrangementButtonTitle = "Replace"
    package static func removeArrangementQuestion(_ combination: String) -> String {
        "Remove the saved arrangement of \(combination)?"
    }
    package static func removeArrangementDetail(profile: String) -> String {
        "Profile \(profile) forgets the workspace each display showed and every workspace's layout for this combination. No window moves."
    }
    package static let connectedDisplaysTitle = "Connected now"
    /// Shown in the detail of the display that carries the menu bar.
    package static let mainDisplayTitle = "Main display"
    package static let copyUUIDTitle = "Copy UUID"
    /// The built-in panel's detail, under its fixed name.
    package static let builtInNote = "The Mac's own panel is always Built-in, in every profile."
    /// The label beside an unnamed display's Name This Display….
    package static let notNamedTitle = "Not named in this profile"
    package static let nameDisplayTitle = "Name This Display…"
    /// Beside a named display's name field: removes its slot rule, asking first.
    package static let removeNameTitle = "Remove Name…"
    /// The title of the slot rule dialog Name This Display… opens.
    package static let newRuleTitle = "New Slot Rule"
    package static let slotPrompt = "Slot"
    package static let matchByTitle = "Match by"
    package static let matchByNameTitle = "Name contains"
    package static let matchByUUIDTitle = "UUID"
    package static let addRuleButtonTitle = "Add"
    package static func removeRuleQuestion(_ slot: String) -> String { "Remove the slot rule \(slot)?" }
    package static let removeRuleButtonTitle = "Remove"
    /// What `koko display-rule remove` changes: only the rule goes, so a
    /// preferred slot naming it stays stored.
    package static func removeRuleDetail(_ slot: String) -> String {
        "A display it matches becomes unclassified until another rule names it. Workspaces that prefer \(slot) keep that preference."
    }
    /// Whether the slot rule dialog's Add button is enabled. A blank slot or
    /// match never reaches the Engine, as the CLI's parser refuses one before
    /// it reaches the app.
    package static func canAddRule(slot: String, match: String) -> Bool {
        [slot, match].allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// The change the slot rule dialog makes, as `koko display-rule add
    /// <profile> <slot> --name <match>` or `--uuid <match>` sends it. Name
    /// text goes as typed; a UUID is trimmed, and a blank one is left out, so
    /// the Engine refuses the rule for having no match, as it refuses blank
    /// name text.
    package static func addRuleChange(profile: String, slot: String, match: String, isUUID: Bool) -> ProfileChange {
        guard isUUID else { return .addRule(profile: profile, rule: SlotRule(slot: slot, nameContains: match)) }
        let uuid = match.trimmingCharacters(in: .whitespacesAndNewlines)
        return .addRule(profile: profile, rule: SlotRule(slot: slot, uuids: uuid.isEmpty ? [] : [uuid]))
    }
    /// `koko rule-remove <app>`.
    package static func ruleRemoveRequest(app: BundleID) -> CommandRequest {
        .ruleRemove(app: app.rawValue, isDryRun: false, ifRevision: nil)
    }

    /// `koko delete` of the workspace the alert asked about, into the
    /// workspace it named and from the display it was asked on, so the
    /// resolver refuses what the alert no longer describes.
    package static func deleteRequest(_ confirmation: DeleteConfirmationModel) -> CommandRequest {
        .delete(
            workspace: "id:\(confirmation.workspace.rawValue)", into: "id:\(confirmation.destination.rawValue)",
            display: confirmation.display.key, isDryRun: false, ifRevision: nil)
    }

    package static let preferredDisplaysTitle = "Preferred displays"
    package static let preferredDisplaysNote =
        "When nothing is saved, a display that arrives shows a hidden workspace that prefers it. Each workspace sets its own on the Workspaces page."
    /// Opens the Workspaces page, where each workspace sets its preferred display.
    package static let showWorkspacesTitle = "Show Workspaces"

    /// At the end of the Appearance page; asks to confirm.
    package static let restoreAppearanceButtonTitle = "Restore Defaults…"
    package static let restoreAppearanceFooter =
        "Resets the border width and the accordion padding. The border color stays."
    package static let restoreAppearanceQuestion = "Restore the default appearance?"
    package static let restoreAppearanceDetail =
        "The focus border width and the accordion padding go back to their defaults. The border color and the hotkeys stay."
    package static let restoreAppearanceConfirmTitle = "Restore Defaults"

    /// The first `externo NN`, from 01, that is none of `rules`' slots, compared without case.
    private static func freeSlot(among rules: [SlotRule]) -> String {
        let taken = Set(rules.map { $0.slot.lowercased() })
        var number = 1
        while taken.contains(externoSlot(number)) { number += 1 }
        return externoSlot(number)
    }

    private static func externoSlot(_ number: Int) -> String {
        number < 10 ? "externo 0\(number)" : "externo \(number)"
    }

    /// The Launch at login checkbox, the approval row while approval is
    /// pending, and the bar top inset.
    package let items: [Item]
    /// One row per `HotkeyRow`, in table order.
    package let hotkeys: [HotkeyItem]
    /// The Hotkeys page's sections: `hotkeys` grouped by `hotkeyGroups`,
    /// each section's rows in table order.
    package var hotkeySections: [HotkeySection] {
        Self.hotkeyGroups.map { group in
            HotkeySection(title: group.title, items: hotkeys.filter { group.rows.contains($0.row) })
        }
    }
    /// The version and commit, as "Version 0.1.0-b25a154", or the build as a fallback.
    package let footer: String
    /// One per workspace, in number order, the unnumbered ones last in the order made.
    package let workspaceItems: [WorkspaceItem]
    /// The workspace the Workspaces page opens on: the one the focused
    /// display (`WorkspaceState.targetWorkspace`) shows, else the first.
    package let selectedWorkspace: WorkspaceID?
    /// The app rules whose number no workspace has, in settings order: a
    /// delete drops its number's rules, so only a hand edit of
    /// `settings.json` leaves one.
    package let orphanRules: [AppRuleItem]
    /// One row per profile, in the order added.
    package let profiles: [ProfileItem]
    /// The active profile's name; nil while none is, or when no profile has
    /// the settings' name.
    package let activeProfile: String?
    /// Under the profile picker, why the active profile is the one: the
    /// first connected display, in reading order, that its rules name
    /// chose it, else it was kept; nil while no profile is active.
    package let profileReason: String?
    /// The profile section's footer: what on the page belongs to the active
    /// profile, or `noActiveProfileReason`.
    package let profileFooter: String
    /// One per connected display, in the order given.
    package let connectedDisplays: [ConnectedDisplayItem]
    /// The connected combination and what its buttons offer.
    package let currentArrangement: CurrentArrangementItem
    /// One row per combination the active profile saved other than the
    /// connected one, in the listing's order; none with no active profile.
    package let savedArrangements: [SavedArrangementItem]

    /// `Other saved arrangements (<count>)`.
    package var otherArrangementsTitle: String { "Other saved arrangements (\(savedArrangements.count))" }
    /// `Profiles (<count>)`.
    package var profilesTitle: String { "Profiles (\(profiles.count))" }

    /// `state` gives the workspaces of the Workspaces page and the display
    /// showing each, and the workspace each connected display shows; `appNames` the apps macOS knows, and
    /// `connectedDisplays` the connected displays, in reading order
    /// (`WorkspaceState.displaysInReadingOrder`, as `koko state` lists
    /// them). `appRules` are the settings' rules. `profiles` and `activeProfile` give the profiles,
    /// the slot rules, the displays' slots, the preferred slots the pages
    /// list and the slots a workspace may prefer. `arrangements` is what
    /// `koko arrangement list` lists: its `active` and `combination` give
    /// the saved arrangements section, as `koko arrangement` reads them,
    /// and its `shown` names `workspaces` (the state's) by id.
    package init(
        loginItem: LoginItemStatus, version: AppVersion, hotkeys: HotkeySettings = HotkeySettings(),
        unavailableHotkeys: [KeyCombination] = [], appRules: [AppRule] = [], state: WorkspaceState = WorkspaceState(),
        workspaces: [Workspace] = [],
        appNames: [BundleID: String] = [:], connectedDisplays: [Display] = [], profiles: [DisplayProfile] = [],
        activeProfile: String? = nil,
        arrangements: CommandReply.ArrangementsListing = CommandReply.ArrangementsListing(
            active: nil, combination: "", arrangements: [])
    ) {
        items =
            switch loginItem {
            case .enabled: [.launchAtLogin(isChecked: true), .barTopInset]
            case .notRegistered: [.launchAtLogin(isChecked: false), .barTopInset]
            case .requiresApproval: [.launchAtLogin(isChecked: false), .loginItemApproval, .barTopInset]
            }
        self.hotkeys = HotkeyRow.allCases.map { row in
            let combinations = row.combinations(in: hotkeys)
            let shortcut =
                switch row {
                case .switchFamily: hotkeys.switchModifiers.symbols + " 1–9"
                case .sendFamily: hotkeys.sendModifiers.symbols + " 1–9"
                case .zoneFamily: hotkeys.zoneModifiers.symbols + " F1–F9"
                case .newWorkspace, .buildMode, .showAll, .back, .cycle, .cycleVariant, .moveToNextDisplay,
                    .moveToPreviousDisplay, .reorderRight, .reorderLeft:
                    combinations.map(\.name).joined()
                }
            return HotkeyItem(
                row: row, shortcut: shortcut, isUnavailable: combinations.contains(where: unavailableHotkeys.contains))
        }
        footer = version.text
        let rules = appRules.map {
            AppRuleItem(
                app: $0.app, name: appNames[$0.app] ?? $0.app.rawValue, workspace: $0.workspace, switch: $0.switch)
        }
        let profile = profiles.first { $0.name == activeProfile }
        self.profiles = profiles.map { ProfileItem(name: $0.name, ruleCount: $0.rules.count) }
        self.activeProfile = profile?.name
        let preferable = profile.map { SlotRule.preferable(rules: $0.rules, displays: connectedDisplays) } ?? []
        let showing = Dictionary(state.desk.shown.map { ($0.value, $0.key) }, uniquingKeysWith: { first, _ in first })
        let ordered = state.workspaces.enumerated().sorted { left, right in
            (left.element.number ?? .max, left.offset) < (right.element.number ?? .max, right.offset)
        }.map(\.element)
        workspaceItems = ordered.map { workspace in
            let display = showing[workspace.id]
            let preferred = workspace.number.map { number in
                let slot = profile?.preferredDisplays[number]
                let unknown = slot.map { preferable.contains($0) ? [] : [$0] } ?? []
                return WorkspaceDisplayItem(
                    number: number, preferredSlot: slot, slots: [nil] + (preferable + unknown).map(Optional.some),
                    disabledReason: profile == nil ? Self.noActivePreferenceReason : nil)
            }
            let members = Dictionary(grouping: workspace.members.values, by: \.app)
            let places = Dictionary(
                grouping: state.waitingPlaces.filter { $0.workspace == workspace.id && !$0.isProvisional },
                by: \.bundleID)
            let windows = Set(members.keys).union(places.keys).map { app in
                WindowsItem(
                    app: app, name: appNames[app] ?? app.rawValue, count: members[app]?.count ?? 0,
                    waiting: places[app]?.count ?? 0)
            }
            return WorkspaceItem(
                id: workspace.id, name: workspace.name, number: workspace.number, display: display,
                shownOn: display.map(state.displayTitle) ?? Self.hiddenTitle,
                numberTitle: workspace.number.map(Self.numberTitle) ?? "Number",
                numberDetail: workspace.number.map { Self.switchHint(hotkeys.switchModifiers, number: $0) }
                    ?? Self.unnumberedTitle,
                preferred: preferred,
                windows: windows.sorted { ($0.name, $0.app.rawValue) < ($1.name, $1.app.rawValue) },
                rules: workspace.number.map { number in rules.filter { $0.workspace == number } } ?? [],
                variants: workspace.variants.indices.map { index in
                    VariantItem(
                        name: workspace.variants[index].name, isDefault: index == 0,
                        isActive: index == workspace.activeVariant)
                },
                canDelete: DeleteConfirmationModel(state, deleting: workspace.id) != nil)
        }
        selectedWorkspace = state.targetWorkspace?.id ?? workspaceItems.first?.id
        let numbers = Set(state.workspaces.compactMap(\.number))
        orphanRules = rules.filter { !numbers.contains($0.workspace) }
        let slotRules = profile?.rules ?? []
        let slots = SlotRule.slots(of: connectedDisplays, rules: slotRules)
        let freeSlot = Self.freeSlot(among: slotRules)
        self.connectedDisplays = connectedDisplays.map { display in
            let kind: ConnectedDisplayItem.Kind =
                if display.isBuiltIn {
                    .builtIn
                } else if let rule = SlotRule.rule(for: display, in: slotRules) {
                    .named(slot: slotRules[rule].slot)
                } else {
                    .unnamed(
                        NameDisplayAction(
                            suggestedSlot: freeSlot, nameText: display.name.flatMap { $0.isEmpty ? nil : $0 },
                            disabledReason: profile == nil ? Self.noActiveProfileReason : nil))
                }
            let shown = state.desk.shown[display.id].flatMap { id in state.workspaces.first { $0.id == id } }
            return ConnectedDisplayItem(
                id: display.id, name: DisplayNames.display(display, slot: slots[display.id]),
                model: display.name.flatMap { $0.isEmpty ? nil : $0 }, kind: kind, isMain: display.isMain,
                frame: display.frame, workspace: shown.map { StatusMenuModel.title(number: $0.number, name: $0.name) },
                uuid: display.isBuiltIn ? nil : display.id.uuid)
        }
        let chooser = connectedDisplays.first { !$0.isBuiltIn && slots[$0.id] != nil }
        profileReason = profile.map { _ in
            chooser.map {
                "Chosen by the connected displays: \(DisplayNames.display($0, slot: slots[$0.id])) is connected."
            }
                ?? "Kept from before: no connected display chooses another profile."
        }
        profileFooter =
            profile.map {
                "Display names, saved arrangements and preferred displays on this page belong to profile \($0.name)."
            } ?? Self.noActiveProfileReason
        let byID = Dictionary(workspaces.map { ($0.id.rawValue, $0) }, uniquingKeysWith: { first, _ in first })
        let entries = arrangements.arrangements.filter { $0.profile == arrangements.active }
        let saved = entries.map { entry in
            let parts = DisplayNames.parts(entry.combination, connected: connectedDisplays, slots: slots)
            return SavedArrangementItem(
                combination: entry.combination,
                title: DisplayNames.combination(entry.combination, connected: connectedDisplays, slots: slots),
                shown: parts.compactMap { part in
                    entry.shown[part.key].map { id in
                        let title = byID[id].map { StatusMenuModel.title(number: $0.number, name: $0.name) }
                        return ShownRow(display: part.name, workspace: title ?? Self.deletedWorkspaceTitle)
                    }
                })
        }
        let connected = entries.firstIndex { $0.combination == arrangements.combination }
        currentArrangement = CurrentArrangementItem(
            profile: arrangements.active, combination: arrangements.combination,
            title: DisplayNames.combination(arrangements.combination, connected: connectedDisplays, slots: slots),
            isSaved: connected != nil,
            shown: connected.map { saved[$0].shown } ?? [],
            savedLine: connected.map {
                SavedArrangement.savedTimeText(entries[$0].savedAt) + ". koko also saves it when it quits."
            })
        savedArrangements = saved.filter { $0.combination != arrangements.combination }
    }
}
