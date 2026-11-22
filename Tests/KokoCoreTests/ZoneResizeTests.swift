import CoreGraphics
import KokoCore
import Testing

struct ZoneResizeTests {
    private let main = Fixtures.mainDisplay.id
    private let visible = Fixtures.mainDisplay.visibleFrame.rect

    /// Workspace 1 with Terminal's windows 11, 12… (keys and members 1, 2…),
    /// each at its own free frame, and the given template's zones on the main display.
    private func launched(windows count: Int, template: String = "Halves") throws -> WorkspaceState {
        let windows = (0..<count).map { i in
            Fixtures.window(
                UInt32(11 + i), Frame(x: 40 + 100 * Double(i), y: 60 + 50 * Double(i), width: 400, height: 300))
        }
        var state = Fixtures.launchedState(apps: [Fixtures.app(pid: 501, windows: windows)])
        let chosen = try #require(BuiltInTemplates.all.first { $0.name == template })
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(.chooseTemplate(chosen, on: main))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        return state
    }

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    private func binding(_ key: Int) -> LiveBinding {
        LiveBinding(pid: 501, processStart: 5_010, windowID: UInt32(10 + key))
    }

    private func arrangement(_ state: WorkspaceState) throws -> Arrangement {
        try #require(state.shownWorkspace(on: main)?.arrangements[state.currentConfiguration])
    }

    private func zones(_ state: WorkspaceState) throws -> [Zone] {
        try #require(try arrangement(state).zoneLayout).zones
    }

    private func shownFrame(_ state: WorkspaceState, _ key: Int) throws -> Frame {
        let window = try #require(state.windows[self.key(key)])
        guard case .shown(let frame) = window.visibility else {
            Issue.record("window \(key) is not shown")
            return Frame(x: 0, y: 0, width: 0, height: 0)
        }
        return frame
    }

    private func zoneFrame(_ rect: ZoneRect) -> Frame {
        Frame(ZoneGeometry.frame(for: rect.fraction, in: visible))
    }

    /// Drags the window with key `key` by its title bar onto the centre of
    /// zone `index` and drops it there, so it is placed in that zone.
    private func snap(_ state: inout WorkspaceState, _ key: Int, toZone index: Int) throws {
        let frame = try shownFrame(state, key)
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
        #expect(try arrangement(state).placements[MemberID(rawValue: key)] == .zone(id: zone.id, display: main))
    }

