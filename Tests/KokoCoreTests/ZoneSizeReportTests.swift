import CoreGraphics
import KokoCore
import Testing

/// A zoned window whose app answers koko's restore larger than the frame
/// koko asked for is reported on the HUD (daily-workflow-gaps Issue 17):
/// koko leaves it where its app put it and its placement stays the zone.
struct ZoneSizeReportTests {
    private let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
    private let vimFrame = Frame(x: 600, y: 200, width: 800, height: 500)
    private let groceriesFrame = Frame(x: 100, y: 100, width: 600, height: 400)
    private let recipesFrame = Frame(x: 700, y: 300, width: 600, height: 400)
    /// The left and right halves of the main display's visible frame.
    private let leftHalf = Frame(x: 0, y: 33, width: 756, height: 949)
    private let rightHalf = Frame(x: 756, y: 33, width: 756, height: 949)
    /// Window 21's answer when its app keeps a 960 pt minimum width.
    private let wide = Frame(x: 756, y: 33, width: 960, height: 949)
    /// One point inside the bottom-right corner of the main display's visible frame.
    private let parkPoint = CGPoint(x: 1511, y: 981)
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let notesLine = "Notes doesn't fit its zone: 960 × 949 pt in 756 × 949"

    private func key(_ rawValue: Int) -> WindowKey { WindowKey(rawValue: rawValue) }

    /// The restore `effects` hold for the window `key`, if any.
    private func restored(_ effects: [Effect], _ key: WindowKey) -> Frame? {
        effects.lazy.compactMap { effect -> Frame? in
            guard case .restore(let window, _, let frame) = effect, window == key else { return nil }
            return frame
        }.first
    }

    /// Every announcement `effects` hold, in order.
    private func announcements(_ effects: [Effect]) -> [String] {
        effects.compactMap { effect in
            if case .announce(let text) = effect { text } else { nil }
        }
    }

    private func parked(_ frame: Frame) -> Frame {
        Frame(x: parkPoint.x, y: parkPoint.y, width: frame.width, height: frame.height)
    }

