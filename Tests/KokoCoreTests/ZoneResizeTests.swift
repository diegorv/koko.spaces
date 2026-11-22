import CoreGraphics
import KokoCore
import Testing

struct ZoneResizeTests {
    /// The display the divider moves on, with the displays connected around it.
    struct Desk: Sendable, CustomTestStringConvertible {
        let name: String
        let displays: [Display]
        let display: Display

        var testDescription: String { name }
        var visible: CGRect { display.visibleFrame.rect }

        /// Workspace 1 with Terminal's windows 11, 12… (keys and members 1,
        /// 2…), each at its own free frame on `display`, then `alsoRunning`,
        /// and the given template's zones on `display`, chosen after a click
        /// on its bare desktop made it the focused display.
        func launched(windows count: Int, template: String = "Halves", alsoRunning: [ObservedApp] = []) throws
            -> WorkspaceState
        {
            let windows = (0..<count).map { i in
                Fixtures.window(
                    UInt32(11 + i),
                    Frame(
                        x: visible.minX + 40 + 100 * Double(i), y: visible.minY + 27 + 50 * Double(i), width: 400,
                        height: 300))
            }
            var state = Fixtures.launchedState(
                displays: displays, apps: [Fixtures.app(pid: 501, windows: windows)] + alsoRunning)
            focus(&state)
            let chosen = try #require(BuiltInTemplates.all.first { $0.name == template })
            _ = state.handle(.setBuildMode(true))
            _ = state.handle(.chooseTemplate(chosen, on: display.id))
            _ = state.handle(.setBuildMode(false))
            expectInvariantsHold(state)
            return state
        }

        /// A click on the bare desktop of `display`, which makes it the focused display.
        func focus(_ state: inout WorkspaceState) {
            _ = state.handle(
                .pointer(.down(location: CGPoint(x: visible.maxX - 10, y: visible.maxY - 10), window: nil)))
            #expect(state.focusedDisplay == display.id)
        }

        /// The frame at the fractions `x`, `y`, `w`, `h` of `display`'s visible frame.
        func frame(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Frame {
            Frame(ZoneGeometry.frame(for: FractionRect(x, y, w, h), in: visible))
        }

        func arrangement(_ state: WorkspaceState) throws -> Arrangement {
            try #require(state.shownWorkspace(on: display.id)?.arrangements[state.currentConfiguration])
        }

        func zones(_ state: WorkspaceState) throws -> [Zone] {
            try #require(try arrangement(state).zoneLayout).zones
        }

        func zoneFrame(_ rect: ZoneRect) -> Frame {
            Frame(ZoneGeometry.frame(for: rect.fraction, in: visible))
        }

        /// Drags the window with key `key` by its title bar onto the centre of
        /// zone `index` and drops it there, so it is placed in that zone.
        func snap(_ state: inout WorkspaceState, _ key: Int, toZone index: Int) throws {
            let frame = try ZoneResizeTests.shownFrame(state, key)
            let zone = try zones(state)[index]
            let titleBar = CGPoint(x: frame.x + 20, y: frame.y + 10)
            let cursor = zoneFrame(zone.rect).center
            let dropped = Frame(
                x: frame.x + cursor.x - titleBar.x, y: frame.y + cursor.y - titleBar.y, width: frame.width,
                height: frame.height)
            let listed = Fixtures.listed(UInt32(10 + key), pid: 501, bounds: frame)
            _ = state.handle(.pointer(.down(location: titleBar, window: listed)))
            _ = state.handle(.pointer(.dragged(location: cursor, frame: dropped)))
            _ = state.handle(.pointer(.up(location: cursor, frame: dropped)))
            expectInvariantsHold(state)
            #expect(
                try arrangement(state).placements[MemberID(rawValue: key)] == .zone(id: zone.id, display: display.id))
        }

