import CoreGraphics
import KokoCore
import Testing

/// What still reads the main display while another display has the focus:
/// the bar snapshot's `active`, which keeps that meaning for today's bar.
/// The status menu describes every display, the focus border outlines the
/// focused window on whichever display shows its workspace, and divider
/// resize works on the display of the resized window. Delete, send and
/// cycle act on the focused display; the tests here pin that on the same desk.
struct MainDisplayReadsTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)
    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)

    private var macBookDisplay: Display { Fixtures.arrangementA[0] }
    private var externalDisplay: Display { Fixtures.arrangementA[1] }

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    /// Arrangement A: Workspace 1 on the MacBook with Terminal's windows 11
    /// and 12 (keys 1 and 2) both in the left half, 11 focused; Workspace 2
    /// on the AW2724HF with Notes' window 21 (key 3) in the left half of its
    /// layout, placed from the MacBook as a switch onto the AW2724HF leaves
    /// it, at that zone's frame there; Workspace 3 hidden and empty, the MacBook's
    /// `previous`. Then a click on the AW2724HF's bare desktop focuses it.
    private func desk() throws -> WorkspaceState {
        let terminal = Fixtures.app(
            pid: 501,
            windows: [
                Fixtures.window(11, Frame(x: 40, y: 60, width: 600, height: 400)),
                Fixtures.window(12, Frame(x: 100, y: 100, width: 600, height: 400)),
            ])
        let notes = Fixtures.app(
            pid: 502, bundleID: "com.apple.Notes",
            windows: [Fixtures.window(21, Frame(x: -142, y: -950, width: 960, height: 630))])
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: [terminal, notes])
        _ = state.handle(.newWorkspace)
        _ = state.handle(.rename(workspace3, to: "Spare"))
        _ = state.handle(.switchTo(workspace1))

        let configuration = state.currentConfiguration
        let one = try #require(state.workspaces.firstIndex { $0.id == workspace1 })
        let two = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        let layout = try #require(state.workspaces[one].arrangements[configuration]?.zoneLayout)
        let left = try #require(layout.zones.first)
        for window in [1, 2] {
            let member = try #require(state.workspaces[one].members.values.first { $0.window == key(window) }?.id)
            state.workspaces[one].arrangements[configuration]?.placements[member] = .zone(
                id: left.id, display: macBook)
            state.windows[key(window)]?.visibility = .shown(
                frame: Frame(ZoneGeometry.frame(for: left.rect.fraction, in: macBookDisplay.visibleFrame.rect)))
        }
        let note = try #require(state.workspaces[two].members.values.first { $0.window == key(3) }?.id)
        let notesLeft = try #require(state.workspaces[two].arrangements[configuration]?.zoneLayout?.zones.first)
        state.workspaces[two].arrangements[configuration]?.placements[note] = .zone(
            id: notesLeft.id, display: macBook)
        state.windows[key(3)]?.visibility = .shown(
            frame: Frame(ZoneGeometry.frame(for: notesLeft.rect.fraction, in: externalDisplay.visibleFrame.rect)))

        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.pointer(.down(location: CGPoint(x: 1500, y: -100), window: nil)))
        expectInvariantsHold(state)
        #expect(state.focusedDisplay == external)
        #expect(state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(state.desk.previous[macBook] == workspace3)
        return state
    }

    private func shownFrame(_ state: WorkspaceState, _ key: WindowKey) throws -> Frame {
        guard case .shown(let frame) = try #require(state.windows[key]).visibility else {
            Issue.record("window \(key) is not shown")
            return Frame(x: 0, y: 0, width: 0, height: 0)
        }
        return frame
    }

    /// Replaces Issue 09's pin of the focus border to the MacBook's
    /// workspace: it now follows the focused window (MVP 03 Issue 13).
    @Test
    func
        `with the focus on the AW2724HF, the bar's active workspace follows the MacBook, the menu both displays, and the focus border the focused window`()
        throws
    {
        var state = try desk()

        let menu = StatusMenuModel(state: state, trust: .trusted, isNativeTilingOn: false)
        let checked = menu.items.compactMap { item -> WorkspaceID? in
            if case .workspace(let row) = item, row.isChecked { row.id } else { nil }
        }
        #expect(menu.label == "1 | 2")
        #expect(checked == [workspace1, workspace2])
        #expect(BarSnapshot(state: state, pid: 1, appName: { _ in nil }).active == workspace1.rawValue)
        #expect(FocusBorderModel(state).frame == (try shownFrame(state, key(1))))

        _ = state.handle(.activated(pid: 502, focusedWindow: 21))

        expectInvariantsHold(state)
        #expect(BarSnapshot(state: state, pid: 1, appName: { _ in nil }).active == workspace1.rawValue)
        #expect(FocusBorderModel(state).frame == (try shownFrame(state, key(3))))
    }

    @Test
    func `with the focus on the AW2724HF, build mode's active zones are those of the AW2724HF's workspace`() throws {
        var state = try desk()
        let two = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        state.workspaces[two].arrangements[state.currentConfiguration]?.zoneLayout?.zones[0].rect.w = 0.3
        #expect(state.activeZonesOnBuildDisplay == nil)

        _ = state.handle(.setBuildMode(true))

        expectInvariantsHold(state)
        #expect(state.activeZonesOnBuildDisplay == [ZoneRect(0, 0, 0.3, 1), ZoneRect(0.5, 0, 0.5, 1)])
    }

    @Test
    func
        `with the focus on the AW2724HF, deleting the MacBook's workspace shows its destination on the MacBook and keeps the focus`()
        throws
    {
        var state = try desk()

        let effects = state.handle(.delete(workspace1, display: nil))

        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook: workspace3, external: workspace2])
        #expect(!effects.contains { if case .park(_, notes21, _) = $0 { true } else { false } })
        #expect(!effects.contains { if case .restore = $0 { false } else { true } })
        #expect(state.focusedDisplay == external)
    }

    /// Send and cycle act on the focused display (`SendTests`, `CycleZoneTests`).
    @Test func `with the focus on the AW2724HF, send and cycle act on its front window and leave the MacBook's alone`()
        throws
    {
        var sent = try desk()
        _ = sent.handle(.activated(pid: 502, focusedWindow: 21))
        #expect(sent.focusedDisplay == external)
        var cycled = sent

        let sending = sent.handle(.sendFrontWindow(toNumber: 3))
        let cycling = cycled.handle(.cycleZone)

        expectInvariantsHold(sent)
        expectInvariantsHold(cycled)
        #expect(sent.workspaces.first { $0.id == workspace3 }?.members.values.contains { $0.window == key(3) } == true)
        #expect(sending.contains { if case .park(_, notes21, _) = $0 { true } else { false } })
        #expect(!sending.contains { if case .park(_, terminal11, _) = $0 { true } else { false } })
        // Notes' window is alone in its zone on the AW2724HF.
        #expect(cycling == [])
    }

    /// Resizes the window by its right edge to `width` and drops it.
    private func resize(_ state: inout WorkspaceState, _ key: WindowKey, _ binding: LiveBinding, toWidth width: Double)
        throws -> (effects: [Effect], dropped: Frame)
    {
        let start = try shownFrame(state, key)
        let dropped = Frame(x: start.x, y: start.y, width: width, height: start.height)
        let listed = Fixtures.listed(binding.windowID, pid: binding.pid, bounds: start)
        let edge = CGPoint(x: start.x + start.width - 1, y: start.center.y)
        let moved = CGPoint(x: dropped.x + dropped.width - 1, y: start.center.y)
        _ = state.handle(.pointer(.down(location: edge, window: listed)))
        _ = state.handle(.pointer(.dragged(location: moved, frame: dropped)))
        let effects = state.handle(.pointer(.up(location: moved, frame: dropped)))
        expectInvariantsHold(state)
        return (effects, dropped)
    }

    /// Replaces Issue 09's free placement on the AW2724HF: divider resize
    /// works on every display (MVP 03 Issue 16, owner decision 2).
    @Test
    func `a resize by an edge of a zoned window moves the divider on the AW2724HF and on the MacBook`() throws {
        var state = try desk()
        let configuration = state.currentConfiguration
        let before = state.workspaces

        let onTheExternal = try resize(&state, key(3), notes21, toWidth: 1_100)

        let two = try #require(state.workspaces.first { $0.id == workspace2 })
        let twoBefore = try #require(before.first { $0.id == workspace2 }?.arrangements[configuration])
        let note = try #require(two.members.values.first { $0.window == key(3) }?.id)
        let zones = try #require(two.arrangements[configuration]?.zoneLayout).zones
        #expect(abs(zones[0].rect.w - 1_100.0 / 1_920) < 1e-9)
        #expect(abs(zones[1].rect.x - 1_100.0 / 1_920) < 1e-9)
        #expect(two.arrangements[configuration]?.placements[note] == twoBefore.placements[note])
        let left = Frame(ZoneGeometry.frame(for: zones[0].rect.fraction, in: externalDisplay.visibleFrame.rect))
        #expect(onTheExternal.effects == [.restore(window: key(3), binding: notes21, frame: left)])
        #expect(externalDisplay.visibleFrame.rect.contains(left.rect))

        let onTheMacBook = try resize(&state, key(1), terminal11, toWidth: 900)

        let one = try #require(state.workspaces.first { $0.id == workspace1 })
        #expect(!onTheMacBook.effects.isEmpty)
        #expect(
            one.arrangements[configuration]?.zoneLayout
                != before.first { $0.id == workspace1 }?.arrangements[configuration]?.zoneLayout)
    }
}
