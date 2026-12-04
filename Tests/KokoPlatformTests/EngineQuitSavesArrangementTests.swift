import Foundation
import KokoCore
import KokoPlatform
import Testing

/// Quitting koko replaces the connected combination's saved arrangement
/// (`.scratch/arrangement-autosave/spec.md`), written to the real
/// `state.json` with the clean-shutdown flag.
@MainActor
struct EngineQuitSavesArrangementTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var runtime: LiveRuntimeStateFile { LiveRuntimeStateFile(folder: folder) }
    private let macBook: Display
    private let aw: Display
    private let pessoal = DisplayProfile(name: "pessoal", rules: [SlotRule(slot: "externo 01", nameContains: "AW")])
    private let both = "built-in,externo 01"
    private let clock = QuitClock()
    private let windowSystem = FakeWindowSystem(apps: [
        ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                    frame: Frame(x: 40, y: 60, width: 800, height: 500))
            ]))
    ])

    init() {
        var macBook = OwnerDisplays.arrangementA[0]
        macBook.name = "Built-in Retina Display"
        macBook.isBuiltIn = true
        var aw = OwnerDisplays.arrangementA[1]
        aw.name = "AW2724HF"
        (self.macBook, self.aw) = (macBook, aw)
    }

    /// A trusted Engine on the MacBook and the AW2724HF with `pessoal`
    /// active, writing `state.json` in `folder`, whose loop has handled its
    /// launch. Its lines go to `logFile` when there is one.
    private func launchedEngine(loggingTo logFile: EventLogFile? = nil) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [macBook, aw]),
            windowSystem: windowSystem, runtimeStateFile: runtime,
            bootSession: BootSessionID(rawValue: 1), trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: FakeScheduler(), pid: 68_444,
            settings: UserSettings(profiles: [pessoal], activeProfile: "pessoal"),
            saveSettings: { _, _ in }, eventLog: EventLog(.events, file: logFile), wallClock: { [clock] in clock.now })
        engine.start()
        await engine.launching?.value
        _ = await engine.read { _, _ in 0 }
        return engine
    }

    /// Saves `both`, then switches the AW2724HF to another workspace and
    /// puts the terminal in another zone; returns what a save stores at the
    /// quit's time.
    private func saveThenChange(_ engine: Engine) async throws -> SavedArrangement {
        #expect(await engine.changeArrangement(.save) == nil)
        let first = try #require(engine.state.savedArrangements["pessoal"]?[both])
        engine.send(.createWorkspace(name: "Later", display: aw.id))
        engine.send(.putWindowInZone(WindowKey(rawValue: 1), zone: 2))
        _ = await engine.read { _, _ in 0 }
        clock.now = clock.now.addingTimeInterval(3_600)
        var saving = engine.state
        _ = saving.handle(.saveArrangement(at: clock.now))
        let expected = try #require(saving.savedArrangements["pessoal"]?[both])
        #expect(expected != first)
        #expect(expected.shown["externo 01"] == engine.state.desk.shown[aw.id])
        return expected
    }

    private func written() throws -> WorkspaceState {
        try RuntimeStateCodec.decode(Data(contentsOf: runtime.url))
    }

    /// The menu's Quit reaches `applicationShouldTerminate`, whose
    /// `terminate` runs this quit.
    @Test(.timeLimit(.minutes(1)))
    func `Quit from the menu writes the updated saved arrangement to state.json with the clean-shutdown flag`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = await launchedEngine()
        let expected = try await saveThenChange(engine)

        await engine.quit()

        let written = try written()
        #expect(written.cleanShutdown)
        #expect(written.savedArrangements == ["pessoal": [both: expected]])
    }

    @Test(.timeLimit(.minutes(1)))
    func `the logout termination writes the updated saved arrangement to state.json with the clean-shutdown flag`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = await launchedEngine()
        let expected = try await saveThenChange(engine)
        var replies = 0

        engine.terminate { replies += 1 }
        await engine.terminating?.value

        #expect(replies == 1)
        let written = try written()
        #expect(written.cleanShutdown)
        #expect(written.savedArrangements == ["pessoal": [both: expected]])
    }

    /// One save at quit writes two records on purpose: the change line, with
    /// the event number and counts, and the `termination` line, the one
    /// `koko log --category termination` shows (README D4 of
    /// `.scratch/log-architecture-2026-12-03`).
    @Test(.timeLimit(.minutes(1)))
    func `a quit that replaces the saved arrangement writes its events line and its termination line, names private`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let logFile = EventLogFile(folder: folder)
        let engine = await launchedEngine(loggingTo: logFile)
        let expected = try await saveThenChange(engine)

        await engine.quit()
        await logFile.finish()

        let records = EventLogRecord.records(in: try EventLogFile.read(folder: folder) ?? Data())
        let quitAt = try #require(
            records.firstIndex { $0.text.hasPrefix("#") && $0.text.split(separator: " ").dropFirst().first == "quit" })
        let index = try #require(Int(records[quitAt].text.split(separator: " ")[0].dropFirst()))
        let fromQuit = records[quitAt...]
        let line = { (record: EventLogRecord) in
            "\(record.category.rawValue)/\(record.level.rawValue) \(record.text) | \(record.privatePart ?? "")"
        }
        #expect(
            fromQuit.filter { $0.privatePart?.contains(both) == true }.map(line) == [
                "events/notice \(index) arrangement replaced profile 0 workspaces \(expected.workspaces.count)"
                    + " | pessoal: built-in,externo 01",
                "termination/notice quit saved the arrangement | of built-in,externo 01 in profile pessoal",
            ])
        #expect(
            fromQuit.filter { $0.text.contains("arrangement") }.map(\.text) == [
                "\(index) arrangement replaced profile 0 workspaces \(expected.workspaces.count)",
                "quit saved the arrangement",
            ])
        #expect(fromQuit.filter { $0.category == .termination }.map(\.text) == ["quit saved the arrangement"])
    }
}

/// The Engine's wall clock, which a test moves.
private final class QuitClock {
    var now = Date(timeIntervalSince1970: 1_795_908_005)
}
