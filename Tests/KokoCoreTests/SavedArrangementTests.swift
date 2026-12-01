import Foundation
import KokoCore
import Testing

/// Saved arrangements per profile and monitor combination
/// (`.scratch/archived/display-profiles/spec.md`): written by a save, and
/// replaced at a quit (`.scratch/arrangement-autosave/spec.md`), applied
/// exactly when the same combination comes back in the same profile.
struct SavedArrangementTests {
    private let panel = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982), visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true, name: "Built-in Retina Display", isBuiltIn: true)
    private let dell = Display(
        id: DisplayID(uuid: "5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C", index: 0),
        frame: Frame(x: 1512, y: 0, width: 2560, height: 1440),
        visibleFrame: Frame(x: 1512, y: 0, width: 2560, height: 1415), isMain: false, name: "DELL P2725HE")
    private static let portableUUID = "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"
    private let portable = Display(
        id: DisplayID(uuid: SavedArrangementTests.portableUUID, index: 0),
        frame: Frame(x: 1512, y: 0, width: 1920, height: 1080),
        visibleFrame: Frame(x: 1512, y: 0, width: 1920, height: 1055), isMain: false, name: "ASUS MB16AC")
    private let aw = Display(
        id: DisplayID(uuid: "8A4C2E6F-1B3D-4F5A-9C7E-0D2F4A6B8C1E", index: 0),
        frame: Frame(x: 1512, y: 0, width: 1920, height: 1080),
        visibleFrame: Frame(x: 1512, y: 0, width: 1920, height: 1055), isMain: false, name: "AW2724HF")
    private let pessoal = DisplayProfile(name: "pessoal", rules: [SlotRule(slot: "externo 01", nameContains: "AW")])

    private let profiles = [
        DisplayProfile(
            name: "trabalho",
            rules: [
                SlotRule(slot: "externo 01", nameContains: "DELL"),
                SlotRule(slot: "externo 02", uuids: [portableUUID]),
            ]),
        DisplayProfile(
            name: "casa",
            rules: [
                SlotRule(slot: "externo 01", nameContains: "LG"),
                SlotRule(slot: "externo 02", uuids: [portableUUID]),
            ]),
    ]

    private let both = "built-in,externo 01"
    private let terminalKey = WindowKey(rawValue: 1)
    private let notesKey = WindowKey(rawValue: 2)

    /// Terminal's window on the panel, Notes' on the DELL.
    private let apps = [
        Fixtures.app(
            pid: 501, bundleID: "com.apple.Terminal",
            windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500))]),
        Fixtures.app(
            pid: 502, bundleID: "com.apple.Notes",
            windows: [Fixtures.window(21, Frame(x: 1600, y: 100, width: 800, height: 600))]),
    ]

    /// The launched state on `displays` with `active` the active profile of
    /// `profiles`, and Terminal's window alone without the DELL.
    private func state(
        _ displays: [Display], active: String? = "trabalho", profiles: [DisplayProfile]? = nil
    ) -> WorkspaceState {
        var state = Fixtures.launchedState(displays: displays, apps: apps(on: displays))
        _ = state.handle(.displayProfilesChanged(profiles: profiles ?? self.profiles, active: nil))
        _ = state.handle(.displayProfilesChanged(profiles: profiles ?? self.profiles, active: active))
        expectInvariantsHold(state)
        return state
    }

    /// The apps a launch on `displays` sees: Notes' window only with the DELL.
    private func apps(on displays: [Display]) -> [ObservedApp] {
        displays.contains { $0.id == dell.id } ? apps : [apps[0]]
    }

    /// The effects of an observation of `displays`, with the same apps running.
    private func observe(
        _ displays: [Display], in state: inout WorkspaceState, apps: [ObservedApp]? = nil
    ) -> [Effect] {
        let effects = state.handle(.observed(Fixtures.observation(displays: displays, apps: apps ?? self.apps)))
        expectInvariantsHold(state)
        return effects
    }

    private func announcements(_ effects: [Effect]) -> [String] {
        effects.compactMap { if case .announce(let text) = $0 { text } else { nil } }
    }

    private func index(of workspace: WorkspaceID, in state: WorkspaceState) throws -> Int {
        try #require(state.workspaces.firstIndex { $0.id == workspace })
    }

    @Test func `saving with the built-in panel and the DELL stores each slot's workspace and each workspace's layout`()
        throws
    {
        var state = state([panel, dell])
        let onPanel = state.shownID(on: panel.id)
        let onDell = state.shownID(on: dell.id)

        #expect(state.combination == both)
        #expect(state.handle(.saveArrangement(at: Fixtures.savedAt)) == [])
        expectInvariantsHold(state)

        let saved = try #require(state.savedArrangements["trabalho"]?[both])
        #expect(saved.shown == ["built-in": onPanel, "externo 01": onDell])
        #expect(saved.displays == ["built-in": panel.id, "externo 01": dell.id])
        #expect(saved.workspaces.map(\.id) == state.workspaces.map(\.id))
        for workspace in state.workspaces {
            let entry = try #require(saved.workspaces.first { $0.id == workspace.id })
            #expect(entry.name == workspace.name)
            #expect(entry.arrangement == workspace.arrangements[state.currentConfiguration])
        }
        #expect(state.savedArrangements.keys.sorted() == ["trabalho"])
    }

    @Test func `after the DELL is unplugged and plugged back, the saved workspaces and layouts come back exactly`()
        throws
    {
        var state = state([panel, dell])
        let configuration = state.currentConfiguration
        let onPanel = state.shownID(on: panel.id)
        let onDell = state.shownID(on: dell.id)
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let saved = try #require(state.savedArrangements["trabalho"]?[both])

        // After the save, on the same combination: another layout and the
        // terminal in a zone of it, and another workspace on the DELL.
        _ = state.handle(.applyTemplate(BuiltInTemplates.all[2], to: onPanel))
        _ = state.handle(.putWindowInZone(terminalKey, zone: 3))
        _ = state.handle(.createWorkspace(name: "Later", display: dell.id))
        expectInvariantsHold(state)

        #expect(announcements(observe([panel], in: &state)) == ["Built-in: no saved arrangement"])
        // On the panel alone: another layout again, and the DELL's workspace shown here.
        _ = state.handle(.applyTemplate(BuiltInTemplates.all[5], to: onPanel))
        _ = state.handle(.switchTo(onDell, display: panel.id))
        expectInvariantsHold(state)

        let effects = observe([panel, dell], in: &state)

        #expect(announcements(effects) == [])
        #expect(state.desk.shown == [panel.id: onPanel, dell.id: onDell])
        for workspace in state.workspaces {
            guard let entry = saved.workspaces.first(where: { $0.id == workspace.id }) else { continue }
            #expect(workspace.arrangements[configuration] == entry.arrangement)
        }
        #expect(state.windows[terminalKey]?.visibility == .shown(frame: Frame(x: 40, y: 60, width: 800, height: 500)))
        #expect(state.windows[notesKey]?.visibility == .shown(frame: Frame(x: 1600, y: 100, width: 800, height: 600)))
        #expect(
            effects.contains(
                .restore(
                    window: terminalKey, binding: LiveBinding(pid: 501, processStart: 5_010, windowID: 11),
                    frame: Frame(x: 40, y: 60, width: 800, height: 500))))
        #expect(state.savedArrangements["trabalho"]?[both] == saved)
    }

    @Test func `a variant switched after the save is left alone, and the saved variant is active again on replug`()
        throws
    {
        var state = state([panel, dell])
        let configuration = state.currentConfiguration
        let onPanel = state.shownID(on: panel.id)
        let home = try index(of: onPanel, in: state)
        _ = state.handle(.createVariant(named: "Stacked", in: onPanel))
        _ = state.handle(.applyVariant(0, to: onPanel))
        _ = state.handle(.applyTemplate(BuiltInTemplates.all[2], to: onPanel))
        expectInvariantsHold(state)
        #expect(state.workspaces[home].activeVariant == 0)
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let saved = try #require(state.savedArrangements["trabalho"]?[both]?.workspaces.first { $0.id == onPanel })
        #expect(saved.variant == 0)
        #expect(saved.variantName == state.workspaces[home].variants[0].name)

        // After the save, the owner switches to the other variant and gives it its own layout.
        _ = state.handle(.applyVariant(1, to: onPanel))
        _ = state.handle(.applyTemplate(BuiltInTemplates.all[5], to: onPanel))
        expectInvariantsHold(state)
        let other = try #require(state.workspaces[home].variants[1].arrangements[configuration])
        #expect(other.zoneLayout != saved.arrangement.zoneLayout)

        _ = observe([panel], in: &state)
        _ = observe([panel, dell], in: &state)

        #expect(state.workspaces[home].activeVariant == 0)
        #expect(
            state.workspaces[home].variants[0].arrangements[configuration]?.zoneLayout == saved.arrangement.zoneLayout)
        #expect(state.workspaces[home].variants[1].arrangements[configuration] == other)
    }

    @Test func `a saved variant that was deleted is skipped on apply and reported`() throws {
        var state = state([panel, dell])
        let configuration = state.currentConfiguration
        let onPanel = state.shownID(on: panel.id)
        let home = try index(of: onPanel, in: state)
        _ = state.handle(.createVariant(named: "Stacked", in: onPanel))
        let name = state.workspaces[home].name
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        #expect(state.savedArrangements["trabalho"]?[both]?.workspaces.first { $0.id == onPanel }?.variant == 1)

        _ = state.handle(.removeVariant(1, in: onPanel))
        let remaining = state.workspaces[home].variants[0].arrangements[configuration]
        #expect(state.workspaces[home].activeVariant == 0)

        _ = observe([panel], in: &state)
        let effects = observe([panel, dell], in: &state)

        #expect(announcements(effects) == ["Saved arrangement: \(name) variant Stacked no longer exists, skipped"])
        #expect(state.workspaces[home].activeVariant == 0)
        #expect(state.workspaces[home].variants[0].arrangements[configuration] == remaining)
    }

    @Test func `a saved variant whose index shifted after an earlier variant was deleted is found by name on replug`()
        throws
    {
        var state = state([panel, dell])
        let configuration = state.currentConfiguration
        let onPanel = state.shownID(on: panel.id)
        let home = try index(of: onPanel, in: state)
        _ = state.handle(.createVariant(named: "Stacked", in: onPanel))
        _ = state.handle(.applyTemplate(BuiltInTemplates.all[2], to: onPanel))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let saved = try #require(state.savedArrangements["trabalho"]?[both]?.workspaces.first { $0.id == onPanel })
        #expect(saved.variant == 1)

        _ = state.handle(.removeVariant(0, in: onPanel))
        expectInvariantsHold(state)
        #expect(state.workspaces[home].variants.map(\.name) == ["Stacked"])

        _ = observe([panel], in: &state)
        let effects = observe([panel, dell], in: &state)

        #expect(announcements(effects) == [])
        #expect(state.workspaces[home].activeVariant == 0)
        #expect(
            state.workspaces[home].variants[0].arrangements[configuration]?.zoneLayout == saved.arrangement.zoneLayout)
    }

    private func skippedLine(_ name: String) -> String {
        "Saved arrangement: \(name) variant Stacked no longer exists, skipped"
    }

    private func parks(_ key: WindowKey, in effects: [Effect]) -> Bool {
        effects.contains { if case .park(key, _, _) = $0 { true } else { false } }
    }

    @Test(arguments: [false, true])
    func `applying with the saved variant deleted or renamed keeps the slot's workspace and its window shown`(
        renames: Bool
    ) throws {
        var state = state([panel])
        let savedID = state.shownID(on: panel.id)
        let home = try index(of: savedID, in: state)
        let name = state.workspaces[home].name
        _ = state.handle(.createVariant(named: "Stacked", in: savedID))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let snapshot = try #require(state.savedArrangements["trabalho"]?["built-in"])

        _ = state.handle(.createWorkspace(name: "Later", display: panel.id))
        let later = state.shownID(on: panel.id)
        _ = state.handle(.sendWindow(terminalKey, to: later))
        _ = state.handle(renames ? .nameVariant(1, to: "Tall", in: savedID) : .removeVariant(1, in: savedID))
        expectInvariantsHold(state)
        #expect(later != savedID)
        #expect(try state.workspaces[index(of: later, in: state)].members.values.contains { $0.window == terminalKey })
        let previous = state.desk.previous[panel.id]
        let terminal = try #require(state.windows[terminalKey]?.visibility)
        guard case .shown = terminal else {
            Issue.record("Terminal is not shown before the apply")
            return
        }
        let variants = state.workspaces[home].variants

        let effects = state.handle(.applyArrangement)
        expectInvariantsHold(state)

        #expect(announcements(effects) == [skippedLine(name)])
        #expect(state.desk.shown[panel.id] == later)
        #expect(state.desk.previous[panel.id] == previous)
        #expect(state.windows[terminalKey]?.visibility == terminal)
        #expect(!parks(terminalKey, in: effects))
        #expect(state.workspaces[home].variants == variants)
        #expect(state.savedArrangements["trabalho"]?["built-in"] == snapshot)
    }

    @Test func `a skipped slot keeps its workspace and build session while the rest of the arrangement comes back`()
        throws
    {
        var state = state([panel, dell])
        let configuration = state.currentConfiguration
        let onPanel = state.shownID(on: panel.id)
        let onDell = state.shownID(on: dell.id)
        let name = try state.workspaces[index(of: onPanel, in: state)].name
        let dellHome = try index(of: onDell, in: state)
        _ = state.handle(.createVariant(named: "Stacked", in: onPanel))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let snapshot = try #require(state.savedArrangements["trabalho"]?[both])
        let dellLayout = try #require(snapshot.workspaces.first { $0.id == onDell }?.arrangement.zoneLayout)

        // After the save: the DELL's saved workspace gets another layout,
        // both displays show new workspaces, the panel's saved variant goes
        // and the panel is in build mode.
        _ = state.handle(.applyTemplate(BuiltInTemplates.all[2], to: onDell))
        _ = state.handle(.createWorkspace(name: "C", display: panel.id))
        _ = state.handle(.createWorkspace(name: "D", display: dell.id))
        let c = state.shownID(on: panel.id)
        let d = state.shownID(on: dell.id)
        _ = state.handle(.removeVariant(1, in: onPanel))
        _ = state.handle(.focusDisplay(panel.id))
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        #expect(state.workspaces[dellHome].arrangements[configuration]?.zoneLayout != dellLayout)
        #expect(state.desk.buildDisplay == panel.id)
        let previous = state.desk.previous[panel.id]
        let held = state.desk.held[panel.id]

        let effects = state.handle(.applyArrangement)
        expectInvariantsHold(state)

        #expect(announcements(effects) == [skippedLine(name)])
        #expect(state.desk.shown == [panel.id: c, dell.id: onDell])
        #expect(state.desk.previous[panel.id] == previous)
        #expect(state.desk.held[panel.id] == held)
        #expect(state.desk.previous[dell.id] == d)
        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == panel.id)
        #expect(state.workspaces[dellHome].arrangements[configuration]?.zoneLayout == dellLayout)
        #expect(state.savedArrangements["trabalho"]?[both] == snapshot)
    }

    @Test(arguments: [false, true])
    func `a valid slot does not take its workspace from a skipped slot, whichever display is skipped`(
        skipsDell: Bool
    ) throws {
        var state = state([panel, dell])
        let configuration = state.currentConfiguration
        let onPanel = state.shownID(on: panel.id)
        let onDell = state.shownID(on: dell.id)
        let (skipped, valid) = skipsDell ? (onDell, onPanel) : (onPanel, onDell)
        let name = try state.workspaces[index(of: skipped, in: state)].name
        let validHome = try index(of: valid, in: state)
        _ = state.handle(.createVariant(named: "Stacked", in: skipped))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let snapshot = try #require(state.savedArrangements["trabalho"]?[both])
        let validLayout = try #require(snapshot.workspaces.first { $0.id == valid }?.arrangement.zoneLayout)

        _ = state.handle(.applyTemplate(BuiltInTemplates.all[2], to: valid))
        _ = state.handle(.swapShownWorkspaces(from: dell.id, to: panel.id))
        _ = state.handle(.removeVariant(1, in: skipped))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [panel.id: onDell, dell.id: onPanel])
        #expect(state.workspaces[validHome].arrangements[configuration]?.zoneLayout != validLayout)

        let effects = state.handle(.applyArrangement)
        expectInvariantsHold(state)

        #expect(announcements(effects) == [skippedLine(name)])
        #expect(state.desk.shown == [panel.id: onDell, dell.id: onPanel])
        #expect(Set(state.desk.shown.values).count == state.desk.shown.count)
        #expect(state.workspaces[validHome].arrangements[configuration]?.zoneLayout == validLayout)
        #expect(state.savedArrangements["trabalho"]?[both] == snapshot)
    }

    @Test(arguments: [false, true])
    func `a valid slot does not take its workspace from a slot whose saved workspace was deleted`(
        skipsDell: Bool
    ) throws {
        var state = state([panel, dell])
        let (skippedDisplay, otherDisplay) = skipsDell ? (dell, panel) : (panel, dell)
        let deleted = state.shownID(on: skippedDisplay.id)
        let otherSaved = state.shownID(on: otherDisplay.id)
        let name = try state.workspaces[index(of: deleted, in: state)].name
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let snapshot = try #require(state.savedArrangements["trabalho"]?[both])

        _ = state.handle(.swapShownWorkspaces(from: dell.id, to: panel.id))
        _ = state.handle(.createWorkspace(name: "C", display: otherDisplay.id))
        let c = state.shownID(on: otherDisplay.id)
        _ = state.handle(.delete(deleted, display: otherDisplay.id, into: c))
        expectInvariantsHold(state)
        #expect(!state.workspaces.contains { $0.id == deleted })
        #expect(state.desk.shown == [skippedDisplay.id: otherSaved, otherDisplay.id: c])

        let effects = state.handle(.applyArrangement)
        expectInvariantsHold(state)

        #expect(announcements(effects) == ["Saved arrangement: \(name) no longer exists, skipped"])
        #expect(state.desk.shown == [skippedDisplay.id: otherSaved, otherDisplay.id: c])
        #expect(state.savedArrangements["trabalho"]?[both] == snapshot)
    }

    @Test func `two skipped saved variants are reported once each in saved order and both slots keep their workspaces`()
        throws
    {
        var state = state([panel, dell])
        let onPanel = state.shownID(on: panel.id)
        let onDell = state.shownID(on: dell.id)
        _ = state.handle(.createVariant(named: "Stacked", in: onPanel))
        _ = state.handle(.createVariant(named: "Stacked", in: onDell))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let snapshot = try #require(state.savedArrangements["trabalho"]?[both])
        _ = state.handle(.swapShownWorkspaces(from: dell.id, to: panel.id))
        _ = state.handle(.removeVariant(1, in: onPanel))
        _ = state.handle(.removeVariant(1, in: onDell))
        let names = try snapshot.workspaces.filter { [onPanel, onDell].contains($0.id) }.map {
            try state.workspaces[index(of: $0.id, in: state)].name
        }

        let effects = state.handle(.applyArrangement)
        expectInvariantsHold(state)

        #expect(announcements(effects) == [names.map(skippedLine).joined(separator: "\n")])
        #expect(state.desk.shown == [panel.id: onDell, dell.id: onPanel])
    }

    @Test func `on replug a skipped slot keeps the workspace it shows, and the returning display gets its own`()
        throws
    {
        var state = state([panel, dell])
        let onPanel = state.shownID(on: panel.id)
        let onDell = state.shownID(on: dell.id)
        let name = try state.workspaces[index(of: onPanel, in: state)].name
        _ = state.handle(.createVariant(named: "Stacked", in: onPanel))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let snapshot = try #require(state.savedArrangements["trabalho"]?[both])

        _ = observe([panel], in: &state)
        _ = state.handle(.createWorkspace(name: "C", display: panel.id))
        let c = state.shownID(on: panel.id)
        _ = state.handle(.removeVariant(1, in: onPanel))
        expectInvariantsHold(state)
        #expect(state.desk.shown == [panel.id: c])

        let effects = observe([panel, dell], in: &state)

        #expect(announcements(effects) == [skippedLine(name)])
        #expect(state.desk.shown == [panel.id: c, dell.id: onDell])
        #expect(state.savedArrangements["trabalho"]?[both] == snapshot)
    }

    @Test func `the HUD names a combination with no saved arrangement by its displays in reading order`() {
        let home = DisplayProfile(name: "home", rules: [SlotRule(slot: "Alienware", nameContains: "AW")])
        var state = state([panel], active: "home", profiles: [home])
        var awMain = aw
        awMain.isMain = true
        awMain.frame = Frame(x: 0, y: 0, width: 1920, height: 1080)
        awMain.visibleFrame = Frame(x: 0, y: 30, width: 1920, height: 1050)
        var panelBelow = panel
        panelBelow.isMain = false
        panelBelow.frame = Frame(x: 242, y: 1080, width: 1512, height: 982)
        panelBelow.visibleFrame = Frame(x: 242, y: 1080, width: 1512, height: 949)

        let effects = observe([awMain, panelBelow], in: &state, apps: [apps[0]])

        #expect(state.combination == "Alienware,built-in")
        #expect(announcements(effects) == ["Alienware + Built-in: no saved arrangement"])
    }

    @Test func `a combination with no saved arrangement moves no window, and the HUD says so once`() {
        var state = state([panel])
        let onPanel = state.shownID(on: panel.id)
        let before = state.windows

        let effects = observe([panel, dell], in: &state, apps: [apps[0]])

        #expect(announcements(effects) == ["Built-in + externo 01: no saved arrangement"])
        #expect(state.desk.shown[panel.id] == onPanel)
        for case .restore(let key, _, let frame) in effects {
            #expect(before[key]?.visibility == .shown(frame: frame))
        }
        #expect(!effects.contains { if case .park = $0 { true } else { false } })
        #expect(announcements(observe([panel, dell], in: &state, apps: [apps[0]])) == [])
        #expect(state.savedArrangements == [:])
    }

    @Test func `a save stores the time it was asked at, to the second, and a later save replaces it`() throws {
        var state = state([panel, dell])

        _ = state.handle(.saveArrangement(at: Fixtures.savedAt.addingTimeInterval(0.75)))
        #expect(state.savedArrangements["trabalho"]?[both]?.savedAt == Fixtures.savedAt)

        let later = Fixtures.savedAt.addingTimeInterval(3_600)
        _ = state.handle(.saveArrangement(at: later))
        expectInvariantsHold(state)
        #expect(state.savedArrangements["trabalho"]?[both]?.savedAt == later)
    }

    @Test func `with no active profile a display change announces nothing and applies nothing`() {
        var state = state([panel], active: nil, profiles: [])

        #expect(announcements(observe([panel, dell], in: &state, apps: [apps[0]])) == [])
        #expect(state.handle(.saveArrangement(at: Fixtures.savedAt)) == [])
        #expect(state.savedArrangements == [:])
    }

    @Test func `the same combination in another profile has its own saved arrangement`() throws {
        var state = state([panel, portable])
        #expect(state.combination == "built-in,externo 02")
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let trabalho = try #require(state.savedArrangements["trabalho"]?["built-in,externo 02"])

        _ = state.handle(.displayProfilesChanged(profiles: profiles, active: "casa"))
        #expect(state.combination == "built-in,externo 02")
        _ = state.handle(.createWorkspace(name: "Casa", display: portable.id))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        expectInvariantsHold(state)

        let casa = try #require(state.savedArrangements["casa"]?["built-in,externo 02"])
        #expect(state.savedArrangements["trabalho"]?["built-in,externo 02"] == trabalho)
        #expect(casa.shown["externo 02"] == state.shownID(on: portable.id))
        #expect(trabalho.shown["externo 02"] != casa.shown["externo 02"])

        // Back in trabalho, applying gives trabalho's workspace to the portable monitor.
        _ = state.handle(.displayProfilesChanged(profiles: profiles, active: "trabalho"))
        _ = state.handle(.applyArrangement)
        expectInvariantsHold(state)
        #expect(state.desk.shown[portable.id] == trabalho.shown["externo 02"])
    }

    @Test func `a saved workspace that was deleted is skipped on apply and reported`() throws {
        var state = state([panel, dell])
        let onPanel = state.shownID(on: panel.id)
        let onDell = state.shownID(on: dell.id)
        let name = try state.workspaces[index(of: onDell, in: state)].name
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))

        _ = observe([panel], in: &state)
        _ = state.handle(.delete(onDell, display: panel.id, into: onPanel))
        #expect(!state.workspaces.contains { $0.id == onDell })

        let effects = observe([panel, dell], in: &state)

        #expect(announcements(effects) == ["Saved arrangement: \(name) no longer exists, skipped"])
        #expect(state.desk.shown[panel.id] == onPanel)
        #expect(state.desk.shown[dell.id] != onDell)
    }

    @Test func `applying swaps a saved workspace another display shows, and removing forgets the saved arrangement`()
        throws
    {
        var state = state([panel, dell])
        let onPanel = state.shownID(on: panel.id)
        let onDell = state.shownID(on: dell.id)
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        _ = state.handle(.swapShownWorkspaces(from: dell.id, to: panel.id))
        #expect(state.desk.shown == [panel.id: onDell, dell.id: onPanel])

        _ = state.handle(.applyArrangement)
        expectInvariantsHold(state)
        #expect(state.desk.shown == [panel.id: onPanel, dell.id: onDell])

        _ = state.handle(.removeArrangement(combination: both))
        #expect(state.savedArrangements == [:])
        _ = state.handle(.swapShownWorkspaces(from: dell.id, to: panel.id))
        #expect(state.handle(.applyArrangement) == [])
        #expect(state.desk.shown == [panel.id: onDell, dell.id: onPanel])
    }

    @Test func `removing a profile deletes its saved arrangements, and another profile's stay`() throws {
        var state = state([panel, portable])
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        _ = state.handle(.displayProfilesChanged(profiles: profiles, active: "casa"))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let casa = try #require(state.savedArrangements["casa"])
        #expect(state.savedArrangements["trabalho"] != nil)

        // `koko profile remove trabalho` while casa is active.
        _ = state.handle(.displayProfilesChanged(profiles: [profiles[1]], active: "casa"))
        expectInvariantsHold(state)

        #expect(state.savedArrangements == ["casa": casa])

        // A profile of the same name added afterwards finds none.
        _ = state.handle(.displayProfilesChanged(profiles: [profiles[1], profiles[0]], active: "trabalho"))
        #expect(state.savedArrangement == nil)
        #expect(state.handle(.applyArrangement) == [])
        #expect(state.savedArrangements == ["casa": casa])
    }

    // MARK: Renaming a slot rule

    /// `name` with an `Alienware` rule for the AW2724HF, preferred by workspace 2.
    private func alienwareProfile(_ name: String) -> DisplayProfile {
        DisplayProfile(
            name: name, rules: [SlotRule(slot: "Alienware", nameContains: "AW")], preferredDisplays: [2: "Alienware"])
    }

    /// `change` resolved as `koko display-rule` resolves it, and its events handled.
    private func change(_ change: ProfileChange, in state: inout WorkspaceState) throws {
        let resolved = try CommandResolver.resolveProfileChange(
            change, profiles: state.displayProfiles, active: state.activeProfile
        ).get()
        for event in resolved.events { _ = state.handle(event) }
        expectInvariantsHold(state)
    }

    @Test func `renaming a slot renames the display, its preference and its saved arrangement, in that profile only`()
        throws
    {
        let (home, office) = (alienwareProfile("home"), alienwareProfile("office"))
        var state = state([panel, aw], active: "office", profiles: [home, office])
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        _ = state.handle(.displayProfilesChanged(profiles: [home, office], active: "home"))
        _ = state.handle(.createWorkspace(name: "Home", display: aw.id))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let onPanel = state.shownID(on: panel.id)
        let onAW = state.shownID(on: aw.id)
        let saved = try #require(state.savedArrangements["home"]?["Alienware,built-in"])
        let officeSaved = try #require(state.savedArrangements["office"])

        try change(.renameRule(profile: "home", slot: "Alienware", to: "Mesa"), in: &state)

        #expect(state.slots[aw.id] == "Mesa")
        #expect(state.preferredSlots == [2: "Mesa"])
        #expect(state.combination == "Mesa,built-in")
        var renamed = saved
        renamed.shown = ["built-in": onPanel, "Mesa": onAW]
        renamed.displays = ["built-in": panel.id, "Mesa": aw.id]
        #expect(state.savedArrangements["home"] == ["Mesa,built-in": renamed])
        #expect(state.displayProfiles[1] == office)
        #expect(state.savedArrangements["office"] == officeSaved)

        // The re-keyed arrangement is the connected combination's, so an apply finds it.
        _ = state.handle(.swapShownWorkspaces(from: aw.id, to: panel.id))
        _ = state.handle(.applyArrangement)
        #expect(state.desk.shown == [panel.id: onPanel, aw.id: onAW])
    }

    @Test
    func `a renamed combination is sorted again, and a slot's numbered monitors follow but a longer name does not`()
        throws
    {
        var state = state([panel, aw], active: "home", profiles: [alienwareProfile("home")])
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let saved = try #require(state.savedArrangement)
        let pair = SavedArrangement(
            shown: ["Alienware#0": saved.shown["built-in"]!, "Alienware#1": saved.shown["Alienware"]!],
            displays: ["Alienware#0": panel.id, "Alienware#1": aw.id], workspaces: saved.workspaces)
        let longer = SavedArrangement(
            shown: ["Alienware 2": saved.shown["Alienware"]!], displays: ["Alienware 2": aw.id],
            workspaces: saved.workspaces)
        state.savedArrangements["home"]?["Alienware#0,Alienware#1"] = pair
        state.savedArrangements["home"]?["Alienware 2"] = longer

        try change(.renameRule(profile: "home", slot: "alienware", to: "zeta"), in: &state)

        let rekeyed = try #require(state.savedArrangements["home"])
        #expect(rekeyed.keys.sorted() == ["Alienware 2", "built-in,zeta", "zeta#0,zeta#1"])
        #expect(rekeyed["built-in,zeta"]?.shown.keys.sorted() == ["built-in", "zeta"])
        #expect(
            rekeyed["zeta#0,zeta#1"]?.shown == [
                "zeta#0": pair.shown["Alienware#0"]!, "zeta#1": pair.shown["Alienware#1"]!,
            ])
        #expect(rekeyed["zeta#0,zeta#1"]?.displays == ["zeta#0": panel.id, "zeta#1": aw.id])
        #expect(rekeyed["Alienware 2"] == longer)
    }

    @Test
    func `renaming onto the name of a removed rule keeps the renamed slot's saved arrangement, not the stale one`()
        throws
    {
        let home = DisplayProfile(
            name: "home",
            rules: [SlotRule(slot: "Mesa", nameContains: "LG"), SlotRule(slot: "Alienware", nameContains: "AW")])
        var state = state([panel, aw], active: "home", profiles: [home])
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let mine = try #require(state.savedArrangements["home"]?["Alienware,built-in"])
        var stale = mine
        stale.savedAt = Fixtures.savedAt.addingTimeInterval(-3600)
        state.savedArrangements["home"]?["Mesa,built-in"] = stale

        try change(.removeRule(profile: "home", slot: "Mesa"), in: &state)
        try change(.renameRule(profile: "home", slot: "Alienware", to: "Mesa"), in: &state)

        #expect(state.savedArrangements["home"]?["Mesa,built-in"]?.savedAt == mine.savedAt)
        #expect(state.savedArrangements["home"]?.count == 1)
    }

    @Test func `a collision is resolved for the renamed combination whatever the dictionary order`() {
        let stale = SavedArrangement(shown: [:], displays: [:], workspaces: [], savedAt: nil)
        var arrangements: [String: SavedArrangement] = [:]
        for index in 0..<30 {
            let mine = SavedArrangement(
                shown: [:], displays: ["built-in": panel.id, "A\(index)": aw.id],
                workspaces: [], savedAt: Fixtures.savedAt)
            arrangements["A\(index),built-in"] = mine
            arrangements["M\(index),built-in"] = stale
        }
        for index in 0..<30 {
            arrangements = SavedArrangement.renamingSlot("A\(index)", to: "M\(index)", in: arrangements)
        }
        #expect(arrangements.count == 30)
        #expect(arrangements.values.allSatisfy { $0.savedAt == Fixtures.savedAt })
    }

    @Test func `a slot name with a comma keeps its combination's key, whichever slot is renamed`() {
        let comma = SavedArrangement(
            shown: [:], displays: ["Left, Dell": dell.id, "built-in": panel.id],
            workspaces: [], savedAt: Fixtures.savedAt)
        let saved = ["Left, Dell,built-in": comma]

        #expect(SavedArrangement.renamingSlot("Alienware", to: "Mesa", in: saved) == saved)
        let renamed = SavedArrangement.renamingSlot("Left, Dell", to: "Mesa", in: saved)
        #expect(renamed.keys.sorted() == ["Mesa,built-in"])
        #expect(renamed["Mesa,built-in"]?.displays.keys.sorted() == ["Mesa", "built-in"])
    }

    // MARK: The save at a quit

    @Test func `quitting replaces the connected combination's saved arrangement with what a save stores then`() throws {
        var state = state([panel, aw], active: "pessoal", profiles: [pessoal])
        #expect(state.combination == both)
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let before = try #require(state.savedArrangements["pessoal"]?[both])

        // After the save: another workspace on the AW2724HF, the terminal in another zone.
        _ = state.handle(.createWorkspace(name: "Later", display: aw.id))
        _ = state.handle(.putWindowInZone(terminalKey, zone: 2))
        expectInvariantsHold(state)
        let later = Fixtures.savedAt.addingTimeInterval(3_600)
        var saving = state
        _ = saving.handle(.saveArrangement(at: later))
        let expected = try #require(saving.savedArrangements["pessoal"]?[both])
        #expect(expected != before)
        #expect(expected.shown["externo 01"] == state.shownID(on: aw.id))

        _ = state.handle(.quit(at: later))

        expectInvariantsHold(state)
        #expect(state.cleanShutdown)
        #expect(state.savedArrangements == ["pessoal": [both: expected]])
    }

    @Test func `quitting with a combination the active profile has not saved creates no arrangement`() {
        var state = state([panel])
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let saved = state.savedArrangements
        _ = observe([panel, dell], in: &state)
        #expect(state.combination == both)

        _ = state.handle(.quit(at: Fixtures.savedAt.addingTimeInterval(60)))

        #expect(state.cleanShutdown)
        #expect(state.savedArrangements == saved)
        #expect(state.savedArrangements["trabalho"]?[both] == nil)
    }

    @Test func `quitting with no active profile changes no arrangement`() {
        var state = state([panel, dell])
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let saved = state.savedArrangements
        _ = state.handle(.displayProfilesChanged(profiles: profiles, active: nil))
        _ = state.handle(.createWorkspace(name: "Later", display: dell.id))

        _ = state.handle(.quit(at: Fixtures.savedAt.addingTimeInterval(60)))

        #expect(state.cleanShutdown)
        #expect(state.savedArrangements == saved)
    }

    @Test func `quitting with no window on the desk changes no arrangement`() {
        var state = Fixtures.launchedState(displays: [panel, aw])
        _ = state.handle(.displayProfilesChanged(profiles: [pessoal], active: "pessoal"))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let saved = state.savedArrangements
        #expect(saved["pessoal"]?[both] != nil)
        _ = state.handle(.createWorkspace(name: "Later", display: aw.id))

        _ = state.handle(.quit(at: Fixtures.savedAt.addingTimeInterval(60)))

        #expect(state.cleanShutdown)
        #expect(state.savedArrangements == saved)
    }
}
