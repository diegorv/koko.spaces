import Foundation
import KokoCore
import Testing

struct SettingsWindowModelTests {
    private let version = AppVersion(shortVersion: "0.1.0", build: "1")

    @Test(arguments: [
        (LoginItemStatus.enabled, [SettingsWindowModel.Item.launchAtLogin(isChecked: true), .barTopInset]),
        (.notRegistered, [.launchAtLogin(isChecked: false), .barTopInset]),
        (.requiresApproval, [.launchAtLogin(isChecked: false), .loginItemApproval, .barTopInset]),
    ])
    func `General lists Launch at login, the approval while pending, and the bar top inset, no Restore defaults`(
        status: LoginItemStatus, items: [SettingsWindowModel.Item]
    ) {
        #expect(SettingsWindowModel(loginItem: status, version: version).items == items)
    }

    @Test func `the rows keep the titles they had in the menu`() {
        #expect(SettingsWindowModel.launchAtLoginTitle == "Launch at login")
    }

    @Test func `a pending approval says what it waits for and offers to open System Settings`() {
        #expect(SettingsWindowModel.loginItemApprovalTitle == "Waiting for approval")
        #expect(
            SettingsWindowModel.loginItemApprovalDescription
                == "Allow koko in System Settings › General › Login Items.")
        #expect(SettingsWindowModel.loginItemApprovalButtonTitle == "Open System Settings…")
    }

    @Test func `the border and inset rows have their titles`() {
        #expect(SettingsWindowModel.focusBorderTitle == "Show focus border")
        #expect(SettingsWindowModel.focusBorderColorTitle == "Color")
        #expect(SettingsWindowModel.focusBorderWidthTitle == "Width (points)")
        #expect(SettingsWindowModel.barTopInsetTitle == "Bar top inset (points)")
    }

    @Test func `the sidebar lists the pages in order, each with its title and symbol`() {
        #expect(SettingsWindowModel.Page.allCases == [.general, .hotkeys, .apps, .displays, .profiles, .appearance])
        #expect(
            SettingsWindowModel.Page.allCases.map(\.title) == [
                "General", "Hotkeys", "Apps", "Displays", "Profiles", "Appearance",
            ])
        #expect(
            SettingsWindowModel.Page.allCases.map(\.symbol) == [
                "gearshape", "keyboard", "square.grid.2x2", "display.2", "person.crop.rectangle.stack", "paintbrush",
            ])
    }

    @Test func `a list page says how its rows work under its title, a page of settings leaves it to each row`() {
        #expect(SettingsWindowModel.Page.apps.note == SettingsWindowModel.appsNote)
        #expect(SettingsWindowModel.Page.displays.note == SettingsWindowModel.workspaceDisplaysNote)
        #expect(SettingsWindowModel.Page.profiles.note == SettingsWindowModel.profilesNote)
        #expect(SettingsWindowModel.Page.general.note == nil)
        #expect(SettingsWindowModel.Page.appearance.note == nil)
    }

    @Test func `the switch, send and zone rows carry their hints and the Hotkeys page has no note`() {
        let model = SettingsWindowModel(loginItem: .notRegistered, version: version)

        #expect(SettingsWindowModel.Page.hotkeys.note == nil)
        #expect(model.hotkeys.filter { $0.row.hint != nil }.map(\.row) == [.switchFamily, .sendFamily, .zoneFamily])
        #expect(HotkeyRow.switchFamily.hint == "Digits 1–9 · click to change the modifiers")
        #expect(HotkeyRow.sendFamily.hint == "Digits 1–9 · click to change the modifiers")
        #expect(HotkeyRow.zoneFamily.hint == "F1–F9 · click to change the modifiers")
    }

    @Test func `each setting row says what it does`() {
        #expect(SettingsWindowModel.launchAtLoginDescription == "Opens koko when you log in.")
        #expect(SettingsWindowModel.focusBorderDescription == "Draws a border around the focused window in a zone.")
        #expect(SettingsWindowModel.focusBorderColorDescription == "The border's color and opacity.")
        #expect(SettingsWindowModel.focusBorderWidthDescription == "How thick the border is.")
        #expect(
            SettingsWindowModel.barTopInsetDescription
                == "Space kept free at the top of each display, for a bar. Applies after koko relaunches.")
        #expect(
            SettingsWindowModel.accordionPaddingDescription
                == "How far each window of an accordion zone sits from the next.")
    }

    @Test func `the accordion padding row has its title`() {
        #expect(SettingsWindowModel.accordionPaddingTitle == "Accordion padding (points)")
    }

    @Test func `turning the border on starts from the default colour`() {
        #expect(SettingsWindowModel.focusBorderOnColor == FocusBorderSettings.color(fromDefaultsValue: "#C4A7E7"))
    }

    @Test func `the footer shows the version and the build`() {
        #expect(SettingsWindowModel(loginItem: .notRegistered, version: version).footer == "Version 0.1.0 (1)")
    }

    @Test func `each hotkey row shows its combination, a family with the digits`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version,
            hotkeys: HotkeySettings(
                switchModifiers: [.control, .option], back: KeyCombination("`", modifiers: [.control])))

        #expect(
            model.hotkeys == [
                .init(row: .switchFamily, shortcut: "⌃⌥ 1–9", isUnavailable: false),
                .init(row: .sendFamily, shortcut: "⌃⌥⌘⇧ 1–9", isUnavailable: false),
                .init(row: .zoneFamily, shortcut: "⌃⌥⌘ F1–F9", isUnavailable: false),
                .init(row: .newWorkspace, shortcut: "⌃⌥⌘N", isUnavailable: false),
                .init(row: .buildMode, shortcut: "⌃⌥⌘M", isUnavailable: false),
                .init(row: .showAll, shortcut: "⌃⌥⌘0", isUnavailable: false),
                .init(row: .back, shortcut: "⌃`", isUnavailable: false),
                .init(row: .cycle, shortcut: "⌃⌥⌘C", isUnavailable: false),
                .init(row: .cycleVariant, shortcut: "⌃⌥⌘L", isUnavailable: false),
                .init(row: .moveToNextDisplay, shortcut: "⌃⌥⌘⇧→", isUnavailable: false),
                .init(row: .moveToPreviousDisplay, shortcut: "⌃⌥⌘⇧←", isUnavailable: false),
                .init(row: .reorderRight, shortcut: "⌃⌥⌘→", isUnavailable: false),
                .init(row: .reorderLeft, shortcut: "⌃⌥⌘←", isUnavailable: false),
            ])
    }

    @Test func `the hotkey rows are grouped in Workspaces, Windows, Layout and Displays`() {
        let sections = SettingsWindowModel(loginItem: .notRegistered, version: version).hotkeySections

        #expect(sections.map(\.title) == ["Workspaces", "Windows", "Layout", "Displays"])
        #expect(
            sections.map { $0.items.map(\.row) } == [
                [.switchFamily, .newWorkspace, .showAll, .back, .reorderRight, .reorderLeft],
                [.sendFamily, .zoneFamily, .cycle],
                [.buildMode, .cycleVariant],
                [.moveToNextDisplay, .moveToPreviousDisplay],
            ])
    }

    @Test func `every hotkey row is in exactly one section, with its combination and its unavailable mark`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, hotkeys: HotkeySettings(),
            unavailableHotkeys: [KeyCombination("C", modifiers: [.control, .option, .command])])

        #expect(model.hotkeys.map(\.row) == HotkeyRow.allCases)
        for item in model.hotkeys {
            #expect(model.hotkeySections.filter { $0.items.contains(item) }.count == 1, "\(item.row)")
        }
        #expect(model.hotkeySections.flatMap(\.items).count == HotkeyRow.allCases.count)
    }

    @Test func `a row is unavailable when any of its combinations failed to register`() {
        let hyper: KeyCombination.Modifiers = [.control, .option, .command]
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, hotkeys: HotkeySettings(),
            unavailableHotkeys: [
                KeyCombination("7", modifiers: hyper.union(.shift)), KeyCombination("0", modifiers: hyper),
            ])

        #expect(model.hotkeys.filter(\.isUnavailable).map(\.row) == [.sendFamily, .showAll])
        #expect(SettingsWindowModel.unavailableHotkeyNote == "Unavailable")
    }

    @Test func `the zone row is unavailable when ⌃⌥⌘F4 failed to register`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, hotkeys: HotkeySettings(),
            unavailableHotkeys: [
                KeyCombination(KeyCombination.functionKeys[3], modifiers: [.control, .option, .command])
            ])

        #expect(model.hotkeys.filter(\.isUnavailable).map(\.row) == [.zoneFamily])
    }

    @Test func `the hotkey texts and Restore Default Hotkeys, which names what it resets`() {
        #expect(SettingsWindowModel.recordingPrompt == "Press keys…")
        #expect(SettingsWindowModel.recordHotkeyNote == "Click a hotkey, then press its new keys. Esc cancels.")
        #expect(SettingsWindowModel.restoreHotkeysButtonTitle == "Restore Default Hotkeys…")
        #expect(SettingsWindowModel.restoreHotkeysQuestion == "Restore the default hotkeys?")
        #expect(
            SettingsWindowModel.restoreHotkeysDetail
                == "Every hotkey goes back to its default. The focus border and the accordion padding stay.")
        #expect(SettingsWindowModel.restoreHotkeysConfirmTitle == "Restore Default Hotkeys")
    }

    @Test func `Appearance's Restore Defaults names the border width and the accordion padding and keeps the colour`() {
        #expect(SettingsWindowModel.restoreAppearanceButtonTitle == "Restore Defaults…")
        #expect(
            SettingsWindowModel.restoreAppearanceFooter
                == "Resets the border width and the accordion padding. The border color stays.")
        #expect(SettingsWindowModel.restoreAppearanceQuestion == "Restore the default appearance?")
        #expect(
            SettingsWindowModel.restoreAppearanceDetail
                == "The focus border width and the accordion padding go back to their defaults. The border color and the hotkeys stay."
        )
        #expect(SettingsWindowModel.restoreAppearanceConfirmTitle == "Restore Defaults")
    }

    // MARK: Apps and workspace displays

    private let chrome = BundleID(rawValue: "com.google.Chrome")
    private let spotify = BundleID(rawValue: "com.spotify.client")

    @Test func `the apps rows follow the settings order with each app's name, else its bundle id, and its workspace`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version,
            appRules: [AppRule(app: spotify, workspace: 5), AppRule(app: chrome, workspace: 2, switch: true)],
            appNames: [chrome: "Google Chrome"])

        #expect(
            model.appRules == [
                SettingsWindowModel.AppRuleItem(app: spotify, name: "com.spotify.client", workspace: 5, switch: false),
                SettingsWindowModel.AppRuleItem(app: chrome, name: "Google Chrome", workspace: 2, switch: true),
            ])
    }

    @Test func `a workspace number reads with the name of the workspace that has it, else as Workspace n`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version,
            workspaceNames: [1: "Workspace 1", 2: "Web", 4: "Music", 5: "Workspace 7"])

        // A name that is already "Workspace n" for its own number gets no number in front.
        #expect(
            model.workspaceTitles == [
                "Workspace 1", "2 · Web", "Workspace 3", "4 · Music", "5 · Workspace 7", "Workspace 6",
                "Workspace 7", "Workspace 8", "Workspace 9",
            ])
        #expect(model.workspaceDisplays.map(\.title) == ["Workspace 1", "2 · Web", "4 · Music", "5 · Workspace 7"])
        #expect(model.workspaceDisplays.map(\.number) == [1, 2, 4, 5])
    }

    @Test func `a workspace display row shows the slot its number prefers in the active profile, else None`() {
        let profiles = [
            DisplayProfile(name: "casa", preferredDisplays: [2: "built-in"]),
            DisplayProfile(name: "trabalho", preferredDisplays: [2: "externo 01", 3: "externo 02"]),
        ]
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaceNames: Self.names(Array(1...4)), profiles: profiles,
            activeProfile: "trabalho")
        let none = SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaceNames: Self.names(Array(1...4)), profiles: profiles)

        #expect(model.workspaceDisplays.prefix(4).map(\.slot) == ["None", "externo 01", "externo 02", "None"])
        #expect(none.workspaceDisplays.allSatisfy { $0.slot == SettingsWindowModel.noPreferenceTitle })
    }

    @Test func `the profiles page lists every profile in the order added with its rule count, and the active one`() {
        let profiles = [
            DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")]),
            DisplayProfile(name: "casa"),
            DisplayProfile(
                name: "pessoal",
                rules: [
                    SlotRule(slot: "externo 01", nameContains: "LG"), SlotRule(slot: "externo 02", uuids: ["AAAA"]),
                ]),
        ]

        let active = SettingsWindowModel(
            loginItem: .notRegistered, version: version, profiles: profiles, activeProfile: "casa")
        let none = SettingsWindowModel(loginItem: .notRegistered, version: version, profiles: profiles)
        let empty = SettingsWindowModel(loginItem: .notRegistered, version: version)

        #expect(
            active.profiles == [
                SettingsWindowModel.ProfileItem(name: "trabalho", ruleCount: 1),
                SettingsWindowModel.ProfileItem(name: "casa", ruleCount: 0),
                SettingsWindowModel.ProfileItem(name: "pessoal", ruleCount: 2),
            ])
        #expect(active.profiles.map(\.rulesTitle) == ["1 slot rule", "No slot rules", "2 slot rules"])
        #expect(active.activeProfile == "casa")
        #expect(none.activeProfile == nil)
        #expect(empty.profiles == [])
    }

    @Test func `an active profile no profile has reads as none active`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, profiles: [DisplayProfile(name: "casa")],
            activeProfile: "escritorio")

        #expect(model.activeProfile == nil)
    }

    @Test func `the profiles page's texts`() {
        #expect(
            SettingsWindowModel.profilesNote
                == "The connected displays choose the active profile when they change; choosing one here sets it until then. Its slot rules name the displays."
        )
        #expect(SettingsWindowModel.activeProfileTitle == "Active profile")
        #expect(SettingsWindowModel.noActiveProfilePickerTitle == "No active profile")
        #expect(SettingsWindowModel.profilesEmptyNote == "No profiles yet. Add one to name your displays by slot.")
        #expect(SettingsWindowModel.addProfileTitle == "Add Profile…")
        #expect(SettingsWindowModel.newProfileTitle == "New Profile")
        #expect(SettingsWindowModel.profileNamePrompt == "Profile name")
        #expect(SettingsWindowModel.addProfileButtonTitle == "Add")
        #expect(SettingsWindowModel.removeProfileButtonTitle == "Remove")
        #expect(SettingsWindowModel.removeProfileLabel("casa") == "Remove casa")
        #expect(SettingsWindowModel.removeProfileQuestion("casa") == "Remove the profile casa?")
        #expect(
            SettingsWindowModel.removeProfileDetail
                == "Its slot rules, its workspaces' preferred slots and its saved arrangements are removed. If it is the active profile, none is active afterwards."
        )
    }

    @Test func `the new profile alert adds only a name that is not blank once trimmed`() {
        #expect(!SettingsWindowModel.canAddProfile(named: ""))
        #expect(!SettingsWindowModel.canAddProfile(named: "  \n"))
        #expect(SettingsWindowModel.canAddProfile(named: " casa "))
    }

    @Test func `the profiles page lists the active profile's slot rules in order, and says when none is active`() {
        let trabalho = DisplayProfile(
            name: "trabalho",
            rules: [
                SlotRule(slot: "externo 01", nameContains: "DELL"),
                SlotRule(slot: "externo 02", nameContains: "Portable", uuids: ["AAAA", "BBBB"]),
            ])
        let profiles = [
            DisplayProfile(name: "casa", rules: [SlotRule(slot: "externo 01", nameContains: "LG")]), trabalho,
        ]

        let active = SettingsWindowModel(
            loginItem: .notRegistered, version: version, profiles: profiles, activeProfile: "trabalho")
        let none = SettingsWindowModel(loginItem: .notRegistered, version: version, profiles: profiles)

        #expect(active.slotRulesTitle == "Slots in profile trabalho")
        #expect(
            active.slotRules == [
                SettingsWindowModel.SlotRuleItem(slot: "externo 01", match: "name contains DELL"),
                SettingsWindowModel.SlotRuleItem(
                    slot: "externo 02", match: "name contains Portable, or UUID AAAA, BBBB"),
            ])
        #expect(none.slotRulesTitle == "No active profile")
        #expect(none.slotRules == [])
    }

    @Test func `the apps and workspace displays notes, and the switch toggle`() {
        #expect(
            SettingsWindowModel.appsNote
                == "A new window of each app joins its workspace without switching to it. Turn on Switch to its workspace to show that workspace and focus the window. Saving an arrangement updates the rules of the apps on the desk."
        )
        #expect(SettingsWindowModel.switchToggleTitle == "Switch to its workspace")
        #expect(
            SettingsWindowModel.workspaceDisplaysNote
                == "When the displays change, a saved arrangement for the new combination decides what each display shows. Without one, a monitor that arrives shows the hidden workspace that prefers its slot. A rule that switches to a hidden workspace, a workspace move, and a display that comes back while its workspace is on another display also use these choices. koko prefer <workspace> <slot> sets them."
        )
    }

    @Test func `the apps page says what to do while it has no rule, and its buttons say what they do`() {
        #expect(
            SettingsWindowModel.appsEmptyNote == "No app rules yet. Add an app to open its new windows in a workspace.")
        #expect(SettingsWindowModel.addAppTitle == "Add App…")
        #expect(SettingsWindowModel.removeAppLabel("Google Chrome") == "Remove Google Chrome")
    }

    @Test func `each control of an app rule row names its app and what it does`() {
        #expect(SettingsWindowModel.workspacePickerLabel("Google Chrome") == "Workspace for Google Chrome")
        #expect(SettingsWindowModel.switchToggleLabel("Google Chrome") == "Switch to its workspace, Google Chrome")
    }

    @Test func `removing an app rule asks first, saying what happens to its windows`() {
        #expect(SettingsWindowModel.removeAppQuestion("Google Chrome") == "Remove the rule for Google Chrome?")
        #expect(
            SettingsWindowModel.removeAppDetail
                == "Its new windows open where they appear. Windows already open stay where they are.")
        #expect(SettingsWindowModel.removeAppButtonTitle == "Remove")
    }

    @Test func `the appearance page groups its rows under headers`() {
        #expect(SettingsWindowModel.focusBorderSectionTitle == "Focus border")
        #expect(SettingsWindowModel.layoutSectionTitle == "Layout")
    }

    @Test func `with one display connected the displays page says a second one is needed`() {
        let one = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: [Fixtures.arrangementA[0]])
        let two = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Fixtures.arrangementA)

        #expect(one.workspaceDisplaysHint == "Only one display is connected, so every workspace opens on it.")
        #expect(two.workspaceDisplaysHint == nil)
    }

    // MARK: Connected displays

    private static let panelName = "Built-in Retina Display"
    private let pessoal = DisplayProfile(
        name: "pessoal", rules: [SlotRule(slot: "externo 01", nameContains: "AW2724HF")])

    /// `displays` with the names macOS gives the owner's MacBook and
    /// AW2724HF and the MacBook's panel built in, in `koko state`'s reading order.
    private static func named(_ displays: [Display]) -> [Display] {
        let named = displays.map { display in
            var display = display
            display.isBuiltIn = display.id == Fixtures.macBookID
            display.name = display.isBuiltIn ? panelName : "AW2724HF"
            return display
        }
        return Fixtures.launchedState(displays: named).displaysInReadingOrder
    }

    @Test(arguments: [
        (
            Fixtures.arrangementA,
            [
                SettingsWindowModel.ConnectedDisplayItem(
                    id: Fixtures.macBookID, name: panelName, slot: "built-in", isMain: true, uuid: nil),
                .init(
                    id: Fixtures.externalID, name: "AW2724HF", slot: "externo 01", isMain: false,
                    uuid: Fixtures.externalID.uuid),
            ]
        ),
        (
            Fixtures.arrangementB,
            [
                .init(
                    id: Fixtures.externalID, name: "AW2724HF", slot: "externo 01", isMain: true,
                    uuid: Fixtures.externalID.uuid),
                .init(id: Fixtures.macBookID, name: panelName, slot: "built-in", isMain: false, uuid: nil),
            ]
        ),
    ])
    func `the connected displays read in reading order with each name, slot in the active profile and main`(
        displays: [Display], rows: [SettingsWindowModel.ConnectedDisplayItem]
    ) {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Self.named(displays),
            profiles: [pessoal], activeProfile: "pessoal")

        #expect(model.connectedDisplays == rows)
        #expect(model.connectedDisplaysFooter == nil)
    }

    @Test func `with no active profile an external display is unclassified and the footer names the Profiles page`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [pessoal])

        #expect(model.connectedDisplays.map(\.slot) == ["built-in", "unclassified"])
        #expect(
            model.connectedDisplaysFooter == "No active profile. Choose one on the Profiles page to name a display.")
    }

    @Test func `an unclassified display's row carries its UUID to copy and the built-in panel's carries none`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [DisplayProfile(name: "casa")], activeProfile: "casa")

        #expect(model.connectedDisplays.map(\.slot) == ["built-in", "unclassified"])
        #expect(model.connectedDisplays.map(\.uuid) == [nil, "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"])
    }

    @Test func `a display macOS has not named yet reads Unnamed display, never its key`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: [Fixtures.arrangementA[1]])

        #expect(model.connectedDisplays.map(\.name) == ["Unnamed display"])
    }

    @Test func `the connected displays section's texts`() {
        #expect(SettingsWindowModel.connectedDisplaysTitle == "Connected displays")
        #expect(SettingsWindowModel.mainDisplayTitle == "Main")
        #expect(SettingsWindowModel.copyUUIDTitle == "Copy UUID")
    }

    // MARK: Slot rules editing

    @Test func `an unclassified AW2724HF offers to be named externo 01 by its name, and a ruled one offers nothing`() {
        let unruled = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [DisplayProfile(name: "pessoal")], activeProfile: "pessoal")
        let ruled = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [pessoal], activeProfile: "pessoal")

        #expect(
            unruled.connectedDisplays.map(\.nameAction) == [
                nil,
                SettingsWindowModel.NameDisplayAction(
                    suggestedSlot: "externo 01", nameText: "AW2724HF", disabledReason: nil),
            ])
        #expect(ruled.connectedDisplays.map(\.nameAction) == [nil, nil])
    }

    @Test func `with no active profile the AW2724HF's name action is disabled with its reason`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [pessoal])

        #expect(
            model.connectedDisplays.last?.nameAction
                == SettingsWindowModel.NameDisplayAction(
                    suggestedSlot: "externo 01", nameText: "AW2724HF",
                    disabledReason: SettingsWindowModel.noActiveProfileReason))
        #expect(
            SettingsWindowModel.noActiveProfileReason
                == "No active profile. Choose one on the Profiles page to name a display.")
    }

    @Test func `the suggested slot is the first externo number the active profile has no rule for`() {
        let profile = DisplayProfile(
            name: "trabalho",
            rules: [
                SlotRule(slot: "Externo 01", nameContains: "DELL"), SlotRule(slot: "externo 03", uuids: ["AAAA"]),
                SlotRule(slot: "sala", nameContains: "LG"),
            ])
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [profile], activeProfile: "trabalho")

        #expect(model.connectedDisplays.last?.nameAction?.suggestedSlot == "externo 02")
    }

    @Test func `a display macOS has not named yet can be named by its UUID only`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: [Fixtures.arrangementA[1]],
            profiles: [DisplayProfile(name: "casa")], activeProfile: "casa")

        #expect(model.connectedDisplays.first?.nameAction?.nameText == nil)
        #expect(model.connectedDisplays.first?.nameAction?.suggestedSlot == "externo 01")
    }

    @Test func `the rule dialog's change is the one koko display-rule add sends`() {
        let uuid = "d4e2a7c9-3b5f-4a1e-8c6d-0f9b7e5a3c21"
        #expect(
            SettingsWindowModel.addRuleChange(profile: "pessoal", slot: "externo 01", match: "AW2724HF", isUUID: false)
                == .addRule(profile: "pessoal", rule: SlotRule(slot: "externo 01", nameContains: "AW2724HF")))
        #expect(
            SettingsWindowModel.addRuleChange(profile: "pessoal", slot: "externo 01", match: " \(uuid) ", isUUID: true)
                == .addRule(profile: "pessoal", rule: SlotRule(slot: "externo 01", uuids: [uuid])))
        #expect(
            SettingsWindowModel.addRuleChange(profile: "pessoal", slot: "externo 01", match: "  ", isUUID: true)
                == .addRule(profile: "pessoal", rule: SlotRule(slot: "externo 01")))
    }

    @Test func `the rule dialog adds only a slot and a match that are not blank once trimmed`() {
        #expect(!SettingsWindowModel.canAddRule(slot: "", match: "AW2724HF"))
        #expect(!SettingsWindowModel.canAddRule(slot: "  \n", match: "AW2724HF"))
        #expect(!SettingsWindowModel.canAddRule(slot: "externo 01", match: ""))
        #expect(!SettingsWindowModel.canAddRule(slot: "externo 01", match: "  \n"))
        #expect(SettingsWindowModel.canAddRule(slot: " externo 01 ", match: " AW2724HF "))
    }

    @Test func `the slot rules editing texts`() {
        #expect(SettingsWindowModel.nameDisplayTitle == "Name This Display…")
        #expect(SettingsWindowModel.addRuleTitle == "Add Rule…")
        #expect(SettingsWindowModel.newRuleTitle == "New Slot Rule")
        #expect(SettingsWindowModel.slotPrompt == "Slot")
        #expect(SettingsWindowModel.matchByTitle == "Match by")
        #expect(SettingsWindowModel.matchByNameTitle == "Name contains")
        #expect(SettingsWindowModel.matchByUUIDTitle == "UUID")
        #expect(SettingsWindowModel.addRuleButtonTitle == "Add")
        #expect(SettingsWindowModel.removeRuleLabel("externo 01") == "Remove externo 01")
    }

    @Test func `removing a slot rule asks first, saying the preferences stay`() {
        #expect(SettingsWindowModel.removeRuleQuestion("externo 01") == "Remove the slot rule externo 01?")
        #expect(
            SettingsWindowModel.removeRuleDetail("externo 01")
                == "A display it matches becomes unclassified until another rule names it. Workspaces that prefer externo 01 keep that preference."
        )
        #expect(SettingsWindowModel.removeRuleButtonTitle == "Remove")
    }

    // MARK: Preferred slots

    @Test func `with pessoal active each row offers None, built-in and externo 01 and shows its preference`() {
        var preferring = pessoal
        preferring.preferredDisplays = [2: "externo 01", 3: "built-in"]
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaceNames: Self.names(Array(1...3)),
            connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [preferring], activeProfile: "pessoal")

        #expect(model.workspaceDisplays.allSatisfy { $0.slots == [nil, "built-in", "externo 01"] })
        #expect(model.workspaceDisplays.prefix(3).map(\.preferredSlot) == [nil, "externo 01", "built-in"])
        #expect(model.workspaceDisplays.prefix(3).map(\.slot) == ["None", "externo 01", "built-in"])
        #expect(model.workspaceDisplays.allSatisfy { $0.disabledReason == nil })
    }

    @Test func `the picker lists the slots koko prefer accepts, a connected display's own after the rules'`() {
        let profile = DisplayProfile(
            name: "trabalho",
            rules: [SlotRule(slot: "sala", nameContains: "LG"), SlotRule(slot: "externo 01", nameContains: "AW2724HF")])
        let frame = Frame(x: 1470, y: 0, width: 1920, height: 1080)
        let second = Display(
            id: DisplayID(uuid: "AAAAAAAA-0000-4000-8000-000000000001", index: 0), frame: frame,
            visibleFrame: frame, isMain: false)
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaceNames: Self.names([1]),
            connectedDisplays: Self.named(Fixtures.arrangementA + [second]), profiles: [profile],
            activeProfile: "trabalho")

        #expect(
            model.workspaceDisplays.first?.slots == [
                nil, "built-in", "sala", "externo 01", "externo 01#0", "externo 01#1",
            ])
    }

    @Test func `the pickers follow the active profile's slots and preferences`() {
        let profiles = [
            DisplayProfile(
                name: "casa", rules: [SlotRule(slot: "sala", nameContains: "AW2724HF")], preferredDisplays: [2: "sala"]),
            DisplayProfile(
                name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "AW2724HF")],
                preferredDisplays: [3: "built-in"]),
        ]
        func model(_ active: String) -> SettingsWindowModel {
            SettingsWindowModel(
                loginItem: .notRegistered, version: version, workspaceNames: Self.names(Array(1...3)),
                connectedDisplays: Self.named(Fixtures.arrangementA),
                profiles: profiles, activeProfile: active)
        }

        #expect(model("casa").workspaceDisplays.allSatisfy { $0.slots == [nil, "built-in", "sala"] })
        #expect(model("casa").workspaceDisplays.prefix(3).map(\.preferredSlot) == [nil, "sala", nil])
        #expect(model("trabalho").workspaceDisplays.allSatisfy { $0.slots == [nil, "built-in", "externo 01"] })
        #expect(model("trabalho").workspaceDisplays.prefix(3).map(\.preferredSlot) == [nil, nil, "built-in"])
    }

    @Test func `a stored preference no slot of the active profile has still shows in its row`() {
        var preferring = pessoal
        preferring.preferredDisplays = [4: "externo 02"]
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaceNames: Self.names(Array(1...4)),
            connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [preferring], activeProfile: "pessoal")

        #expect(model.workspaceDisplays[3].slots == [nil, "built-in", "externo 01", "externo 02"])
        #expect(model.workspaceDisplays[3].preferredSlot == "externo 02")
        #expect(model.workspaceDisplays[2].slots == [nil, "built-in", "externo 01"])
    }

    @Test func `with no active profile the workspace rows are disabled with their reason`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaceNames: Self.names(Array(1...3)),
            connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [pessoal])

        #expect(
            model.workspaceDisplays.allSatisfy {
                $0.disabledReason == SettingsWindowModel.noActivePreferenceReason && $0.preferredSlot == nil
            })
        #expect(model.workspaceDisplays.allSatisfy { $0.slots == [nil] })
        #expect(
            SettingsWindowModel.noActivePreferenceReason
                == "No active profile. Choose one on the Profiles page to set a preferred slot.")
    }

    /// Names "Workspace n" for each of `numbers`, as the state's workspaces
    /// with those numbers give them.
    private static func names(_ numbers: [Int]) -> [Int: String] {
        Dictionary(uniqueKeysWithValues: numbers.map { ($0, "Workspace \($0)") })
    }

    @Test func `with workspaces 1 to 5 and home active the displays rows are 1 to 5`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaceNames: Self.names(Array(1...5)),
            connectedDisplays: Self.named(Fixtures.arrangementA), profiles: [DisplayProfile(name: "home")],
            activeProfile: "home")

        #expect(model.workspaceDisplays.map(\.number) == [1, 2, 3, 4, 5])
        #expect(model.workspaceTitles.count == 9)
    }

    @Test func `a number no workspace has is listed when the active profile prefers a slot for it`() {
        let home = DisplayProfile(name: "home", preferredDisplays: [7: "built-in"])
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaceNames: Self.names([1, 2, 4]),
            connectedDisplays: Self.named(Fixtures.arrangementA), profiles: [home], activeProfile: "home")

        #expect(model.workspaceDisplays.map(\.number) == [1, 2, 4, 7])
        #expect(model.workspaceDisplays.last?.title == "Workspace 7")
        #expect(model.workspaceDisplays.last?.slot == "built-in")
    }

    @Test func `with no active profile the displays rows are the numbers a workspace has, disabled`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaceNames: Self.names(Array(1...3)),
            connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [DisplayProfile(name: "home", preferredDisplays: [7: "built-in"])])

        #expect(model.workspaceDisplays.map(\.number) == [1, 2, 3])
        #expect(
            model.workspaceDisplays.allSatisfy { $0.disabledReason == SettingsWindowModel.noActivePreferenceReason })
    }

    // MARK: Saved arrangements

    private let both = "built-in,externo 01"

    private func saved(_ profile: String, _ combination: String) -> CommandReply.SavedArrangementEntry {
        CommandReply.SavedArrangementEntry(profile: profile, combination: combination, shown: [:], workspaces: [])
    }

    /// The model on fixture A, the AW2724HF `externo 01` in `pessoal`, with
    /// `active` the active profile and `entries` what `koko arrangement list` lists.
    private func arrangementsModel(
        active: String?, entries: [CommandReply.SavedArrangementEntry]
    ) -> SettingsWindowModel {
        SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [DisplayProfile(name: "casa"), pessoal], activeProfile: active,
            arrangements: CommandReply.ArrangementsListing(active: active, combination: both, arrangements: entries))
    }

    @Test func `with pessoal active and nothing saved the section shows the combination, Not saved, and only Save`() {
        let current = arrangementsModel(active: "pessoal", entries: [saved("casa", both)]).currentArrangement

        #expect(current.combination == both)
        #expect(current.title == "Built-in + externo 01")
        #expect(current.status == "Not saved")
        #expect(current.canSave)
        #expect(!current.canApply)
        #expect(!current.canRemove)
        #expect(current.disabledReason == nil)
    }

    @Test func `with the connected combination saved in pessoal the section says Saved and enables all three`() {
        let current = arrangementsModel(active: "pessoal", entries: [saved("pessoal", both)]).currentArrangement

        #expect(current.combination == both)
        #expect(current.status == "Saved")
        #expect(current.canSave)
        #expect(current.canApply)
        #expect(current.canRemove)
    }

    @Test func `the list has one row per other combination the active profile saved, and none of another profile's`() {
        let model = arrangementsModel(
            active: "pessoal",
            entries: [
                saved("casa", both), saved("casa", "built-in"), saved("pessoal", both), saved("pessoal", "externo 01"),
            ])

        #expect(
            model.savedArrangements == [
                SettingsWindowModel.SavedArrangementItem(combination: "externo 01", title: "externo 01", shown: [])
            ])
        #expect(arrangementsModel(active: "casa", entries: [saved("pessoal", both)]).savedArrangements == [])
    }

    /// The model of `home` with `combination` connected, `entries` saved, and
    /// `workspaces` the state's.
    private func homeModel(
        _ entries: [CommandReply.SavedArrangementEntry], workspaces: [Workspace] = [],
        combination: String = "Alienware"
    ) -> SettingsWindowModel {
        SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaces: workspaces,
            profiles: [DisplayProfile(name: "home")], activeProfile: "home",
            arrangements: CommandReply.ArrangementsListing(
                active: "home", combination: combination, arrangements: entries))
    }

    @Test func `the connected combination's saved arrangement is the top row's subtitle and is not listed again`() {
        let entries = [
            CommandReply.SavedArrangementEntry(
                profile: "home", combination: "Alienware", shown: ["Alienware": 20], workspaces: [20],
                savedAt: Fixtures.savedAt),
            saved("home", "Alienware,built-in"),
        ]

        let model = homeModel(entries, workspaces: [workspace(id: 20, number: 2, name: "Workspace 2")])

        #expect(model.currentArrangement.status == "Saved")
        #expect(model.currentArrangement.shown == ["Alienware: Workspace 2"])
        let savedLine =
            "Saved " + DateFormatter.localizedString(from: Fixtures.savedAt, dateStyle: .medium, timeStyle: .short)
        #expect(model.currentArrangement.savedLine == savedLine)
        #expect(model.savedArrangements.map(\.combination) == ["Alienware,built-in"])
    }

    @Test func `with the connected combination not saved the top row has no subtitle and every saved one is listed`() {
        let model = homeModel([saved("home", "Alienware,built-in"), saved("home", "built-in")])

        #expect(model.currentArrangement.status == "Not saved")
        #expect(model.currentArrangement.shown == [])
        #expect(model.currentArrangement.savedLine == nil)
        #expect(model.savedArrangements.map(\.combination) == ["Alienware,built-in", "built-in"])
    }

    /// The rows of `home` with `Alienware,built-in` saved showing the
    /// workspace with id 10 on `Alienware` and id 14 on `built-in`, among
    /// `workspaces`: ids differ from numbers, so a row reads the workspace by id.
    private func homeRows(_ workspaces: [Workspace]) -> [SettingsWindowModel.SavedArrangementItem] {
        let entry = CommandReply.SavedArrangementEntry(
            profile: "home", combination: "Alienware,built-in", shown: ["built-in": 14, "Alienware": 10],
            workspaces: [10, 14])
        return homeModel([entry], workspaces: workspaces).savedArrangements
    }

    private func workspace(id: Int, number: Int, name: String) -> Workspace {
        Workspace(id: WorkspaceID(rawValue: id), number: number, name: name, arrangements: [:])
    }

    @Test func `a saved arrangement's row lists the workspace each slot shows, in the combination's order`() {
        let rows = homeRows([
            workspace(id: 10, number: 1, name: "Workspace 1"), workspace(id: 14, number: 5, name: "Workspace 5"),
        ])

        #expect(rows.map(\.title) == ["Alienware + Built-in"])
        #expect(rows.map(\.shown) == [["Alienware: Workspace 1", "Built-in: Workspace 5"]])
    }

    @Test func `a row reads a workspace's title now, and one deleted since as deleted workspace`() {
        let rows = homeRows([workspace(id: 10, number: 1, name: "Code")])

        #expect(rows.map(\.shown) == [["Alienware: 1 · Code", "Built-in: deleted workspace"]])
        #expect(SettingsWindowModel.deletedWorkspaceTitle == "deleted workspace")
    }

    // MARK: The Displays page's saved arrangement line

    /// `home` with `Alienware,built-in` connected and saved showing the
    /// workspace with id 10 on `Alienware` and id 14 on `built-in`, among `workspaces`.
    private func homeBothModel(_ workspaces: [Workspace]) -> SettingsWindowModel {
        let entry = CommandReply.SavedArrangementEntry(
            profile: "home", combination: "Alienware,built-in", shown: ["built-in": 14, "Alienware": 10],
            workspaces: [10, 14])
        return homeModel([entry], workspaces: workspaces, combination: "Alienware,built-in")
    }

    @Test func `with the connected combination saved the displays line names it and lists each slot's workspace`() {
        let model = homeBothModel([
            workspace(id: 10, number: 2, name: "Workspace 2"), workspace(id: 14, number: 5, name: "Workspace 5"),
        ])

        #expect(
            model.workspaceDisplaysArrangement
                == SettingsWindowModel.DisplaysArrangementItem(
                    title: "Alienware + Built-in has a saved arrangement. It decides what each display shows:",
                    shown: ["Alienware: Workspace 2", "Built-in: Workspace 5"]))
    }

    @Test func `with the combination not saved the displays line says so, and with no profile there is none`() {
        let model = homeModel([saved("home", "Alienware,built-in")])

        #expect(
            model.workspaceDisplaysArrangement
                == SettingsWindowModel.DisplaysArrangementItem(
                    title:
                        "Alienware has no saved arrangement, so a monitor that arrives shows the hidden workspace that prefers its slot.",
                    shown: []))
        #expect(arrangementsModel(active: nil, entries: [saved("pessoal", both)]).workspaceDisplaysArrangement == nil)
    }

    @Test func `with the AW2724HF main the connected combination reads in reading order, not sorted`() {
        let entry = CommandReply.SavedArrangementEntry(
            profile: "pessoal", combination: both, shown: ["built-in": 14, "externo 01": 10], workspaces: [10, 14])
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version,
            workspaces: [
                workspace(id: 10, number: 1, name: "Workspace 1"), workspace(id: 14, number: 5, name: "Workspace 5"),
            ],
            connectedDisplays: Self.named(Fixtures.arrangementB), profiles: [pessoal], activeProfile: "pessoal",
            arrangements: CommandReply.ArrangementsListing(active: "pessoal", combination: both, arrangements: [entry]))

        #expect(model.currentArrangement.title == "externo 01 + Built-in")
        #expect(model.currentArrangement.shown == ["externo 01: Workspace 1", "Built-in: Workspace 5"])
        #expect(
            model.workspaceDisplaysArrangement?.title
                == "externo 01 + Built-in has a saved arrangement. It decides what each display shows:")
    }

    @Test func `the displays line's slots read as the Profiles page's rows, renamed and deleted workspaces included`() {
        let model = homeBothModel([workspace(id: 10, number: 2, name: "Code")])

        #expect(model.workspaceDisplaysArrangement?.shown == ["Alienware: 2 · Code", "Built-in: deleted workspace"])
        #expect(model.workspaceDisplaysArrangement?.shown == model.currentArrangement.shown)
    }

    @Test func `a saved arrangement with a time has a Saved line in medium date and short time, one without none`() {
        let entries = [
            CommandReply.SavedArrangementEntry(
                profile: "pessoal", combination: "externo 01", shown: [:], workspaces: [], savedAt: Fixtures.savedAt),
            saved("pessoal", "built-in"),
        ]

        let rows = arrangementsModel(active: "pessoal", entries: entries).savedArrangements

        #expect(
            rows.map(\.savedLine) == [
                "Saved " + DateFormatter.localizedString(from: Fixtures.savedAt, dateStyle: .medium, timeStyle: .short),
                nil,
            ])
    }

    @Test func `with no active profile the section's buttons are disabled with its reason and it lists nothing`() {
        let model = arrangementsModel(active: nil, entries: [saved("pessoal", both)])
        let current = model.currentArrangement

        #expect(current.combination == both)
        #expect(current.status == "Not saved")
        #expect(!current.canSave)
        #expect(!current.canApply)
        #expect(!current.canRemove)
        #expect(current.disabledReason == SettingsWindowModel.noActiveArrangementReason)
        #expect(model.savedArrangements == [])
        #expect(
            SettingsWindowModel.noActiveArrangementReason
                == "No active profile. Choose one in the picker above.")
    }

    /// `workspaceDisplaysNote` names `koko prefer` by the owner's choice
    /// (menu-settings-usability Issue 09), so the Displays page's note is left out.
    @Test func `with no active profile no text the window shows names a koko command`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, workspaceNames: Self.names([1]),
            connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [pessoal])
        let notes = SettingsWindowModel.Page.allCases.filter { $0 != .displays }.compactMap(\.note)
        let reasons =
            model.workspaceDisplays.compactMap(\.disabledReason)
            + model.connectedDisplays.compactMap { $0.nameAction?.disabledReason }
        let footers = [model.connectedDisplaysFooter, model.currentArrangement.disabledReason].compactMap { $0 }
        let texts = notes + reasons + footers + [model.slotRulesTitle]

        #expect(footers.count == 2)
        #expect(texts.filter { $0.contains("koko ") } == [])
    }

    @Test func `the saved arrangements texts`() {
        #expect(SettingsWindowModel.savedArrangementsTitle == "Saved arrangements")
        #expect(SettingsWindowModel.saveArrangementTitle == "Save Current Arrangement")
        #expect(SettingsWindowModel.applyArrangementTitle == "Apply")
        #expect(SettingsWindowModel.removeArrangementTitle == "Remove")
        #expect(SettingsWindowModel.removeArrangementLabel("externo 01") == "Remove externo 01")
        #expect(
            SettingsWindowModel.replaceArrangementQuestion(both)
                == "Replace the saved arrangement of built-in,externo 01?")
        #expect(
            SettingsWindowModel.replaceArrangementDetail(profile: "pessoal")
                == "The desk as it is now replaces what profile pessoal saved for this combination, and the rules of the apps on the desk are updated."
        )
        #expect(SettingsWindowModel.replaceArrangementButtonTitle == "Replace")
        #expect(
            SettingsWindowModel.removeArrangementQuestion("externo 01")
                == "Remove the saved arrangement of externo 01?")
        #expect(
            SettingsWindowModel.removeArrangementDetail(profile: "pessoal")
                == "Profile pessoal forgets the workspace each display showed and every workspace's layout for this combination. No window moves."
        )
    }
}
