import CoreGraphics
import KokoCore
import Testing

/// Switching from a menu row, back, ⌘Tab and comebacks act on the target
/// display, the focused display or else the main one (ADR-0010), and change
/// that display alone. A switch to the workspace another display shows
/// moves the focus there and moves no window. A pill or ⌃⌥⌘N for a hidden
/// workspace acts on its own display instead (ADR-0017,
/// `PreferredDisplaySwitchTests`).
struct FocusedDisplaySwitchTests {
    private let macBook = Fixtures.macBookID
    private let external = Fixtures.externalID
    private let workspace1 = WorkspaceID(rawValue: 1)
    private let workspace2 = WorkspaceID(rawValue: 2)
    private let workspace3 = WorkspaceID(rawValue: 3)

    private let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private let terminal12 = LiveBinding(pid: 501, processStart: 5_010, windowID: 12)
    private let terminal13 = LiveBinding(pid: 501, processStart: 5_010, windowID: 13)
    private let notes21 = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
    private let mail31 = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)

    /// Points on the bare desktop of each display in arrangement A.
    private let onTheMacBook = CGPoint(x: 1200, y: 700)
    private let onTheExternal = CGPoint(x: 1500, y: -100)

    /// The frames the first launch sees, in key order: Terminal's windows 11
    /// and 12 on the MacBook, Terminal's window 13 and Notes' window 21 on
    /// the AW2724HF, and Mail's window 31 on the MacBook.
    private static let launchFrames: [(windowID: UInt32, frame: Frame)] = [
        (11, Frame(x: 40, y: 60, width: 800, height: 500)),
        (12, Frame(x: 700, y: 300, width: 600, height: 400)),
        (13, Frame(x: 900, y: -900, width: 600, height: 400)),
        (21, Frame(x: -142, y: -950, width: 960, height: 630)),
        (31, Frame(x: 100, y: 100, width: 600, height: 400)),
    ]

    private var macBookDisplay: Display { Fixtures.arrangementA[0] }
    private var externalDisplay: Display { Fixtures.arrangementA[1] }

    private func key(_ windowID: UInt32) -> WindowKey {
        WindowKey(rawValue: Self.launchFrames.firstIndex { $0.windowID == windowID }! + 1)
    }

    /// The core with a simulated desk that carries out its restores and
    /// parks, so that each observation sees the windows where koko put them.
    private struct SimulatedDesk {
        var state = WorkspaceState()
        var frames: [UInt32: Frame]
        var minimized: Set<UInt32> = []

        init(pointerFollowsDisplay: Bool = true) {
            frames = Dictionary(uniqueKeysWithValues: FocusedDisplaySwitchTests.launchFrames.map { ($0, $1) })
            if !pointerFollowsDisplay { _ = state.handle(.setPointerFollowsDisplay(false)) }
            _ = state.handle(
                .launched(persisted: nil, observation: observation(), bootSession: Fixtures.bootSession))
        }

        @discardableResult
        mutating func handle(_ event: Event) -> [Effect] {
            let effects = state.handle(event)
            for effect in effects {
                switch effect {
                case .restore(_, let binding, let frame): frames[binding.windowID] = frame
                case .park(_, let binding, let position):
                    frames[binding.windowID]?.x = position.x
                    frames[binding.windowID]?.y = position.y
                case .focus, .activateKoko, .movePointer, .announce: break
                }
            }
            return effects
        }

        func observation() -> Observation {
            func windows(_ ids: [UInt32]) -> [WindowCandidate] {
                ids.compactMap { id in
                    frames[id].map { Fixtures.window(id, $0, isMinimized: minimized.contains(id)) }
                }
            }
            return Fixtures.observation(
                displays: Fixtures.arrangementA,
                apps: [
                    Fixtures.app(pid: 501, bundleID: "com.apple.Terminal", windows: windows([11, 12, 13])),
                    Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: windows([21])),
                    Fixtures.app(pid: 503, bundleID: "com.apple.mail", windows: windows([31])),
                ])
        }

        mutating func observe() -> [Effect] { handle(.observed(observation())) }
    }

    /// Arrangement A: Workspace 1 on the MacBook with Terminal's window 11,
    /// the MacBook's front window; Workspace 2 on the AW2724HF with Terminal's
    /// window 13 and Notes' window 21; the hidden Workspace 3 with Terminal's
    /// window 12 and Mail's window 31 (its most recently focused member),
    /// parked at the MacBook's corner. No display is focused.
    private func desk(pointerFollowsDisplay: Bool = true) -> SimulatedDesk {
        var desk = SimulatedDesk(pointerFollowsDisplay: pointerFollowsDisplay)
        desk.handle(.newWorkspace)
        desk.handle(.rename(workspace3, to: "Mail"))
        desk.handle(.switchTo(workspace1))
        for window: UInt32 in [12, 31] {
            desk.handle(.activated(pid: window == 12 ? 501 : 503, focusedWindow: window))
            desk.handle(.sendFrontWindow(toNumber: 3))
        }
        desk.state.focusedDisplay = nil
        expectInvariantsHold(desk.state)
        #expect(desk.state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(desk.state.workspaces.first { $0.id == workspace3 }?.members.count == 2)
        return desk
    }

    private func focus(_ desk: inout SimulatedDesk, _ display: DisplayID) {
        desk.handle(.pointer(.down(location: display == external ? onTheExternal : onTheMacBook, window: nil)))
        #expect(desk.state.focusedDisplay == display)
    }

    /// `frame`, on the MacBook, mapped to the same share of the AW2724HF's
    /// visible frame.
    private func onTheExternal(_ frame: Frame) -> Frame {
        let (from, to) = (macBookDisplay.visibleFrame, externalDisplay.visibleFrame)
        return Frame(
            x: to.x + (frame.x - from.x) * to.width / from.width,
            y: to.y + (frame.y - from.y) * to.height / from.height,
            width: frame.width * to.width / from.width, height: frame.height * to.height / from.height)
    }

    /// `frame`, on the AW2724HF, mapped to the same share of the MacBook's
    /// visible frame.
    private func onTheMacBook(_ frame: Frame) -> Frame {
        let (from, to) = (externalDisplay.visibleFrame, macBookDisplay.visibleFrame)
        return Frame(
            x: to.x + (frame.x - from.x) * to.width / from.width,
            y: to.y + (frame.y - from.y) * to.height / from.height,
            width: frame.width * to.width / from.width, height: frame.height * to.height / from.height)
    }

    /// Where `app`'s window of `width` parks on `display` in arrangement A.
    private func parkPoint(on display: Display, app: String, width: Double) -> CGPoint {
        ParkingGeometry.parkPoint(
            in: display.visibleFrame, of: display.frame,
            corner: ParkingGeometry.corner(for: display.frame, among: Fixtures.arrangementA.map(\.frame)),
            app: BundleID(rawValue: app), width: width)
    }

    private func frame(of windowID: UInt32) -> Frame {
        Self.launchFrames.first { $0.windowID == windowID }!.frame
    }

    private static func isPointerMove(_ effect: Effect) -> Bool {
        if case .movePointer = effect { true } else { false }
    }

    private func names(_ effect: Effect, _ binding: LiveBinding) -> Bool {
        switch effect {
        case .restore(_, let other, _), .park(_, let other, _), .focus(_, let other): other == binding
        case .activateKoko, .movePointer, .announce: false
        }
    }

    // MARK: Switching

    @Test
    func
        `after activating a window on the AW2724HF, a menu row shows workspace 3 there and parks only its old windows`()
    {
        var desk = desk()
        desk.handle(.activated(pid: 502, focusedWindow: 21))
        let macBookWindow = desk.state.windows[key(11)]
        let macBookPrevious = desk.state.desk.previous[macBook]

        let effects = desk.handle(.switchTo(workspace3))

        expectInvariantsHold(desk.state)
        #expect(
            effects == [
                .restore(window: key(12), binding: terminal12, frame: onTheExternal(frame(of: 12))),
                .restore(window: key(31), binding: mail31, frame: onTheExternal(frame(of: 31))),
                .park(
                    window: key(13), binding: terminal13,
                    position: parkPoint(on: externalDisplay, app: "com.apple.Terminal", width: 600)),
                .park(
                    window: key(21), binding: notes21,
                    position: parkPoint(on: externalDisplay, app: "com.apple.Notes", width: 960)),
                .focus(window: key(31), binding: mail31),
            ])
        #expect(desk.state.desk.shown == [macBook: workspace1, external: workspace3])
        #expect(desk.state.desk.previous[external] == workspace2)
        #expect(desk.state.desk.previous[macBook] == macBookPrevious)
        #expect(desk.state.windows[key(11)] == macBookWindow)
        #expect(desk.state.focusedDisplay == external)
        for window: UInt32 in [12, 31] {
            #expect(desk.state.windows[key(window)]?.display == external)
            #expect(externalDisplay.visibleFrame.rect.contains(desk.frames[window]!.rect))
        }
    }

    @Test(arguments: [true, false])
    func
        `a switch to the workspace the other display shows only focuses that display's front window and moves the focus and the pointer there`(
            fromTheExternal: Bool
        )
    {
        var desk = desk()
        // Notes' window 21 becomes the AW2724HF's most recently focused
        // member, so it is focused over the lowest key, 13.
        desk.handle(.activated(pid: 502, focusedWindow: 21))
        focus(&desk, fromTheExternal ? external : macBook)
        let before = desk.state

        let effects = desk.handle(.switchToNumber(fromTheExternal ? 1 : 2, display: nil))

        expectInvariantsHold(desk.state)
        #expect(
            effects
                == (fromTheExternal
                    ? [
                        .focus(window: key(11), binding: terminal11),
                        .movePointer(to: frame(of: 11).center, display: macBookDisplay.frame),
                    ]
                    : [
                        .focus(window: key(21), binding: notes21),
                        .movePointer(to: frame(of: 21).center, display: externalDisplay.frame),
                    ]))
        #expect(desk.state.focusedDisplay == (fromTheExternal ? macBook : external))
        #expect(desk.state.desk == before.desk)
        #expect(desk.state.windows == before.windows)
    }

    @Test
    func `with show all on, the same collision ends it with the re-assert of every display, then the focus there`() {
        var desk = desk()
        focus(&desk, external)
        desk.handle(.showAll)
        var expected = desk.state
        let reassert = expected.handle(.switchTo(workspace2))

        let effects = desk.handle(.switchToNumber(1, display: nil))

        expectInvariantsHold(desk.state)
        #expect(reassert.contains { names($0, terminal12) } && reassert.contains { names($0, mail31) })
        #expect(reassert.last == .announce("Show all ended"))
        #expect(
            effects == reassert.dropLast() + [
                .focus(window: key(11), binding: terminal11),
                .movePointer(to: frame(of: 11).center, display: macBookDisplay.frame),
                .announce("Show all ended"),
            ])
        #expect(desk.state.desk == expected.desk)
        #expect(desk.state.desk.view == .normal)
        #expect(desk.state.focusedDisplay == macBook)
    }

    @Test
    func
        `a switch to the workspace the other display shows with no window there activates koko and moves the pointer to the centre of that display`()
    {
        var desk = desk()
        focus(&desk, external)
        for window: UInt32 in [13, 21] {
            desk.handle(.activated(pid: window == 13 ? 501 : 502, focusedWindow: window))
            desk.handle(.sendFrontWindow(toNumber: 3))
        }
        #expect(desk.state.workspaces.first { $0.id == workspace2 }?.members.isEmpty == true)
        focus(&desk, macBook)

        let effects = desk.handle(.switchToNumber(2, display: nil))

        expectInvariantsHold(desk.state)
        #expect(
            effects == [
                .activateKoko,
                .movePointer(to: externalDisplay.visibleFrame.center, display: externalDisplay.frame),
            ])
        #expect(desk.state.focusedDisplay == external)
    }

    @Test(arguments: [2, 3])
    func `a menu row switch that keeps the focused display moves no pointer`(number: Int) {
        var desk = desk()
        focus(&desk, external)

        let effects = desk.handle(.switchTo(WorkspaceID(rawValue: number)))

        expectInvariantsHold(desk.state)
        #expect(desk.state.focusedDisplay == external)
        #expect(!effects.contains(where: Self.isPointerMove))
    }

    /// A pointer move while the button holds a window would make the next
    /// drag event read the other display, and the window would jump there.
    @Test func `a switch to the workspace the other display shows during a drag moves no pointer`() {
        var desk = desk()
        focus(&desk, macBook)
        let titleBar = CGPoint(x: 440, y: 70)
        desk.handle(.pointer(.down(location: titleBar, window: Fixtures.listed(11, pid: 501, bounds: frame(of: 11)))))
        #expect(desk.state.drag != .idle)

        let effects = desk.handle(.switchToNumber(2, display: nil))

        #expect(effects.contains { names($0, notes21) || names($0, terminal13) })
        #expect(!effects.contains(where: Self.isPointerMove))
    }

    /// A window across two displays can have its centre off the display
    /// that shows its workspace: the pointer must still land on that display.
    @Test func `a focused window centred off its display sends the pointer to the nearest point of that display`() {
        var desk = desk()
        desk.handle(.activated(pid: 502, focusedWindow: 21))
        let straddling = Frame(x: -142, y: -400, width: 960, height: 1000)
        desk.state.windows[key(21)]?.visibility = .shown(frame: straddling)
        focus(&desk, macBook)

        let effects = desk.handle(.switchToNumber(2, display: nil))

        guard case .movePointer(let point, let display)? = effects.last else {
            Issue.record("no pointer move: \(effects)")
            return
        }
        #expect(display == externalDisplay.frame)
        #expect(externalDisplay.visibleFrame.rect.contains(point))
        #expect(point.x == straddling.center.x)
    }

    @Test(arguments: [false, true])
    func `with pointerFollowsDisplay off, sent before the launch or the relaunch, the same switch moves no pointer`(
        relaunches: Bool
    ) {
        var desk = desk(pointerFollowsDisplay: relaunches)
        if relaunches {
            var state = WorkspaceState()
            _ = state.handle(.setPointerFollowsDisplay(false))
            _ = state.handle(
                .launched(persisted: desk.state, observation: desk.observation(), bootSession: Fixtures.bootSession))
            #expect(state.desk.shown == desk.state.desk.shown)
            desk.state = state
        }
        focus(&desk, macBook)

        let effects = desk.handle(.switchToNumber(2, display: nil))

        expectInvariantsHold(desk.state)
        #expect(desk.state.focusedDisplay == external)
        #expect(effects.contains { names($0, notes21) || names($0, terminal13) })
        #expect(!effects.contains(where: Self.isPointerMove))
    }

    @Test func `with the AW2724HF focused, show all again parks the hidden windows and focuses its front window`() {
        var desk = desk()
        focus(&desk, external)
        desk.handle(.showAll)
        let shown = desk.state.desk.shown

        let effects = desk.handle(.showAll)

        expectInvariantsHold(desk.state)
        #expect(
            effects == [
                .park(
                    window: key(12), binding: terminal12,
                    position: parkPoint(on: macBookDisplay, app: "com.apple.Terminal", width: 600)),
                .park(
                    window: key(31), binding: mail31,
                    position: parkPoint(on: macBookDisplay, app: "com.apple.mail", width: 600)),
                .focus(window: key(13), binding: terminal13),
            ])
        #expect(desk.state.desk.view == .normal)
        #expect(desk.state.desk.shown == shown)
        #expect(desk.state.focusedDisplay == external)
    }

    @Test func `⌃⌥⌘B on the AW2724HF toggles its previous workspace and leaves the MacBook alone`() {
        var desk = desk()
        focus(&desk, external)
        desk.handle(.switchTo(workspace3))
        let macBookWindow = desk.state.windows[key(11)]
        let macBookPrevious = desk.state.desk.previous[macBook]

        let back = desk.handle(.switchToPrevious)

        expectInvariantsHold(desk.state)
        #expect(desk.state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(desk.state.desk.previous[external] == workspace3)
        #expect(desk.state.desk.previous[macBook] == macBookPrevious)
        #expect(!back.contains { names($0, terminal11) })

        let again = desk.handle(.switchToPrevious)

        expectInvariantsHold(desk.state)
        #expect(desk.state.desk.shown == [macBook: workspace1, external: workspace3])
        #expect(desk.state.desk.previous[external] == workspace2)
        #expect(desk.state.desk.previous[macBook] == macBookPrevious)
        #expect(!again.contains { names($0, terminal11) })
        #expect(desk.state.windows[key(11)] == macBookWindow)
    }

    /// A switch event by number or by id, naming `display`.
    enum SwitchForm: CaseIterable {
        case number, workspace

        func event(_ display: DisplayID?) -> Event {
            switch self {
            case .number: .switchToNumber(3, display: display)
            case .workspace: .switchTo(WorkspaceID(rawValue: 3), display: display)
            }
        }
    }

    @Test(arguments: SwitchForm.allCases)
    func
        `a switch naming a display shows the workspace there, a row naming none the focused display, a number naming none its own display, and one naming a display that is gone changes nothing`(
            form: SwitchForm
        )
    {
        var desk = desk()
        focus(&desk, external)
        var named = desk
        var gone = desk
        var none = desk

        named.handle(form.event(macBook))
        let goneEffects = gone.handle(form.event(DisplayID(uuid: "GONE", index: 0)))
        none.handle(form.event(nil))

        expectInvariantsHold(named.state)
        expectInvariantsHold(none.state)
        #expect(named.state.desk.shown == [macBook: workspace3, external: workspace2])
        // Workspace 3's windows are parked on the MacBook, its own display.
        #expect(
            none.state.desk.shown
                == (form == .number
                    ? [macBook: workspace3, external: workspace2] : [macBook: workspace1, external: workspace3]))
        #expect(goneEffects == [])
        #expect(gone.state == desk.state)
    }

    @Test func `a switch to a number no workspace has, naming a display that is gone, announces nothing`() {
        var desk = desk()
        let before = desk.state

        let effects = desk.handle(.switchToNumber(9, display: DisplayID(uuid: "GONE", index: 0)))

        #expect(effects == [])
        #expect(desk.state == before)
    }

    // MARK: Frames on another display

    @Test
    func
        `a workspace switched onto the AW2724HF gets its zone fractions there and a placement resolving to nothing its mapped last shown frame`()
        throws
    {
        var desk = desk()
        let index = try #require(desk.state.workspaces.firstIndex { $0.id == workspace3 })
        let configuration = desk.state.currentConfiguration
        let layout = try #require(desk.state.workspaces[index].arrangements[configuration]?.zoneLayout)
        let zone = try #require(layout.zones.first)
        let members = desk.state.workspaces[index].members.values
        let vim = try #require(members.first { $0.window == key(12) }?.id)
        let mail = try #require(members.first { $0.window == key(31) }?.id)
        desk.state.workspaces[index].arrangements[configuration]?.placements[mail] = .zone(
            id: zone.id, display: macBook)
        desk.state.workspaces[index].arrangements[configuration]?.placements[vim] = .zone(
            id: ZoneID(rawValue: 999), display: macBook)
        focus(&desk, external)

        let effects = desk.handle(.switchTo(workspace3))

        expectInvariantsHold(desk.state)
        let zoneFrame = Frame(ZoneGeometry.frame(for: zone.rect.fraction, in: externalDisplay.visibleFrame.rect))
        #expect(effects.contains(.restore(window: key(31), binding: mail31, frame: zoneFrame)))
        #expect(effects.contains(.restore(window: key(12), binding: terminal12, frame: onTheExternal(frame(of: 12)))))
    }

    /// Mapped proportionally between visible frames, a centre in the
    /// MacBook's menu bar would land above the AW2724HF.
    @Test func `a last shown frame centred in the MacBook's menu bar comes back with its centre on the AW2724HF`()
        throws
    {
        var desk = desk()
        let index = try #require(desk.state.workspaces.firstIndex { $0.id == workspace3 })
        let configuration = desk.state.currentConfiguration
        let vim = try #require(desk.state.workspaces[index].members.values.first { $0.window == key(12) }?.id)
        desk.state.workspaces[index].arrangements[configuration]?.placements[vim] = .zone(
            id: ZoneID(rawValue: 999), display: macBook)
        let inTheMenuBar = Frame(x: 700, y: -199, width: 600, height: 400)
        desk.state.windows[key(12)]?.visibility = .parked(lastShown: inTheMenuBar)
        expectInvariantsHold(desk.state)
        focus(&desk, external)

        desk.handle(.switchTo(workspace3))

        expectInvariantsHold(desk.state)
        let restored = try #require(desk.frames[12])
        #expect(externalDisplay.frame.rect.contains(restored.center))
        #expect(restored.width == onTheExternal(inTheMenuBar).width)
        #expect(restored.height == onTheExternal(inTheMenuBar).height)
    }

    // MARK: ⌘Tab, Dock and comebacks

    @Test(arguments: [true, false])
    func `activating a parked window of an app with a shown member on each display focuses the focused display's one`(
        isTheExternalFocused: Bool
    ) {
        var desk = desk()
        focus(&desk, isTheExternalFocused ? external : macBook)
        let before = desk.state.desk

        let effects = desk.handle(.activated(pid: 501, focusedWindow: 12))

        expectInvariantsHold(desk.state)
        #expect(
            effects == [
                isTheExternalFocused
                    ? .focus(window: key(13), binding: terminal13) : .focus(window: key(11), binding: terminal11)
            ])
        #expect(desk.state.desk == before)
        #expect(desk.state.focusedDisplay == (isTheExternalFocused ? external : macBook))
    }

    /// The AW2724HF switched to Workspace 3, so Workspace 2 is hidden with
    /// its windows parked at the AW2724HF's corner (with `minimizingNotes`,
    /// Notes' window 21 minimized first, so it stays shown and left alone);
    /// then the focus goes to `focused`.
    private func externalWorkspaceHidden(focused: DisplayID, minimizingNotes: Bool = false) -> SimulatedDesk {
        var desk = desk()
        focus(&desk, external)
        if minimizingNotes {
            desk.minimized.insert(21)
            desk.observe()
            #expect(desk.state.windows[key(21)]?.isLeftAlone == true)
        }
        desk.handle(.switchTo(workspace3))
        focus(&desk, focused)
        expectInvariantsHold(desk.state)
        #expect(desk.state.desk.shown == [macBook: workspace1, external: workspace3])
        return desk
    }

    @Test
    func
        `with focus on the MacBook, ⌘Tab to a parked window last shown on the AW2724HF shows its workspace on the MacBook`()
    {
        var desk = externalWorkspaceHidden(focused: macBook)

        let effects = desk.handle(.activated(pid: 502, focusedWindow: 21))

        expectInvariantsHold(desk.state)
        #expect(desk.state.desk.shown == [macBook: workspace2, external: workspace3])
        #expect(desk.state.desk.previous[macBook] == workspace1)
        #expect(
            effects == [
                .restore(window: key(13), binding: terminal13, frame: onTheMacBook(frame(of: 13))),
                .restore(window: key(21), binding: notes21, frame: onTheMacBook(frame(of: 21))),
                .park(
                    window: key(11), binding: terminal11,
                    position: parkPoint(on: macBookDisplay, app: "com.apple.Terminal", width: 800)),
                .focus(window: key(21), binding: notes21),
            ])
        #expect(desk.state.focusedDisplay == macBook)
    }

    @Test func `with focus on the AW2724HF, ⌘Tab to a parked window last shown there shows its workspace there`() {
        var desk = externalWorkspaceHidden(focused: external)

        let effects = desk.handle(.activated(pid: 502, focusedWindow: 21))

        expectInvariantsHold(desk.state)
        #expect(desk.state.desk.shown == [macBook: workspace1, external: workspace2])
        #expect(desk.state.desk.previous[external] == workspace3)
        #expect(effects.contains(.restore(window: key(21), binding: notes21, frame: frame(of: 21))))
        #expect(!effects.contains { names($0, terminal11) })
        #expect(effects.last == .focus(window: key(21), binding: notes21))
    }

    @Test(arguments: [true, false])
    func `a comeback of a shown window of a hidden workspace shows its workspace on the focused display`(
        isTheExternalFocused: Bool
    ) {
        let focused = isTheExternalFocused ? external : macBook
        var desk = externalWorkspaceHidden(focused: focused, minimizingNotes: true)
        #expect(desk.state.windows[key(21)]?.visibility == .shown(frame: frame(of: 21)))

        desk.minimized.remove(21)
        let effects = desk.observe()

        expectInvariantsHold(desk.state)
        #expect(desk.state.desk.shown[focused] == workspace2)
        #expect(
            desk.state.desk.shown[isTheExternalFocused ? macBook : external]
                == (isTheExternalFocused ? workspace1 : workspace3))
        #expect(effects.last == .focus(window: key(21), binding: notes21))
        #expect(desk.state.windows[key(21)]?.display == focused)
    }
}