    /// Resizes the window with key `key` from where it is shown to `frame`,
    /// with ⇧ held before the drop when `shift` is set. Returns the drop's effects.
    private func resize(_ state: inout WorkspaceState, _ key: Int, to frame: Frame, shift: Bool = false) throws
        -> [Effect]
    {
        let start = try shownFrame(state, key)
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

    /// The layout took `expected` with every zone keeping its id, no placement
    /// changed, and the drop restored exactly the windows `restored` (keys, in
    /// order) to the new frames of their zones, where each is now shown.
    private func expectDividerMoved(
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
                    .restore(window: key($0.key), binding: binding($0.key), frame: zoneFrame(newZones[$0.zone].rect))
                }, sourceLocation: sourceLocation)
        for window in restored {
            #expect(
                state.windows[key(window.key)]?.visibility == .shown(frame: zoneFrame(newZones[window.zone].rect)),
                sourceLocation: sourceLocation)
        }
        #expect(state.drag == .idle, sourceLocation: sourceLocation)
    }

    @Test
    func `resizing the middle edge of Halves to 62 percent moves the split and restores both windows`() throws {
        var state = try launched(windows: 2)
        try snap(&state, 1, toZone: 0)
        try snap(&state, 2, toZone: 1)
        let before = try arrangement(state)

        let effects = try resize(&state, 1, to: Frame(x: 0, y: 33, width: 0.62 * 1512, height: 949))

        try expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)], effects: effects,
            restored: [(1, 0), (2, 1)])
    }

    @Test
    func
        `a resize in a workspace whose members were placed from the AW2724HF moves the divider and restores both windows`()
        throws
    {
        var state = try launched(windows: 2)
        try snap(&state, 1, toZone: 0)
        try snap(&state, 2, toZone: 1)
        let configuration = state.currentConfiguration
        let index = try #require(state.workspaces.firstIndex { $0.id == state.desk.shown[main] })
        let ids = try zones(state).map(\.id)
        for (member, zone) in [(1, 0), (2, 1)] {
            state.workspaces[index].arrangements[configuration]?.placements[MemberID(rawValue: member)] = .zone(
                id: ids[zone], display: Fixtures.externalID)
        }
        expectInvariantsHold(state)
        let before = try arrangement(state)

        let effects = try resize(&state, 1, to: Frame(x: 0, y: 33, width: 0.62 * 1512, height: 949))

        try expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)], effects: effects,
            restored: [(1, 0), (2, 1)])
    }

    @Test
    func `a middle edge dropped at 49 percent snaps back to the half and restores the resized window`() throws {
        var state = try launched(windows: 2)
        try snap(&state, 1, toZone: 0)
        try snap(&state, 2, toZone: 1)
        let before = try arrangement(state)

        let effects = try resize(&state, 1, to: Frame(x: 0, y: 33, width: 0.49 * 1512, height: 949))

        try expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)], effects: effects,
            restored: [(1, 0)])
    }

    @Test
    func `resizing the right edge of the top-left quarter moves only the top row`() throws {
        var state = try launched(windows: 4, template: "Quarters")
        for key in 1...4 { try snap(&state, key, toZone: key - 1) }
        let before = try arrangement(state)

        let effects = try resize(&state, 1, to: Frame(x: 0, y: 33, width: 0.62 * 1512, height: 474.5))

        try expectDividerMoved(
            state, from: before,
            to: [
                ZoneRect(0, 0, 0.62, 0.5), ZoneRect(0.62, 0, 0.38, 0.5),
                ZoneRect(0, 0.5, 0.5, 0.5), ZoneRect(0.5, 0.5, 0.5, 0.5),
            ], effects: effects, restored: [(1, 0), (2, 1)])
    }

    @Test
    func `resizing the right edge of Priority's large zone moves both right zones`() throws {
        var state = try launched(windows: 3, template: "Priority")
        for key in 1...3 { try snap(&state, key, toZone: key - 1) }
        let before = try arrangement(state)

        let effects = try resize(&state, 1, to: Frame(x: 0, y: 33, width: 0.7 * 1512, height: 949))

        try expectDividerMoved(
            state, from: before,
            to: [ZoneRect(0, 0, 0.7, 1), ZoneRect(0.7, 0, 0.3, 0.5), ZoneRect(0.7, 0.5, 0.3, 0.5)], effects: effects,
            restored: [(1, 0), (2, 1), (3, 2)])
    }

    @Test
    func `resizing the top edge of a stacked quarter restores every window in the changed zones`() throws {
        var state = try launched(windows: 5, template: "Quarters")
        for key in 1...4 { try snap(&state, key, toZone: key - 1) }
        try snap(&state, 5, toZone: 3)
        let before = try arrangement(state)

        let effects = try resize(
            &state, 4, to: Frame(x: 756, y: 33 + 0.7 * 949, width: 756, height: 0.3 * 949))

        try expectDividerMoved(
            state, from: before,
            to: [
                ZoneRect(0, 0, 0.5, 0.5), ZoneRect(0.5, 0, 0.5, 0.7),
                ZoneRect(0, 0.5, 0.5, 0.5), ZoneRect(0.5, 0.7, 0.5, 0.3),
            ], effects: effects, restored: [(2, 1), (4, 3), (5, 3)])
    }

    @Test
    func `a left-alone window in a changed zone is not restored`() throws {
        var state = try launched(windows: 2)
        try snap(&state, 1, toZone: 0)
        try snap(&state, 2, toZone: 1)
        state.windows[key(2)]?.isLeftAlone = true
        let leftAloneVisibility = state.windows[key(2)]?.visibility
        let before = try arrangement(state)

        let effects = try resize(&state, 1, to: Frame(x: 0, y: 33, width: 0.62 * 1512, height: 949))

        try expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)], effects: effects,
            restored: [(1, 0)])
        #expect(state.windows[key(2)]?.visibility == leftAloneVisibility)
    }

    @Test
    func `a corner resize moving two interior edges moves both dividers, the vertical one first`() throws {
        var state = try launched(windows: 4, template: "Quarters")
        for key in 1...4 { try snap(&state, key, toZone: key - 1) }
        let before = try arrangement(state)

        let effects = try resize(&state, 1, to: Frame(x: 0, y: 33, width: 0.62 * 1512, height: 0.4 * 949))

        // Once the top row's divider is at 0.62, the top-left zone's bottom
        // edge overlaps the bottom-right zone's top edge, so the whole middle line moves.
        try expectDividerMoved(
            state, from: before,
            to: [
                ZoneRect(0, 0, 0.62, 0.4), ZoneRect(0.62, 0, 0.38, 0.4),
                ZoneRect(0, 0.4, 0.5, 0.6), ZoneRect(0.5, 0.4, 0.5, 0.6),
            ], effects: effects, restored: [(1, 0), (2, 1), (3, 2), (4, 3)])
    }

    @Test
    func `a corner resize moving one interior and one outer edge moves the divider and ignores the outer edge`()
        throws
    {
        var state = try launched(windows: 4, template: "Quarters")
        for key in 1...4 { try snap(&state, key, toZone: key - 1) }
        let before = try arrangement(state)

        // The right edge to 62 %, the top edge 100 points down off the menu bar.
        let effects = try resize(&state, 1, to: Frame(x: 0, y: 133, width: 0.62 * 1512, height: 374.5))

        try expectDividerMoved(
            state, from: before,
            to: [
                ZoneRect(0, 0, 0.62, 0.5), ZoneRect(0.62, 0, 0.38, 0.5),
                ZoneRect(0, 0.5, 0.5, 0.5), ZoneRect(0.5, 0.5, 0.5, 0.5),
            ], effects: effects, restored: [(1, 0), (2, 1)])
    }

    @Test
    func `a resize by an outer edge makes a free placement and leaves the layout as it was`() throws {
        var state = try launched(windows: 2)
        try snap(&state, 1, toZone: 0)
        try snap(&state, 2, toZone: 1)
        let before = try arrangement(state)
        let resized = Frame(x: 100, y: 33, width: 656, height: 949)

        let effects = try resize(&state, 1, to: resized)

        #expect(effects == [])
        let after = try arrangement(state)
        #expect(after.zoneLayout == before.zoneLayout)
        #expect(after.placements[MemberID(rawValue: 1)] == .free(frame: resized, display: main))
        #expect(after.placements[MemberID(rawValue: 2)] == before.placements[MemberID(rawValue: 2)])
        #expect(state.windows[key(1)]?.visibility == .shown(frame: resized))
    }

    @Test
    func `a middle-edge resize with shift held makes a free placement and leaves the layout as it was`() throws {
        var state = try launched(windows: 2)
        try snap(&state, 1, toZone: 0)
        try snap(&state, 2, toZone: 1)
        let before = try arrangement(state)
        let resized = Frame(x: 0, y: 33, width: 0.62 * 1512, height: 949)

        let effects = try resize(&state, 1, to: resized, shift: true)

        #expect(effects == [])
        let after = try arrangement(state)
        #expect(after.zoneLayout == before.zoneLayout)
        #expect(after.placements[MemberID(rawValue: 1)] == .free(frame: resized, display: main))
        #expect(after.placements[MemberID(rawValue: 2)] == before.placements[MemberID(rawValue: 2)])
        #expect(state.windows[key(1)]?.visibility == .shown(frame: resized))
    }

    @Test
    func `another workspace with the same template keeps its layout`() throws {
        var state = try launched(windows: 2)
        _ = state.handle(.newWorkspace)
        expectInvariantsHold(state)
        _ = state.handle(.switchTo(WorkspaceID(rawValue: 1)))
        expectInvariantsHold(state)
        try #require(state.desk.shown[main] == WorkspaceID(rawValue: 1))
        let other = try #require(state.workspaces.first { $0.id == WorkspaceID(rawValue: 2) })
        #expect(
            other.arrangements[state.currentConfiguration]?.zoneLayout?.zones.map(\.rect.fraction)
                == BuiltInTemplates.all.first { $0.name == "Halves" }?.zones.map(\.fraction))
        try snap(&state, 1, toZone: 0)
        try snap(&state, 2, toZone: 1)
        let before = try arrangement(state)

        let effects = try resize(&state, 1, to: Frame(x: 0, y: 33, width: 0.62 * 1512, height: 949))

        try expectDividerMoved(
            state, from: before, to: [ZoneRect(0, 0, 0.62, 1), ZoneRect(0.62, 0, 0.38, 1)], effects: effects,
            restored: [(1, 0), (2, 1)])
        #expect(state.workspaces.first { $0.id == WorkspaceID(rawValue: 2) } == other)
    }
}
