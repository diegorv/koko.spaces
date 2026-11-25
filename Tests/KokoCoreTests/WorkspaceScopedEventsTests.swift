import CoreGraphics
import KokoCore
import Testing

/// The CLI's workspace-scoped events (`applyTemplate`, `applyVariant`,
/// `createVariant`, `nameVariant`, `removeVariant`, `seatApp`, `unseatApp`)
/// name a workspace, shown on the focused display, shown on the other
/// display, or hidden: a shown one changes on the display that shows it, a
/// hidden one changes its arrangement with no effect.
struct WorkspaceScopedEventsTests {
    private static let textEditFrame = Frame(x: 700, y: 100, width: 500, height: 400)
    private let slack = BundleID(rawValue: "com.tinyspeck.slackmacgap")
    private var macBook: Display { TwoDisplayDesk.macBook }
    private var external: Display { TwoDisplayDesk.external }

    /// Where the named workspace is.
    enum Target: CaseIterable {
        case focusedDisplay, otherDisplay, hidden
    }

    /// The named workspace, its one window, the zone number that window is
    /// in, and the display that shows the workspace (nil when hidden).
    private struct Named {
        let id: WorkspaceID
        let window: WindowKey
        let zone: Int
        let display: Display?
    }

    /// Arrangement A focused on the MacBook: Workspace 1 there with
    /// Terminal in zone 1 of Halves, Workspace 2 on the AW2724HF with Notes
    /// in zone 1, and a hidden Workspace 3 with TextEdit parked in zone 2.
    private func desk() throws -> (WorkspaceState, [Target: Named]) {
        let textEdit = Fixtures.app(
            pid: 503, bundleID: "com.apple.TextEdit", windows: [Fixtures.window(31, Self.textEditFrame)])
        var state = Fixtures.launchedState(displays: Fixtures.arrangementA, apps: TwoDisplayDesk.apps + [textEdit])
        let one = try #require(state.desk.shown[macBook.id])
        let two = try #require(state.desk.shown[external.id])
        let terminal = try key(11, in: state)
        let notes = try key(21, in: state)
        let editor = try key(31, in: state)
        _ = state.handle(.createWorkspace(name: nil, display: macBook.id))
        let three = try #require(state.desk.shown[macBook.id])
        _ = state.handle(.sendWindow(editor, to: three))
        _ = state.handle(.activated(pid: 503, focusedWindow: 31))
        _ = state.handle(.putFrontWindowInZone(2))
        _ = state.handle(.switchTo(one, display: macBook.id))
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.putFrontWindowInZone(1))
        _ = state.handle(.activated(pid: 502, focusedWindow: 21))
        _ = state.handle(.putFrontWindowInZone(1))
        TwoDisplayDesk.focus(macBook.id, in: &state)
        expectInvariantsHold(state)
        #expect(state.desk.shown == [macBook.id: one, external.id: two])
        #expect(state.targetDisplay == macBook.id)
        guard case .parked = state.windows[editor]?.visibility else {
            Issue.record("TextEdit is not parked in the hidden workspace")
            return (state, [:])
        }
        return (
            state,
            [
                .focusedDisplay: Named(id: one, window: terminal, zone: 1, display: macBook),
                .otherDisplay: Named(id: two, window: notes, zone: 1, display: external),
                .hidden: Named(id: three, window: editor, zone: 2, display: nil),
            ]
        )
    }

    private func key(_ windowID: UInt32, in state: WorkspaceState) throws -> WindowKey {
        try #require(state.windows.values.first { $0.binding.windowID == windowID }).key
    }

    private func workspace(_ id: WorkspaceID, in state: WorkspaceState) throws -> Workspace {
        try #require(state.workspaces.first { $0.id == id })
    }

    private func zones(_ id: WorkspaceID, in state: WorkspaceState) throws -> [Zone] {
        try #require(try workspace(id, in: state).arrangements[state.currentConfiguration]?.zoneLayout).zones
    }

    private func template(_ name: String) throws -> Template {
        try #require(BuiltInTemplates.all.first { $0.name == name })
    }

    private func frame(of rect: ZoneRect, on display: Display) -> Frame {
        Frame(ZoneGeometry.frame(for: rect.fraction, in: display.visibleFrame.rect))
    }

    /// Every workspace but `id` and the desk's displays and focus are as
    /// they were.
    private func expectOnlyChanged(
        _ id: WorkspaceID, from before: WorkspaceState, to after: WorkspaceState,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(
            after.workspaces.filter { $0.id != id } == before.workspaces.filter { $0.id != id },
            sourceLocation: sourceLocation)
        #expect(after.desk == before.desk, sourceLocation: sourceLocation)
        #expect(after.focusedDisplay == before.focusedDisplay, sourceLocation: sourceLocation)
    }

    /// The restore of the named workspace's window to `rect` on the display
    /// that shows it; for a hidden workspace, no effect, and the window
    /// takes `rect` when the MacBook shows the workspace next.
    private func expectRestored(
        _ named: Named, to rect: ZoneRect, effects: [Effect], in state: WorkspaceState,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        let binding = try #require(state.windows[named.window]).binding
        guard let display = named.display else {
            #expect(effects == [], sourceLocation: sourceLocation)
            var shown = state
            let switched = shown.handle(.switchTo(named.id, display: macBook.id))
            #expect(
                switched.contains(
                    .restore(window: named.window, binding: binding, frame: frame(of: rect, on: macBook))),
                sourceLocation: sourceLocation)
            return
        }
        #expect(
            effects == [.restore(window: named.window, binding: binding, frame: frame(of: rect, on: display))],
            sourceLocation: sourceLocation)
    }

    @Test(arguments: Target.allCases)
    func `applyTemplate changes the named workspace's zones and restores its windows only where a display shows it`(
        target: Target
    ) throws {
        var (state, targets) = try desk()
        let named = try #require(targets[target])
        let before = state
        let thirds = try template("Thirds")

        let effects = state.handle(.applyTemplate(thirds, to: named.id))

        expectInvariantsHold(state)
        #expect(try zones(named.id, in: state).map(\.rect) == thirds.zones)
        expectOnlyChanged(named.id, from: before, to: state)
        // Halves' left half overlaps the left third most, its right half the right third.
        try expectRestored(named, to: thirds.zones[named.zone == 1 ? 0 : 2], effects: effects, in: state)
    }

    @Test(arguments: Target.allCases)
    func `applyVariant arranges the named workspace by that variant only where a display shows it`(target: Target)
        throws
    {
        var (state, targets) = try desk()
        let named = try #require(targets[target])
        let halves = try zones(named.id, in: state).map(\.rect)
        _ = state.handle(.createVariant(named: "thirds", in: named.id))
        _ = state.handle(.applyTemplate(try template("Thirds"), to: named.id))
        expectInvariantsHold(state)
        let before = state

        let effects = state.handle(.applyVariant(0, to: named.id))

        expectInvariantsHold(state)
        #expect(try workspace(named.id, in: state).activeVariant == 0)
        #expect(try zones(named.id, in: state).map(\.rect) == halves)
        expectOnlyChanged(named.id, from: before, to: state)
        try expectRestored(named, to: halves[named.zone - 1], effects: effects, in: state)
    }

    @Test(arguments: Target.allCases)
    func `createVariant and nameVariant change only the named workspace's variants and move nothing`(target: Target)
        throws
    {
        var (state, targets) = try desk()
        let named = try #require(targets[target])
        let before = state

        #expect(state.handle(.createVariant(named: " wide ", in: named.id)) == [])
        #expect(state.handle(.nameVariant(0, to: " first ", in: named.id)) == [])

        expectInvariantsHold(state)
        let workspace = try workspace(named.id, in: state)
        #expect(workspace.variants.map(\.name) == ["first", "wide"])
        #expect(workspace.activeVariant == 1)
        #expect(state.windows == before.windows)
        expectOnlyChanged(named.id, from: before, to: state)
    }

    @Test(arguments: Target.allCases)
    func `removeVariant of the active variant arranges the named workspace by the first only where a display shows it`(
        target: Target
    ) throws {
        var (state, targets) = try desk()
        let named = try #require(targets[target])
        let halves = try zones(named.id, in: state).map(\.rect)
        _ = state.handle(.createVariant(named: "thirds", in: named.id))
        _ = state.handle(.applyTemplate(try template("Thirds"), to: named.id))
        let before = state

        let effects = state.handle(.removeVariant(1, in: named.id))

        expectInvariantsHold(state)
        #expect(try workspace(named.id, in: state).variants.map(\.name) == ["Variant 1"])
        #expect(try zones(named.id, in: state).map(\.rect) == halves)
        expectOnlyChanged(named.id, from: before, to: state)
        try expectRestored(named, to: halves[named.zone - 1], effects: effects, in: state)
    }

    @Test(arguments: Target.allCases)
    func `seatApp and unseatApp change only the named workspace's seats and move nothing`(target: Target) throws {
        var (state, targets) = try desk()
        let named = try #require(targets[target])
        let before = state

        #expect(state.handle(.seatApp(slack, zone: 2, variant: 0, in: named.id)) == [])

        expectInvariantsHold(state)
        let right = try zones(named.id, in: state)[1].id
        #expect(try workspace(named.id, in: state).arrangements[state.currentConfiguration]?.seats[right] == [slack])
        #expect(state.windows == before.windows)
        expectOnlyChanged(named.id, from: before, to: state)

        #expect(state.handle(.unseatApp(slack, variant: 0, in: named.id)) == [])

        expectInvariantsHold(state)
        #expect(try workspace(named.id, in: state).arrangements[state.currentConfiguration]?.seats[right] == nil)
        #expect(state.windows == before.windows)
    }

    @Test func `during show all only a hidden workspace's template, variant or active-variant delete goes ahead`()
        throws
    {
        var (state, targets) = try desk()
        _ = state.handle(.showAll)
        let thirds = try template("Thirds")
        for target in Target.allCases {
            let named = try #require(targets[target])
            _ = state.handle(.createVariant(named: "wide", in: named.id))
        }
        expectInvariantsHold(state)

        for target in Target.allCases {
            let named = try #require(targets[target])
            let before = state
            let events: [Event] = [
                .applyTemplate(thirds, to: named.id), .removeVariant(1, in: named.id), .applyVariant(0, to: named.id),
            ]
            for event in events { #expect(state.handle(event) == []) }
            expectInvariantsHold(state)
            if named.display == nil {
                #expect(try workspace(named.id, in: state).variants.map(\.name) == ["Variant 1"])
                #expect(state.windows == before.windows)
            } else {
                #expect(state == before)
            }
        }
    }
}
