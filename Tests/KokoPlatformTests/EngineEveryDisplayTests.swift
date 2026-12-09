import CoreGraphics
import Foundation
import KokoCore
import KokoPlatform
import Testing

/// The Engine on the owner's displays (ADR-0010): a window on the display
/// other than the main one is a member of the workspace shown there, a
/// window dragged there becomes one and one another app moved there is put
/// back, a switch on the main display moves none of that display's windows,
/// and a switch acts on the focused display.
@MainActor
struct EngineEveryDisplayTests {
    private let scheduler = FakeScheduler()
    private let file = FakeRuntimeStateFile()

    struct Arrangement: Sendable, CustomTestStringConvertible {
        let name: String
        let displays: [Display]
        /// A frame centred on the main display, one on the other display, and
        /// another one there for a window moved onto it.
        let onMain: Frame
        let onOther: Frame
        let movedToOther: Frame

        var testDescription: String { name }
    }

    nonisolated static let arrangements = [
        Arrangement(
            name: "A", displays: OwnerDisplays.arrangementA, onMain: Frame(x: 40, y: 60, width: 800, height: 500),
            onOther: Frame(x: -142, y: -950, width: 960, height: 630),
            movedToOther: Frame(x: 300, y: -700, width: 800, height: 500)),
        Arrangement(
            name: "B", displays: OwnerDisplays.arrangementB, onMain: Frame(x: 40, y: 60, width: 800, height: 500),
            onOther: Frame(x: 400, y: 1200, width: 600, height: 400),
            movedToOther: Frame(x: 500, y: 1300, width: 800, height: 500)),
    ]