        /// The layout took `expected` with every zone keeping its id, no placement
        /// changed, and the drop restored exactly the windows `restored` (keys, in
        /// order) to the new frames of their zones, where each is now shown.
        func expectDividerMoved(
            _ state: WorkspaceState, from before: Arrangement, to expected: [ZoneRect], effects: [Effect],
            restored: [(key: Int, zone: Int)], sourceLocation: SourceLocation = #_sourceLocation
        ) throws {
            let after = try arrangement(state)
            let newZones = try zones(state)
            let oldZones = try #require(before.zoneLayout).zones
            #expect(newZones.map(\.id) == oldZones.map(\.id), sourceLocation: sourceLocation)
            #expect(newZones.count == expected.count, sourceLocation: sourceLocation)
            for (zone, rect) in zip(newZones, expected) {
                let isClose =
                    abs(zone.rect.x - rect.x) < 1e-9 && abs(zone.rect.y - rect.y) < 1e-9
                    && abs(zone.rect.w - rect.w) < 1e-9 && abs(zone.rect.h - rect.h) < 1e-9
                #expect(isClose, "zone \(zone.id): got \(zone.rect), expected \(rect)", sourceLocation: sourceLocation)
            }
            #expect(after.placements == before.placements, sourceLocation: sourceLocation)
            #expect(
                effects
                    == restored.map {
                        .restore(
                            window: WindowKey(rawValue: $0.key), binding: ZoneResizeTests.binding($0.key),
                            frame: zoneFrame(newZones[$0.zone].rect))
                    }, sourceLocation: sourceLocation)
            for window in restored {
                let frame = zoneFrame(newZones[window.zone].rect)
                #expect(
                    state.windows[WindowKey(rawValue: window.key)]?.visibility == .shown(frame: frame),
                    sourceLocation: sourceLocation)
                // Grown by a hair: a fraction of 1050 pt can overshoot by rounding.
                #expect(visible.insetBy(dx: -1e-6, dy: -1e-6).contains(frame.rect), sourceLocation: sourceLocation)
            }
            #expect(state.drag == .idle, sourceLocation: sourceLocation)
        }
    }

    static let mainDesk = Desk(name: "main fixture", displays: [Fixtures.mainDisplay], display: Fixtures.mainDisplay)
    static let externalOfA = Desk(
        name: "AW2724HF of arrangement A", displays: Fixtures.arrangementA, display: Fixtures.arrangementA[1])
    static let macBookOfA = Desk(
        name: "MacBook of arrangement A", displays: Fixtures.arrangementA, display: Fixtures.arrangementA[0])
    static let desks = [mainDesk, externalOfA]

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    private static func binding(_ key: Int) -> LiveBinding {
        LiveBinding(pid: 501, processStart: 5_010, windowID: UInt32(10 + key))
    }

    private static func shownFrame(_ state: WorkspaceState, _ key: Int) throws -> Frame {
        let window = try #require(state.windows[WindowKey(rawValue: key)])
        guard case .shown(let frame) = window.visibility else {
            Issue.record("window \(key) is not shown")
            return Frame(x: 0, y: 0, width: 0, height: 0)
        }
        return frame
    }

    /// Resizes the window with key `key` from where it is shown to `frame`,
    /// with ⇧ held before the drop when `shift` is set. The cursor ends one
    /// point inside the dropped frame's bottom-right corner. Returns the drop's effects.
    private func resize(_ state: inout WorkspaceState, _ key: Int, to frame: Frame, shift: Bool = false) throws
        -> [Effect]
    {
        let start = try Self.shownFrame(state, key)
        let listed = Fixtures.listed(UInt32(10 + key), pid: 501, bounds: start)
        let corner = CGPoint(x: frame.x + frame.width - 1, y: frame.y + frame.height - 1)
        _ = state.handle(
            .pointer(.down(location: CGPoint(x: start.x + start.width - 1, y: start.center.y), window: listed)))
        expectInvariantsHold(state)
        _ = state.handle(.pointer(.dragged(location: corner, frame: frame)))
        expectInvariantsHold(state)
        if shift {
            _ = state.handle(.pointer(.shiftChanged(isShiftDown: true)))
            expectInvariantsHold(state)
        }
        let effects = state.handle(.pointer(.up(location: corner, frame: frame)))
        expectInvariantsHold(state)
        return effects
    }

    @Test(arguments: desks)
    func `resizing the middle edge of Halves to 62 percent moves the split and restores both windows`(desk: Desk)
        throws
    {
        var state = try desk.launched(windows: 2)
        try desk.snap(&state, 1, toZone: 0)
        try desk.snap(&state, 2, toZone: 1)
        let before = try desk.arrangement(state)

        let effects = try resize(&state, 1, to: desk.frame(0, 0, 0.62, 1))

        try desk.expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)], effects: effects,
            restored: [(1, 0), (2, 1)])
    }

    @Test
    func
        `a resize in a workspace whose members were placed from the AW2724HF moves the divider and restores both windows`()
        throws
    {
        let desk = Self.mainDesk
        var state = try desk.launched(windows: 2)
        try desk.snap(&state, 1, toZone: 0)
        try desk.snap(&state, 2, toZone: 1)
        let configuration = state.currentConfiguration
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[desk.display.id] })
        let ids = try desk.zones(state).map(\.id)
        for (member, zone) in [(1, 0), (2, 1)] {
            state.workspaces[index].arrangements[configuration]?.placements[MemberID(rawValue: member)] = .zone(
                id: ids[zone], display: Fixtures.externalID)
        }
        expectInvariantsHold(state)
        let before = try desk.arrangement(state)

        let effects = try resize(&state, 1, to: desk.frame(0, 0, 0.62, 1))

        try desk.expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)], effects: effects,
            restored: [(1, 0), (2, 1)])
    }

    @Test(arguments: desks)
    func `a middle edge dropped at 49 percent snaps back to the half and restores the resized window`(desk: Desk)
        throws
    {
        var state = try desk.launched(windows: 2)
        try desk.snap(&state, 1, toZone: 0)
        try desk.snap(&state, 2, toZone: 1)
        let before = try desk.arrangement(state)

        let effects = try resize(&state, 1, to: desk.frame(0, 0, 0.49, 1))

        try desk.expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)], effects: effects,
            restored: [(1, 0)])
    }

    @Test(arguments: desks)
    func `resizing the right edge of the top-left quarter moves only the top row`(desk: Desk) throws {
        var state = try desk.launched(windows: 4, template: "Quarters")
        for key in 1...4 { try desk.snap(&state, key, toZone: key - 1) }
        let before = try desk.arrangement(state)

        let effects = try resize(&state, 1, to: desk.frame(0, 0, 0.62, 0.5))

        try desk.expectDividerMoved(
            state, from: before,
            to: [
                ZoneRect(0, 0, 0.62, 0.5), ZoneRect(0.62, 0, 0.38, 0.5),
                ZoneRect(0, 0.5, 0.5, 0.5), ZoneRect(0.5, 0.5, 0.5, 0.5),
            ], effects: effects, restored: [(1, 0), (2, 1)])
    }

    @Test(arguments: desks)
    func `resizing the right edge of Priority's large zone moves both right zones`(desk: Desk) throws {
        var state = try desk.launched(windows: 3, template: "Priority")
        for key in 1...3 { try desk.snap(&state, key, toZone: key - 1) }
        let before = try desk.arrangement(state)

        let effects = try resize(&state, 1, to: desk.frame(0, 0, 0.7, 1))

        try desk.expectDividerMoved(
            state, from: before,
            to: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 0.5), ZoneRect(0.7, 0.5, 0.3, 0.5)], effects: effects,
            restored: [(1, 0), (2, 1), (3, 2)])
    }

    @Test(arguments: desks)
    func `resizing the top edge of a stacked quarter restores every window in the changed zones`(desk: Desk) throws {
        var state = try desk.launched(windows: 5, template: "Quarters")
        for key in 1...4 { try desk.snap(&state, key, toZone: key - 1) }
        try desk.snap(&state, 5, toZone: 3)
        let before = try desk.arrangement(state)

        let effects = try resize(&state, 4, to: desk.frame(0.5, 0.7, 0.5, 0.3))

        try desk.expectDividerMoved(
            state, from: before,
            to: [
                ZoneRect(0, 0, 0.5, 0.5), ZoneRect(0.5, 0, 0.5, 0.7),
                ZoneRect(0, 0.5, 0.5, 0.5), ZoneRect(0.5, 0.7, 0.5, 0.3),
            ], effects: effects, restored: [(2, 1), (4, 3), (5, 3)])
    }

    @Test(arguments: desks)
    func `a left-alone window in a changed zone is not restored`(desk: Desk) throws {
        var state = try desk.launched(windows: 2)
        try desk.snap(&state, 1, toZone: 0)
        try desk.snap(&state, 2, toZone: 1)
        state.windows[key(2)]?.isLeftAlone = true
        let leftAloneVisibility = state.windows[key(2)]?.visibility
        let before = try desk.arrangement(state)

        let effects = try resize(&state, 1, to: desk.frame(0, 0, 0.62, 1))

        try desk.expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)], effects: effects,
            restored: [(1, 0)])
        #expect(state.windows[key(2)]?.visibility == leftAloneVisibility)
    }

    @Test(arguments: desks)
    func `a corner resize moving two interior edges moves both dividers, the vertical one first`(desk: Desk) throws {
        var state = try desk.launched(windows: 4, template: "Quarters")
        for key in 1...4 { try desk.snap(&state, key, toZone: key - 1) }
        let before = try desk.arrangement(state)

        let effects = try resize(&state, 1, to: desk.frame(0, 0, 0.62, 0.4))

        // Once the top row's divider is at 0.62, the top-left zone's bottom
        // edge overlaps the bottom-right zone's top edge, so the whole middle line moves.
        try desk.expectDividerMoved(
            state, from: before,
            to: [
                ZoneRect(0, 0, 0.62, 0.4), ZoneRect(0.62, 0, 0.38, 0.4),
                ZoneRect(0, 0.4, 0.5, 0.6), ZoneRect(0.5, 0.4, 0.5, 0.6),
            ], effects: effects, restored: [(1, 0), (2, 1), (3, 2), (4, 3)])
    }

    @Test(arguments: desks)
    func `a corner resize moving one interior and one outer edge moves the divider and ignores the outer edge`(
        desk: Desk
    ) throws {
        var state = try desk.launched(windows: 4, template: "Quarters")
        for key in 1...4 { try desk.snap(&state, key, toZone: key - 1) }
        let before = try desk.arrangement(state)

        // The right edge to 62 %, the top edge a tenth of the height down off the menu bar.
        let effects = try resize(&state, 1, to: desk.frame(0, 0.1, 0.62, 0.4))

        try desk.expectDividerMoved(
            state, from: before,
            to: [
                ZoneRect(0, 0, 0.62, 0.5), ZoneRect(0.62, 0, 0.38, 0.5),
                ZoneRect(0, 0.5, 0.5, 0.5), ZoneRect(0.5, 0.5, 0.5, 0.5),
            ], effects: effects, restored: [(1, 0), (2, 1)])
    }

    @Test(arguments: desks)
    func `a resize by an outer edge makes a free placement and leaves the layout as it was`(desk: Desk) throws {
        var state = try desk.launched(windows: 2)
        try desk.snap(&state, 1, toZone: 0)
        try desk.snap(&state, 2, toZone: 1)
        let before = try desk.arrangement(state)
        let resized = desk.frame(0.1, 0, 0.4, 1)

        let effects = try resize(&state, 1, to: resized)

        #expect(effects == [])
        let after = try desk.arrangement(state)
        #expect(after.zoneLayout == before.zoneLayout)
        #expect(after.placements[MemberID(rawValue: 1)] == .free(frame: resized, display: desk.display.id))
        #expect(after.placements[MemberID(rawValue: 2)] == before.placements[MemberID(rawValue: 2)])
        #expect(state.windows[key(1)]?.visibility == .shown(frame: resized))
    }

    @Test(arguments: desks)
    func `a middle-edge resize with shift held makes a free placement and leaves the layout as it was`(desk: Desk)
        throws
    {
        var state = try desk.launched(windows: 2)
        try desk.snap(&state, 1, toZone: 0)
        try desk.snap(&state, 2, toZone: 1)
        let before = try desk.arrangement(state)
        let resized = desk.frame(0, 0, 0.62, 1)

        let effects = try resize(&state, 1, to: resized, shift: true)

        #expect(effects == [])
        let after = try desk.arrangement(state)
        #expect(after.zoneLayout == before.zoneLayout)
        #expect(after.placements[MemberID(rawValue: 1)] == .free(frame: resized, display: desk.display.id))
        #expect(after.placements[MemberID(rawValue: 2)] == before.placements[MemberID(rawValue: 2)])
        #expect(state.windows[key(1)]?.visibility == .shown(frame: resized))
    }

    @Test
    func `another workspace with the same template keeps its layout`() throws {
        let desk = Self.mainDesk
        let main = desk.display.id
        var state = try desk.launched(windows: 2)
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))
        expectInvariantsHold(state)
        try #require(state.desk.shown[main] == WorkspaceID(rawValue: 1))
        let other = try #require(state.workspaces.first { $0.id == WorkspaceID(rawValue: 2) })
        #expect(
            other.arrangements[state.currentConfiguration]?.zoneLayout?.zones.map(\.rect.fraction)
                == BuiltInTemplates.all.first { $0.name == "Halves" }?.zones.map(\.fraction))
        try desk.snap(&state, 1, toZone: 0)
        try desk.snap(&state, 2, toZone: 1)
        let before = try desk.arrangement(state)

        let effects = try resize(&state, 1, to: desk.frame(0, 0, 0.62, 1))

        try desk.expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)], effects: effects,
            restored: [(1, 0), (2, 1)])
        #expect(state.workspaces.first { $0.id == WorkspaceID(rawValue: 2) } == other)
    }

    // MARK: Two displays

    /// The cursor can cross the y=0 seam while an edge is dragged; the
    /// divider still moves on the display of the grabbed window.
    @Test
    func
        `a bottom edge of the AW2724HF's top-left quarter dragged past the seam onto the MacBook moves the AW2724HF's divider only`()
        throws
    {
        let desk = Self.externalOfA
        let macBook = Fixtures.macBookID
        let notes = Fixtures.app(
            pid: 502, bundleID: "com.apple.Notes",
            windows: [Fixtures.window(21, Frame(x: 40, y: 60, width: 600, height: 400))])
        var state = try desk.launched(windows: 4, template: "Quarters", alsoRunning: [notes])
        for key in 1...4 { try desk.snap(&state, key, toZone: key - 1) }
        let before = try desk.arrangement(state)
        let onTheMacBook = try #require(state.shownWorkspace(on: macBook))
        let notesWindow = try #require(state.windows.values.first { $0.binding.windowID == 21 })
        let start = try Self.shownFrame(state, 1)
        let dropped = Frame(x: start.x, y: start.y, width: start.width, height: 1_100)
        try #require(
            Fixtures.arrangementA[0].frame.rect.contains(CGPoint(x: dropped.rect.maxX - 1, y: dropped.rect.maxY - 1)))

        let effects = try resize(&state, 1, to: dropped)

        try desk.expectDividerMoved(
            state, from: before,
            to: [
                ZoneRect(0, 0, 0.5, 0.9), ZoneRect(0.5, 0, 0.5, 0.5),
                ZoneRect(0, 0.9, 0.5, 0.1), ZoneRect(0.5, 0.5, 0.5, 0.5),
            ], effects: effects, restored: [(1, 0), (3, 2)])
        #expect(state.shownWorkspace(on: desk.display.id)?.members.values.contains { $0.window == key(1) } == true)
        #expect(state.shownWorkspace(on: macBook) == onTheMacBook)
        #expect(state.windows[notesWindow.key] == notesWindow)
    }

    @Test
    func
        `a workspace snapped on the MacBook, switched onto the AW2724HF and resized there by an inner edge moves its divider there`()
        throws
    {
        let external = Self.externalOfA
        var state = try Self.macBookOfA.launched(windows: 2)
        try Self.macBookOfA.snap(&state, 1, toZone: 0)
        try Self.macBookOfA.snap(&state, 2, toZone: 1)
        _ = state.handle(.newWorkspace)
        _ = state.handle(.setBuildMode(false))
        external.focus(&state)
        _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))
        expectInvariantsHold(state)
        try #require(state.desk.shown[external.display.id] == WorkspaceID(rawValue: 1))
        let before = try external.arrangement(state)

        let effects = try resize(&state, 1, to: external.frame(0, 0, 0.62, 1))

        try external.expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)], effects: effects,
            restored: [(1, 0), (2, 1)])
    }

    @Test(arguments: desks)
    func `a divider moved by the inner edge of a window in an accordion zone lays its stack out in the new rect`(
        desk: Desk
    ) throws {
        var state = try desk.launched(windows: 3)
        try desk.snap(&state, 1, toZone: 0)
        try desk.snap(&state, 2, toZone: 1)
        try desk.snap(&state, 3, toZone: 1)
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.setAccordion(.vertical, zone: try desk.zones(state)[1].id, on: desk.display.id))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        let start = try Self.shownFrame(state, 2)
        let left = desk.visible.minX + 0.55 * desk.visible.width

        let effects = try resize(
            &state, 2, to: Frame(x: left, y: start.y, width: start.x + start.width - left, height: start.height))

        let zones = try desk.zones(state)
        #expect(abs(zones[1].rect.x - 0.55) < 1e-9)
        #expect(zones[1].accordion == .vertical)
        let stackFrame = { (index: Int) in
            Frame(
                ZoneGeometry.accordionFrame(
                    in: desk.zoneFrame(zones[1].rect).rect, index: index, count: 2, direction: .vertical,
                    padding: 30))
        }
        #expect(
            effects == [
                .restore(window: key(1), binding: Self.binding(1), frame: desk.zoneFrame(zones[0].rect)),
                .restore(window: key(2), binding: Self.binding(2), frame: stackFrame(0)),
                .restore(window: key(3), binding: Self.binding(3), frame: stackFrame(1)),
            ])
        #expect(state.windows[key(3)]?.visibility == .shown(frame: stackFrame(1)))
    }
}
