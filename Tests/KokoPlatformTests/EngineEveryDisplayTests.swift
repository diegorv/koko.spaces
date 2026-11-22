import CoreGraphics
import Foundation
import KokoCore
import KokoPlatform
import Testing

/// The Engine on the owner's displays (ADR-0010): a window on the display
/// other than the main one is a member of the workspace shown there, a
/// window moved there becomes one, a switch on the main display moves none
/// of that display's windows, and a switch acts on the focused display.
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

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func
        `a window moved onto the other display moves to its workspace and a switch on the main display leaves it alone`(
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

        windowSystem.move(terminal) { $0 = arrangement.movedToOther }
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

    /// After `focusing` puts the focus on the other display, ⌃⌥⌘3, as its
    /// binding sends it, switches that display alone: Notes' window 21 parks
    /// and Terminal's window 11 gets no call.
    private func expectTheOtherDisplaySwitches(
        _ arrangement: Arrangement, focusing: (Engine, Display) async -> Void, switching: Event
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
        await focusing(engine, other)
        #expect(engine.state.focusedDisplay == other.id)
        let callsBefore = windowSystem.calls.count

        await engine.process(switching)
        await engine.waitForEffects()

        let calls = windowSystem.calls.dropFirst(callsBefore)
        #expect(engine.state.invariantViolations() == [])
        #expect(engine.state.desk.shown == [main.id: WorkspaceID(rawValue: 1), other.id: WorkspaceID(rawValue: 3)])
        #expect(calls.contains { if case .park(notes, _) = $0 { true } else { false } })
        #expect(
            !calls.contains { call in
                switch call {
                case .restore(let binding, _), .park(let binding, _), .focus(let binding): binding == terminal
                case .activateKoko: false
                }
            })
        #expect(windowSystem.frame(of: 11) == arrangement.onMain)
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func `a hotkey press after an activation on the other display switches that display alone`(
        arrangement: Arrangement
    ) async throws {
        let hotkey = try #require(
            HotkeySettings().bindings.first {
                $0.keys == KeyCombination("3", modifiers: [.control, .option, .command])
            })
        try await expectTheOtherDisplaySwitches(
            arrangement,
            focusing: { engine, _ in await engine.process(.activated(pid: 502, focusedWindow: 21)) },
            switching: hotkey.event)
    }

    @Test(.timeLimit(.minutes(1)), arguments: arrangements)
    func `a mouse-down on the other display then a switch URL without a display switches that display alone`(
        arrangement: Arrangement
    ) async throws {
        let url = try #require(URL(string: "koko://switch?number=3"))
        let number = try #require(SwitchURL.number(in: url))
        try await expectTheOtherDisplaySwitches(
            arrangement,
            focusing: { engine, other in
                let bareDesktop = CGPoint(x: other.frame.x + other.frame.width - 20, y: other.frame.y + 20)
                await engine.process(.pointer(.down(location: bareDesktop, window: nil)))
            },
            switching: .switchToNumber(number, display: SwitchURL.display(in: url)))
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
}