    private static func app(pid: Int32, _ bundleID: String, windowID: UInt32, frame: Frame) -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: bundleID), pid: pid, processStart: Double(pid) * 10,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID, frame: frame)
            ]))
    }

    /// An Engine launched on `arrangement`'s displays over `windowSystem`.
    private func launchedEngine(_ arrangement: Arrangement, _ windowSystem: FakeWindowSystem) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: arrangement.displays), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        await engine.process(
            .launched(
                persisted: nil, observation: await windowSystem.observe(displays: arrangement.displays, time: .zero),
                bootSession: BootSessionID(rawValue: 1)))
        return engine
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func `a window on the other display joins its workspace and a switch on the main display leaves it alone`(
        arrangement: Arrangement
    ) async throws {
        let terminal = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
        let notes = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther),
        ])
        let engine = await launchedEngine(arrangement, windowSystem)

        let other = try #require(arrangement.displays.first { !$0.isMain })
        let shownThere = try #require(engine.state.desk.shown[other.id])
        let notesKey = try #require(engine.state.windows.values.first { $0.binding == notes }?.key)
        #expect(engine.state.windows[notesKey]?.display == other.id)
        #expect(
            engine.state.workspaces.first { $0.id == shownThere }?.members.values.map(\.window) == [notesKey])
        #expect(engine.state.invariantViolations() == [])

        await engine.process(.newWorkspace)
        await engine.waitForEffects()

        #expect(engine.state.invariantViolations() == [])
        #expect(windowSystem.calls.count { if case .park(terminal, _) = $0 { true } else { false } } == 1)
        #expect(
            !windowSystem.calls.contains { call in
                switch call {
                case .restore(let binding, _), .park(let binding, _), .focus(let binding): binding == notes
                case .activateKoko: false
                }
            })
        #expect(windowSystem.frame(of: 21) == arrangement.onOther)
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements, [false, true])
    func `a switch to the workspace the other display shows moves the pointer there, unless it is there already`(
        arrangement: Arrangement, isAlreadyThere: Bool
    ) async throws {
        let notes = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther),
        ])
        let engine = await launchedEngine(arrangement, windowSystem)
        let other = try #require(arrangement.displays.first { !$0.isMain })
        let shownThere = try #require(engine.state.desk.shown[other.id])
        // A corner of the other display's whole frame, outside its visible frame.
        let onOther = CGPoint(x: other.frame.x + 2, y: other.frame.y + 2)
        windowSystem.pointer = isAlreadyThere ? onOther : arrangement.onMain.center

        await engine.process(.switchTo(shownThere))
        await engine.waitForEffects()

        #expect(engine.state.focusedDisplay == other.id)
        #expect(windowSystem.calls.last == .focus(notes))
        #expect(windowSystem.warps == (isAlreadyThere ? [] : [arrangement.onOther.center]))
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func `koko switch with no display to the workspace the other display shows gives it the keyboard, not the pointer`(
        arrangement: Arrangement
    ) async throws {
        let notes = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther),
        ])
        let engine = await launchedEngine(arrangement, windowSystem)
        let other = try #require(arrangement.displays.first { !$0.isMain })
        let shownThere = try #require(engine.state.desk.shown[other.id])
        windowSystem.pointer = arrangement.onMain.center
        let shown = engine.state.desk.shown

        // The events `koko switch` sends; this Engine runs no loop to answer a request.
        let resolved = try CommandResolver.resolveSwitch(
            workspace: "id:\(shownThere.rawValue)", display: nil, in: engine.state
        ).get()
        for event in resolved.events { await engine.process(event) }
        await engine.waitForEffects()

        #expect(resolved.resolution.display == other.id)
        #expect(engine.state.desk.shown == shown)
        #expect(engine.state.focusedDisplay == other.id)
        #expect(windowSystem.calls.last == .focus(notes))
        #expect(windowSystem.warps == [])
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func `a window another app moved onto the other display is put back on the main display, in its workspace`(
        arrangement: Arrangement
    ) async throws {
        let terminal = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther),
        ])
        let engine = await launchedEngine(arrangement, windowSystem)
        let main = try #require(arrangement.displays.first { $0.isMain })
        let terminalKey = try #require(engine.state.windows.values.first { $0.binding == terminal }?.key)
        let shownOnMain = try #require(engine.state.desk.shown[main.id])

        windowSystem.move(terminal) { $0 = arrangement.movedToOther }
        await engine.process(
            .observed(await windowSystem.observe(displays: arrangement.displays, time: .seconds(1))))
        await engine.waitForEffects()

        #expect(engine.state.invariantViolations() == [])
        #expect(windowSystem.calls.contains { if case .restore(terminal, _) = $0 { true } else { false } })
        #expect(windowSystem.frame(of: 11) == arrangement.onMain)
        #expect(owner(of: terminalKey, in: engine) == shownOnMain)
        #expect(engine.state.windows[terminalKey]?.display == main.id)
    }

    @Test(arguments: [false, true], [false, true])
    func `taking back the workspace closes build and its prompt even while physical moves wait for mouse up`(
        isMouseDown: Bool, templatePrompt: Bool
    ) async throws {
        let arrangement = Self.arrangements[0]
        let windows = FakeWindowSystem(apps: [
            Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther)
        ])
        let engine = await launchedEngine(arrangement, windows)
        let survivor = try #require(arrangement.displays.first { $0.isMain })
        let external = try #require(arrangement.displays.first { !$0.isMain })
        let held = try #require(engine.state.desk.shown[external.id])
        let binding = LiveBinding(pid: 502, processStart: 5020, windowID: 21)
        windows.move(binding) { $0 = arrangement.onMain }
        await engine.process(.observed(await windows.observe(displays: [survivor], time: .seconds(1))))
        await engine.waitForEffects()
        #expect(engine.state.desk.held[survivor.id] == held)
        await engine.process(.setBuildMode(true))
        #expect(BuildModePanelModel(engine.state)?.workspace == held)
        #expect(ZoneOverlayModel(engine.state).display == survivor.id)
        if templatePrompt { engine.openSaveTemplate() } else { engine.openNewVariant() }
        #expect(templatePrompt ? engine.isNamingTemplate : engine.isNamingVariant)

        let calls = windows.calls.count
        var replug = await windows.observe(displays: arrangement.displays, time: .seconds(2))
        replug.isLeftMouseDown = isMouseDown
        await engine.process(.observed(replug))
        await engine.waitForEffects()
        #expect(engine.state.desk.shown[external.id] == held)
        #expect(engine.state.desk.view == .normal)
        #expect(engine.state.desk.buildDisplay == nil)
        #expect(BuildModePanelModel(engine.state) == nil)
        #expect(ZoneOverlayModel(engine.state).display == nil)
        #expect(!engine.isNamingTemplate && !engine.isNamingVariant)
        if isMouseDown {
            #expect(windows.calls.count == calls)
            await engine.process(.observed(await windows.observe(displays: arrangement.displays, time: .seconds(3))))
            await engine.waitForEffects()
        }
        let restored = try #require(windows.frame(of: 21))
        #expect(external.frame.rect.contains(restored.center))
    }

    /// Holds ⇧ so that the drop does not snap into the other display's zone.
    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func
        `a window dragged onto the other display moves to its workspace and a switch on the main display leaves it alone`(
            arrangement: Arrangement
        ) async throws
    {
        let terminal = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther),
        ])
        let engine = await launchedEngine(arrangement, windowSystem)
        let main = try #require(arrangement.displays.first { $0.isMain })
        let other = try #require(arrangement.displays.first { !$0.isMain })
        let terminalKey = try #require(engine.state.windows.values.first { $0.binding == terminal }?.key)
        let member = try #require(
            engine.state.workspaces.first { $0.id == engine.state.desk.shown[main.id] }?.members.values
                .first { $0.window == terminalKey }?.id)
        let (start, moved) = (arrangement.onMain, arrangement.movedToOther)
        let cursor = CGPoint(x: moved.x + 100, y: moved.y + 10)
        let underCursor = WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: start)

        await engine.process(.pointer(.down(location: CGPoint(x: start.x + 100, y: start.y + 10), window: underCursor)))
        windowSystem.move(terminal) { $0 = moved }
        await engine.process(.pointer(.dragged(location: cursor, frame: moved)))
        await engine.process(.pointer(.shiftChanged(isShiftDown: true)))
        await engine.process(.pointer(.up(location: cursor, frame: moved)))
        await engine.process(
            .observed(await windowSystem.observe(displays: arrangement.displays, time: .seconds(1))))
        await engine.waitForEffects()

        #expect(engine.state.invariantViolations() == [])
        let shownThere = try #require(engine.state.workspaces.first { $0.id == engine.state.desk.shown[other.id] })
        #expect(shownThere.members[member]?.window == terminalKey)
        #expect(
            shownThere.arrangements[engine.state.currentConfiguration]?.placements[member]
                == .free(frame: arrangement.movedToOther, display: other.id))
        #expect(engine.state.windows[terminalKey]?.display == other.id)

        await engine.process(.newWorkspace)
        await engine.waitForEffects()

        #expect(engine.state.invariantViolations() == [])
        #expect(
            !windowSystem.calls.contains { call in
                switch call {
                case .restore(let binding, _), .park(let binding, _), .focus(let binding): binding == terminal
                case .activateKoko: false
                }
            })
        #expect(windowSystem.frame(of: 11) == arrangement.movedToOther)
    }

    /// An Engine on `arrangement` with Terminal's window 11 on the main
    /// display (Workspace 1) and Notes' window 21 on the other one
    /// (Workspace 2), and an empty, hidden Workspace 3.
    private func withAHiddenWorkspace(
        _ arrangement: Arrangement, _ windowSystem: FakeWindowSystem
    ) async throws -> Engine {
        let engine = await launchedEngine(arrangement, windowSystem)
        await engine.process(.newWorkspace)
        await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
        await engine.waitForEffects()
        let main = try #require(arrangement.displays.first { $0.isMain })
        let other = try #require(arrangement.displays.first { !$0.isMain })
        #expect(engine.state.desk.shown == [main.id: WorkspaceID(rawValue: 1), other.id: WorkspaceID(rawValue: 2)])
        #expect(engine.state.workspaces.count == 3)
        return engine
    }

    /// A point on `display`'s bare desktop, inside its visible frame.
    private static func bareDesktop(of display: Display) -> CGPoint {
        let area = display.visibleFrame
        return CGPoint(x: area.x + area.width - 20, y: area.y + area.height - 20)
    }

    /// After `focusing` puts the focus and the pointer on `focused`,
    /// `switching`, ⌃⌥⌘3 or `koko://switch?number=3` as each sends it, shows
    /// the empty hidden Workspace 3 on `target` alone, whatever display has
    /// the focus (ADR-0017): the window shown there parks, the other
    /// display's window gets no call, and the pointer moves onto `target`.
    /// With `preferring`, Workspace 3 prefers that display's slot first.
    private func expectWorkspace3Shown(
        on target: DisplayID, _ arrangement: Arrangement, focused: DisplayID, preferring: DisplayID? = nil,
        focusing: (Engine, Display) async -> Void, switching: Event
    ) async throws {
        let terminal = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
        let notes = LiveBinding(pid: 502, processStart: 5_020, windowID: 21)
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther),
        ])
        let engine = try await withAHiddenWorkspace(arrangement, windowSystem)
        let main = try #require(arrangement.displays.first { $0.isMain })
        let other = try #require(arrangement.displays.first { !$0.isMain })
        let focusedDisplay = try #require(arrangement.displays.first { $0.id == focused })
        let targetDisplay = try #require(arrangement.displays.first { $0.id == target })
        if let preferring {
            let profile = DisplayProfile(
                name: "home", rules: [SlotRule(slot: "preferred", uuids: [preferring.uuid])],
                preferredDisplays: [3: "preferred"])
            await engine.process(.displayProfilesChanged(profiles: [profile], active: nil))
            await engine.process(.displayProfilesChanged(profiles: [profile], active: "home"))
        }
        await focusing(engine, focusedDisplay)
        windowSystem.pointer = Self.bareDesktop(of: focusedDisplay)
        #expect(engine.state.focusedDisplay == focused)
        let callsBefore = windowSystem.calls.count

        await engine.process(switching)
        await engine.waitForEffects()

        let calls = windowSystem.calls.dropFirst(callsBefore)
        let (parked, untouched) = target == main.id ? (terminal, notes) : (notes, terminal)
        #expect(engine.state.invariantViolations() == [])
        #expect(
            engine.state.desk.shown
                == (target == main.id
                    ? [main.id: WorkspaceID(rawValue: 3), other.id: WorkspaceID(rawValue: 2)]
                    : [main.id: WorkspaceID(rawValue: 1), other.id: WorkspaceID(rawValue: 3)]))
        #expect(engine.state.focusedDisplay == target)
        #expect(calls.contains { if case .park(parked, _) = $0 { true } else { false } })
        #expect(
            !calls.contains { call in
                switch call {
                case .restore(let binding, _), .park(let binding, _), .focus(let binding): binding == untouched
                case .activateKoko: false
                }
            })
        #expect(
            windowSystem.frame(of: untouched.windowID) == (target == main.id ? arrangement.onOther : arrangement.onMain)
        )
        #expect(windowSystem.warps == (focused == target ? [] : [targetDisplay.visibleFrame.center]))
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func `a hotkey press after an activation on the other display shows an empty hidden workspace on the main display`(
        arrangement: Arrangement
    ) async throws {
        let hotkey = try #require(
            HotkeySettings().bindings.first {
                $0.keys == KeyCombination("3", modifiers: [.control, .option, .command])
            })
        let main = try #require(arrangement.displays.first { $0.isMain })
        let other = try #require(arrangement.displays.first { !$0.isMain })
        try await expectWorkspace3Shown(
            on: main.id, arrangement, focused: other.id,
            focusing: { engine, _ in await engine.process(.activated(pid: 502, focusedWindow: 21)) },
            switching: hotkey.event)
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func
        `a mouse-down on the other display then a switch URL without a display shows an empty hidden workspace on the main display`(
            arrangement: Arrangement
        ) async throws
    {
        let url = try #require(URL(string: "koko://switch?number=3"))
        let number = try #require(SwitchURL.number(in: url))
        let main = try #require(arrangement.displays.first { $0.isMain })
        let other = try #require(arrangement.displays.first { !$0.isMain })
        try await expectWorkspace3Shown(
            on: main.id, arrangement, focused: other.id,
            focusing: { engine, display in
                await engine.process(.pointer(.down(location: Self.bareDesktop(of: display), window: nil)))
            },
            switching: .switchToNumber(number, display: SwitchURL.display(in: url)))
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func
        `a mouse-down on the built-in display then a switch URL without a display shows a hidden workspace on the AW2724HF it prefers`(
            arrangement: Arrangement
        ) async throws
    {
        let url = try #require(URL(string: "koko://switch?number=3"))
        let number = try #require(SwitchURL.number(in: url))
        try await expectWorkspace3Shown(
            on: OwnerDisplays.externalID, arrangement, focused: OwnerDisplays.macBookID,
            preferring: OwnerDisplays.externalID,
            focusing: { engine, display in
                await engine.process(.pointer(.down(location: Self.bareDesktop(of: display), window: nil)))
            },
            switching: .switchToNumber(number, display: SwitchURL.display(in: url)))
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func `a switch URL naming a display that is gone changes nothing, and switches no focused display instead`(
        arrangement: Arrangement
    ) async throws {
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther),
        ])
        let engine = try await withAHiddenWorkspace(arrangement, windowSystem)
        let other = try #require(arrangement.displays.first { !$0.isMain })
        let bareDesktop = CGPoint(x: other.frame.x + other.frame.width - 20, y: other.frame.y + 20)
        await engine.process(.pointer(.down(location: bareDesktop, window: nil)))
        #expect(engine.state.focusedDisplay == other.id)
        let url = try #require(URL(string: "koko://switch?number=3&display=GONE%230"))
        let number = try #require(SwitchURL.number(in: url))
        let display = try #require(SwitchURL.display(in: url))
        let before = engine.state
        let callsBefore = windowSystem.calls.count

        await engine.process(.switchToNumber(number, display: display))
        await engine.waitForEffects()

        #expect(engine.state == before)
        #expect(windowSystem.calls.count == callsBefore)
    }

    /// What has the focus before ⌘Tab to TextEdit, and what that app posts
    /// once TextEdit is in front. On the real Mac (2026-11-22, arrangement
    /// A) an activation from one app to another posts only NSWorkspace's
    /// activation when the activated app keeps its focused window, and
    /// Finder, losing the focus, then posts a focus change with no window.
    /// koko is not watched, so it posts nothing; TextEdit, activated from
    /// koko, posts its own focus change.
    enum FrontBeforeTab: CaseIterable, CustomTestStringConvertible {
        /// Finder activated, then its window on the AW2724HF clicked.
        case finderClickedOnTheExternal
        /// Finder activated with no focused window: the focus stays on the MacBook.
        case finderWithNoWindow
        /// koko, after the MacBook's switch to an empty workspace.
        case koko

        var testDescription: String {
            switch self {
            case .finderClickedOnTheExternal: "Finder clicked on the AW2724HF"
            case .finderWithNoWindow: "Finder with no focused window"
            case .koko: "koko"
            }
        }
    }

    /// The Issue's steps on arrangement A: Workspace 1 (TextEdit's window
    /// 11, Calculator's window 12) is hidden, parked at the MacBook's corner,
    /// because the MacBook switched to the empty Workspace 3, and the
    /// AW2724HF shows Workspace 2 (Finder's window 21). Then `front` takes
    /// the focus and TextEdit is activated, with the triggers in the order
    /// the platform sends them. The target display shows Workspace 1, with
    /// TextEdit restored there and focused.
    @Test(.timeLimit(.minutes(1)), arguments: FrontBeforeTab.allCases)
    func `⌘Tab to a parked window shows its workspace on the focused display whatever app was in front`(
        front: FrontBeforeTab
    ) async throws {
        let arrangement = Self.arrangements[0]
        let (textEdit, finder): (Int32, Int32) = (601, 603)
        let textEdit11 = LiveBinding(pid: textEdit, processStart: 6_010, windowID: 11)
        let finderFrame = arrangement.onOther
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: textEdit, "com.apple.TextEdit", windowID: 11, frame: arrangement.onMain),
            Self.app(
                pid: 602, "com.apple.calculator", windowID: 12, frame: Frame(x: 900, y: 400, width: 300, height: 400)),
            Self.app(pid: finder, "com.apple.finder", windowID: 21, frame: finderFrame),
        ])
        // The loop runs, as in the app: a scan's `observed` and `activated`
        // reach the core only through it, in the order they were sent.
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: arrangement.displays), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler)
        engine.start()
        await engine.launching?.value
        func settle() async {
            while engine.queuedEventCount > 0 { await Task.yield() }
            await engine.waitForEffects()
        }
        defer { engine.finish() }
        let (macBook, external) = (OwnerDisplays.macBookID, OwnerDisplays.externalID)
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        engine.send(.switchToNumber(3, display: nil))
        await settle()
        let textEditKey = try #require(engine.state.windows.values.first { $0.binding == textEdit11 }?.key)
        #expect(engine.state.desk.shown == [macBook: WorkspaceID(rawValue: 3), external: WorkspaceID(rawValue: 2)])
        #expect(engine.state.windows[textEditKey]?.visibility == .parked(lastShown: arrangement.onMain))

        switch front {
        case .finderClickedOnTheExternal:
            engine.send(.activated(pid: finder, focusedWindow: 21))
            let inside = CGPoint(x: finderFrame.x + 100, y: finderFrame.y + 100)
            let underCursor = WindowListEntry(windowID: 21, pid: finder, layer: 0, bounds: finderFrame)
            engine.send(.pointer(.down(location: inside, window: underCursor)))
        case .finderWithNoWindow:
            engine.send(.activated(pid: finder, focusedWindow: nil))
        case .koko:
            break
        }
        await settle()
        let target = front == .finderClickedOnTheExternal ? external : macBook
        #expect(engine.state.focusedDisplay == target)
        // The ⌘Tab comes well after the switches above focused and parked TextEdit's window.
        scheduler.advance(by: Engine.ownFocusReportTime)
        await settle()
        let callsBefore = windowSystem.calls.count

        windowSystem.frontmostWindow = 11
        engine.requestScan(thenActivate: textEdit)
        switch front {
        case .finderClickedOnTheExternal, .finderWithNoWindow:
            engine.send(.activated(pid: finder, focusedWindow: nil))
            engine.requestScan(thenActivate: finder)
        case .koko:
            engine.send(.activated(pid: textEdit, focusedWindow: 11))
            engine.requestScan(thenActivate: textEdit)
        }
        await engine.scanning?.value
        await settle()

        let calls = windowSystem.calls.dropFirst(callsBefore)
        let untouched = target == external ? (macBook, WorkspaceID(rawValue: 3)) : (external, WorkspaceID(rawValue: 2))
        #expect(engine.state.invariantViolations() == [])
        #expect(engine.state.desk.shown[target] == WorkspaceID(rawValue: 1))
        #expect(engine.state.desk.shown[untouched.0] == untouched.1)
        let display = try #require(arrangement.displays.first { $0.id == target })
        let restored = try #require(windowSystem.frame(of: 11))
        #expect(display.frame.rect.contains(restored.center))
        // Each window's calls run on its own queue: only TextEdit's own order is fixed.
        let textEditCalls = calls.filter { call in
            switch call {
            case .restore(let binding, _), .park(let binding, _), .focus(let binding): binding == textEdit11
            case .activateKoko: false
            }
        }
        #expect(textEditCalls.last == .focus(textEdit11))
        #expect(engine.state.focusedWindow == textEditKey)
    }

    // MARK: The window with the keyboard, in the platform's order

    private static let terminalPID: Int32 = 703
    private static let terminal31 = LiveBinding(pid: terminalPID, processStart: 7_030, windowID: 31)

    /// An Engine on arrangement A over `windowSystem` with its loop
    /// running, as in the app: a scan's `observed` and `activated` reach the
    /// core only through it, in the order they were sent.
    private func runningEngine(_ windowSystem: FakeWindowSystem) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: Self.arrangements[0].displays), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: scheduler)
        engine.start()
        await engine.launching?.value
        await settle(engine)
        return engine
    }

    /// Lets the scan in flight and every queued event reach the core, and
    /// the effects they start finish.
    private func settle(_ engine: Engine) async {
        await engine.scanning?.value
        while engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()
    }

    /// `open -a Terminal` as the real Mac reported it on 2026-11-22: the app
    /// is activated before Accessibility lists its window, so the scan that
    /// activation asks for finds none, and its window is focused before koko
    /// watches the app, so no focus change comes for it. The launch's own
    /// scan then lists the window, at `frame`, and asks for no activation.
    private func launchTerminal(_ engine: Engine, _ windowSystem: FakeWindowSystem, at frame: Frame) async {
        var terminal = Self.app(pid: Self.terminalPID, "com.apple.Terminal", windowID: 31, frame: frame)
        let opened = terminal.answer
        terminal.answer = .answered([])
        windowSystem.apps.append(terminal)
        windowSystem.frontmostWindow = Self.terminal31.windowID
        engine.requestScan(thenActivate: Self.terminalPID)
        await settle(engine)
        windowSystem.apps[windowSystem.apps.count - 1].answer = opened
        engine.requestScan()
        await settle(engine)
    }

    /// ⌃⌥⌘⇧ and `number`, as its default binding sends it.
    private func sendBinding(_ number: Int) throws -> Event {
        try #require(
            HotkeySettings().bindings.first {
                $0.keys == KeyCombination(Character("\(number)"), modifiers: [.control, .option, .command, .shift])
            }
        ).event
    }

    private func owner(of key: WindowKey, in engine: Engine) -> WorkspaceID? {
        engine.state.workspaces.first { $0.members.values.contains { $0.window == key } }?.id
    }

    /// MVP 03 Issue 19's run 1: the MacBook shows the empty Workspace 1, so
    /// koko is in front, and the AW2724HF shows Workspace 2 (Herdr, GitHub
    /// Desktop). Terminal is launched and its window opens on the MacBook,
    /// then another app moves it onto the AW2724HF by Accessibility, which
    /// only a scan sees: koko puts it back on the MacBook, in Workspace 1
    /// (crossings-and-rules owner decision 1).
    @Test(.timeLimit(.minutes(1)))
    func `a just-launched window moved onto the other display by Accessibility is put back on the MacBook`()
        async throws
    {
        let arrangement = Self.arrangements[0]
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 701, "dev.herdr.app", windowID: 21, frame: arrangement.onOther),
            Self.app(
                pid: 702, "com.github.GitHubClient", windowID: 22,
                frame: Frame(x: 900, y: -700, width: 600, height: 500)),
        ])
        let engine = await runningEngine(windowSystem)
        defer { engine.finish() }
        let (macBook, external) = (OwnerDisplays.macBookID, OwnerDisplays.externalID)
        #expect(engine.state.desk.shown == [macBook: WorkspaceID(rawValue: 1), external: WorkspaceID(rawValue: 2)])

        await launchTerminal(engine, windowSystem, at: arrangement.onMain)
        let terminalKey = try #require(engine.state.windows.values.first { $0.binding == Self.terminal31 }?.key)
        #expect(owner(of: terminalKey, in: engine) == WorkspaceID(rawValue: 1))

        let callsBefore = windowSystem.calls.count
        windowSystem.move(Self.terminal31) { $0 = arrangement.movedToOther }
        engine.requestScan()
        await settle(engine)

        let calls = windowSystem.calls.dropFirst(callsBefore)
        #expect(engine.state.invariantViolations() == [])
        #expect(owner(of: terminalKey, in: engine) == WorkspaceID(rawValue: 1))
        #expect(calls.contains { if case .restore(Self.terminal31, _) = $0 { true } else { false } })
        #expect(windowSystem.frame(of: 31) == arrangement.onMain)
        #expect(engine.state.windows[terminalKey]?.display == macBook)
    }

    /// MVP 03 Issue 19's run 2: GitHub Desktop, in Workspace 1 on the
    /// MacBook, was focused last there. Terminal is launched on the
    /// AW2724HF, so it is in Workspace 2 and in front. A
    /// mouse-down on its title bar (no activation: Terminal is already in
    /// front), a drag and a drop on the MacBook move it into Workspace 1;
    /// the scan after the drop sees it there. ⌃⌥⌘⇧2 sends Terminal back, not
    /// GitHub Desktop.
    @Test(.timeLimit(.minutes(1)))
    func `a window dragged onto the other display is sent back by the old number, not that display's last focused`()
        async throws
    {
        let arrangement = Self.arrangements[0]
        let gitHub22 = LiveBinding(pid: 702, processStart: 7_020, windowID: 22)
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 701, "dev.herdr.app", windowID: 21, frame: arrangement.onOther),
            Self.app(pid: 702, "com.github.GitHubClient", windowID: 22, frame: arrangement.onMain),
        ])
        let engine = await runningEngine(windowSystem)
        defer { engine.finish() }
        let (macBook, external) = (OwnerDisplays.macBookID, OwnerDisplays.externalID)
        let gitHubKey = try #require(engine.state.windows.values.first { $0.binding == gitHub22 }?.key)
        windowSystem.frontmostWindow = 22
        engine.send(.activated(pid: 702, focusedWindow: 22))
        await settle(engine)
        #expect(engine.state.focusedDisplay == macBook)

        let start = arrangement.movedToOther
        await launchTerminal(engine, windowSystem, at: start)
        let terminalKey = try #require(engine.state.windows.values.first { $0.binding == Self.terminal31 }?.key)
        #expect(owner(of: terminalKey, in: engine) == WorkspaceID(rawValue: 2))

        let titleBar = CGPoint(x: start.x + 100, y: start.y + 10)
        let cursor = CGPoint(x: 500, y: 200)
        let dropped = Frame(
            x: start.x + cursor.x - titleBar.x, y: start.y + cursor.y - titleBar.y, width: start.width,
            height: start.height)
        let underCursor = WindowListEntry(windowID: 31, pid: Self.terminalPID, layer: 0, bounds: start)
        engine.send(.pointer(.down(location: titleBar, window: underCursor)))
        windowSystem.move(Self.terminal31) { $0 = dropped }
        engine.send(.pointer(.dragged(location: cursor, frame: dropped)))
        engine.send(.pointer(.up(location: cursor, frame: dropped)))
        engine.requestScan()
        await settle(engine)
        #expect(owner(of: terminalKey, in: engine) == WorkspaceID(rawValue: 1))
        let callsBefore = windowSystem.calls.count

        engine.send(try sendBinding(2))
        await settle(engine)

        let calls = windowSystem.calls.dropFirst(callsBefore)
        #expect(engine.state.invariantViolations() == [])
        #expect(owner(of: terminalKey, in: engine) == WorkspaceID(rawValue: 2))
        #expect(calls.contains { if case .restore(Self.terminal31, _) = $0 { true } else { false } })
        let restored = try #require(windowSystem.frame(of: 31))
        let externalDisplay = try #require(arrangement.displays.first { $0.id == external })
        #expect(externalDisplay.frame.rect.contains(restored.center))
        #expect(owner(of: gitHubKey, in: engine) == WorkspaceID(rawValue: 1))
        #expect(
            !calls.contains { call in
                switch call {
                case .restore(let binding, _), .park(let binding, _): binding == gitHub22
                case .focus, .activateKoko: false
                }
            })
    }

    /// What reaches koko after a click on the AW2724HF's bare desktop while
    /// T3 Code's window on the MacBook has the keyboard. Finder comes to the
    /// front with no window, and one reading still names T3 Code's window
    /// after the click. Which one the real Mac sends was not probed (MVP 03
    /// Issue 22), so both are replayed.
    enum LateReading: CaseIterable, CustomTestStringConvertible {
        /// Finder's focus change asks for a scan that ends before macOS
        /// reports Finder in front, so its frontmost app is still T3 Code.
        case scanBeforeFinderIsFront
        /// T3 Code posts a focus change for its own window after it lost the
        /// keyboard, as Chrome did in the background (MVP 03 Issue 21).
        case focusChangeOfTheAppThatLostTheKeyboard

        var testDescription: String {
            switch self {
            case .scanBeforeFinderIsFront: "a scan before Finder is in front"
            case .focusChangeOfTheAppThatLostTheKeyboard: "a late focus change of T3 Code"
            }
        }
    }

    /// The Issue's steps on arrangement A: T3 Code's window 11 in Workspace
    /// 1 on the MacBook has the keyboard, GitHub Desktop's window 21 is in
    /// Workspace 2 on the AW2724HF, and Workspace 3 is empty and hidden. A
    /// click on the AW2724HF's bare desktop (the pointer service sends the
    /// mouse-down with no window and, with nothing grabbed, no mouse-up,
    /// then asks for a scan), Finder's activation with no window and `late`,
    /// in the order the platform sends them. The menu row of Workspace 3
    /// then switches the AW2724HF alone (⌃⌥⌘3 would show it on its own
    /// display, ADR-0017).
    @Test(.timeLimit(.minutes(1)), arguments: LateReading.allCases)
    func `a click on the other display's bare desktop then a menu row switches that display alone`(
        late: LateReading
    ) async throws {
        let arrangement = Self.arrangements[0]
        let (t3Code, finder): (Int32, Int32) = (801, 803)
        let t3Code11 = LiveBinding(pid: t3Code, processStart: 8_010, windowID: 11)
        let gitHub21 = LiveBinding(pid: 802, processStart: 8_020, windowID: 21)
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: t3Code, "com.t3tools.t3code", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 802, "com.github.GitHubClient", windowID: 21, frame: arrangement.onOther),
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.finder"), pid: finder, processStart: 8_030,
                activationPolicy: .regular, isKoko: false, answer: .answered([])),
        ])
        let engine = await runningEngine(windowSystem)
        defer { engine.finish() }
        let (macBook, external) = (OwnerDisplays.macBookID, OwnerDisplays.externalID)
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        await settle(engine)
        #expect(engine.state.desk.shown == [macBook: WorkspaceID(rawValue: 1), external: WorkspaceID(rawValue: 2)])
        windowSystem.frontmostWindow = 11
        engine.requestScan(thenActivate: t3Code)
        await settle(engine)
        #expect(engine.state.focusedDisplay == macBook)

        let bareDesktop = CGPoint(x: 1582, y: -105)
        engine.send(.pointer(.down(location: bareDesktop, window: nil)))
        engine.requestScan()
        switch late {
        case .scanBeforeFinderIsFront:
            engine.send(.activated(pid: finder, focusedWindow: nil))
            engine.requestScan(thenActivate: finder)
            await settle(engine)
            windowSystem.frontmostWindow = nil
            engine.requestScan(thenActivate: finder)
        case .focusChangeOfTheAppThatLostTheKeyboard:
            windowSystem.frontmostWindow = nil
            engine.requestScan(thenActivate: finder)
            engine.send(.activated(pid: finder, focusedWindow: nil))
            engine.requestScan(thenActivate: finder)
            await settle(engine)
            engine.send(.activated(pid: t3Code, focusedWindow: 11))
            engine.requestScan(thenActivate: t3Code)
        }
        await settle(engine)
        #expect(engine.state.focusedDisplay == external)
        let callsBefore = windowSystem.calls.count

        engine.send(.switchTo(WorkspaceID(rawValue: 3)))
        await settle(engine)

        let calls = windowSystem.calls.dropFirst(callsBefore)
        #expect(engine.state.invariantViolations() == [])
        #expect(engine.state.desk.shown == [macBook: WorkspaceID(rawValue: 1), external: WorkspaceID(rawValue: 3)])
        #expect(calls.contains { if case .park(gitHub21, _) = $0 { true } else { false } })
        #expect(
            !calls.contains { call in
                switch call {
                case .restore(let binding, _), .park(let binding, _), .focus(let binding): binding == t3Code11
                case .activateKoko: false
                }
            })
        #expect(windowSystem.frame(of: 11) == arrangement.onMain)
    }

    /// The Issue's desk, then a click on the AW2724HF's bare desktop whose
    /// scan finds Finder in front with no window, and ⌘Tab back to T3
    /// Code's window 11 on the MacBook, whose scan names it in front.
    /// ⌃⌥⌘⇧3 sends it to Workspace 3, which empties Workspace 1, so koko
    /// activates itself. The keyboard stays on the MacBook (owner answer
    /// 5): ⌃⌥⌘3 then switches the MacBook alone.
    @Test(.timeLimit(.minutes(1)))
    func `after a bare-desktop click and ⌘Tab back, a send that activates koko keeps the display sent from`()
        async throws
    {
        let arrangement = Self.arrangements[0]
        let (t3Code, finder, koko): (Int32, Int32, Int32) = (801, 803, 804)
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: t3Code, "com.t3tools.t3code", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 802, "com.github.GitHubClient", windowID: 21, frame: arrangement.onOther),
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.finder"), pid: finder, processStart: 8_030,
                activationPolicy: .regular, isKoko: false, answer: .answered([])),
        ])
        let engine = await runningEngine(windowSystem)
        defer { engine.finish() }
        let (macBook, external) = (OwnerDisplays.macBookID, OwnerDisplays.externalID)
        engine.send(.newWorkspace)
        engine.send(.switchTo(WorkspaceID(rawValue: 1)))
        await settle(engine)
        windowSystem.frontmostWindow = 11
        engine.requestScan(thenActivate: t3Code)
        await settle(engine)

        engine.send(.pointer(.down(location: CGPoint(x: 1582, y: -105), window: nil)))
        windowSystem.frontmostWindow = nil
        engine.requestScan()
        engine.send(.activated(pid: finder, focusedWindow: nil))
        engine.requestScan(thenActivate: finder)
        await settle(engine)
        #expect(engine.state.focusedDisplay == external)
        windowSystem.frontmostWindow = 11
        engine.send(.activated(pid: t3Code, focusedWindow: 11))
        engine.requestScan(thenActivate: t3Code)
        await settle(engine)
        #expect(engine.state.focusedDisplay == macBook)

        let callsBefore = windowSystem.calls.count
        engine.send(try sendBinding(3))
        await settle(engine)
        #expect(windowSystem.calls.dropFirst(callsBefore).contains(.activateKoko))
        // koko's activation, as the app's own trigger reports it.
        windowSystem.frontmostWindow = nil
        engine.send(.activated(pid: koko, focusedWindow: nil))
        await settle(engine)
        #expect(engine.state.focusedDisplay == macBook)

        let hotkey = try #require(
            HotkeySettings().bindings.first {
                $0.keys == KeyCombination("3", modifiers: [.control, .option, .command])
            })
        engine.send(hotkey.event)
        await settle(engine)

        #expect(engine.state.invariantViolations() == [])
        #expect(engine.state.desk.shown == [macBook: WorkspaceID(rawValue: 3), external: WorkspaceID(rawValue: 2)])
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func `Rename… opens for the workspace of the other display while that display has the focus`(
        arrangement: Arrangement
    ) async throws {
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther),
        ])
        let engine = await launchedEngine(arrangement, windowSystem)
        let other = try #require(arrangement.displays.first { !$0.isMain })
        await engine.process(.activated(pid: 502, focusedWindow: 21))
        #expect(engine.state.focusedDisplay == other.id)

        engine.openRename()

        #expect(engine.renaming == engine.state.desk.shown[other.id])
    }

    @Test(.timeLimit(.minutes(1)))
    func
        `on arrangement A a seated app's new window on the AW2724HF is restored to its zone inside the AW's visible frame`()
        async throws
    {
        let arrangement = Self.arrangements[0]
        var notes = Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther)
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: arrangement.onMain), notes,
        ])
        let engine = await launchedEngine(arrangement, windowSystem)
        let other = try #require(arrangement.displays.first { !$0.isMain })
        await engine.process(.activated(pid: 502, focusedWindow: 21))
        await engine.process(.putFrontWindowInZone(1, seats: true))
        await engine.waitForEffects()
        let zoneFrame = try #require(windowSystem.frame(of: 21))
        #expect(zoneFrame != arrangement.onOther)

        notes.answer = .answered([
            WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 21, frame: zoneFrame),
            WindowCandidate(
                role: "AXWindow", subrole: "AXStandardWindow", windowID: 22, frame: arrangement.movedToOther),
        ])
        windowSystem.apps[1] = notes
        await engine.process(
            .observed(await windowSystem.observe(displays: arrangement.displays, time: .seconds(1))))
        await engine.waitForEffects()

        #expect(engine.state.invariantViolations() == [])
        #expect(windowSystem.frame(of: 22) == zoneFrame)
        let visible = other.visibleFrame
        #expect(zoneFrame.x >= visible.x && zoneFrame.x + zoneFrame.width <= visible.x + visible.width)
        #expect(zoneFrame.y >= visible.y && zoneFrame.y + zoneFrame.height <= visible.y + visible.height)
        let newcomer = try #require(engine.state.windows.values.first { $0.binding.windowID == 22 })
        #expect(newcomer.display == other.id)
        #expect(windowSystem.frame(of: 11) == arrangement.onMain)
        #expect(!windowSystem.calls.contains(.focus(newcomer.binding)))
    }

    @Test(.timeLimit(.minutes(1)))
    func
        `on arrangement A a seated app's new window opening on the AW2724HF is restored into its seat on the MacBook and not focused`()
        async throws
    {
        let arrangement = Self.arrangements[0]
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: arrangement.onMain),
            Self.app(pid: 502, "com.apple.Notes", windowID: 21, frame: arrangement.onOther),
        ])
        let engine = await launchedEngine(arrangement, windowSystem)
        let macBook = try #require(arrangement.displays.first { $0.isMain })
        await engine.process(.activated(pid: 501, focusedWindow: 11))
        await engine.process(.putFrontWindowInZone(1, seats: true))
        await engine.waitForEffects()
        let zoneFrame = try #require(windowSystem.frame(of: 11))
        #expect(zoneFrame != arrangement.onMain)

        windowSystem.apps[0].answer = .answered([])
        await engine.process(
            .observed(await windowSystem.observe(displays: arrangement.displays, time: .seconds(1))))
        windowSystem.apps[0].answer = .answered([
            WindowCandidate(
                role: "AXWindow", subrole: "AXStandardWindow", windowID: 12, frame: arrangement.movedToOther)
        ])
        await engine.process(
            .observed(await windowSystem.observe(displays: arrangement.displays, time: .seconds(2))))
        await engine.waitForEffects()

        #expect(engine.state.invariantViolations() == [])
        #expect(windowSystem.frame(of: 12) == zoneFrame)
        let visible = macBook.visibleFrame
        #expect(zoneFrame.x >= visible.x && zoneFrame.x + zoneFrame.width <= visible.x + visible.width)
        #expect(zoneFrame.y >= visible.y && zoneFrame.y + zoneFrame.height <= visible.y + visible.height)
        let newcomer = try #require(engine.state.windows.values.first { $0.binding.windowID == 12 })
        #expect(newcomer.display == macBook.id)
        #expect(!windowSystem.calls.contains(.focus(newcomer.binding)))
        #expect(windowSystem.frame(of: 21) == arrangement.onOther)
    }

    // MARK: A switch right after a display change (daily-workflow-gaps Issue 22)

    private static let terminal11 = LiveBinding(pid: 501, processStart: 5_010, windowID: 11)
    private static let gitHub31 = LiveBinding(pid: 503, processStart: 5_030, windowID: 31)
    private static let chrome41 = LiveBinding(pid: 504, processStart: 5_040, windowID: 41)
    private static let gitHubFrame = Frame(x: 600, y: -900, width: 900, height: 700)

    /// The hand check's desk on arrangement A, with the loop running: the
    /// MacBook shows Workspace 1 (Terminal's window 11), the AW2724HF shows
    /// Workspace 2 (GitHub Desktop's window 31), which is focused and in
    /// front, and Workspace 3 (Chrome's window 41) is hidden, parked at the
    /// AW2724HF's corner. `displays` hands the Engine its displays.
    private func deskBeforeTheChange(_ windowSystem: FakeWindowSystem, _ displays: FakeDisplayProvider) async
        -> Engine
    {
        let engine = Engine(
            displayProvider: displays, windowSystem: windowSystem, runtimeStateFile: file,
            bootSession: BootSessionID(rawValue: 1), trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler)
        engine.start()
        await engine.launching?.value
        await settle(engine)
        engine.send(.activated(pid: 503, focusedWindow: 31))
        engine.send(.newWorkspace)
        await settle(engine)
        windowSystem.apps.append(
            Self.app(
                pid: 504, "com.google.Chrome", windowID: 41, frame: Frame(x: 0, y: -1000, width: 1000, height: 800)))
        engine.requestScan()
        await settle(engine)
        engine.send(.setBuildMode(false))
        engine.send(.switchToNumber(2, display: OwnerDisplays.externalID))
        windowSystem.frontmostWindow = 31
        engine.send(.activated(pid: 503, focusedWindow: 31))
        await settle(engine)
        return engine
    }

    /// Lets the queued events reach the core and their effects finish,
    /// without waiting for a held scan.
    private func drain(_ engine: Engine) async {
        while engine.queuedEventCount > 0 { await Task.yield() }
        await engine.waitForEffects()
    }

    /// The AW2724HF moves from above the MacBook to below it, as
    /// `displayplacer` moves it: macOS moves the windows on it with it.
    private func moveTheExternalBelow(_ windowSystem: FakeWindowSystem, _ displays: FakeDisplayProvider) {
        let frames = framesOnTheExternal(windowSystem)
        displays.displays = OwnerDisplays.below
        macOSMovesTheExternalsWindows(from: frames, windowSystem)
    }

    /// Where GitHub Desktop's window 31 and Chrome's parked window 41 are,
    /// the AW2724HF's windows.
    private func framesOnTheExternal(_ windowSystem: FakeWindowSystem) -> [(LiveBinding, Frame)] {
        [Self.gitHub31, Self.chrome41].compactMap { window in
            windowSystem.frame(of: window.windowID).map { (window, $0) }
        }
    }

    /// macOS moves each window that was at `frames` in arrangement A with
    /// the AW2724HF when it moves below the MacBook, wherever koko put the
    /// window since.
    private func macOSMovesTheExternalsWindows(from frames: [(LiveBinding, Frame)], _ windowSystem: FakeWindowSystem) {
        for (window, frame) in frames {
            windowSystem.move(window) {
                $0 = Frame(x: frame.x + 242, y: frame.y + 2036, width: frame.width, height: frame.height)
            }
        }
    }

    /// Where the change's own observation, the scan
    /// `didChangeScreenParametersNotification` asks for, falls around the switch.
    enum ChangeOrder: CaseIterable, Sendable, CustomTestStringConvertible {
        /// The change's scan read the new displays and the moved windows
        /// before the switch, and reaches the core after it.
        case switchBeforeTheChangesObservation
        /// A first observation read the new displays before macOS moved the
        /// windows; a second one, after the switch, sees them moved.
        case switchBetweenTwoObservations
        /// The change is adopted and re-asserted before the switch.
        case switchAfterTheObservation

        var testDescription: String {
            switch self {
            case .switchBeforeTheChangesObservation: "the switch before the change's observation"
            case .switchBetweenTwoObservations: "the switch between two observations"
            case .switchAfterTheObservation: "the switch after the change's observation"
            }
        }
    }

    @Test(
        .timeLimit(.minutes(1)),
        arguments: ChangeOrder.allCases, [OwnerDisplays.externalID, OwnerDisplays.macBookID])
    func
        `a switch of either display around a display change to below shows workspace 3 there and parks its windows at its new corner for good`(
            order: ChangeOrder, target: DisplayID
        ) async throws
    {
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: Frame(x: 40, y: 60, width: 600, height: 400)),
            Self.app(pid: 503, "com.github.GitHubClient", windowID: 31, frame: Self.gitHubFrame),
        ])
        let displays = FakeDisplayProvider(displays: OwnerDisplays.arrangementA)
        let engine = await deskBeforeTheChange(windowSystem, displays)
        defer { engine.finish() }
        #expect(
            engine.state.desk.shown == [
                OwnerDisplays.macBookID: WorkspaceID(rawValue: 1), OwnerDisplays.externalID: WorkspaceID(rawValue: 2),
            ])
        let switching = Event.switchToNumber(3, display: target)

        switch order {
        case .switchBeforeTheChangesObservation:
            moveTheExternalBelow(windowSystem, displays)
            windowSystem.holdsObservations = true
            engine.requestScan()
            for _ in 0..<10_000 where windowSystem.heldCount == 0 { await Task.yield() }
            windowSystem.holdsObservations = false
            scheduler.advance(by: .milliseconds(100))
            engine.send(switching)
            await drain(engine)
            windowSystem.releaseObservation(0)
            await settle(engine)
        case .switchBetweenTwoObservations:
            let frames = framesOnTheExternal(windowSystem)
            displays.displays = OwnerDisplays.below
            engine.requestScan()
            await settle(engine)
            scheduler.advance(by: .milliseconds(100))
            engine.send(switching)
            await settle(engine)
            macOSMovesTheExternalsWindows(from: frames, windowSystem)
            scheduler.advance(by: .milliseconds(100))
            engine.requestScan()
            await settle(engine)
        case .switchAfterTheObservation:
            moveTheExternalBelow(windowSystem, displays)
            engine.requestScan()
            await settle(engine)
            scheduler.advance(by: .milliseconds(100))
            engine.send(switching)
            await settle(engine)
        }
        for _ in 0..<2 {
            scheduler.advance(by: .seconds(2))
            engine.requestScan()
            await settle(engine)
        }

        #expect(engine.state.invariantViolations() == [])
        #expect(engine.state.desk.shown[target] == WorkspaceID(rawValue: 3))
        let display = try #require(OwnerDisplays.below.first { $0.id == target })
        let (former, app, width) =
            target == OwnerDisplays.externalID
            ? (Self.gitHub31, "com.github.GitHubClient", Self.gitHubFrame.width)
            : (Self.terminal11, "com.apple.Terminal", 600.0)
        let point = ParkingGeometry.parkPoint(
            in: display.visibleFrame, of: display.frame,
            corner: ParkingGeometry.corner(for: display.frame, among: OwnerDisplays.below.map(\.frame)),
            app: BundleID(rawValue: app), width: width)
        let lastMove = windowSystem.calls.last { call in
            switch call {
            case .restore(let binding, _), .park(let binding, _): binding == former
            case .focus, .activateKoko: false
            }
        }
        #expect(lastMove == .park(former, point))
        #expect(windowSystem.frame(of: former.windowID)?.x == Double(point.x))
    }

    /// Which scan sends the activation asked for before the switch.
    enum ActivationScan: CaseIterable, Sendable, CustomTestStringConvertible {
        /// The scan asked for with the activation.
        case itsOwnScan
        /// A plain scan asked for after the switch (koko's own park moving
        /// window 31, the window-id check), which replaces the first one.
        case aNewerPlainScan

        var testDescription: String {
            switch self {
            case .itsOwnScan: "sent by its own scan"
            case .aNewerPlainScan: "sent by a newer plain scan"
            }
        }
    }

    /// GitHub Desktop has the keyboard on the AW2724HF when the display
    /// changes. A trigger asks for a scan with an activation (GitHub
    /// Desktop's focus change as macOS moves its window), and the scan that
    /// sends it reads GitHub Desktop in front with window 31 focused, then
    /// sends its activation after the switch of the AW2724HF: koko's focus
    /// on Chrome has not landed yet.
    @Test(.timeLimit(.minutes(1)), arguments: ActivationScan.allCases)
    func
        `after a display change to below, the activation asked for before a switch of the AW2724HF does not take the switch back`(
            scan: ActivationScan
        ) async throws
    {
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: Frame(x: 40, y: 60, width: 600, height: 400)),
            Self.app(pid: 503, "com.github.GitHubClient", windowID: 31, frame: Self.gitHubFrame),
        ])
        let displays = FakeDisplayProvider(displays: OwnerDisplays.arrangementA)
        let engine = await deskBeforeTheChange(windowSystem, displays)
        defer { engine.finish() }
        let external = OwnerDisplays.externalID
        moveTheExternalBelow(windowSystem, displays)
        engine.requestScan()
        await settle(engine)
        #expect(engine.state.desk.shown[external] == WorkspaceID(rawValue: 2))
        #expect(engine.state.focusedDisplay == external)

        windowSystem.holdsObservations = true
        engine.requestScan(thenActivate: 503)
        for _ in 0..<10_000 where windowSystem.heldCount == 0 { await Task.yield() }
        windowSystem.holdsObservations = false
        scheduler.advance(by: .milliseconds(100))
        let callsBefore = windowSystem.calls.count
        engine.send(.switchToNumber(3, display: external))
        await drain(engine)
        if scan == .aNewerPlainScan {
            windowSystem.holdsObservations = true
            engine.requestScan()
            for _ in 0..<10_000 where windowSystem.heldCount < 2 { await Task.yield() }
            windowSystem.holdsObservations = false
        }
        for index in (0..<windowSystem.heldCount).reversed() { windowSystem.releaseObservation(index) }
        await settle(engine)

        let calls = windowSystem.calls.dropFirst(callsBefore)
        #expect(engine.state.invariantViolations() == [])
        #expect(engine.state.desk.shown[external] == WorkspaceID(rawValue: 3))
        #expect(calls.contains { if case .park(Self.gitHub31, _) = $0 { true } else { false } })
        #expect(!calls.contains { if case .restore(Self.gitHub31, _) = $0 { true } else { false } })
        let parked = try #require(windowSystem.frame(of: 31))
        #expect(!OwnerDisplays.below.contains { $0.visibleFrame.rect.contains(parked.center) })
    }

    /// The scan asked for with GitHub Desktop's activation is the one that
    /// sees the AW2724HF unplugged. Before it lands, a switch of the
    /// AW2724HF parks window 31 and a switch back restores it, so koko's
    /// own park is undone; the unplug then parks 31 again. The activation
    /// is the user's ⌘Tab to a parked window, not one read before koko's
    /// park landed.
    @Test(.timeLimit(.minutes(1)))
    func
        `an activation of a window a switch parked and a switch back restored shows its workspace after the unplug parks it`()
        async throws
    {
        let windowSystem = FakeWindowSystem(apps: [
            Self.app(pid: 501, "com.apple.Terminal", windowID: 11, frame: Frame(x: 40, y: 60, width: 600, height: 400)),
            Self.app(pid: 503, "com.github.GitHubClient", windowID: 31, frame: Self.gitHubFrame),
        ])
        let displays = FakeDisplayProvider(displays: OwnerDisplays.arrangementA)
        let engine = await deskBeforeTheChange(windowSystem, displays)
        defer { engine.finish() }
        let external = OwnerDisplays.externalID
        displays.displays = OwnerDisplays.arrangementA.filter { $0.id == OwnerDisplays.macBookID }

        windowSystem.holdsObservations = true
        engine.requestScan(thenActivate: 503)
        for _ in 0..<10_000 where windowSystem.heldCount == 0 { await Task.yield() }
        windowSystem.holdsObservations = false
        engine.send(.switchToNumber(3, display: external))
        engine.send(.switchToNumber(2, display: external))
        await drain(engine)
        let callsBefore = windowSystem.calls.count
        windowSystem.releaseObservation(0)
        await settle(engine)

        #expect(engine.state.invariantViolations() == [])
        #expect(engine.state.desk.shown[OwnerDisplays.macBookID] == WorkspaceID(rawValue: 2))
        let lastMove = windowSystem.calls.dropFirst(callsBefore).last { call in
            switch call {
            case .restore(let binding, _), .park(let binding, _): binding == Self.gitHub31
            case .focus, .activateKoko: false
            }
        }
        #expect(lastMove.map { if case .restore = $0 { true } else { false } } == true)
    }
}
