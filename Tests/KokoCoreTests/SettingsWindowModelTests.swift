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

    @Test func `the sidebar lists the pages in order, each with its title and symbol, and has no Profiles page`() {
        #expect(SettingsWindowModel.Page.allCases == [.general, .workspaces, .displays, .hotkeys, .appearance])
        #expect(
            SettingsWindowModel.Page.allCases.map(\.title) == [
                "General", "Workspaces", "Displays", "Hotkeys", "Appearance",
            ])
        #expect(
            SettingsWindowModel.Page.allCases.map(\.symbol) == [
                "gearshape", "rectangle.stack", "display.2", "keyboard", "paintbrush",
            ])
    }

    @Test func `the switch, send and zone rows carry their hints`() {
        let model = SettingsWindowModel(loginItem: .notRegistered, version: version)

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

    // MARK: Profile

    @Test
    func `the Profiles section lists every profile in the order added with its named displays, and the active one`() {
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
        #expect(active.profiles.map(\.rulesTitle) == ["1 named display", "No named displays", "2 named displays"])
        #expect(active.profilesTitle == "Profiles (3)")
        #expect(active.activeProfile == "casa")
        #expect(none.activeProfile == nil)
        #expect(empty.profiles == [])
        #expect(empty.profilesTitle == "Profiles (0)")
    }

    @Test func `an active profile no profile has reads as none active`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, profiles: [DisplayProfile(name: "casa")],
            activeProfile: "escritorio")

        #expect(model.activeProfile == nil)
    }

    @Test func `the profile section's texts`() {
        #expect(SettingsWindowModel.profilePickerTitle == "Profile")
        #expect(SettingsWindowModel.noActiveProfilePickerTitle == "None")
        #expect(SettingsWindowModel.addProfileTitle == "Add Profile…")
        #expect(SettingsWindowModel.newProfileTitle == "New Profile")
        #expect(SettingsWindowModel.profileNamePrompt == "Profile name")
        #expect(SettingsWindowModel.addProfileButtonTitle == "Add")
        #expect(SettingsWindowModel.removeRowTitle == "Remove…")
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

    @Test func `the appearance page groups its rows under headers`() {
        #expect(SettingsWindowModel.focusBorderSectionTitle == "Focus border")
        #expect(SettingsWindowModel.layoutSectionTitle == "Layout")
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

    /// The owner's desk on fixture B with `home` active: the AW2724HF, main,
    /// named `Alienware` and showing Workspace 2, over the MacBook showing
    /// Workspace 5, with `Alienware,built-in` saved showing the same.
    private func homeOnB(profile: DisplayProfile? = nil) throws -> SettingsWindowModel {
        var state = Fixtures.launchedState(displays: Self.named(Fixtures.arrangementB))
        for number in 3...5 {
            state.workspaces.append(workspace(id: number + 10, number: number, name: "Workspace \(number)"))
        }
        let two = try #require(state.workspaces.first { $0.number == 2 })
        state.desk.shown[Fixtures.externalID] = two.id
        state.desk.shown[Fixtures.macBookID] = WorkspaceID(rawValue: 15)
        let entry = CommandReply.SavedArrangementEntry(
            profile: "home", combination: "Alienware,built-in",
            shown: ["Alienware": two.id.rawValue, "built-in": 15], workspaces: [two.id.rawValue, 15],
            savedAt: Fixtures.savedAt)
        return SettingsWindowModel(
            loginItem: .notRegistered, version: version, state: state, workspaces: state.workspaces,
            connectedDisplays: state.displaysInReadingOrder, profiles: [profile ?? home], activeProfile: "home",
            arrangements: CommandReply.ArrangementsListing(
                active: "home", combination: "Alienware,built-in", arrangements: [entry]))
    }

    @Test
    func `with home active the page says Alienware chose it, draws both displays and lists their saved arrangement`()
        throws
    {
        let model = try homeOnB()

        #expect(model.profileReason == "Chosen by the connected displays: Alienware is connected.")
        #expect(
            model.profileFooter
                == "Display names, saved arrangements and preferred displays on this page belong to profile home.")
        #expect(
            model.connectedDisplays == [
                SettingsWindowModel.ConnectedDisplayItem(
                    id: Fixtures.externalID, name: "Alienware", model: "AW2724HF", kind: .named(slot: "Alienware"),
                    isMain: true, frame: Fixtures.arrangementB[0].frame, workspace: "Workspace 2",
                    uuid: Fixtures.externalID.uuid),
                SettingsWindowModel.ConnectedDisplayItem(
                    id: Fixtures.macBookID, name: "Built-in", model: Self.panelName, kind: .builtIn, isMain: false,
                    frame: Fixtures.arrangementB[1].frame, workspace: "Workspace 5", uuid: nil),
            ])
        let current = model.currentArrangement
        #expect(current.heading == "Saved arrangement for Alienware + Built-in")
        #expect(current.isSaved)
        #expect(
            current.shown == [
                SettingsWindowModel.ShownRow(display: "Alienware", workspace: "Workspace 2"),
                SettingsWindowModel.ShownRow(display: "Built-in", workspace: "Workspace 5"),
            ])
        #expect(
            current.savedLine == SavedArrangement.savedTimeText(Fixtures.savedAt)
                + ". koko also saves it when it quits.")
        #expect(model.savedArrangements == [])
    }

    @Test func `with no connected display named by the active profile, the profile reads as kept from before`() throws {
        let model = try homeOnB(
            profile: DisplayProfile(name: "home", rules: [SlotRule(slot: "Mesa", nameContains: "DELL")]))

        #expect(model.profileReason == "Kept from before: no connected display chooses another profile.")
    }

    @Test(arguments: [
        (
            Fixtures.arrangementA,
            [
                SettingsWindowModel.ConnectedDisplayItem(
                    id: Fixtures.macBookID, name: "Built-in", model: panelName, kind: .builtIn, isMain: true,
                    frame: Fixtures.arrangementA[0].frame, workspace: "Workspace 1", uuid: nil),
                .init(
                    id: Fixtures.externalID, name: "externo 01", model: "AW2724HF", kind: .named(slot: "externo 01"),
                    isMain: false, frame: Fixtures.arrangementA[1].frame, workspace: "Workspace 2",
                    uuid: Fixtures.externalID.uuid),
            ]
        ),
        (
            Fixtures.arrangementB,
            [
                .init(
                    id: Fixtures.externalID, name: "externo 01", model: "AW2724HF", kind: .named(slot: "externo 01"),
                    isMain: true, frame: Fixtures.arrangementB[0].frame, workspace: "Workspace 1",
                    uuid: Fixtures.externalID.uuid),
                .init(
                    id: Fixtures.macBookID, name: "Built-in", model: panelName, kind: .builtIn, isMain: false,
                    frame: Fixtures.arrangementB[1].frame, workspace: "Workspace 2", uuid: nil),
            ]
        ),
    ])
    func `the connected displays read in reading order with each name, model, kind, frame and shown workspace`(
        displays: [Display], rows: [SettingsWindowModel.ConnectedDisplayItem]
    ) {
        let state = Fixtures.launchedState(displays: Self.named(displays))
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, state: state,
            connectedDisplays: state.displaysInReadingOrder, profiles: [pessoal], activeProfile: "pessoal")

        #expect(model.connectedDisplays == rows)
    }

    @Test func `two monitors on one rule keep the rule's own slot to rename, each named by its numbered slot`() {
        let frame = Frame(x: 1470, y: 0, width: 1920, height: 1080)
        var second = Display(
            id: DisplayID(uuid: "AAAAAAAA-0000-4000-8000-000000000001", index: 0), frame: frame,
            visibleFrame: frame, isMain: false)
        second.name = "AW2724HF"
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version,
            connectedDisplays: Self.named(Fixtures.arrangementA) + [second], profiles: [pessoal],
            activeProfile: "pessoal")

        #expect(model.connectedDisplays.map(\.name) == ["Built-in", "externo 01#0", "externo 01#1"])
        #expect(
            model.connectedDisplays.map(\.kind) == [
                .builtIn, .named(slot: "externo 01"), .named(slot: "externo 01"),
            ])
    }

    @Test
    func `an unnamed AW2724HF offers Name This Display, the built-in panel no name control, and no text has a UUID`() {
        let entry = CommandReply.SavedArrangementEntry(
            profile: "casa", combination: "\(Fixtures.externalID.key),built-in",
            shown: [Fixtures.externalID.key: 2, "built-in": 1], workspaces: [1, 2])
        let state = Fixtures.launchedState(displays: Self.named(Fixtures.arrangementA))
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, state: state, workspaces: state.workspaces,
            connectedDisplays: state.displaysInReadingOrder, profiles: [DisplayProfile(name: "casa")],
            activeProfile: "casa",
            arrangements: CommandReply.ArrangementsListing(
                active: "casa", combination: "\(Fixtures.externalID.key),built-in", arrangements: [entry]))

        #expect(
            model.connectedDisplays.map(\.kind) == [
                .builtIn,
                .unnamed(
                    SettingsWindowModel.NameDisplayAction(
                        suggestedSlot: "externo 01", nameText: "AW2724HF", disabledReason: nil)),
            ])
        #expect(model.connectedDisplays.map(\.name) == ["Built-in", "AW2724HF"])
        #expect(model.connectedDisplays.map(\.uuid) == [nil, Fixtures.externalID.uuid])
        let current = model.currentArrangement
        let texts =
            model.connectedDisplays.flatMap { [$0.name, $0.model, $0.workspace].compactMap { $0 } }
            + [current.heading, current.savedLine ?? ""] + current.shown.flatMap { [$0.display, $0.workspace] }
            + [model.profileReason ?? "", model.profileFooter]
        #expect(texts.filter { $0.localizedCaseInsensitiveContains(Fixtures.externalID.uuid) } == [])
        #expect(current.heading == "Saved arrangement for Built-in + AW2724HF")
    }

    @Test func `with no active profile the AW2724HF is unnamed and the footer says to choose a profile`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [pessoal])

        #expect(model.connectedDisplays.map(\.name) == ["Built-in", "AW2724HF"])
        #expect(model.connectedDisplays.last?.nameAction != nil)
        #expect(model.profileReason == nil)
        #expect(model.profileFooter == "No active profile. Choose one in the Profile picker above.")
    }

    @Test func `a display macOS has not named yet reads Unnamed display, never its key`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: [Fixtures.arrangementA[1]])

        #expect(model.connectedDisplays.map(\.name) == ["Unnamed display"])
        #expect(model.connectedDisplays.map(\.model) == [nil])
    }

    @Test func `the connected displays section's texts`() {
        #expect(SettingsWindowModel.connectedDisplaysTitle == "Connected now")
        #expect(SettingsWindowModel.mainDisplayTitle == "Main display")
        #expect(SettingsWindowModel.copyUUIDTitle == "Copy UUID")
        #expect(SettingsWindowModel.builtInNote == "The Mac's own panel is always Built-in, in every profile.")
        #expect(SettingsWindowModel.notNamedTitle == "Not named in this profile")
        #expect(SettingsWindowModel.removeNameTitle == "Remove Name…")
        #expect(SettingsWindowModel.preferredDisplaysTitle == "Preferred displays")
        #expect(
            SettingsWindowModel.preferredDisplaysNote
                == "When nothing is saved, a display that arrives shows a hidden workspace that prefers it. Each workspace sets its own on the Workspaces page."
        )
        #expect(SettingsWindowModel.showWorkspacesTitle == "Show Workspaces")
    }

    // MARK: Naming a display

    @Test func `an unnamed AW2724HF offers to be named externo 01 by its name, and a named one offers nothing`() {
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

    @Test func `with no active profile the name and arrangement controls are disabled with the reason`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [pessoal],
            arrangements: CommandReply.ArrangementsListing(
                active: nil, combination: "\(Fixtures.externalID.key),built-in",
                arrangements: [saved("pessoal", both)]))
        let current = model.currentArrangement

        #expect(
            model.connectedDisplays.last?.nameAction
                == SettingsWindowModel.NameDisplayAction(
                    suggestedSlot: "externo 01", nameText: "AW2724HF",
                    disabledReason: SettingsWindowModel.noActiveProfileReason))
        #expect(!current.canSave)
        #expect(!current.canApply)
        #expect(!current.canRemove)
        #expect(current.disabledReason == SettingsWindowModel.noActiveProfileReason)
        #expect(model.savedArrangements == [])
        #expect(
            SettingsWindowModel.noActiveProfileReason == "No active profile. Choose one in the Profile picker above.")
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
        #expect(SettingsWindowModel.newRuleTitle == "New Slot Rule")
        #expect(SettingsWindowModel.slotPrompt == "Slot")
        #expect(SettingsWindowModel.matchByTitle == "Match by")
        #expect(SettingsWindowModel.matchByNameTitle == "Name contains")
        #expect(SettingsWindowModel.matchByUUIDTitle == "UUID")
        #expect(SettingsWindowModel.addRuleButtonTitle == "Add")
    }

    @Test func `removing a slot rule asks first, saying the preferences stay`() {
        #expect(SettingsWindowModel.removeRuleQuestion("externo 01") == "Remove the slot rule externo 01?")
        #expect(
            SettingsWindowModel.removeRuleDetail("externo 01")
                == "A display it matches becomes unclassified until another rule names it. Workspaces that prefer externo 01 keep that preference."
        )
        #expect(SettingsWindowModel.removeRuleButtonTitle == "Remove")
    }

    // MARK: The Workspaces page

    private let githubDesktop = BundleID(rawValue: "com.github.GitHubClient")
    private let herdr = BundleID(rawValue: "dev.herdr.Herdr")
    private let spotify = BundleID(rawValue: "com.spotify.client")
    private let chrome = BundleID(rawValue: "com.google.Chrome")
    private let home = DisplayProfile(
        name: "home", rules: [SlotRule(slot: "Alienware", nameContains: "AW2724HF")],
        preferredDisplays: [2: "Alienware"])

    /// The owner's desk on fixture A with `home` active: workspaces 1 to 5,
    /// 2 on the AW2724HF (`Alienware`), which is focused, and 5 on the
    /// MacBook. Workspace 2 has a GitHub Desktop window, a waiting place of
    /// GitHub Desktop and a Herdr window, and a second variant, the active
    /// one.
    private func homeDesk() throws -> WorkspaceState {
        var state = Fixtures.launchedState(displays: Self.named(Fixtures.arrangementA))
        state.displayProfiles = [home]
        state.activeProfile = "home"
        for number in 3...5 {
            state.workspaces.append(workspace(id: number + 10, number: number, name: "Workspace \(number)"))
        }
        let two = try #require(state.workspaces.firstIndex { $0.number == 2 })
        try #require(state.desk.shown[Fixtures.externalID] == state.workspaces[two].id)
        state.desk.shown[Fixtures.macBookID] = WorkspaceID(rawValue: 15)
        state.focusedDisplay = Fixtures.externalID
        state.workspaces[two].members = [
            MemberID(rawValue: 1): Member(
                id: MemberID(rawValue: 1), app: githubDesktop, window: WindowKey(rawValue: 1), fingerprint: nil),
            MemberID(rawValue: 3): Member(
                id: MemberID(rawValue: 3), app: herdr, window: WindowKey(rawValue: 3), fingerprint: nil),
        ]
        state.waitingPlaces = [place(2, app: githubDesktop, workspace: state.workspaces[two].id)]
        state.workspaces[two].variants.append(Variant(name: "Stacked", arrangements: [:]))
        state.workspaces[two].activeVariant = 1
        return state
    }

    /// A place of `app`'s window `member` in `workspace`, waiting unless
    /// `provisional`.
    private func place(_ member: Int, app: BundleID, workspace: WorkspaceID, provisional: Bool = false)
        -> WaitingPlace
    {
        WaitingPlace(
            member: MemberID(rawValue: member), bundleID: app, workspace: workspace, pid: 700, processStart: 1,
            frame: Frame(x: 0, y: 0, width: 800, height: 600), display: Fixtures.macBookID, title: nil,
            isProvisional: provisional)
    }

    /// The model of `state` with `rules` and `home` active, as the Settings
    /// window builds it from the Engine.
    private func deskModel(_ state: WorkspaceState, rules: [AppRule] = []) -> SettingsWindowModel {
        SettingsWindowModel(
            loginItem: .notRegistered, version: version, appRules: rules, state: state,
            appNames: [githubDesktop: "GitHub Desktop", herdr: "Herdr"],
            connectedDisplays: state.displaysInReadingOrder, profiles: [home], activeProfile: "home")
    }

    /// A state with no display holding one workspace per number in `numbers`.
    private func numbered(_ numbers: [Int]) -> WorkspaceState {
        var state = WorkspaceState()
        state.workspaces = numbers.map { workspace(id: $0 + 10, number: $0, name: "Workspace \($0)") }
        return state
    }

    @Test func `the boxes list workspaces 1 to 5 with the display showing each, and the focused display's is selected`()
        throws
    {
        let model = deskModel(try homeDesk())

        #expect(model.workspaceItems.map(\.name) == (1...5).map { "Workspace \($0)" })
        #expect(model.workspaceItems.map(\.shownOn) == ["Hidden", "Alienware", "Hidden", "Hidden", "Built-in"])
        #expect(model.selectedWorkspace == model.workspaceItems[1].id)
        #expect(SettingsWindowModel.hiddenTitle == "Hidden")
    }

    @Test func `the boxes read in number order with the unnumbered ones last, in the order made`() {
        var state = WorkspaceState()
        state.workspaces = [
            workspace(id: 1, number: 3, name: "C"),
            Workspace(id: WorkspaceID(rawValue: 2), number: nil, name: "Late", arrangements: [:]),
            workspace(id: 3, number: 1, name: "A"),
            Workspace(id: WorkspaceID(rawValue: 4), number: nil, name: "Later", arrangements: [:]),
        ]

        let model = deskModel(state)

        #expect(model.workspaceItems.map(\.name) == ["A", "C", "Late", "Later"])
        // No display shows a workspace, so the first box is selected.
        #expect(model.selectedWorkspace == WorkspaceID(rawValue: 3))
    }

    @Test func `workspace 2's detail lists its rules, its preferred display, its variants and Arrange enabled`() throws
    {
        let model = deskModel(
            try homeDesk(),
            rules: [
                AppRule(app: githubDesktop, workspace: 2), AppRule(app: spotify, workspace: 5),
                AppRule(app: herdr, workspace: 2, switch: true),
            ])
        let two = try #require(model.workspaceItems.first { $0.number == 2 })

        #expect(
            two.rules == [
                SettingsWindowModel.AppRuleItem(
                    app: githubDesktop, name: "GitHub Desktop", workspace: 2, switch: false),
                SettingsWindowModel.AppRuleItem(app: herdr, name: "Herdr", workspace: 2, switch: true),
            ])
        #expect(two.preferred?.preferredSlot == "Alienware")
        #expect(two.preferred?.slots == [nil, "built-in", "Alienware"])
        #expect(two.preferred?.disabledReason == nil)
        #expect(
            two.variants == [
                SettingsWindowModel.VariantItem(name: "Variant 1", isDefault: true, isActive: false),
                SettingsWindowModel.VariantItem(name: "Stacked", isDefault: false, isActive: true),
            ])
        #expect(two.shownOn == "Alienware")
        #expect(two.display == Fixtures.externalID)
        #expect(two.canArrange)
        #expect(two.canDelete)
    }

    @Test func `workspace 3, hidden, has Arrange disabled and no rule of another workspace`() throws {
        let model = deskModel(try homeDesk(), rules: [AppRule(app: githubDesktop, workspace: 2)])
        let three = try #require(model.workspaceItems.first { $0.number == 3 })

        #expect(!three.canArrange)
        #expect(three.display == nil)
        #expect(three.shownOn == "Hidden")
        #expect(three.rules == [])
        #expect(three.preferred?.preferredSlot == nil)
        #expect(three.variants == [SettingsWindowModel.VariantItem(name: "Variant 1", isDefault: true, isActive: true)])
    }

    @Test func `a workspace's windows are listed by app with their count, and its waiting places by app beside them`()
        throws
    {
        let model = deskModel(try homeDesk())
        let two = try #require(model.workspaceItems.first { $0.number == 2 })

        #expect(
            two.windows == [
                SettingsWindowModel.WindowsItem(app: githubDesktop, name: "GitHub Desktop", count: 1, waiting: 1),
                SettingsWindowModel.WindowsItem(app: herdr, name: "Herdr", count: 1, waiting: 0),
            ])
        #expect(two.windows.map(\.countTitle) == ["1 window", "1 window"])
        #expect(two.windows.map(\.waitingTitle) == ["1 waiting", nil])
        #expect(model.workspaceItems.first { $0.number == 3 }?.windows == [])
    }

    /// Workspace 2 gets a second GitHub Desktop place and a provisional
    /// Herdr place; workspace 3, with no member, a Herdr place.
    @Test func `a window and places read both, places alone read N waiting, a provisional place adds nothing`()
        throws
    {
        var state = try homeDesk()
        let two = try #require(state.workspaces.first { $0.number == 2 }?.id)
        let three = try #require(state.workspaces.first { $0.number == 3 }?.id)
        state.waitingPlaces += [
            place(4, app: githubDesktop, workspace: two), place(5, app: herdr, workspace: two, provisional: true),
            place(6, app: herdr, workspace: three),
        ]

        let model = deskModel(state)

        let twoItem = try #require(model.workspaceItems.first { $0.id == two })
        #expect(
            twoItem.windows == [
                SettingsWindowModel.WindowsItem(app: githubDesktop, name: "GitHub Desktop", count: 1, waiting: 2),
                SettingsWindowModel.WindowsItem(app: herdr, name: "Herdr", count: 1, waiting: 0),
            ])
        #expect(twoItem.windows.map(\.countTitle) == ["1 window", "1 window"])
        #expect(twoItem.windows.map(\.waitingTitle) == ["2 waiting", nil])
        let threeItem = try #require(model.workspaceItems.first { $0.id == three })
        #expect(threeItem.windows == [SettingsWindowModel.WindowsItem(app: herdr, name: "Herdr", count: 0, waiting: 1)])
        #expect(threeItem.windows.map(\.countTitle) == [nil])
        #expect(threeItem.windows.map(\.waitingTitle) == ["1 waiting"])
        let titles = model.workspaceItems.flatMap(\.windows).flatMap { [$0.countTitle, $0.waitingTitle] }
        #expect(!titles.compactMap { $0 }.contains { $0.contains("missing") })
    }

    @Test func `the number reads with the switch hotkey, and an unnumbered workspace says it is reached from the menu`()
    {
        var state = numbered([2])
        state.workspaces.append(Workspace(id: WorkspaceID(rawValue: 30), number: nil, name: "Late", arrangements: [:]))
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, hotkeys: HotkeySettings(switchModifiers: [.control, .option]),
            appRules: [AppRule(app: chrome, workspace: 2)], state: state, profiles: [home], activeProfile: "home")

        #expect(model.workspaceItems.map(\.numberTitle) == ["Number 2", "Number"])
        #expect(model.workspaceItems.map(\.numberDetail) == ["⌃⌥2 switches to it", "None, reached from the menu"])
        #expect(model.workspaceItems.last?.preferred == nil)
        #expect(model.workspaceItems.last?.rules == [])
    }

    @Test(arguments: [(1, false, true), (5, true, true), (9, true, false)])
    func `move left is disabled for workspace 1 and move right for workspace 9`(
        number: Int, canMoveLeft: Bool, canMoveRight: Bool
    ) throws {
        let item = try #require(deskModel(numbered([number])).workspaceItems.first)

        #expect(item.canMoveLeft == canMoveLeft)
        #expect(item.canMoveRight == canMoveRight)
    }

    @Test func `an unnumbered workspace moves neither way`() throws {
        var state = WorkspaceState()
        state.workspaces = [Workspace(id: WorkspaceID(rawValue: 30), number: nil, name: "Late", arrangements: [:])]
        let item = try #require(deskModel(state).workspaceItems.first)

        #expect(!item.canMoveLeft)
        #expect(!item.canMoveRight)
    }

    @Test func `a rule for a number no workspace has is listed apart, under no workspace`() {
        let model = deskModel(
            numbered([1, 2, 4]),
            rules: [
                AppRule(app: chrome, workspace: 7), AppRule(app: githubDesktop, workspace: 2),
                AppRule(app: spotify, workspace: 3),
            ])

        #expect(
            model.orphanRules == [
                SettingsWindowModel.AppRuleItem(app: chrome, name: "com.google.Chrome", workspace: 7, switch: false),
                SettingsWindowModel.AppRuleItem(app: spotify, name: "com.spotify.client", workspace: 3, switch: false),
            ])
        #expect(model.workspaceItems.flatMap(\.rules).map(\.app) == [githubDesktop])
        #expect(SettingsWindowModel.orphanRulesTitle == "Rules for workspaces that don't exist")
    }

    @Test func `with no more workspaces than displays no workspace can be deleted`() {
        let model = deskModel(Fixtures.launchedState(displays: Self.named(Fixtures.arrangementA)))

        #expect(model.workspaceItems.count == 2)
        #expect(model.workspaceItems.allSatisfy { !$0.canDelete })
    }

    @Test func `the page's changes are the requests the CLI sends, each workspace by its id`() throws {
        let item = try #require(deskModel(numbered([2])).workspaceItems.first)
        func cli(_ arguments: [String]) -> CommandRequest? {
            if case .socket(let request, _) = CommandParser.parse(arguments) { request } else { nil }
        }

        #expect(item.renameRequest(to: "Code") == cli(["rename", "id:12", "Code"]))
        #expect(item.renumberRequest(to: 3) == cli(["renumber", "id:12", "3"]))
        #expect(
            item.ruleSetRequest(app: chrome, switch: true)
                == cli(["rule-set", "com.google.Chrome", "id:12", "--switch"]))
        #expect(item.ruleSetRequest(app: chrome, switch: false) == cli(["rule-set", "com.google.Chrome", "id:12"]))
        #expect(SettingsWindowModel.ruleRemoveRequest(app: chrome) == cli(["rule-remove", "com.google.Chrome"]))
    }

    @Test func `the delete sends the resolver's delete into the workspace and from the display the alert names`() throws
    {
        let state = try homeDesk()
        let confirmation = try #require(DeleteConfirmationModel(state, deleting: WorkspaceID(rawValue: 13)))

        #expect(
            SettingsWindowModel.deleteRequest(confirmation)
                == .delete(
                    workspace: "id:13", into: "id:\(confirmation.destination.rawValue)",
                    display: confirmation.display.key, isDryRun: false, ifRevision: nil))
        #expect(confirmation.display == Fixtures.externalID)
    }

    @Test func `the Workspaces page's texts`() {
        #expect(SettingsWindowModel.nameFieldTitle == "Name")
        #expect(SettingsWindowModel.moveLeftTitle == "Move Left")
        #expect(SettingsWindowModel.moveRightTitle == "Move Right")
        #expect(SettingsWindowModel.shownOnTitle == "Shown on")
        #expect(SettingsWindowModel.preferredDisplayTitle == "Preferred display")
        #expect(
            SettingsWindowModel.preferredDisplayDescription
                == "Used when no saved arrangement decides what a display shows.")
        #expect(SettingsWindowModel.windowsTitle == "Windows")
        #expect(SettingsWindowModel.workspaceRulesTitle == "New windows of these apps open here")
        #expect(SettingsWindowModel.switchToggleTitle == "Switch to it")
        #expect(SettingsWindowModel.switchToggleLabel("Herdr") == "Switch to it, Herdr")
        #expect(SettingsWindowModel.variantsTitle == "Variants")
        #expect(SettingsWindowModel.arrangeOnScreenTitle == "Arrange on Screen…")
        #expect(SettingsWindowModel.deleteWorkspaceTitle == "Delete Workspace…")
        #expect(SettingsWindowModel.newWorkspaceTitle == "New Workspace")
        #expect(SettingsWindowModel.addAppTitle == "Add App…")
        #expect(SettingsWindowModel.removeAppLabel("Herdr") == "Remove Herdr")
    }

    @Test func `the rules note says what Switch to it does and what a save does to the rules`() {
        #expect(
            SettingsWindowModel.workspaceRulesNote
                == "A new window of each app opens in this workspace without switching to it. Turn on Switch to it to show this workspace and focus the window. Saving an arrangement updates the rules of the apps on the desk."
        )
    }

    @Test func `removing an app rule asks first, saying what happens to its windows`() {
        #expect(SettingsWindowModel.removeAppQuestion("Herdr") == "Remove the rule for Herdr?")
        #expect(
            SettingsWindowModel.removeAppDetail
                == "Its new windows open where they appear. Windows already open stay where they are.")
        #expect(SettingsWindowModel.removeAppButtonTitle == "Remove")
    }

    // MARK: Preferred display

    private let pessoalPreferring: DisplayProfile = {
        var profile = DisplayProfile(name: "pessoal", rules: [SlotRule(slot: "externo 01", nameContains: "AW2724HF")])
        profile.preferredDisplays = [2: "externo 01", 3: "built-in"]
        return profile
    }()

    /// The pickers of workspaces `numbers`, on fixture A, with `profiles`
    /// and `active` the active profile.
    private func pickers(
        _ numbers: [Int], displays: [Display] = Fixtures.arrangementA, profiles: [DisplayProfile], active: String?
    ) -> [SettingsWindowModel.WorkspaceDisplayItem?] {
        SettingsWindowModel(
            loginItem: .notRegistered, version: version, state: numbered(numbers),
            connectedDisplays: Self.named(displays), profiles: profiles, activeProfile: active
        ).workspaceItems.map(\.preferred)
    }

    @Test func `with pessoal active each picker offers None, built-in and externo 01 and shows its preference`() {
        let pickers = pickers([1, 2, 3], profiles: [pessoalPreferring], active: "pessoal")

        #expect(pickers.allSatisfy { $0?.slots == [nil, "built-in", "externo 01"] })
        #expect(pickers.map { $0?.preferredSlot } == [nil, "externo 01", "built-in"])
        #expect(pickers.map { $0?.slot } == ["None", "externo 01", "built-in"])
        #expect(pickers.allSatisfy { $0?.disabledReason == nil })
        #expect(pickers.map { $0?.number } == [1, 2, 3])
    }

    @Test func `the picker lists the slots koko prefer accepts, a connected display's own after the rules'`() {
        let profile = DisplayProfile(
            name: "trabalho",
            rules: [SlotRule(slot: "sala", nameContains: "LG"), SlotRule(slot: "externo 01", nameContains: "AW2724HF")])
        let frame = Frame(x: 1470, y: 0, width: 1920, height: 1080)
        let second = Display(
            id: DisplayID(uuid: "AAAAAAAA-0000-4000-8000-000000000001", index: 0), frame: frame,
            visibleFrame: frame, isMain: false)

        let pickers = pickers([1], displays: Fixtures.arrangementA + [second], profiles: [profile], active: "trabalho")

        #expect(pickers.first??.slots == [nil, "built-in", "sala", "externo 01", "externo 01#0", "externo 01#1"])
    }

    @Test func `the pickers follow the active profile's slots and preferences`() {
        let profiles = [
            DisplayProfile(
                name: "casa", rules: [SlotRule(slot: "sala", nameContains: "AW2724HF")], preferredDisplays: [2: "sala"]),
            DisplayProfile(
                name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "AW2724HF")],
                preferredDisplays: [3: "built-in"]),
        ]
        let casa = pickers([1, 2, 3], profiles: profiles, active: "casa")
        let trabalho = pickers([1, 2, 3], profiles: profiles, active: "trabalho")

        #expect(casa.allSatisfy { $0?.slots == [nil, "built-in", "sala"] })
        #expect(casa.map { $0?.preferredSlot } == [nil, "sala", nil])
        #expect(trabalho.allSatisfy { $0?.slots == [nil, "built-in", "externo 01"] })
        #expect(trabalho.map { $0?.preferredSlot } == [nil, nil, "built-in"])
    }

    @Test func `a stored preference no slot of the active profile has still shows in its picker`() {
        var preferring = pessoal
        preferring.preferredDisplays = [4: "externo 02"]
        let pickers = pickers([3, 4], profiles: [preferring], active: "pessoal")

        #expect(pickers[1]?.slots == [nil, "built-in", "externo 01", "externo 02"])
        #expect(pickers[1]?.preferredSlot == "externo 02")
        #expect(pickers[0]?.slots == [nil, "built-in", "externo 01"])
    }

    @Test func `with no active profile the pickers are disabled with their reason`() {
        let pickers = pickers([1, 2, 3], profiles: [pessoalPreferring], active: nil)

        #expect(
            pickers.allSatisfy {
                $0?.disabledReason == SettingsWindowModel.noActivePreferenceReason && $0?.preferredSlot == nil
            })
        #expect(pickers.allSatisfy { $0?.slots == [nil] })
        #expect(
            SettingsWindowModel.noActivePreferenceReason
                == "No active profile. Choose one on the Displays page to set a preferred display.")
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

    @Test func `with pessoal active and nothing saved the section says so and offers only Save`() {
        let current = arrangementsModel(active: "pessoal", entries: [saved("casa", both)]).currentArrangement

        #expect(current.combination == both)
        #expect(current.title == "Built-in + externo 01")
        #expect(current.heading == "Saved arrangement for Built-in + externo 01")
        #expect(!current.isSaved)
        #expect(current.canSave)
        #expect(!current.canApply)
        #expect(!current.canRemove)
        #expect(current.disabledReason == nil)
        #expect(SettingsWindowModel.nothingSavedNote == "Nothing saved for these displays yet.")
    }

    @Test func `with the connected combination saved in pessoal the section enables Apply, Replace and Remove`() {
        let current = arrangementsModel(active: "pessoal", entries: [saved("pessoal", both)]).currentArrangement

        #expect(current.combination == both)
        #expect(current.isSaved)
        #expect(current.canSave)
        #expect(current.canApply)
        #expect(current.canRemove)
    }

    @Test func `other saved arrangements list only the combinations not connected, none of another profile's`() {
        let model = arrangementsModel(
            active: "pessoal",
            entries: [
                saved("casa", both), saved("casa", "built-in"), saved("pessoal", both), saved("pessoal", "externo 01"),
            ])

        #expect(
            model.savedArrangements == [
                SettingsWindowModel.SavedArrangementItem(combination: "externo 01", title: "externo 01", shown: [])
            ])
        #expect(model.otherArrangementsTitle == "Other saved arrangements (1)")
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

    @Test func `the connected combination's saved arrangement is the section's rows and is not listed again`() {
        let entries = [
            CommandReply.SavedArrangementEntry(
                profile: "home", combination: "Alienware", shown: ["Alienware": 20], workspaces: [20],
                savedAt: Fixtures.savedAt),
            saved("home", "Alienware,built-in"),
        ]

        let model = homeModel(entries, workspaces: [workspace(id: 20, number: 2, name: "Workspace 2")])

        #expect(model.currentArrangement.isSaved)
        #expect(
            model.currentArrangement.shown == [
                SettingsWindowModel.ShownRow(display: "Alienware", workspace: "Workspace 2")
            ])
        let savedTime =
            "Saved " + DateFormatter.localizedString(from: Fixtures.savedAt, dateStyle: .medium, timeStyle: .short)
        #expect(model.currentArrangement.savedLine == savedTime + ". koko also saves it when it quits.")
        #expect(model.savedArrangements.map(\.combination) == ["Alienware,built-in"])
    }

    @Test func `a save from before saves were stamped reads Saved with no time`() {
        let model = homeModel([saved("home", "Alienware")])

        #expect(model.currentArrangement.savedLine == "Saved. koko also saves it when it quits.")
        #expect(SavedArrangement.savedTimeText(nil) == "Saved")
    }

    @Test func `with the connected combination not saved the section has no rows and every saved one is listed`() {
        let model = homeModel([saved("home", "Alienware,built-in"), saved("home", "built-in")])

        #expect(!model.currentArrangement.isSaved)
        #expect(model.currentArrangement.shown == [])
        #expect(model.currentArrangement.savedLine == nil)
        #expect(model.savedArrangements.map(\.combination) == ["Alienware,built-in", "built-in"])
        #expect(model.otherArrangementsTitle == "Other saved arrangements (2)")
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

    @Test func `a saved arrangement's row lists the workspace each display shows, in the combination's order`() {
        let rows = homeRows([
            workspace(id: 10, number: 1, name: "Workspace 1"), workspace(id: 14, number: 5, name: "Workspace 5"),
        ])

        #expect(rows.map(\.title) == ["Alienware + Built-in"])
        #expect(
            rows.map(\.shown) == [
                [
                    SettingsWindowModel.ShownRow(display: "Alienware", workspace: "Workspace 1"),
                    SettingsWindowModel.ShownRow(display: "Built-in", workspace: "Workspace 5"),
                ]
            ])
    }

    @Test func `a row reads a workspace's title now, and one deleted since as deleted workspace`() {
        let rows = homeRows([workspace(id: 10, number: 1, name: "Code")])

        #expect(
            rows.map(\.shown) == [
                [
                    SettingsWindowModel.ShownRow(display: "Alienware", workspace: "1 · Code"),
                    SettingsWindowModel.ShownRow(display: "Built-in", workspace: "deleted workspace"),
                ]
            ])
        #expect(SettingsWindowModel.deletedWorkspaceTitle == "deleted workspace")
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
        #expect(
            model.currentArrangement.shown == [
                SettingsWindowModel.ShownRow(display: "externo 01", workspace: "Workspace 1"),
                SettingsWindowModel.ShownRow(display: "Built-in", workspace: "Workspace 5"),
            ])
    }

    @Test func `the save time reads in medium date and short time`() {
        #expect(
            SavedArrangement.savedTimeText(Fixtures.savedAt)
                == "Saved "
                + DateFormatter.localizedString(from: Fixtures.savedAt, dateStyle: .medium, timeStyle: .short))
    }

    @Test func `with no active profile no text the window shows names a koko command`() {
        let model = SettingsWindowModel(
            loginItem: .notRegistered, version: version, state: numbered([1]),
            connectedDisplays: Self.named(Fixtures.arrangementA),
            profiles: [pessoal])
        let reasons =
            model.workspaceItems.compactMap { $0.preferred?.disabledReason }
            + model.connectedDisplays.compactMap { $0.nameAction?.disabledReason }
        let footers = [model.profileFooter, model.currentArrangement.disabledReason].compactMap { $0 }
        let texts = reasons + footers

        #expect(footers.count == 2)
        #expect(texts.filter { $0.contains("koko ") } == [])
    }

    @Test func `the saved arrangements texts`() {
        #expect(SettingsWindowModel.saveArrangementTitle == "Save Current Arrangement")
        #expect(SettingsWindowModel.applyArrangementTitle == "Apply")
        #expect(SettingsWindowModel.replaceRowTitle == "Replace…")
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
