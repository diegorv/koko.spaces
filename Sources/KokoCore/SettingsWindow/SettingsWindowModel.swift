import Foundation

/// What the Settings window shows: a pure projection of the login item
/// status, koko's version, the hotkeys and those that failed to register,
/// the workspaces with their app rules and preferred displays, the
/// connected displays, the profiles and the saved arrangements, with the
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
        case hotkeys
        /// The connected displays.
        case displays
        /// The profiles, the active one, its slot rules and its saved arrangements.
        case profiles
        /// The focus border and the accordion padding.
        case appearance

        package var title: String {
            switch self {
            case .general: "General"
            case .workspaces: "Workspaces"
            case .hotkeys: "Hotkeys"
            case .displays: "Displays"
            case .profiles: "Profiles"
            case .appearance: "Appearance"
            }
        }

        /// The SF Symbol beside the title in the sidebar.
        package var symbol: String {
            switch self {
            case .general: "gearshape"
            case .workspaces: "rectangle.stack"
            case .hotkeys: "keyboard"
            case .displays: "display.2"
            case .profiles: "person.crop.rectangle.stack"
            case .appearance: "paintbrush"
            }
        }

        /// Shown under the title of a page of list rows; nil on a page whose
        /// rows each carry a description.
        package var note: String? {
            switch self {
            case .profiles: SettingsWindowModel.profilesNote
            case .general, .workspaces, .hotkeys, .displays, .appearance: nil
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

    /// One app's windows in a workspace on the Workspaces page.
    package struct WindowsItem: Hashable, Sendable {
        package let app: BundleID
        /// The name macOS shows for the app, else its bundle id.
        package let name: String
        package let count: Int
        /// How many of them are missing: their app closed (`Member.window` nil).
        package let missing: Int

        package init(app: BundleID, name: String, count: Int, missing: Int) {
            self.app = app
            self.name = name
            self.count = count
            self.missing = missing
        }

        /// "1 window", "2 windows".
        package var countTitle: String { count == 1 ? "1 window" : "\(count) windows" }
        /// "1 missing"; nil when none is.
        package var missingTitle: String? { missing == 0 ? nil : "\(missing) missing" }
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

    /// One profile on the Profiles page.
    package struct ProfileItem: Hashable, Sendable {
        package let name: String
        package let ruleCount: Int

        package init(name: String, ruleCount: Int) {
            self.name = name
            self.ruleCount = ruleCount
        }

        /// "No slot rules", "1 slot rule", "2 slot rules".
        package var rulesTitle: String {
            switch ruleCount {
            case 0: "No slot rules"
            case 1: "1 slot rule"
            default: "\(ruleCount) slot rules"
            }
        }
    }

    /// One slot rule of the active profile on the Profiles page.
    package struct SlotRuleItem: Hashable, Sendable {
        package let slot: String
        /// How the rule matches: "name contains DELL", "UUID A, B", or both
        /// joined by ", or".
        package let match: String

        package init(slot: String, match: String) {
            self.slot = slot
            self.match = match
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

    /// One connected display on the Displays page.
    package struct ConnectedDisplayItem: Hashable, Sendable {
        package let id: DisplayID
        /// The name macOS gives the display, else `DisplayNames.unnamed`.
        package let name: String
        /// `built-in` for the Mac's own panel, else the slot of the active
        /// profile's rule it matches, else `unclassified`.
        package let slot: String
        /// The display that carries the menu bar.
        package let isMain: Bool
        /// The CoreGraphics UUID, which `koko display-rule add-uuid` takes;
        /// nil for the built-in panel, whose slot never comes from a rule.
        package let uuid: String?
        /// Set on an external display that is `unclassified`; nil on any other.
        package let nameAction: NameDisplayAction?

        package init(
            id: DisplayID, name: String, slot: String, isMain: Bool, uuid: String?,
            nameAction: NameDisplayAction? = nil
        ) {
            self.id = id
            self.name = name
            self.slot = slot
            self.isMain = isMain
            self.uuid = uuid
            self.nameAction = nameAction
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

    /// The top of the Profiles page's saved arrangements: the connected
    /// combination, whether the active profile saved it (as `koko state`'s
    /// `arrangement.saved` says) and which of `koko arrangement save`,
    /// `apply` and `remove` its buttons offer. When saved, it is the only row
    /// of that combination: `savedArrangements` leaves it out.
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
        package let shown: [String]
        /// The saved arrangement's `SavedArrangementItem.savedLine`; nil when not saved.
        package let savedLine: String?

        package init(
            profile: String?, combination: String, title: String, isSaved: Bool, shown: [String] = [],
            savedLine: String? = nil
        ) {
            self.profile = profile
            self.combination = combination
            self.title = title
            self.isSaved = isSaved
            self.shown = shown
            self.savedLine = savedLine
        }

        /// "Saved" or "Not saved".
        package var status: String { isSaved ? "Saved" : "Not saved" }
        /// Why every button is disabled, the section's footer; nil while a profile is active.
        package var disabledReason: String? { profile == nil ? SettingsWindowModel.noActiveArrangementReason : nil }
        package var canSave: Bool { profile != nil }
        /// `apply` and `remove` need a saved arrangement to act on.
        package var canApply: Bool { profile != nil && isSaved }
        package var canRemove: Bool { canApply }
    }

    /// One saved arrangement of the active profile on the Profiles page,
    /// which its row removes.
    package struct SavedArrangementItem: Hashable, Sendable {
        package let combination: String
        /// `combination` as the screen shows it (`DisplayNames.combination`),
        /// such as `Alienware + Built-in`.
        package let title: String
        /// One line per slot, in `title`'s order: `<slot>: <title>`, the slot
        /// as `title` names it, such as `Built-in: 5 · Music`, by the
        /// workspace's number and name now, or `<slot>: deleted workspace`.
        package let shown: [String]
        /// The line under `shown`: `Saved <date and time>`, in the system's
        /// medium date and short time style and the local time zone; nil
        /// for a save from before saves were stamped.
        package let savedLine: String?

        package init(combination: String, title: String, shown: [String], savedLine: String? = nil) {
            self.combination = combination
            self.title = title
            self.shown = shown
            self.savedLine = savedLine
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
        "No active profile. Choose one on the Profiles page to set a preferred slot."
    /// The slot rules' header while no profile is active.
    package static let noActiveProfileTitle = "No active profile"
    package static let profilesNote =
        "The connected displays choose the active profile when they change; choosing one here sets it until then. Its slot rules name the displays."
    package static let activeProfileTitle = "Active profile"
    /// The picker's entry while no profile is active; there is no choosing
    /// it, since only removing the active profile leaves none active.
    package static let noActiveProfilePickerTitle = "No active profile"
    /// Shown on the Profiles page in place of the rows while there is no profile.
    package static let profilesEmptyNote = "No profiles yet. Add one to name your displays by slot."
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
    package static let savedArrangementsTitle = "Saved arrangements"
    /// The saved arrangements' footer, and why their buttons are disabled, while no profile is active.
    package static let noActiveArrangementReason = "No active profile. Choose one in the picker above."
    /// A saved arrangement's slot whose workspace was deleted since the save,
    /// which `koko arrangement apply` skips.
    package static let deletedWorkspaceTitle = "deleted workspace"
    /// `koko arrangement save`.
    package static let saveArrangementTitle = "Save Current Arrangement"
    /// `koko arrangement apply`.
    package static let applyArrangementTitle = "Apply"
    /// `koko arrangement remove`, on the connected combination and on each saved one's row.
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
    package static let connectedDisplaysTitle = "Connected displays"
    /// Shown on the row of the display that carries the menu bar.
    package static let mainDisplayTitle = "Main"
    package static let copyUUIDTitle = "Copy UUID"
    package static let nameDisplayTitle = "Name This Display…"
    /// The help text of "Name This Display…" and "Add Rule…", and the
    /// connected displays' footer, while no profile is active.
    package static let noActiveProfileReason = "No active profile. Choose one on the Profiles page to name a display."
    package static let addRuleTitle = "Add Rule…"
    /// The title of the slot rule dialog both buttons open.
    package static let newRuleTitle = "New Slot Rule"
    package static let slotPrompt = "Slot"
    package static let matchByTitle = "Match by"
    package static let matchByNameTitle = "Name contains"
    package static let matchByUUIDTitle = "UUID"
    package static let addRuleButtonTitle = "Add"
    /// What VoiceOver reads for a rule's remove button.
    package static func removeRuleLabel(_ slot: String) -> String { "Remove \(slot)" }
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
    /// The header over `slotRules`: the active profile's name, or
    /// `noActiveProfileTitle`.
    package let slotRulesTitle: String
    /// The active profile's rules, in order; none with no active profile.
    package let slotRules: [SlotRuleItem]
    /// One row per profile, in the order added.
    package let profiles: [ProfileItem]
    /// The active profile's name; nil while none is, or when no profile has
    /// the settings' name.
    package let activeProfile: String?
    /// One row per connected display, in the order given.
    package let connectedDisplays: [ConnectedDisplayItem]
    /// Under the connected displays: `noActiveProfileReason` while no profile
    /// is active, else nil.
    package let connectedDisplaysFooter: String?
    /// The connected combination and what its buttons offer.
    package let currentArrangement: CurrentArrangementItem
    /// One row per combination the active profile saved other than the
    /// connected one, in the listing's order; none with no active profile.
    package let savedArrangements: [SavedArrangementItem]

    /// `state` gives the workspaces of the Workspaces page and the display
    /// showing each, `appNames` the apps macOS knows, and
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
            let windows = Dictionary(grouping: workspace.members.values, by: \.app).map { app, members in
                WindowsItem(
                    app: app, name: appNames[app] ?? app.rawValue, count: members.count,
                    missing: members.count { $0.window == nil })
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
        slotRulesTitle = profile.map { "Slots in profile \($0.name)" } ?? Self.noActiveProfileTitle
        slotRules = (profile?.rules ?? []).map { rule in
            let byName = rule.nameContains.map { ["name contains \($0)"] } ?? []
            let byUUID = rule.uuids.isEmpty ? [] : ["UUID " + rule.uuids.joined(separator: ", ")]
            return SlotRuleItem(slot: rule.slot, match: (byName + byUUID).joined(separator: ", or "))
        }
        let slots = SlotRule.slots(of: connectedDisplays, rules: profile?.rules ?? [])
        let freeSlot = Self.freeSlot(among: profile?.rules ?? [])
        self.connectedDisplays = connectedDisplays.map { display in
            // The built-in panel always has a slot, so a display with none is an unclassified external one.
            let nameAction =
                slots[display.id] == nil
                ? NameDisplayAction(
                    suggestedSlot: freeSlot, nameText: display.name.flatMap { $0.isEmpty ? nil : $0 },
                    disabledReason: profile == nil ? Self.noActiveProfileReason : nil)
                : nil
            return ConnectedDisplayItem(
                id: display.id, name: DisplayNames.display(display, slot: nil),
                slot: slots[display.id] ?? SlotRule.unclassified, isMain: display.isMain,
                uuid: display.isBuiltIn ? nil : display.id.uuid, nameAction: nameAction)
        }
        connectedDisplaysFooter = profile == nil ? Self.noActiveProfileReason : nil
        let byID = Dictionary(workspaces.map { ($0.id.rawValue, $0) }, uniquingKeysWith: { first, _ in first })
        let saved = arrangements.arrangements.filter { $0.profile == arrangements.active }.map { entry in
            let parts = DisplayNames.parts(entry.combination, connected: connectedDisplays, slots: slots)
            return SavedArrangementItem(
                combination: entry.combination,
                title: DisplayNames.combination(entry.combination, connected: connectedDisplays, slots: slots),
                shown: parts.compactMap { part in
                    entry.shown[part.key].map { id in
                        let title = byID[id].map { StatusMenuModel.title(number: $0.number, name: $0.name) }
                        return "\(part.name): \(title ?? Self.deletedWorkspaceTitle)"
                    }
                },
                savedLine: entry.savedAt.map {
                    "Saved " + DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .short)
                })
        }
        let connected = saved.first { $0.combination == arrangements.combination }
        currentArrangement = CurrentArrangementItem(
            profile: arrangements.active, combination: arrangements.combination,
            title: DisplayNames.combination(arrangements.combination, connected: connectedDisplays, slots: slots),
            isSaved: connected != nil,
            shown: connected?.shown ?? [], savedLine: connected?.savedLine)
        savedArrangements = saved.filter { $0.combination != arrangements.combination }
    }
}
