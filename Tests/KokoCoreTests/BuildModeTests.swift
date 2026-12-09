import CoreGraphics
import KokoCore
import Testing

struct BuildModeTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let main = Fixtures.mainDisplay.id
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    /// Workspace 1 with Terminal's windows 11 and 12 (keys 1 and 2, members
    /// 1 and 2), both at free placements, in the normal view.
    private func launched() -> WorkspaceState {
        let state = Fixtures.launchedState(apps: [
            Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])
        ])
        expectInvariantsHold(state)
        return state
    }

    @Test func `entering build mode sets the building view and moves nothing`() {
        var state = launched()
        var expected = state

        let effects = state.handle(.setBuildMode(true))

        expectInvariantsHold(state)
        #expect(effects == [])
        expected.desk.view = .building
        expected.desk.buildDisplay = main
        #expect(state == expected)
    }

    @Test func `leaving build mode returns to the normal view and moves nothing`() {
        var state = launched()
        let before = state
        _ = state.handle(.setBuildMode(true))

        let effects = state.handle(.setBuildMode(false))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state == before)
    }

    @Test func `the build-mode toggle enters build mode, then leaves it`() {
        var state = launched()

        #expect(state.handle(.toggleBuildMode) == [])
        expectInvariantsHold(state)
        #expect(state.desk.view == .building)

        #expect(state.handle(.toggleBuildMode) == [])
        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
    }

    @Test func `a switch while building ends build mode`() {
        var state = launched()
        _ = state.handle(.newWorkspace)
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)

        _ = state.handle(.switchTo(workspace2))

        expectInvariantsHold(state)
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace2], previous: [Fixtures.mainDisplay.id: workspace1],
                    view: .normal))
    }

    @Test func `a switch to the active workspace while building ends build mode too`() {
        var state = launched()
        _ = state.handle(.setBuildMode(true))

        let effects = state.handle(.switchTo(workspace1))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.desk.view == .normal)
    }

    @Test func `entering build mode during show all parks every window of other workspaces again`() {
        var state = launched()
        _ = state.handle(.newWorkspace)
        // As show all (Issue 20) leaves the desk: workspace 1's windows back on screen.
        state.desk.view = .showingAll
        state.desk.buildDisplay = nil
        state.windows[key(1)]?.visibility = .shown(frame: terminalFrame)
        state.windows[key(2)]?.visibility = .shown(frame: vimFrame)
        expectInvariantsHold(state)

        let effects = state.handle(.setBuildMode(true))

        expectInvariantsHold(state)
        let parkPoint = CGPoint(x: 1511, y: 981)
        #expect(
            effects == [
                .park(window: key(1), binding: terminal11, position: parkPoint),
                .park(window: key(2), binding: terminal12, position: parkPoint),
                .announce("Show all ended"),
            ])
        #expect(
            state.desk
                == Desk(
                    shown: [Fixtures.mainDisplay.id: workspace2], previous: [Fixtures.mainDisplay.id: workspace1],
                    view: .building, buildDisplay: main))
    }

    /// The main display's visible frame split in halves and thirds.
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    private let leftThird = Frame(x: 0, y: 33, width: 504, height: 949)
    private let rightThird = Frame(x: 1_008, y: 33, width: 504, height: 949)

    private func template(_ name: String) throws -> Template {
        try #require(BuiltInTemplates.all.first { $0.name == name })
    }

    /// `launched()` plus an empty workspace 2, back on workspace 1, with
    /// window 11 snapped to the right half of workspace 1's Halves (zones 1
    /// and 2) and window 12 at its free placement.
    private func rightHalfSnapped() throws -> WorkspaceState {
        var state = launched()
        _ = state.handle(.newWorkspace)
        _ = state.handle(.switchTo(workspace1))
        let configuration = state.currentConfiguration
        state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)] = .zone(
            id: ZoneID(rawValue: 2), display: main)
        state.windows[key(1)]?.visibility = .shown(frame: rightHalf)
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        return state
    }

    @Test
    func
        `choosing Thirds over Halves moves a right-half window to the right third and leaves a free window where it is`()
        throws
    {
        var state = try rightHalfSnapped()
        let thirds = try template("Thirds")
        let workspace2Before = state.workspaces[1]
        let configuration = state.currentConfiguration

        let effects = state.handle(.chooseTemplate(thirds, on: main))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key(1), binding: terminal11, frame: rightThird)])
        #expect(
            state.workspaces[0].arrangements[configuration]
                == Arrangement(
                    zoneLayout: ZoneLayout(zones: [
                        Zone(id: ZoneID(rawValue: 5), rect: ZoneRect(0, 0, 1.0 / 3, 1)),
                        Zone(id: ZoneID(rawValue: 6), rect: ZoneRect(1.0 / 3, 0, 1.0 / 3, 1)),
                        Zone(id: ZoneID(rawValue: 7), rect: ZoneRect(2.0 / 3, 0, 1.0 / 3, 1)),
                    ]),
                    placements: [
                        MemberID(rawValue: 1): .zone(id: ZoneID(rawValue: 7), display: main),
                        MemberID(rawValue: 2): .free(frame: vimFrame, display: main),
                    ]))
        #expect(state.windows[key(1)]?.visibility == .shown(frame: rightThird))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: vimFrame))
        #expect(state.workspaces[1] == workspace2Before)
        #expect(try template("Thirds") == thirds)
        #expect(
            thirds.zones == [
                ZoneRect(0, 0, 1.0 / 3, 1), ZoneRect(1.0 / 3, 0, 1.0 / 3, 1), ZoneRect(2.0 / 3, 0, 1.0 / 3, 1),
            ])
    }

    @Test func `a zone that overlaps two new zones equally moves to the first of them`() throws {
        // Full's one zone overlaps each half by exactly half the display.
        var state = try rightHalfSnapped()
        _ = state.handle(.chooseTemplate(try template("Full"), on: main))
        expectInvariantsHold(state)
        let configuration = state.currentConfiguration
        #expect(
            state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)]
                == .zone(id: ZoneID(rawValue: 5), display: main))

        _ = state.handle(.chooseTemplate(try template("Halves"), on: main))

        expectInvariantsHold(state)
        #expect(
            state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)]
                == .zone(id: ZoneID(rawValue: 6), display: main))
    }

    @Test func `a Full window moves to the first third when Thirds is chosen`() throws {
        // Full's one zone overlaps each third by a third of the display, equal within a tolerance.
        var state = try rightHalfSnapped()
        _ = state.handle(.chooseTemplate(try template("Full"), on: main))
        expectInvariantsHold(state)
        let configuration = state.currentConfiguration

        let effects = state.handle(.chooseTemplate(try template("Thirds"), on: main))

        expectInvariantsHold(state)
        #expect(
            state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)]
                == .zone(id: ZoneID(rawValue: 6), display: main))
        #expect(effects == [.restore(window: key(1), binding: terminal11, frame: leftThird)])
    }

    @Test func `a minimized window in a zone gets the new zone and is not restored`() throws {
        var state = try rightHalfSnapped()
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    Fixtures.app(
                        pid: 501,
                        windows: [
                            Fixtures.window(11, rightHalf, isMinimized: true), Fixtures.window(12, vimFrame),
                        ])
                ])))
        expectInvariantsHold(state)
        let configuration = state.currentConfiguration

        let effects = state.handle(.chooseTemplate(try template("Thirds"), on: main))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(
            state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)]
                == .zone(id: ZoneID(rawValue: 7), display: main))
    }

    @Test func `a template with no zones or a display koko has not seen changes nothing`() throws {
        var state = try rightHalfSnapped()
        let before = state
        let unknown = DisplayID(uuid: "00000000-0000-0000-0000-000000000000", index: 0)

        #expect(state.handle(.chooseTemplate(Template(name: "None", zones: []), on: main)) == [])
        expectInvariantsHold(state)
        #expect(state.handle(.chooseTemplate(try template("Thirds"), on: unknown)) == [])
        expectInvariantsHold(state)
        #expect(state == before)
    }

    @Test func `a template with a zone off the unit square or without a positive size changes nothing`() throws {
        var state = try rightHalfSnapped()
        let before = state

        let offScreen = Template(name: "Off screen", zones: [ZoneRect(5, 0, 0.5, 1)])
        #expect(state.handle(.applyTemplate(offScreen, to: state.shownID(on: main))) == [])
        expectInvariantsHold(state)
        #expect(state == before)

        let flat = Template(name: "Flat", zones: [ZoneRect(0, 0, 1, 0)])
        #expect(state.handle(.applyTemplate(flat, to: state.shownID(on: main))) == [])
        expectInvariantsHold(state)
        #expect(state == before)
    }

    /// Arrangement A: the MacBook's workspace holds Terminal's window 11
    /// (key 1) in the right half of its one layout, placed from the
    /// AW2724HF as a switch there leaves it, and is being built.
    private func placedFromTheExternal() throws -> WorkspaceState {
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)])])
        let configuration = state.currentConfiguration
        let zone = try #require(state.workspaces[0].arrangements[configuration]?.zoneLayout?.zones[1])
        state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)] = .zone(
            id: zone.id, display: Fixtures.externalID)
        state.windows[key(1)]?.visibility = .shown(
            frame: Frame(ZoneGeometry.frame(for: zone.rect.fraction, in: Fixtures.arrangementA[0].visibleFrame.rect)))
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        #expect(state.desk.shown[Fixtures.macBookID] == workspace1)
        return state
    }

    @Test
    func
        `choosing Thirds on the MacBook replaces its workspace's one layout and moves a member placed from the AW2724HF to the overlapping zone`()
        throws
    {
        var state = try placedFromTheExternal()
        let thirds = try template("Thirds")
        let configuration = state.currentConfiguration

        let effects = state.handle(.chooseTemplate(thirds, on: Fixtures.macBookID))

        expectInvariantsHold(state)
        let layout = try #require(state.workspaces[0].arrangements[configuration]?.zoneLayout)
        #expect(layout.zones.map(\.rect) == thirds.zones)
        let rightThird = Frame(x: 980, y: 33, width: 490, height: 857)
        #expect(effects == [.restore(window: key(1), binding: terminal11, frame: rightThird)])
        #expect(
            state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)]
                == .zone(id: layout.zones[2].id, display: Fixtures.externalID))
    }

    @Test func `choosing a template on a display other than the build display changes nothing`() throws {
        var state = try placedFromTheExternal()
        let before = state

        #expect(state.handle(.chooseTemplate(try template("Thirds"), on: Fixtures.externalID)) == [])
        expectInvariantsHold(state)
        #expect(state == before)
    }

    @Test func `outside build mode choosing a template changes nothing`() throws {
        var state = try rightHalfSnapped()
        _ = state.handle(.setBuildMode(false))
        let before = state

        #expect(state.handle(.chooseTemplate(try template("Thirds"), on: main)) == [])
        expectInvariantsHold(state)
        #expect(state == before)
    }

    // MARK: applyTemplate, the CLI's template outside build mode

    @Test
    func
        `applyTemplate outside build mode changes the display's zones and moves zoned windows to the overlapping zone`()
        throws
    {
        var state = try rightHalfSnapped()
        _ = state.handle(.setBuildMode(false))
        let thirds = try template("Thirds")
        let configuration = state.currentConfiguration

        let effects = state.handle(.applyTemplate(thirds, to: state.shownID(on: main)))

        expectInvariantsHold(state)
        #expect(effects == [.restore(window: key(1), binding: terminal11, frame: rightThird)])
        let layout = try #require(state.workspaces[0].arrangements[configuration]?.zoneLayout)
        #expect(layout.zones.map(\.rect) == thirds.zones)
        #expect(
            state.workspaces[0].arrangements[configuration]?.placements[MemberID(rawValue: 1)]
                == .zone(id: layout.zones[2].id, display: main))
        #expect(state.windows[key(1)]?.visibility == .shown(frame: rightThird))
        #expect(state.windows[key(2)]?.visibility == .shown(frame: vimFrame))
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
    }

    @Test func `applyTemplate in build mode on that display gives the same state as chooseTemplate`() throws {
        var applied = try rightHalfSnapped()
        var chosen = applied
        let thirds = try template("Thirds")

        let appliedEffects = applied.handle(.applyTemplate(thirds, to: applied.shownID(on: main)))
        let chosenEffects = chosen.handle(.chooseTemplate(thirds, on: main))

        expectInvariantsHold(applied)
        #expect(applied == chosen)
        #expect(appliedEffects == chosenEffects)
        #expect(!appliedEffects.isEmpty)
    }

    @Test func `applyTemplate on fixture A changes only the workspace named`() throws {
        let notesFrame = Frame(x: -142, y: -950, width: 960, height: 630)
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(pid: 501, windows: [Fixtures.window(11, terminalFrame)]),
                Fixtures.app(pid: 603, bundleID: "com.apple.Notes", windows: [Fixtures.window(51, notesFrame)]),
            ])
        for (pid, window) in [(Int32(501), UInt32(11)), (603, 51)] {
            _ = state.handle(.activated(pid: pid, focusedWindow: window))
            _ = state.handle(.putFrontWindowInZone(2))
        }
        expectInvariantsHold(state)
        let notes = try #require(state.windows.values.first { $0.binding.windowID == 51 }).key
        let external = try #require(state.shownWorkspace(on: Fixtures.externalID))
        #expect(
            external.arrangements[state.currentConfiguration]?.placements.values.contains {
                if case .zone = $0 { true } else { false }
            } == true)

        let effects = state.handle(.applyTemplate(try template("Thirds"), to: state.shownID(on: Fixtures.macBookID)))

        expectInvariantsHold(state)
        #expect(state.shownWorkspace(on: Fixtures.externalID) == external)
        #expect(state.activeZones(on: Fixtures.macBookID) == (try template("Thirds")).zones)
        #expect(!effects.isEmpty)
        #expect(
            !effects.contains {
                switch $0 {
                case .restore(let window, _, _), .park(let window, _, _), .focus(let window, _): window == notes
                default: false
                }
            })
    }

    @Test func `applyTemplate during show all changes nothing`() throws {
        var state = try rightHalfSnapped()
        _ = state.handle(.setBuildMode(false))
        _ = state.handle(.showAll)
        #expect(state.desk.view == .showingAll)
        let before = state

        #expect(state.handle(.applyTemplate(try template("Thirds"), to: state.shownID(on: main))) == [])
        expectInvariantsHold(state)
        #expect(state == before)
    }

    @Test func `the active zones and marks of a display are those of its shown workspace`() throws {
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA)
        let configuration = state.currentConfiguration
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[Fixtures.externalID] })
        state.workspaces[index].arrangements[configuration]?.zoneLayout?.zones[1].accordion = .vertical
        let externalRects = try #require(state.workspaces[index].arrangements[configuration]?.zoneLayout).zones.map(
            \.rect)
        let unknown = DisplayID(uuid: "00000000-0000-0000-0000-000000000000", index: 0)

        #expect(state.activeZones(on: Fixtures.externalID) == externalRects)
        #expect(state.activeAccordions(on: Fixtures.externalID) == [TemplateAccordion(zone: 2, direction: .vertical)])
        #expect(state.activeAccordions(on: Fixtures.macBookID) == [])
        #expect(state.activeZones(on: unknown) == nil)
        #expect(state.activeAccordions(on: unknown) == [])
        #expect(state.activeZonesOnBuildDisplay == nil)

        TwoDisplayDesk.focus(Fixtures.externalID, in: &state)
        _ = state.handle(.setBuildMode(true))

        #expect(state.desk.buildDisplay == Fixtures.externalID)
        #expect(state.activeZonesOnBuildDisplay == externalRects)
        #expect(state.activeAccordionsOnBuildDisplay == [TemplateAccordion(zone: 2, direction: .vertical)])
    }

    // MARK: On the focused display

    @Test func `with the focus on the AW2724HF, build mode builds there and the build-mode panel names it`() {
        var state = TwoDisplayDesk.focusedOnTheExternal()

        #expect(state.handle(.toggleBuildMode) == [])

        expectInvariantsHold(state)
        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == Fixtures.externalID)
        #expect(BuildModePanelModel(state)?.display == Fixtures.externalID)
        #expect(BuildModePanelModel(state)?.workspace == workspace2)
    }

    @Test
    func
        `⌃⌥⌘M with the focus on the AW2724HF, then a click on the MacBook and Arrange this workspace, keeps building on the AW2724HF`()
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        _ = state.handle(.toggleBuildMode)
        TwoDisplayDesk.focus(Fixtures.macBookID, in: &state)
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == Fixtures.macBookID)

        #expect(state.handle(.setBuildMode(true)) == [])

        expectInvariantsHold(state)
        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == Fixtures.externalID)
    }

    @Test func `leaving build mode on the AW2724HF clears the build display`() {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        _ = state.handle(.setBuildMode(true))

        _ = state.handle(.setBuildMode(false))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
    }

    /// Workspace 1 is the MacBook's, workspace 2 the AW2724HF's: each
    /// switch re-asserts its own display.
    @Test(arguments: [1, 2])
    func `while building on the AW2724HF only a switch there ends build mode and clears the build display`(
        number: Int
    ) {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        _ = state.handle(.setBuildMode(true))
        let display = number == 1 ? Fixtures.macBookID : Fixtures.externalID

        _ = state.handle(.switchToNumber(number, display: display))

        expectInvariantsHold(state)
        let endsBuildMode = display == Fixtures.externalID
        #expect(state.desk.view == (endsBuildMode ? .normal : .building))
        #expect(state.desk.buildDisplay == (endsBuildMode ? nil : Fixtures.externalID))
    }

    @Test
    func `choosing a template while building on the AW2724HF changes only the layout of the workspace shown there`()
        throws
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        _ = state.handle(.setBuildMode(true))
        let configuration = state.currentConfiguration
        let macBookWorkspace = state.workspaces[0]
        let thirds = try template("Thirds")

        _ = state.handle(.chooseTemplate(thirds, on: Fixtures.externalID))

        expectInvariantsHold(state)
        #expect(state.workspaces[1].arrangements[configuration]?.zoneLayout?.zones.map(\.rect) == thirds.zones)
        #expect(state.workspaces[0] == macBookWorkspace)
        #expect(state.activeZonesOnBuildDisplay == thirds.zones)

        let afterAW = state
        #expect(state.handle(.chooseTemplate(try template("Full"), on: Fixtures.macBookID)) == [])
        #expect(state == afterAW)
    }

    @Test func `a zone member is restored in the build display's visible frame`() throws {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let configuration = state.currentConfiguration
        let layout = try #require(state.workspaces[1].arrangements[configuration]?.zoneLayout)
        let external = Fixtures.arrangementA[1]
        state.workspaces[1].arrangements[configuration]?.placements[MemberID(rawValue: 2)] = .zone(
            id: layout.zones[1].id, display: Fixtures.externalID)
        state.windows[key(2)]?.visibility = .shown(
            frame: Frame(ZoneGeometry.frame(for: layout.zones[1].rect.fraction, in: external.visibleFrame.rect)))
        _ = state.handle(.setBuildMode(true))
        expectInvariantsHold(state)
        let thirds = try template("Thirds")

        let effects = state.handle(.chooseTemplate(thirds, on: Fixtures.externalID))

        expectInvariantsHold(state)
        let rightThird = Frame(ZoneGeometry.frame(for: thirds.zones[2].fraction, in: external.visibleFrame.rect))
        #expect(effects == [.restore(window: key(2), binding: TwoDisplayDesk.notes21, frame: rightThird)])
    }

    @Test func `renaming trims surrounding whitespace and keeps the number`() {
        var state = launched()
        _ = state.handle(.newWorkspace)

        let effects = state.handle(.rename(workspace2, to: "  Code \n"))

        expectInvariantsHold(state)
        #expect(effects == [])
        #expect(state.workspaces.map(\.name) == ["Workspace 1", "Code"])
        #expect(state.workspaces.map(\.number) == [1, 2])
    }

    @Test(arguments: ["", "   ", "\n\t "])
    func `an empty or blank name is refused`(name: String) {
        var state = launched()
        let before = state

        #expect(state.handle(.rename(workspace1, to: name)) == [])
        expectInvariantsHold(state)
        #expect(state == before)
    }

    @Test func `renaming a workspace that does not exist changes nothing`() {
        var state = launched()
        let before = state

        #expect(state.handle(.rename(workspace2, to: "Code")) == [])
        #expect(state == before)
    }

    @Test func `build-mode events before the first launch change nothing`() {
        let template = BuiltInTemplates.all[2]
        let events: [Event] = [
            .setBuildMode(true), .setBuildMode(false), .toggleBuildMode, .chooseTemplate(template, on: main),
            .rename(workspace1, to: "Code"),
        ]
        for event in events {
            var state = WorkspaceState()

            #expect(state.handle(event) == [])
            #expect(state == WorkspaceState())
        }
    }
}