    private func terminal(_ windows: [WindowCandidate]) -> ObservedApp {
        Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows, name: "Terminal")
    }

    private func notes(_ windows: [WindowCandidate], name: String? = "Notes") -> ObservedApp {
        Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows, name: name)
    }

    /// Workspace 1 active with Terminal's free windows 11 and 12 (keys 1 and
    /// 2), and workspace 2 parked with Notes' windows 21 in the right-half
    /// zone and 22 (keys 3 and 4) free, or in zone `notes22Zone` (0 is the
    /// left half). koko's last restores, by the switch back to workspace 1,
    /// are answered.
    private func twoWorkspaces(notes22Zone: Int? = nil) throws -> WorkspaceState {
        let terminalWindows = [Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)]
        var state = Fixtures.launchedState(apps: [terminal(terminalWindows)])
        _ = state.handle(.activated(pid: 501, focusedWindow: 11))
        _ = state.handle(.newWorkspace)
        _ = state.handle(
            .observed(
                Fixtures.observation(apps: [
                    terminal(terminalWindows),
                    notes([Fixtures.window(21, groceriesFrame), Fixtures.window(22, recipesFrame)]),
                ])))
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        let zones = try #require(state.workspaces[index].arrangements[state.currentConfiguration]?.zoneLayout).zones
        state.workspaces[index].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 3)] =
            .zone(id: zones[1].id, display: Fixtures.mainDisplay.id)
        if let notes22Zone {
            state.workspaces[index].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 4)] =
                .zone(id: zones[notes22Zone].id, display: Fixtures.mainDisplay.id)
        }
        _ = state.handle(.activated(pid: 502, focusedWindow: 22))
        _ = state.handle(.switchTo(workspace1))
        _ = state.handle(workspace1Shown(terminal11At: terminalFrame))
        expectInvariantsHold(state)
        return state
    }

    /// An observation with workspace 1 shown, window 11 at `frame`, and
    /// workspace 2's windows parked.
    private func workspace1Shown(terminal11At frame: Frame) -> Event {
        .observed(
            Fixtures.observation(apps: [
                terminal([Fixtures.window(11, frame), Fixtures.window(12, vimFrame)]),
                notes([Fixtures.window(21, parked(groceriesFrame)), Fixtures.window(22, parked(recipesFrame))]),
            ]))
    }

    /// An observation with workspace 2 shown, windows 21 and 22 at the
    /// frames given, and workspace 1's windows parked. `beingMoved` are
    /// koko's moves still pending.
    private func workspace2Shown(
        notes21At frame: Frame, notes22At other: Frame? = nil, notesName: String? = "Notes",
        isMinimized: Bool = false, displays: [Display] = [Fixtures.mainDisplay], beingMoved: Set<WindowKey> = [],
        isLeftMouseDown: Bool = false
    ) -> Event {
        var observation = Fixtures.observation(
            displays: displays,
            apps: [
                terminal([Fixtures.window(11, parked(terminalFrame)), Fixtures.window(12, parked(vimFrame))]),
                notes(
                    [
                        Fixtures.window(21, frame, isMinimized: isMinimized),
                        Fixtures.window(22, other ?? recipesFrame),
                    ], name: notesName),
            ])
        observation.windowsBeingMoved = beingMoved
        observation.isLeftMouseDown = isLeftMouseDown
        return .observed(observation)
    }

    /// `twoWorkspaces(notes22Zone:)` switched to workspace 2, which restores
    /// window 21 to the right half.
    private func switchedToWorkspace2(notes22Zone: Int? = nil) throws -> WorkspaceState {
        var state = try twoWorkspaces(notes22Zone: notes22Zone)
        let effects = state.handle(.switchTo(workspace2))
        expectInvariantsHold(state)
        #expect(restored(effects, key(3)) == rightHalf)
        return state
    }

    @Test func `a zoned window that answers koko's restore wider than its zone shows its size on the HUD`() throws {
        var state = try switchedToWorkspace2()

        let effects = state.handle(workspace2Shown(notes21At: wide))

        expectInvariantsHold(state)
        #expect(effects.last == .announce(notesLine))
        #expect(announcements(effects) == [notesLine])
    }

    @Test(arguments: [
        (Frame(x: 756, y: 33, width: 756, height: 1000), "Notes doesn't fit its zone: 756 × 1000 pt in 756 × 949"),
        (Frame(x: 756, y: 33, width: 960, height: 1000), "Notes doesn't fit its zone: 960 × 1000 pt in 756 × 949"),
    ])
    func `an answer taller than its zone, or wider and taller, shows its size too`(answer: Frame, line: String) throws {
        var state = try switchedToWorkspace2()

        let effects = state.handle(workspace2Shown(notes21At: answer))

        expectInvariantsHold(state)
        #expect(announcements(effects) == [line])
    }

    @Test func `the same frame seen again shows nothing more, and the next restore's answer shows it again`() throws {
        var state = try switchedToWorkspace2()
        #expect(announcements(state.handle(workspace2Shown(notes21At: wide))) == [notesLine])

        let again = state.handle(workspace2Shown(notes21At: wide))

        expectInvariantsHold(state)
        #expect(announcements(again) == [])
        _ = state.handle(.switchTo(workspace1))
        expectInvariantsHold(state)
        let back = state.handle(.switchTo(workspace2))
        expectInvariantsHold(state)
        #expect(restored(back, key(3)) == rightHalf)
        #expect(announcements(state.handle(workspace2Shown(notes21At: wide))) == [notesLine])
    }

    @Test
    func `a window that does not fit stays where its app put it: no second restore, and its placement stays the zone`()
        throws
    {
        var state = try switchedToWorkspace2()
        let index = try #require(state.workspaces.firstIndex { $0.id == workspace2 })
        let placement = state.workspaces[index].arrangements[state.currentConfiguration]?.placements[
            MemberID(rawValue: 3)]
        guard case .zone? = placement else {
            Issue.record("window 21 is not zoned: \(String(describing: placement))")
            return
        }

        let effects = state.handle(workspace2Shown(notes21At: wide))

        expectInvariantsHold(state)
        #expect(restored(effects, key(3)) == nil)
        #expect(state.windows[key(3)]?.visibility == .shown(frame: wide))
        #expect(
            state.workspaces[index].arrangements[state.currentConfiguration]?.placements[MemberID(rawValue: 3)]
                == placement)
    }

    @Test(
        arguments: [
            (Frame(x: 756, y: 33, width: 756, height: 949), nil),
            (Frame(x: 756, y: 33, width: 760, height: 953), nil),
            (Frame(x: 756, y: 33, width: 600, height: 400), nil),
            (Frame(x: 756, y: 33, width: 761, height: 949), "Notes doesn't fit its zone: 761 × 949 pt in 756 × 949"),
        ] as [(Frame, String?)])
    func
        `an answer at koko's frame, within 4 pt of it, or smaller than it shows nothing, and one 5 pt wider shows its size`(
            answer: Frame, line: String?
        ) throws
    {
        var state = try switchedToWorkspace2()

        let effects = state.handle(workspace2Shown(notes21At: answer))

        expectInvariantsHold(state)
        #expect(announcements(effects) == (line.map { [$0] } ?? []))
    }

    @Test func `a free window that answers at another size shows nothing`() throws {
        var state = try twoWorkspaces()
        _ = state.handle(.switchTo(workspace2))
        #expect(restored(state.handle(.switchTo(workspace1)), key(1)) == terminalFrame)

        let effects = state.handle(
            workspace1Shown(terminal11At: Frame(x: 40, y: 60, width: 1000, height: 500)))

        expectInvariantsHold(state)
        #expect(announcements(effects) == [])
    }

    /// `switchedToWorkspace2(notes22Zone: 1)` with the right-half zone marked
    /// horizontal accordion in build mode, then build mode left: windows 21
    /// and 22 are laid out at their offset frames, which are returned.
    private func accordionDesk() throws -> (WorkspaceState, [WindowKey: Frame]) {
        var state = try switchedToWorkspace2(notes22Zone: 1)
        _ = state.handle(workspace2Shown(notes21At: rightHalf, notes22At: rightHalf))
        let zone = try #require(
            state.shownWorkspace(on: Fixtures.mainDisplay.id)?.arrangements[
                state.currentConfiguration]?.zoneLayout?.zones[1])
        _ = state.handle(.setBuildMode(true))
        let marked = state.handle(.setAccordion(.horizontal, zone: zone.id, on: Fixtures.mainDisplay.id))
        _ = state.handle(.setBuildMode(false))
        expectInvariantsHold(state)
        var frames: [WindowKey: Frame] = [:]
        for case .restore(let window, _, let frame) in marked { frames[window] = frame }
        #expect(Set(frames.keys) == [key(3), key(4)])
        return (state, frames)
    }

    @Test
    func
        `an accordion window answered at its offset frame shows nothing, and one wider than that frame shows its size against it`()
        throws
    {
        var (state, frames) = try accordionDesk()
        let (first, second) = (try #require(frames[key(3)]), try #require(frames[key(4)]))
        let (offsetKey, offset) = first.x > second.x ? (key(3), first) : (key(4), second)
        #expect(offset.width < rightHalf.width)

        let exact = state.handle(workspace2Shown(notes21At: first, notes22At: second))

        expectInvariantsHold(state)
        #expect(announcements(exact) == [])

        (state, _) = try accordionDesk()
        let wider = Frame(x: offset.x, y: offset.y, width: offset.width + 100, height: offset.height)
        let answer =
            offsetKey == key(3)
            ? workspace2Shown(notes21At: wider, notes22At: second) : workspace2Shown(notes21At: first, notes22At: wider)

        let effects = state.handle(answer)

        expectInvariantsHold(state)
        let size = { (frame: Frame) in "\(Int(frame.width)) × \(Int(frame.height))" }
        #expect(announcements(effects) == ["Notes doesn't fit its zone: \(size(wider)) pt in \(size(offset))"])
    }

    @Test func `two windows that do not fit in one observation give one announcement, a line each in window-key order`()
        throws
    {
        var state = try switchedToWorkspace2(notes22Zone: 0)

        let effects = state.handle(
            workspace2Shown(notes21At: wide, notes22At: Frame(x: 0, y: 33, width: 900, height: 949)))

        expectInvariantsHold(state)
        #expect(announcements(effects) == [notesLine + "\n" + "Notes doesn't fit its zone: 900 × 949 pt in 756 × 949"])

        var same = try switchedToWorkspace2(notes22Zone: 0)

        let sameSizes = same.handle(
            workspace2Shown(notes21At: wide, notes22At: Frame(x: 0, y: 33, width: 960, height: 949)))

        expectInvariantsHold(same)
        #expect(announcements(sameSizes) == [notesLine])
    }

    @Test func `with no app name the bundle id names the window`() throws {
        var state = try switchedToWorkspace2()

        let effects = state.handle(workspace2Shown(notes21At: wide, notesName: nil))

        expectInvariantsHold(state)
        #expect(announcements(effects) == ["com.apple.Notes doesn't fit its zone: 960 × 949 pt in 756 × 949"])
    }

    @Test
    func
        `nothing is shown while koko's restore is pending, for a window left alone, during show all, or with the displays not settled`()
        throws
    {
        var pending = try switchedToWorkspace2()
        #expect(announcements(pending.handle(workspace2Shown(notes21At: wide, beingMoved: [key(3)]))) == [])
        expectInvariantsHold(pending)
        #expect(announcements(pending.handle(workspace2Shown(notes21At: wide))) == [notesLine])

        var leftAlone = try switchedToWorkspace2()
        #expect(announcements(leftAlone.handle(workspace2Shown(notes21At: wide, isMinimized: true))) == [])
        expectInvariantsHold(leftAlone)

        var showingAll = try switchedToWorkspace2()
        _ = showingAll.handle(.showAll)
        #expect(showingAll.desk.view == .showingAll)
        let everyWindow = Event.observed(
            Fixtures.observation(apps: [
                terminal([Fixtures.window(11, terminalFrame), Fixtures.window(12, vimFrame)]),
                notes([Fixtures.window(21, wide), Fixtures.window(22, recipesFrame)]),
            ]))
        #expect(announcements(showingAll.handle(everyWindow)) == [])
        expectInvariantsHold(showingAll)

        var unsettled = try switchedToWorkspace2()
        let plugged = workspace2Shown(notes21At: wide, displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])
        #expect(announcements(unsettled.handle(plugged)) == [])
        expectInvariantsHold(unsettled)
    }

    @Test func `an answer seen while the user holds the mouse button or koko's drag holds the window shows nothing`()
        throws
    {
        var buttonDown = try switchedToWorkspace2()
        #expect(announcements(buttonDown.handle(workspace2Shown(notes21At: wide, isLeftMouseDown: true))) == [])
        expectInvariantsHold(buttonDown)

        var grabbed = try switchedToWorkspace2()
        let titleBar = CGPoint(x: rightHalf.x + 360, y: rightHalf.y + 10)
        _ = grabbed.handle(
            .pointer(.down(location: titleBar, window: Fixtures.listed(21, pid: 502, bounds: rightHalf))))
        #expect(grabbed.drag.grab?.window == key(3))
        #expect(announcements(grabbed.handle(workspace2Shown(notes21At: wide))) == [])
        expectInvariantsHold(grabbed)
    }

    @Test
    func
        `on fixture A, a zoned workspace swapped onto the MacBook shows the window that does not fit its half there, and nothing back on the AW2724HF`()
        throws
    {
        let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
        let awRightHalf = Frame(x: 718, y: -1050, width: 960, height: 1050)
        let macBookRightHalf = Frame(x: 735, y: 33, width: 735, height: 857)
        func observed(terminal11At terminal: Frame, gitHub41At gitHub: Frame) -> Event {
            .observed(
                Fixtures.observation(
                    displays: Fixtures.arrangementA,
                    apps: [
                        self.terminal([Fixtures.window(11, terminal)]),
                        Fixtures.app(
                            pid: 504, bundleID: "com.github.GitHubClient", windows: [Fixtures.window(41, gitHub)],
                            name: "GitHub Desktop"),
                    ]))
        }
        var state = Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                terminal([Fixtures.window(11, terminalFrame)]),
                Fixtures.app(
                    pid: 504, bundleID: "com.github.GitHubClient",
                    windows: [Fixtures.window(41, Frame(x: -100, y: -900, width: 800, height: 500))],
                    name: "GitHub Desktop"),
            ])
        let gitHubKey = try #require(state.windows.values.first { $0.binding.windowID == 41 }?.key)
        _ = state.handle(.activated(pid: 504, focusedWindow: 41))
        #expect(state.focusedDisplay == Fixtures.externalID)
        #expect(restored(state.handle(.putFrontWindowInZone(2)), gitHubKey) == awRightHalf)
        #expect(announcements(state.handle(observed(terminal11At: terminalFrame, gitHub41At: awRightHalf))) == [])
        expectInvariantsHold(state)

        let there = state.handle(.swapShownWorkspaces(from: Fixtures.externalID, to: Fixtures.macBookID))
        expectInvariantsHold(state)
        #expect(restored(there, gitHubKey) == macBookRightHalf)
        let terminalOnTheAW = try #require(restored(there, key(1)))
        // 225 pt past the MacBook's right edge, its centre still on the MacBook.
        let spilling = Frame(x: 735, y: 33, width: 960, height: 857)
        let answer = state.handle(observed(terminal11At: terminalOnTheAW, gitHub41At: spilling))

        expectInvariantsHold(state)
        #expect(answer.last == .announce("GitHub Desktop doesn't fit its zone: 960 × 857 pt in 735 × 857"))
        #expect(announcements(answer).count == 1)

        let back = state.handle(.swapShownWorkspaces(from: Fixtures.macBookID, to: Fixtures.externalID))
        expectInvariantsHold(state)
        #expect(restored(back, gitHubKey) == awRightHalf)
        let terminalBack = try #require(restored(back, key(1)))
        #expect(announcements(state.handle(observed(terminal11At: terminalBack, gitHub41At: awRightHalf))) == [])
        expectInvariantsHold(state)
    }
}
