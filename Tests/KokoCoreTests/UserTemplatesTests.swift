import KokoCore
import Testing

/// Saving the active workspace's zones as your own template, renaming and
/// overwriting it, and applying it.
struct UserTemplatesTests {
    private let main = Fixtures.mainDisplay.id
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    /// A 70 / 30 split with the right column cut in two, as a drag of the dividers leaves it.
    private let wide = [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 0.4), ZoneRect(0.7, 0.4, 0.3, 0.6)]

    /// Workspace 1 with `zones` on `display`, being built, and Terminal's
    /// window 11 (key 1, member 1) snapped to the first zone.
    private func building(
        on display: Display = Fixtures.mainDisplay, zones: [ZoneRect]? = nil
    ) -> WorkspaceState {
        var state = Fixtures.launchedState(
            displays: [display], apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)])])
        let configuration = state.currentConfiguration
        if let zones {
            state.workspaces[0].arrangements[configuration]?.zoneLayout = ZoneLayout(
                zones: zones.enumerated().map { Zone(id: ZoneID(rawValue: 100 + $0.offset), rect: $0.element) })
        }
        let first = state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones.first
        if let first {
            state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)] = .zone(
                id: first.id, display: display.id)
            state.windows[WindowKey(rawValue: 1)]?.visibility = .shown(
                frame: Frame(ZoneGeometry.frame(for: first.rect.fraction, in: display.visibleFrame.rect)))
        }
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        return state
    }

    @Test func `the active workspace's zones on the main display are saved as the fractions they are`() {
        let state = building(zones: wide)
        var settings = UserSettings()

        #expect(state.activeZonesOnBuildDisplay == wide)
        let saved = settings.saveTemplate(named: "Wide", zones: state.activeZonesOnBuildDisplay ?? [])

        #expect(saved)
        #expect(settings.templates == [Template(name: "Wide", zones: wide)])
        #expect(WorkspaceState().activeZonesOnBuildDisplay == nil)
    }

    @Test func `applying a saved template on a display of another size gives the same layout there`() throws {
        var settings = UserSettings()
        let saved = settings.saveTemplate(
            named: "Wide", zones: try #require(building(zones: wide).activeZonesOnBuildDisplay))
        #expect(saved)
        let large = Display(
            id: DisplayID(uuid: "5B3E2A10-7C4D-4E8F-9A1B-2C3D4E5F6A7B", index: 0),
            frame: Frame(x: 0, y: 0, width: 2560, height: 1440),
            visibleFrame: Frame(x: 0, y: 25, width: 2560, height: 1415), isMain: true)
        var state = building(on: large)

        let effects = state.handle(.chooseTemplate(try #require(settings.templates.first), on: large.id))

        expectInvariantsHold(state)
        #expect(state.activeZonesOnBuildDisplay == wide)
        let leftColumn = Frame(x: 0, y: 25, width: 1792, height: 1415)
        #expect(effects == [.restore(window: WindowKey(rawValue: 1), binding: terminal11, frame: leftColumn)])
        #expect(state.windows[WindowKey(rawValue: 1)]?.visibility == .shown(frame: leftColumn))
    }

    @Test
    func
        `saving while building on the AW2724HF keeps its zones, and choosing the template while building on the MacBook gives the same layout there`()
        throws
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        _ = state.handle(.setBuildMode(true))
        let configuration = state.currentConfiguration
        state.workspaces[1].arrangements[configuration]?.zoneLayout = ZoneLayout(
            zones: wide.enumerated().map { Zone(id: ZoneID(rawValue: 100 + $0.offset), rect: $0.element) })
        expectInvariantsHold(state)
        #expect(state.activeZonesOnBuildDisplay == wide)
        var settings = UserSettings()
        let saved = settings.saveTemplate(named: "Wide", zones: state.activeZonesOnBuildDisplay ?? [])
        #expect(saved)
        #expect(settings.templates == [Template(name: "Wide", zones: wide)])

        _ = state.handle(.setBuildMode(false))
        TwoDisplayDesk.focus(Fixtures.macBookID, in: &state)
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.chooseTemplate(try #require(settings.templates.first), on: Fixtures.macBookID))

        expectInvariantsHold(state)
        #expect(state.desk.buildDisplay == Fixtures.macBookID)
        #expect(state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones.map(\.rect) == wide)
        #expect(state.activeZonesOnBuildDisplay == wide)
    }

    @Test func `the name loses its surrounding whitespace and each template is kept after the ones before it`() {
        var settings = UserSettings()

        let first = settings.saveTemplate(named: "  Wide\n", zones: wide)
        let second = settings.saveTemplate(named: "Two", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)])

        #expect(first && second)

        #expect(settings.templates.map(\.name) == ["Wide", "Two"])
    }

    @Test(arguments: [
        ("", TemplateNameRefusal.blank), (" \n ", .blank), ("Halves", .taken), (" priority ", .taken),
        ("Wide", .taken), ("WIDE", .taken),
    ])
    func `a blank name or one a template already has, ignoring case, is refused`(
        name: String, refusal: TemplateNameRefusal
    ) {
        var settings = UserSettings(templates: [Template(name: "Wide", zones: wide)])
        let before = settings

        #expect(settings.refusal(forTemplateName: name) == refusal)
        let saved = settings.saveTemplate(named: name, zones: wide)

        #expect(!saved)
        #expect(settings == before)
    }

    @Test func `a free name is not refused, and a layout with no zones is not saved`() {
        var settings = UserSettings()

        #expect(settings.refusal(forTemplateName: "Wide") == nil)
        let saved = settings.saveTemplate(named: "Wide", zones: [])

        #expect(!saved)
        #expect(settings.templates == [])
    }

    @Test func `saving a layout with zone 2 vertical keeps the mark, overwriting replaces it and renaming keeps it`()
        throws
    {
        var state = building(zones: wide)
        let zone2 = try #require(state.workspaces[0].arrangements[state.currentConfiguration]?.zoneLayout).zones[1]
        _ = state.handle(.setAccordion(.vertical, zone: zone2.id, on: main))
        expectInvariantsHold(state)
        var settings = UserSettings()
        let vertical = [TemplateAccordion(zone: 2, direction: .vertical)]

        #expect(state.activeAccordionsOnBuildDisplay == vertical)
        let saved = settings.saveTemplate(
            named: "Code stack", zones: state.activeZonesOnBuildDisplay ?? [],
            accordions: state.activeAccordionsOnBuildDisplay)
        #expect(saved)
        #expect(settings.templates == [Template(name: "Code stack", zones: wide, accordions: vertical)])

        let horizontal = [TemplateAccordion(zone: 3, direction: .horizontal)]
        let overwritten = settings.overwriteTemplate(named: "code stack", with: wide, accordions: horizontal)
        #expect(overwritten)
        #expect(settings.templates == [Template(name: "Code stack", zones: wide, accordions: horizontal)])
        let unmarked = settings.overwriteTemplate(named: "Code stack", with: wide)
        #expect(unmarked)
        #expect(settings.templates == [Template(name: "Code stack", zones: wide)])

        _ = settings.overwriteTemplate(named: "Code stack", with: wide, accordions: vertical)
        let renamed = settings.renameTemplate(named: "Code stack", to: "Stack")
        #expect(renamed)
        #expect(settings.templates == [Template(name: "Stack", zones: wide, accordions: vertical)])
        #expect(WorkspaceState().activeAccordionsOnBuildDisplay == [])
    }

    /// A template of yours named Two: two halves.
    private var two: Template { Template(name: "Two", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)]) }

    @Test func `renaming keeps the zones and the place, and the new name loses its surrounding whitespace`() {
        var settings = UserSettings(templates: [Template(name: "Wide", zones: wide), two])

        let renamed = settings.renameTemplate(named: "wide", to: "  Wider\n")

        #expect(renamed)
        #expect(settings.templates == [Template(name: "Wider", zones: wide), two])
    }

    @Test func `a template may be renamed to its own name in another case`() {
        var settings = UserSettings(templates: [Template(name: "Wide", zones: wide)])

        #expect(settings.refusal(forTemplateName: "WIDE", renaming: "Wide") == nil)
        let renamed = settings.renameTemplate(named: "Wide", to: "WIDE")

        #expect(renamed)
        #expect(settings.templates == [Template(name: "WIDE", zones: wide)])
    }

    @Test(arguments: [
        ("", TemplateNameRefusal.blank), (" \n ", .blank), ("Halves", .taken), ("two", .taken), (" TWO ", .taken),
    ])
    func `renaming to a blank name or one another template has is refused`(name: String, refusal: TemplateNameRefusal) {
        var settings = UserSettings(templates: [Template(name: "Wide", zones: wide), two])
        let before = settings

        #expect(settings.refusal(forTemplateName: name, renaming: "Wide") == refusal)
        let renamed = settings.renameTemplate(named: "Wide", to: name)

        #expect(!renamed)
        #expect(settings == before)
    }

    @Test func `overwriting replaces the zones and keeps the name and the place`() {
        var settings = UserSettings(templates: [Template(name: "Wide", zones: wide), two])
        let tall = [ZoneRect(0, 0, 1, 0.5), ZoneRect(0, 0.5, 1, 0.5)]

        let overwritten = settings.overwriteTemplate(named: "WIDE", with: tall)

        #expect(overwritten)
        #expect(settings.templates == [Template(name: "Wide", zones: tall), two])
    }

    @Test(arguments: ["Halves", "full", "Priority", "Nope"])
    func `a built-in template, or a name none of yours has, is never renamed or overwritten`(name: String) {
        var settings = UserSettings(templates: [Template(name: "Wide", zones: wide)])
        let before = settings

        let renamed = settings.renameTemplate(named: name, to: "Mine")
        let overwritten = settings.overwriteTemplate(named: name, with: two.zones)

        #expect(!renamed && !overwritten)
        #expect(settings == before)
    }

    @Test func `a template is not overwritten with no zones`() {
        var settings = UserSettings(templates: [Template(name: "Wide", zones: wide)])
        let before = settings

        let overwritten = settings.overwriteTemplate(named: "Wide", with: [])

        #expect(!overwritten)
        #expect(settings == before)
    }
}
