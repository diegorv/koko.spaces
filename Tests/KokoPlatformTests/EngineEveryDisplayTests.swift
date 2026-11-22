import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

/// The Engine on the owner's displays (ADR-0010): a window on the display
/// other than the main one is a member of the workspace shown there, and a
/// switch on the main display moves none of that display's windows.
@MainActor
struct EngineEveryDisplayTests {
    private let scheduler = FakeScheduler()
    private let file = FakeRuntimeStateFile()

    struct Arrangement: Sendable, CustomTestStringConvertible {
        let name: String
        let displays: [Display]
        /// A frame centred on the main display, and one on the other display.
        let onMain: Frame
        let onOther: Frame

        var testDescription: String { name }
    }

    nonisolated static let arrangements = [
        Arrangement(
            name: "A", displays: OwnerDisplays.arrangementA, onMain: Frame(x: 40, y: 60, width: 800, height: 500),
            onOther: Frame(x: -142, y: -950, width: 960, height: 630)),
        Arrangement(
            name: "B", displays: OwnerDisplays.arrangementB, onMain: Frame(x: 40, y: 60, width: 800, height: 500),
            onOther: Frame(x: 400, y: 1200, width: 600, height: 400)),
    ]

    private static func app(pid: Int32, _ bundleID: String, windowID: UInt32, frame: Frame) -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: bundleID), pid: pid, processStart: Double(pid) * 10,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID, frame: frame)
            ]))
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
}
