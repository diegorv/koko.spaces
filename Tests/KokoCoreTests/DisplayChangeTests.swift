import CoreGraphics
import KokoCore
import Testing

struct DisplayChangeTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let freeFrame = Frame(x: 100, y: 100, width: 800, height: 600)
    private let recipesFrame = Frame(x: 700, y: 300, width: 600, height: 400)

    /// A laptop with a 1440×900 visible frame, the main display.
    private let laptop = Display(
        id: Fixtures.mainDisplay.id, frame: Frame(x: 0, y: 0, width: 1440, height: 900),
        visibleFrame: Frame(x: 0, y: 0, width: 1440, height: 900), isMain: true)
    /// An external display with a 2560×1440 visible frame, right of the laptop.
    private let externalBeside = Display(
        id: Fixtures.sideDisplay.id, frame: Frame(x: 1440, y: 0, width: 2560, height: 1440),
        visibleFrame: Frame(x: 1440, y: 0, width: 2560, height: 1440), isMain: false)
    /// The lid closed: the external display alone, now the main display.
    private let externalAlone = Display(
        id: Fixtures.sideDisplay.id, frame: Frame(x: 0, y: 0, width: 2560, height: 1440),
        visibleFrame: Frame(x: 0, y: 0, width: 2560, height: 1440), isMain: true)
    /// One point inside the bottom-right corner of the external display alone.
    private let externalParkPoint = CGPoint(x: 2559, y: 1439)

    private let notesWorkspace = WorkspaceID(rawValue: 3)
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
    private let notes22 = LiveBinding(pid: 502, processStart: 5_020, windowID: 22)

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }
    private func member(_ rawValue: Int) -> MemberID { MemberID(rawValue: rawValue) }

    private func terminal() -> ObservedApp {
        Fixtures.app(
            pid: 501, bundleID: "com.apple.Terminal",
            windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)])
    }

    private func notes() -> ObservedApp {
        Fixtures.app(
            pid: 502, bundleID: "com.apple.Notes",
            windows: [Fixtures.window(21, freeFrame), Fixtures.window(22, recipesFrame)])
    }

    private func observed(_ displays: [Display]) -> Event {
        .observed(Fixtures.observation(displays: displays, apps: [terminal(), notes()]))
    }

    /// `frame` on the laptop's visible frame, mapped proportionally onto the external display's.
    private func onTheExternalDisplay(_ frame: Frame) -> Frame {
        Frame(
            x: frame.x * 2560 / 1440, y: frame.y * 1440 / 900, width: frame.width * 2560 / 1440,
            height: frame.height * 1440 / 900)
    }

    /// Puts `member` of the workspace at `index` in the right half of the main display.
    private func placeInTheRightHalf(_ state: inout WorkspaceState, workspace index: Int, member: MemberID) throws {
        let configuration = state.currentConfiguration
        let zone = try #require(state.workspaces[index].arrangements[configuration]?.zoneLayout).zones[1]
        state.workspaces[index].arrangements[configuration]?.placements[member] = .zone(id: zone.id, display: laptop.id)
    }

    /// The laptop with the external display beside it. Workspace 1, parked,
    /// holds Terminal's windows 11 at its free frame and 12 in the right half
    /// (keys and members 1 and 2). Workspace 2, empty, is the external
    /// display's. Workspace 3, active in the normal view, holds Notes'
    /// windows 21 at its free frame and 22 in the right half (keys and
    /// members 3 and 4).
    private func twoWorkspaces() throws -> WorkspaceState {
        let displays = [laptop, externalBeside]
        var state = Fixtures.launchedState(displays: displays, apps: [terminal()])
        try placeInTheRightHalf(&state, workspace: 0, member: member(2))
        _ = state.handle(.newWorkspace)
        _ = state.handle(observed(displays))
        let index = try #require(state.workspaces.firstIndex { $0.id == notesWorkspace })
        try placeInTheRightHalf(&state, workspace: index, member: member(4))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        #expect(state.desk.shown[laptop.id] == notesWorkspace)
        return state
    }

    @Test
    func
        `the first observation of a new display configuration seeds each workspace's arrangement from its most recently used one`()
        throws
    {
        var state = try twoWorkspaces()
        let before = state
        let previous = before.currentConfiguration
        let layout1 = try #require(before.workspaces[0].arrangements[previous]?.zoneLayout)
        let layout2 = try #require(before.workspaces[2].arrangements[previous]?.zoneLayout)

        _ = state.handle(observed([externalAlone]))

        expectInvariantsHold(state)
        let lidClosed = DisplayConfigurationID(displays: [externalAlone.id])
        #expect(
            state.workspaces[0].arrangements[lidClosed]
                == Arrangement(
                    zoneLayout: layout1,
                    placements: [
                        member(1): .free(frame: onTheExternalDisplay(terminalFrame), display: externalAlone.id),
                        member(2): .zone(id: layout1.zones[1].id, display: externalAlone.id),
                    ]))
        #expect(
            state.workspaces[2].arrangements[lidClosed]
                == Arrangement(
                    zoneLayout: layout2,
                    placements: [
                        member(3): .free(
                            frame: Frame(x: 100.0 * 2560 / 1440, y: 160, width: 800.0 * 2560 / 1440, height: 960),
                            display: externalAlone.id),
                        member(4): .zone(id: layout2.zones[1].id, display: externalAlone.id),
                    ]))
        let stored = before.workspaces.map { $0.arrangements[previous] }
        #expect(state.workspaces.map { $0.arrangements[previous] } == stored)
    }

    @Test func `a new display configuration is seeded from the one used last, not an earlier one`() throws {
        var state = try twoWorkspaces()
        _ = state.handle(observed([laptop]))
        let laptopAlone = DisplayConfigurationID(displays: [laptop.id])
        let movedFrame = Frame(x: 200, y: 100, width: 400, height: 300)
        state.workspaces[2].arrangements[laptopAlone]?.placements[member(3)] = .free(
            frame: movedFrame, display: laptop.id)

        _ = state.handle(observed([externalAlone]))

        expectInvariantsHold(state)
        let lidClosed = DisplayConfigurationID(displays: [externalAlone.id])
        #expect(
            state.workspaces[2].arrangements[lidClosed]?.placements[member(3)]
                == .free(frame: onTheExternalDisplay(movedFrame), display: externalAlone.id))
    }

    @Test
    func
        `coming back to a display configuration seen before uses its stored arrangement and parks the hidden windows on their own display`()
        throws
    {
        var state = try twoWorkspaces()
        let before = state
        let previous = before.currentConfiguration
        _ = state.handle(observed([externalAlone]))
        expectInvariantsHold(state)
        // Moved while the lid is closed: seeding back from here would put
        // Notes' window 21 elsewhere than its stored free frame.
        let lidClosed = DisplayConfigurationID(displays: [externalAlone.id])
        state.workspaces[2].arrangements[lidClosed]?.placements[member(3)] = .free(
            frame: Frame(x: 1000, y: 500, width: 400, height: 300), display: externalAlone.id)

        let effects = state.handle(observed([laptop, externalBeside]))

        expectInvariantsHold(state)
        let stored = before.workspaces.map { $0.arrangements[previous] }
        #expect(state.workspaces.map { $0.arrangements[previous] } == stored)
        // The laptop gets the Notes workspace back. Terminal's windows took
        // the external display as their own when the laptop went away, so
        // they park at its bottom-right corner.
        #expect(state.desk.shown == [laptop.id: notesWorkspace, externalBeside.id: WorkspaceID(rawValue: 2)])
        #expect(
            effects == [
                .restore(window: key(3), binding: notes21, frame: freeFrame),
                .restore(window: key(4), binding: notes22, frame: Frame(x: 720, y: 0, width: 720, height: 900)),
                .park(window: key(1), binding: terminal11, position: CGPoint(x: 3999, y: 1439)),
                .park(window: key(2), binding: terminal12, position: CGPoint(x: 3999, y: 1439)),
            ])
    }

    @Test
    func
        `the lid closing with the external display's workspace empty shows the laptop's there, keeps every membership, parks each other window once and restores that workspace's members`()
        throws
    {
        var state = try twoWorkspaces()
        let before = state

        let effects = state.handle(observed([externalAlone]))

        expectInvariantsHold(state)
        #expect(state.workspaces.map(\.members) == before.workspaces.map(\.members))
        #expect(state.displays == [externalAlone])
        #expect(state.desk.shown == [externalAlone.id: notesWorkspace])
        #expect(state.desk.previous[externalAlone.id] == WorkspaceID(rawValue: 2))
        #expect(state.desk.returning == [laptop.id: notesWorkspace])
        #expect(
            effects == [
                .restore(window: key(3), binding: notes21, frame: onTheExternalDisplay(freeFrame)),
                .restore(window: key(4), binding: notes22, frame: Frame(x: 1280, y: 0, width: 1280, height: 1440)),
                .park(window: key(1), binding: terminal11, position: externalParkPoint),
                .park(window: key(2), binding: terminal12, position: externalParkPoint),
            ])
    }

    @Test
    func
        `free placements and last shown frames on the display that went away are remapped proportionally onto the main display, which every window there takes as its own`()
        throws
    {
        var state = try twoWorkspaces()

        let effects = state.handle(observed([externalAlone]))

        expectInvariantsHold(state)
        #expect(effects.first == .restore(window: key(3), binding: notes21, frame: onTheExternalDisplay(freeFrame)))
        #expect(state.windows[key(1)]?.visibility == .parked(lastShown: onTheExternalDisplay(terminalFrame)))
        #expect(state.windows[key(2)]?.visibility == .parked(lastShown: onTheExternalDisplay(vimFrame)))
        #expect(state.windows.values.allSatisfy { $0.display == externalAlone.id })
    }

    @Test func `a display change during show all ends it and parks the other workspaces' windows again`() throws {
        var state = try twoWorkspaces()
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let effects = state.handle(observed([externalAlone]))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(
            effects.filter { if case .park = $0 { true } else { false } } == [
                .park(window: key(1), binding: terminal11, position: externalParkPoint),
                .park(window: key(2), binding: terminal12, position: externalParkPoint),
            ])
    }

    @Test func `a display change while the left button is down re-asserts the desk once the button is up`() throws {
        var state = try twoWorkspaces()
        let before = state
        var buttonDown = Fixtures.observation(displays: [externalAlone], apps: [terminal(), notes()])
        buttonDown.isLeftMouseDown = true

        let duringTheDrag = state.handle(.observed(buttonDown))
        let stillDown = state.handle(.observed(buttonDown))
        let afterTheDrop = state.handle(observed([externalAlone]))

        expectInvariantsHold(state)
        #expect(duringTheDrag == [])
        #expect(stillDown == [])
        #expect(state.workspaces.map(\.members) == before.workspaces.map(\.members))
        #expect(
            afterTheDrop == [
                .restore(window: key(3), binding: notes21, frame: onTheExternalDisplay(freeFrame)),
                .restore(window: key(4), binding: notes22, frame: Frame(x: 1280, y: 0, width: 1280, height: 1440)),
                .park(window: key(1), binding: terminal11, position: externalParkPoint),
                .park(window: key(2), binding: terminal12, position: externalParkPoint),
            ])
    }

    @Test
    func
        `another display made main with the same displays connected switches nothing and keeps each workspace's zone layout and zone placements`()
        throws
    {
        var state = try twoWorkspaces()
        let configuration = state.currentConfiguration
        let layout2 = try #require(state.workspaces[2].arrangements[configuration]?.zoneLayout)
        let externalMain = Display(
            id: externalBeside.id, frame: Frame(x: 0, y: 0, width: 2560, height: 1440),
            visibleFrame: Frame(x: 0, y: 0, width: 2560, height: 1440), isMain: true)
        let laptopLeft = Display(
            id: laptop.id, frame: Frame(x: -1440, y: 0, width: 1440, height: 900),
            visibleFrame: Frame(x: -1440, y: 0, width: 1440, height: 900), isMain: false)

        let desk = state.desk
        let layouts = state.workspaces.map { $0.arrangements[configuration]?.zoneLayout }

        let effects = state.handle(observed([externalMain, laptopLeft]))

        expectInvariantsHold(state)
        #expect(state.currentConfiguration == configuration)
        #expect(state.desk == desk)
        #expect(layouts.allSatisfy { $0 != nil })
        #expect(state.workspaces.map { $0.arrangements[configuration]?.zoneLayout } == layouts)
        #expect(
            state.workspaces[2].arrangements[configuration]?.placements[member(4)]
                == .zone(id: layout2.zones[1].id, display: laptop.id))
        // The laptop, still showing the Notes workspace, is now left of the external display.
        #expect(
            effects.contains(
                .restore(window: key(4), binding: notes22, frame: Frame(x: -720, y: 0, width: 720, height: 900))))
    }

    @Test
    func
        `a divider moved on the AW2724HF in arrangement A is kept in the lid-closed layout seeded from it and in arrangement A's after the lid opens`()
        throws
    {
        let external = Fixtures.arrangementA[1]
        let terminal = Fixtures.app(
            pid: 501,
            windows: [
                Fixtures.window(11, Frame(x: -142, y: -950, width: 600, height: 400)),
                Fixtures.window(12, Frame(x: 300, y: -900, width: 600, height: 400)),
            ])
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: [terminal])
        let arrangementA = state.currentConfiguration
        let workspace = try #require(state.desk.shown[external.id])
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace })
        let zones = try #require(state.workspaces[index].arrangements[arrangementA]?.zoneLayout).zones
        for (window, zone) in [(1, zones[0]), (2, zones[1])] {
            let member = try #require(state.workspaces[index].members.values.first { $0.window == key(window) }?.id)
            state.workspaces[index].arrangements[arrangementA]?.placements[member] = .zone(
                id: zone.id, display: external.id)
            state.windows[key(window)]?.visibility = .shown(
                frame: Frame(ZoneGeometry.frame(for: zone.rect.fraction, in: external.visibleFrame.rect)))
        }
        expectInvariantsHold(state)
        let start = Frame(x: -242, y: -1050, width: 960, height: 1050)
        let resized = Frame(x: -242, y: -1050, width: 0.62 * 1920, height: 1050)
        let edge = CGPoint(x: resized.x + resized.width - 1, y: -500)
        _ = state.handle(
            .pointer(.down(location: CGPoint(x: 717, y: -500), window: Fixtures.listed(11, pid: 501, bounds: start))))
        _ = state.handle(.pointer(.dragged(location: edge, frame: resized)))
        _ = state.handle(.pointer(.up(location: edge, frame: resized)))
        expectInvariantsHold(state)
        let moved = try #require(state.workspaces[index].arrangements[arrangementA]?.zoneLayout)
        #expect(abs(moved.zones[0].rect.w - 0.62) < 1e-9)
        let splitOnLidClosed = Frame(x: 0, y: 30, width: 0.62 * 1920, height: 1050)

        let closing = state.handle(.observed(Fixtures.observation(displays: Fixtures.lidClosed, apps: [terminal])))

        expectInvariantsHold(state)
        let lidClosed = DisplayConfigurationID(displays: [external.id])
        #expect(state.currentConfiguration == lidClosed)
        #expect(state.desk.shown[external.id] == workspace)
        #expect(state.workspaces[index].arrangements[lidClosed]?.zoneLayout == moved)
        #expect(closing.contains(.restore(window: key(1), binding: terminal11, frame: splitOnLidClosed)))

        let opening = state.handle(.observed(Fixtures.observation(displays: Fixtures.arrangementA, apps: [terminal])))

        expectInvariantsHold(state)
        #expect(state.currentConfiguration == arrangementA)
        #expect(state.desk.shown[external.id] == workspace)
        #expect(state.workspaces[index].arrangements[arrangementA]?.zoneLayout == moved)
        #expect(
            opening.contains(
                .restore(
                    window: key(1), binding: terminal11,
                    frame: Frame(ZoneGeometry.frame(for: moved.zones[0].rect.fraction, in: external.visibleFrame.rect)))
            ))
    }

    // MARK: Variants

    /// Every variant of every workspace has an arrangement for the current configuration.
    private func expectEveryVariantArranged(_ state: WorkspaceState, sourceLocation: SourceLocation = #_sourceLocation)
    {
        for workspace in state.workspaces {
            for variant in workspace.variants {
                #expect(
                    variant.arrangements[state.currentConfiguration] != nil, "\(workspace.id) \(variant.name)",
                    sourceLocation: sourceLocation)
            }
        }
    }

    private func zoneRects(
        _ state: WorkspaceState, workspace: Int, variant: Int, _ configuration: DisplayConfigurationID
    )
        -> [ZoneRect]?
    {
        state.workspaces[workspace].variants[variant].arrangements[configuration]?.zoneLayout?.zones.map(\.rect)
    }

    @Test func `unplugging the AW2724HF and plugging it back keeps each variant's own layout per configuration`()
        throws
    {
        let macBook = TwoDisplayDesk.macBook
        var state = TwoDisplayDesk.launched()
        let arrangementA = state.currentConfiguration
        let macBookAlone = DisplayConfigurationID(displays: [macBook.id])
        let template = { (name: String) in try #require(BuiltInTemplates.all.first { $0.name == name }) }
        for event: Event in [
            .setBuildMode(true), .addVariant(named: "stacked", on: macBook.id),
            .chooseTemplate(try template("Full"), on: macBook.id), .setBuildMode(false),
        ] {
            _ = state.handle(event)
        }
        expectInvariantsHold(state)

        _ = state.handle(.observed(Fixtures.observation(displays: [macBook], apps: TwoDisplayDesk.apps)))
        expectInvariantsHold(state)
        expectEveryVariantArranged(state)
        #expect(zoneRects(state, workspace: 0, variant: 1, macBookAlone) == [ZoneRect(0, 0, 1, 1)])
        #expect(
            zoneRects(state, workspace: 0, variant: 0, macBookAlone) == [
                ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1),
            ])
        for event: Event in [
            .setBuildMode(true), .chooseTemplate(try template("Thirds"), on: macBook.id), .setBuildMode(false),
        ] {
            _ = state.handle(event)
        }

        _ = state.handle(.observed(twoDisplayObservation(Fixtures.arrangementA)))

        expectInvariantsHold(state)
        expectEveryVariantArranged(state)
        #expect(state.currentConfiguration == arrangementA)
        #expect(zoneRects(state, workspace: 0, variant: 1, arrangementA) == [ZoneRect(0, 0, 1, 1)])
        #expect(zoneRects(state, workspace: 0, variant: 1, macBookAlone)?.count == 3)
        #expect(
            zoneRects(state, workspace: 0, variant: 0, arrangementA) == [
                ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1),
            ])
        #expect(
            zoneRects(state, workspace: 0, variant: 0, macBookAlone) == [
                ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1),
            ])
    }

    @Test
    func
        `a variant added with the AW2724HF connected gets a layout for the MacBook alone, seeded from arrangement A's`()
        throws
    {
        let external = TwoDisplayDesk.external
        var state = TwoDisplayDesk.focusedOnTheExternal()
        let arrangementA = state.currentConfiguration
        let thirds = try #require(BuiltInTemplates.all.first { $0.name == "Thirds" })
        for event: Event in [
            .setBuildMode(true), .addVariant(named: "thirds", on: external.id),
            .chooseTemplate(thirds, on: external.id),
            .setBuildMode(false),
        ] {
            _ = state.handle(event)
        }
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[external.id] })
        expectInvariantsHold(state)

        _ = state.handle(.observed(Fixtures.observation(displays: [TwoDisplayDesk.macBook], apps: TwoDisplayDesk.apps)))

        expectInvariantsHold(state)
        expectEveryVariantArranged(state)
        let macBookAlone = DisplayConfigurationID(displays: [TwoDisplayDesk.macBook.id])
        for variant in 0..<2 {
            let layouts = state.workspaces[index].variants[variant].arrangements
            #expect(layouts[macBookAlone]?.zoneLayout == layouts[arrangementA]?.zoneLayout)
        }
        #expect(zoneRects(state, workspace: index, variant: 1, macBookAlone) == thirds.zones)
    }

    // MARK: Build mode on the build display

    /// An observation of the two-display desk's apps, where they were, on `displays`.
    private func twoDisplayObservation(_ displays: [Display], isLeftMouseDown: Bool = false) -> Observation {
        var observation = Fixtures.observation(displays: displays, apps: TwoDisplayDesk.apps)
        observation.isLeftMouseDown = isLeftMouseDown
        return observation
    }

    @Test(arguments: [false, true])
    func `unplugging the build display ends build mode and closes the name prompt, the button down or not`(
        isLeftMouseDown: Bool
    ) {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        let created = WorkspaceID(rawValue: 3)

        _ = state.handle(.observed(twoDisplayObservation([TwoDisplayDesk.macBook], isLeftMouseDown: isLeftMouseDown)))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
        #expect(state.namePrompt == nil)
        #expect(state.workspaces.contains { $0.id == created })

        _ = state.handle(.observed(twoDisplayObservation([TwoDisplayDesk.macBook])))

        expectInvariantsHold(state)
        #expect(state.desk.view == .normal)
    }

    @Test func `closing the lid while building on the AW2724HF keeps building there`() {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        _ = state.handle(.setBuildMode(true))

        _ = state.handle(.observed(twoDisplayObservation(Fixtures.lidClosed)))

        expectInvariantsHold(state)
        #expect(state.desk.view == .building)
        #expect(state.desk.buildDisplay == Fixtures.externalID)
        #expect(state.desk.shown == [Fixtures.externalID: WorkspaceID(rawValue: 2)])
    }

    @Test
    func
        `closing the lid after ⌃⌥⌘N on the AW2724HF hands it the MacBook's workspace and ends build mode, keeping the new workspace`()
    {
        var state = TwoDisplayDesk.focusedOnTheExternal()
        _ = state.handle(.newWorkspace)
        let created = WorkspaceID(rawValue: 3)

        _ = state.handle(.observed(twoDisplayObservation(Fixtures.lidClosed)))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [Fixtures.externalID: WorkspaceID(rawValue: 1)])
        #expect(state.desk.previous[Fixtures.externalID] == created)
        #expect(state.desk.view == .normal)
        #expect(state.desk.buildDisplay == nil)
        #expect(state.namePrompt == nil)
        #expect(state.workspaces.contains { $0.id == created })
    }
}
