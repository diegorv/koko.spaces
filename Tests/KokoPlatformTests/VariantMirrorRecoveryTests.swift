import Foundation
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct VariantMirrorRecoveryTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private let displays = [OwnerDisplays.arrangementA[0]]
    private var main: DisplayID { displays[0].id }
    private let offline = DisplayConfigurationID(displays: OwnerDisplays.arrangementA.map(\.id))
    private let one = WorkspaceID(rawValue: 1)
    private let hud = FakeHUD()
    private let windows = FakeWindowSystem(apps: [
        ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5010,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                    frame: Frame(x: 50, y: 50, width: 640, height: 480))
            ]))
    ])
    private var runtime: LiveRuntimeStateFile { LiveRuntimeStateFile(folder: folder) }
    private var preferences: LiveSettingsFile { LiveSettingsFile(folder: folder) }

    private func seed(workspaces: Int = 1) async throws -> Arrangement {
        var state = WorkspaceState()
        let observation = await windows.observe(displays: displays, time: .zero)
        _ = state.handle(.launched(persisted: nil, observation: observation, bootSession: BootSessionID(rawValue: 1)))
        _ = state.handle(.putWindowInZone(WindowKey(rawValue: 1), zone: 1, seats: true))
        state.workspaces[0].variants[0].name = "Dev"
        var arrangement = try #require(state.workspaces[0].arrangements[state.currentConfiguration])
        arrangement.zoneLayout?.zones[0].accordion = .vertical
        state.workspaces[0].arrangements[offline] = arrangement
        if workspaces > 1 {
            for n in 2...workspaces {
                _ = state.handle(.createWorkspace(name: "Desk \(n)", display: main))
                _ = state.handle(.nameVariant(0, to: "Other \(n)", in: WorkspaceID(rawValue: n)))
            }
            _ = state.handle(.switchTo(one, display: main))
        }
        try await runtime.write(RuntimeStateCodec.encode(state))
        try SettingsCodec.encode(UserSettings(barTopInset: 54, variants: state.variantDefinitions)).write(
            to: preferences.url)
        return arrangement
    }

    private func launch(
        scheduler: FakeScheduler = FakeScheduler(), writeBeforeStart: Bool = false,
        runtimeStore: (any RuntimeStateFile)? = nil, logFile: EventLogFile? = nil,
        writer: (@MainActor (UserSettings, Set<SettingsField>) async throws -> Void)? = nil
    ) async throws -> Engine {
        let settings = try SettingsCodec.decode(Data(contentsOf: preferences.url))
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: displays), windowSystem: windows,
            runtimeStateFile: runtimeStore ?? runtime, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: hud,
            scheduler: scheduler, settings: settings, variantRecoveryFiles: preferences,
            saveSettings: writer ?? { try await preferences.save($0, fields: $1) },
            eventLog: EventLog(.events, file: logFile))
        if writeBeforeStart { engine.setFocusBorderWidth(6) }
        engine.start()
        await engine.launching?.value
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        return engine
    }

    @Test(.timeLimit(.minutes(1)))
    func `a persisted rename survives a failed settings mirror and relaunch with disconnected placements`() async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let arrangement = try await seed()
        let first = try await launch()
        let savedSettings = try Data(contentsOf: preferences.url)
        // An actual atomic settings write cannot replace this directory.
        try FileManager.default.removeItem(at: preferences.url)
        try FileManager.default.createDirectory(at: preferences.url, withIntermediateDirectories: false)
        first.send(.nameVariant(0, to: "Code", in: WorkspaceID(rawValue: 1)))
        _ = await first.read { _, _ in 0 }
        await first.settingsWriting?.value
        first.finish()
        #expect(try RuntimeStateCodec.decode(Data(contentsOf: runtime.url)).workspaces[0].variants[0].name == "Code")
        try FileManager.default.removeItem(at: preferences.url)
        try savedSettings.write(to: preferences.url)
        let restarted = try await launch()
        await restarted.quit()
        let persisted = try RuntimeStateCodec.decode(Data(contentsOf: runtime.url))
        #expect(persisted.workspaces[0].variants[0].name == "Code")
        #expect(persisted.workspaces[0].arrangements[offline] == arrangement)
        #expect(try SettingsCodec.decode(Data(contentsOf: preferences.url)).variants[1]?.first?.name == "Code")
    }
    private func settings() throws -> UserSettings { try SettingsCodec.decode(Data(contentsOf: preferences.url)) }
    private func persisted() throws -> WorkspaceState { try RuntimeStateCodec.decode(Data(contentsOf: runtime.url)) }

    private func settle(_ engine: Engine) async {
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
    }

    private func archive() throws -> URL {
        let archives = try FileManager.default.contentsOfDirectory(
            at: folder.appending(path: "variant-recovery"), includingPropertiesForKeys: nil)
        #expect(archives.count == 1)
        return try #require(archives.first)
    }

    enum IntermediateWrite: CaseIterable, Sendable { case failed, written, writtenButUnconfirmed }

    @Test(.timeLimit(.minutes(1)), arguments: IntermediateWrite.allCases)
    func `a newer runtime intent waits for the intermediate mirror and survives its own failed write`(
        intermediate: IntermediateWrite
    ) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = try await seed()
        var gate: CheckedContinuation<Void, Never>?
        let engine = try await launch { settings, fields in
            if fields.contains(.variants), let name = settings.variants[1]?.first?.name {
                if name == "B" {
                    await withCheckedContinuation { gate = $0 }
                    if intermediate == .failed { throw CocoaError(.fileWriteUnknown) }
                    if intermediate == .writtenButUnconfirmed {
                        try await preferences.save(settings, fields: fields)
                        throw CocoaError(.fileWriteUnknown)
                    }
                }
                if name == "C" { throw CocoaError(.fileWriteUnknown) }
            }
            try await preferences.save(settings, fields: fields)
        }
        engine.send(.nameVariant(0, to: "B", in: one))
        for _ in 0..<10_000 where gate == nil { await Task.yield() }
        let release = try #require(gate)
        engine.send(.nameVariant(0, to: "C", in: one))
        for _ in 0..<100 { await Task.yield() }
        #expect(try persisted().workspaces[0].variants[0].name == "B")
        #expect(try settings().variants[1]?.first?.name == "Dev")
        release.resume()
        await settle(engine)
        #expect(try persisted().workspaces[0].variants[0].name == "C")
        #expect(try settings().variants[1]?.first?.name == (intermediate == .failed ? "Dev" : "B"))
        engine.finish()
        let restarted = try await launch()
        await restarted.quit()
        #expect(try settings().variants[1]?.first?.name == "C")
        #expect(try persisted().workspaces[0].arrangements[offline] == original)
    }

    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func `legacy disagreement archives both original files before adopting an offline edit`(
        archiveFails: Bool
    ) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await seed()
        var edit = try settings()
        edit.variants[1]?[0].name = "Design"
        try SettingsCodec.encode(edit).write(to: preferences.url)
        let runtimeBytes = try Data(contentsOf: runtime.url)
        let settingsBytes = try Data(contentsOf: preferences.url)
        if archiveFails { try Data().write(to: folder.appending(path: "variant-recovery")) }
        let scheduler = FakeScheduler()
        let engine = try await launch(
            scheduler: scheduler, writeBeforeStart: archiveFails)
        if archiveFails {
            #expect(!engine.state.isLaunched)
            engine.setFocusBorderWidth(7)
            scheduler.advance(by: .seconds(10))
            await engine.quit()
            #expect(try Data(contentsOf: runtime.url) == runtimeBytes)
            #expect(try Data(contentsOf: preferences.url) == settingsBytes)
            #expect(hud.announcements.contains { $0.contains("Could not archive") })
        } else {
            await engine.quit()
            let copies = try archive()
            #expect(try Data(contentsOf: copies.appending(path: "state.json")) == runtimeBytes)
            #expect(try Data(contentsOf: copies.appending(path: "settings.json")) == settingsBytes)
            #expect(try persisted().workspaces[0].variants[0].name == "Design")
            #expect(try settings().barTopInset == 54)
        }
    }

    /// The day-file records `logFile`, whose folder is `logFolder`, wrote.
    private func records(in logFile: EventLogFile, folder logFolder: URL) async throws -> [EventLogRecord] {
        await logFile.finish()
        return EventLogRecord.records(in: try EventLogFile.read(folder: logFolder) ?? Data())
    }

    @Test(.timeLimit(.minutes(1)))
    func `a blocked mirror writes each file's first skipped write at error, and the next skips write none`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await seed()
        var edit = try settings()
        edit.variants[1]?[0].name = "Design"
        try SettingsCodec.encode(edit).write(to: preferences.url)
        try Data().write(to: folder.appending(path: "variant-recovery"))
        let logFolder = folder.appending(path: "log", directoryHint: .isDirectory)
        let logFile = EventLogFile(folder: logFolder)
        let engine = try await launch(logFile: logFile)
        #expect(!engine.state.isLaunched)
        for width in [6.0, 7.0] {
            engine.setFocusBorderWidth(width)
            await engine.settingsWriting?.value
        }
        let observation = await windows.observe(displays: displays, time: .zero)
        await engine.process(
            .launched(persisted: nil, observation: observation, bootSession: BootSessionID(rawValue: 1)))
        await engine.process(.createWorkspace(name: "Notes", display: main))
        await engine.writing?.value
        engine.finish()

        let skipped = try await records(in: logFile, folder: logFolder).filter { $0.text.contains("write skipped") }
        #expect(
            skipped.map(\.text) == [
                "settings.json write skipped: variant mirror blocked",
                "state.json write skipped: variant mirror blocked",
            ])
        #expect(skipped.map(\.category) == [.settings, .runtimeState])
        #expect(skipped.map(\.level) == [.error, .error])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a failed archive writes its action with the error's type and code, and the error private`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await seed()
        var edit = try settings()
        edit.variants[1]?[0].name = "Design"
        try SettingsCodec.encode(edit).write(to: preferences.url)
        try Data().write(to: folder.appending(path: "variant-recovery"))
        let logFolder = folder.appending(path: "log", directoryHint: .isDirectory)
        let logFile = EventLogFile(folder: logFolder)
        let engine = try await launch(logFile: logFile)
        engine.finish()

        let problems = try await records(in: logFile, folder: logFolder).filter { $0.category == .variantRecovery }
        let action =
            "Could not archive state.json and settings.json. Check the application support folder and relaunch"
        #expect(problems.count == 1)
        let problem = try #require(problems.first)
        #expect(problem.text.hasPrefix("\(action): NSError "))
        #expect(Int(problem.text.dropFirst("\(action): NSError ".count)) != nil)
        #expect(problem.level == .error)
        #expect(problem.privatePart?.contains("variant-recovery") == true)
        #expect(!problem.text.contains(folder.path))
    }

    /// The `variant-recovery` records of one failed border-width save, whose
    /// writer `fail` makes fail.
    private func settingsWriteProblems(
        _ fail: @escaping @MainActor (UserSettings, Set<SettingsField>) async throws -> Void
    ) async throws -> [EventLogRecord] {
        _ = try await seed()
        let logFolder = folder.appending(path: "log", directoryHint: .isDirectory)
        let logFile = EventLogFile(folder: logFolder)
        let engine = try await launch(logFile: logFile, writer: fail)
        engine.setFocusBorderWidth(6)
        await engine.settingsWriting?.value
        engine.finish()
        return try await records(in: logFile, folder: logFolder).filter { $0.category == .variantRecovery }
    }

    @Test(.timeLimit(.minutes(1)))
    func `a settings save that failed before writing and one that failed in the write say which`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let before = try await settingsWriteProblems { value, fields in
            // A directory in the file's place: reading it fails before any write.
            try FileManager.default.removeItem(at: preferences.url)
            try FileManager.default.createDirectory(at: preferences.url, withIntermediateDirectories: false)
            try await preferences.save(value, fields: fields)
        }
        try? FileManager.default.removeItem(at: folder)
        let during = try await settingsWriteProblems { _, _ in throw CocoaError(.fileWriteNoPermission) }

        #expect(before.count == 1)
        #expect(during.count == 1)
        #expect(
            before.first?.text.hasPrefix(
                "Settings write failed before writing. Check settings.json access and retry: NSError ") == true)
        #expect(
            during.first?.text
                == "Settings write failed while writing. Check settings.json access and retry: NSError 513")
        #expect(before.map(\.level) == [.error])
        #expect(during.map(\.level) == [.error])
        #expect(before.first?.privatePart?.contains("settings.json") == true)
    }

    @Test(.timeLimit(.minutes(1)))
    func `an unsettled mirror writes its skip once, and again after a write of the file succeeded`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await seed()
        let logFolder = folder.appending(path: "log", directoryHint: .isDirectory)
        let logFile = EventLogFile(folder: logFolder)
        let fault = WriteFault()
        let engine = try await launch(logFile: logFile) { value, fields in
            if fault.fails { throw CocoaError(.fileWriteUnknown) }
            try await preferences.save(value, fields: fields)
        }
        func diskVariant(_ name: String) throws {
            var disk = try settings()
            disk.variants[1]?[0].name = name
            try SettingsCodec.encode(disk).write(to: preferences.url)
        }
        // A failed mirror write leaves the mirror uncertain; a disk copy that
        // matches neither side keeps it unsettled.
        engine.send(.nameVariant(0, to: "Code", in: one))
        await settle(engine)
        try diskVariant("Design")
        for width in [6.0, 7.0] {
            engine.setFocusBorderWidth(width)
            await settle(engine)
        }
        try diskVariant("Dev")
        fault.fails = false
        engine.setFocusBorderWidth(8)
        await settle(engine)
        fault.fails = true
        engine.send(.nameVariant(0, to: "Next", in: one))
        await settle(engine)
        try diskVariant("Design")
        engine.setFocusBorderWidth(9)
        await settle(engine)
        engine.finish()

        let lines = try await records(in: logFile, folder: logFolder)
            .filter { $0.category == .settings }
        #expect(
            lines.map(\.text) == [
                "settings.json write skipped: variant mirror unsettled",
                "settings.json written: focusBorderWidth=8.0 variants",
                "settings.json write skipped: variant mirror unsettled",
            ])
        #expect(lines.map(\.level) == [.error, .notice, .error])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a variant change saved through the mirror names variants in its written line`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await seed()
        let logFolder = folder.appending(path: "log", directoryHint: .isDirectory)
        let logFile = EventLogFile(folder: logFolder)
        let engine = try await launch(logFile: logFile)
        engine.send(.nameVariant(0, to: "Code", in: one))
        await settle(engine)
        engine.finish()

        let written = try await records(in: logFile, folder: logFolder).filter { $0.category == .settings }
        #expect(written.map(\.text).contains("settings.json written: variants"), "\(written.map(\.text))")
        #expect(try settings().variants[1]?.first?.name == "Code")
    }

    @Test(.timeLimit(.minutes(1)), arguments: [2, 10])
    func `an independent edit after a number exchange stays archived with its original number`(
        other: Int
    ) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = try await seed(workspaces: other)
        let engine = try await launch { _, _ in throw CocoaError(.fileWriteUnknown) }
        let newOwner = WorkspaceID(rawValue: other)
        engine.send(.renumberWorkspace(newOwner, to: 1))
        await settle(engine)
        engine.finish()
        var edit = try settings()
        edit.variants[1]?[0].name = "Uncertain"
        try SettingsCodec.encode(edit).write(to: preferences.url)
        let logFolder = folder.appending(path: "log", directoryHint: .isDirectory)
        let logFile = EventLogFile(folder: logFolder)
        let restarted = try await launch(logFile: logFile)
        await restarted.quit()
        await logFile.finish()
        let recovery = EventLogRecord.records(in: try #require(try EventLogFile.read(folder: logFolder)))
            .filter { $0.category == .variantRecovery }
        // The archive's path is private; the workspace numbers are ids and stay public.
        #expect(recovery.contains { $0.text.hasPrefix("Reapply independent edits for workspace numbers 1") })
        #expect(recovery.allSatisfy { !$0.text.contains(folder.path) })
        let state = try persisted()
        let originalOwner = try #require(state.workspaces.first { $0.id == one })
        #expect(originalOwner.number == (other == 2 ? 2 : nil))
        #expect(originalOwner.variants[0].name == "Dev")
        #expect(originalOwner.arrangements[offline] == original)
        #expect(state.workspaces.first { $0.id == newOwner }?.number == 1)
        #expect(try settings().variants[1]?.first?.name == "Other \(other)")
        #expect(hud.announcements.contains { $0.contains("workspace numbers 1") })
        #expect(
            try SettingsCodec.decode(Data(contentsOf: archive().appending(path: "settings.json"))).variants
                == edit.variants)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a failed mirror retries once on the clock, on a settings save and once on quit`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = try await seed()
        let scheduler = FakeScheduler()
        var attempts = 0
        let engine = try await launch(scheduler: scheduler) { _, fields in
            if fields.contains(.variants) { attempts += 1 }
            throw CocoaError(.fileWriteUnknown)
        }
        engine.send(.nameVariant(0, to: "Code", in: one))
        await settle(engine)
        #expect(attempts == 1)
        scheduler.advance(by: .seconds(2))
        await settle(engine)
        #expect(attempts == 2)
        scheduler.advance(by: .seconds(10))
        await settle(engine)
        #expect(attempts == 2)
        engine.setFocusBorderWidth(5)
        await settle(engine)
        #expect(attempts == 3)
        scheduler.advance(by: .seconds(10))
        await settle(engine)
        #expect(attempts == 3)
        await engine.quit()
        #expect(attempts == 4)
        #expect(try settings().variants[1]?.first?.name == "Dev")
        #expect(try persisted().workspaces[0].arrangements[offline] == original)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a later ordinary save repairs a failed mirror while preserving unrelated settings`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await seed()
        let fault = WriteFault()
        let engine = try await launch { value, fields in
            if fault.fails { throw CocoaError(.fileWriteUnknown) }
            try await preferences.save(value, fields: fields)
        }
        engine.send(.createVariant(named: "Other", in: one))
        await settle(engine)
        engine.send(.removeVariant(0, in: one))
        await settle(engine)
        fault.fails = false
        engine.setFocusBorderWidth(5)
        await settle(engine)
        #expect(try settings().variants[1]?.map(\.name) == ["Other"])
        #expect(try settings().focusBorderWidth == 5)
        #expect(try settings().barTopInset == 54)
        await engine.quit()
        let restarted = try await launch()
        await restarted.quit()
        let state = try persisted()
        #expect(state.workspaces[0].variants.map(\.name) == ["Other"])
        #expect(state.workspaces[0].activeVariant == 0)
        #expect(state.workspaces[0].arrangements[offline]?.zoneLayout?.zones[0].accordion == .vertical)
    }
    @MainActor private final class WriteFault { var fails = true }

    @Test(.timeLimit(.minutes(1)), arguments: [true, false])
    func `offline edits win on the same workspace after preserving both sides of a rename`(pending: Bool) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let arrangement = try await seed(workspaces: 2)
        let first = try await launch { value, fields in
            if pending { throw CocoaError(.fileWriteUnknown) }
            try await preferences.save(value, fields: fields)
        }
        first.send(.nameVariant(0, to: "Code", in: one))
        await settle(first)
        first.finish()
        let before = try Data(contentsOf: runtime.url)
        var disk = try settings()
        // Reverting a completed write to its old name is a supported offline edit too.
        let edited = pending ? "Design" : "Dev"
        disk.variants[1]?[0].name = edited
        try SettingsCodec.encode(disk).write(to: preferences.url)
        let editedBytes = try Data(contentsOf: preferences.url)
        let second = try await launch()
        await second.quit()
        let copies = try archive()
        #expect(try Data(contentsOf: copies.appending(path: "state.json")) == before)
        #expect(try Data(contentsOf: copies.appending(path: "settings.json")) == editedBytes)
        let original = try RuntimeStateCodec.decode(before).workspaces.first { $0.id == one }
        #expect(original?.arrangements[offline] == arrangement)
        #expect(try persisted().workspaces.first { $0.id == one }?.variants.first?.name == edited)
        #expect(try persisted().workspaces.first { $0.id.rawValue == 2 }?.variants.first?.name == "Other 2")
    }

    @Test(.timeLimit(.minutes(1)))
    func `quit answers at its deadline when the last mirror attempt is still in progress`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await seed()
        let scheduler = FakeScheduler()
        var attempts = 0
        var gate: CheckedContinuation<Void, Never>?
        let engine = try await launch(scheduler: scheduler) { _, fields in
            if fields.contains(.variants) {
                attempts += 1
                if attempts == 2 { await withCheckedContinuation { gate = $0 } }
                throw CocoaError(.fileWriteUnknown)
            }
        }
        engine.send(.nameVariant(0, to: "Code", in: one))
        await settle(engine)
        var replies = 0
        engine.terminate { replies += 1 }
        for _ in 0..<10_000 where gate == nil { await Task.yield() }
        let release = try #require(gate)
        #expect(replies == 0)
        scheduler.advance(by: Engine.terminationTimeout)
        #expect(replies == 1)
        release.resume()
        await engine.terminating?.value
        #expect(replies == 1)
        #expect(attempts == 2)
        #expect(try persisted().workspaces[0].variants[0].name == "Code")
        #expect(try settings().variants[1]?.first?.name == "Dev")
    }

    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func `an interrupted variant addition or deletion keeps the runtime list and arrangement memory at relaunch`(
        deletes: Bool
    ) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = try await seed()
        let first = try await launch()
        first.send(.createVariant(named: "Spare", in: one))
        await settle(first)
        first.finish()
        let interrupted = try await launch { _, _ in throw CocoaError(.fileWriteUnknown) }
        let event: Event = deletes ? .removeVariant(1, in: one) : .createVariant(named: "Build", in: one)
        interrupted.send(event)
        await settle(interrupted)
        interrupted.finish()
        #expect(try settings().variants[1]?.map(\.name) == ["Dev", "Spare"])
        let expected = deletes ? ["Dev"] : ["Dev", "Spare", "Build"]
        #expect(try persisted().workspaces[0].variants.map(\.name) == expected)
        let recovered = try await launch()
        await recovered.quit()
        let state = try persisted()
        #expect(state.workspaces[0].variants.map(\.name) == expected)
        #expect(state.workspaces[0].arrangements[offline] == original)
        #expect(
            state.workspaces[0].arrangements[state.currentConfiguration]?.seats.values.first == [
                BundleID(rawValue: "com.apple.Terminal")
            ])
        #expect(try settings().variants[1]?.map(\.name) == expected)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a repeated failure before settings replacement keeps the latest rename in runtime`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let expected = try await seed()
        let engine = try await launch()
        let old = try Data(contentsOf: preferences.url)
        try FileManager.default.removeItem(at: preferences.url)
        try FileManager.default.createDirectory(at: preferences.url, withIntermediateDirectories: false)
        engine.send(.nameVariant(0, to: "B", in: one))
        await settle(engine)
        engine.send(.nameVariant(0, to: "C", in: one))
        await settle(engine)
        #expect(engine.state.workspaces[0].variants[0].name == "C")
        #expect(try persisted().workspaces[0].variants[0].name == "C")
        engine.finish()
        try FileManager.default.removeItem(at: preferences.url)
        try old.write(to: preferences.url)
        let recovered = try await launch()
        await recovered.quit()
        #expect(try persisted().workspaces[0].variants[0].name == "C")
        #expect(try persisted().workspaces[0].arrangements[offline] == expected)
    }

    @Test(.timeLimit(.minutes(1)))
    func `an ordinary settings save publishes a rename made durable by a later workspace write`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await seed()
        let engine = try await launch()
        let old = try Data(contentsOf: runtime.url)
        try FileManager.default.removeItem(at: runtime.url)
        try FileManager.default.createDirectory(at: runtime.url, withIntermediateDirectories: false)
        engine.send(.nameVariant(0, to: "C", in: one))
        await settle(engine)
        engine.setFocusBorderWidth(6)
        await settle(engine)
        #expect(try settings().focusBorderWidth == 6)
        #expect(try settings().variants[1]?.first?.name == "Dev")
        try FileManager.default.removeItem(at: runtime.url)
        try old.write(to: runtime.url)
        engine.send(.rename(one, to: "Title"))
        await settle(engine)
        #expect(try persisted().workspaces[0].variants[0].name == "C")
        engine.setFocusBorderWidth(8)
        await settle(engine)
        #expect(try settings().focusBorderWidth == 8)
        #expect(try settings().variants[1]?.first?.name == "C")
        await engine.quit()
    }
    /// Keep the real file readable throughout bootstrap and fail its first and later runtime writes.
    private final class ReadOnlyRuntime: RuntimeStateFile {
        let file: LiveRuntimeStateFile
        init(_ file: LiveRuntimeStateFile) { self.file = file }
        func read() async throws -> Data? { try await file.read() }
        func write(_ data: Data) async throws { throw CocoaError(.fileWriteNoPermission) }
        func setAside() async throws { try await file.setAside() }
    }

    @Test(.timeLimit(.minutes(1)))
    func `an unrelated setting preserves a newly adopted offline edit while its first runtime write fails`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await seed()
        let first = try await launch()
        first.send(.nameVariant(0, to: "Code", in: one))
        await settle(first)
        first.finish()
        var edit = try settings()
        edit.variants[1]?[0].name = "Design"
        try SettingsCodec.encode(edit).write(to: preferences.url)
        let engine = try await launch(runtimeStore: ReadOnlyRuntime(runtime))
        #expect(engine.state.workspaces[0].variants[0].name == "Design")
        #expect(try persisted().workspaces[0].variants[0].name == "Code")
        engine.setFocusBorderWidth(8)
        await settle(engine)
        #expect(try settings().focusBorderWidth == 8)
        #expect(try settings().variants[1]?.first?.name == "Design")
        await engine.quit()
        #expect(try settings().variants[1]?.first?.name == "Design")
    }

    @Test(.timeLimit(.minutes(1)), arguments: [false, true], [false, true])
    func `a settings save queued during a mirror write keeps its receipt when recreating the file`(
        unconfirmed: Bool, newerAccepted: Bool
    )
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try await seed()
        var gate: CheckedContinuation<Void, Never>?
        let engine = try await launch { value, fields in
            if fields.contains(.variants), value.variants[1]?.first?.name == "Next" {
                throw CocoaError(.fileWriteUnknown)
            }
            if fields.contains(.variants), value.variants[1]?.first?.name == "Code" {
                await withCheckedContinuation { gate = $0 }
            } else if fields == [.focusBorderWidth] {
                // Force the full-file fallback after the preceding mirror has landed.
                try FileManager.default.removeItem(at: preferences.url)
            }
            try await preferences.save(value, fields: fields)
            if unconfirmed, fields.contains(.variants) { throw CocoaError(.fileWriteUnknown) }
        }
        engine.send(.nameVariant(0, to: "Code", in: one))
        for _ in 0..<10_000 where gate == nil { await Task.yield() }
        let release = try #require(gate)
        let receipt = try #require(RuntimeStateCodec.variantMirrorIntent(in: Data(contentsOf: runtime.url))?.id)
        engine.setFocusBorderWidth(8)
        if newerAccepted {
            engine.send(.nameVariant(0, to: "Next", in: one))
            for _ in 0..<10_000 where engine.settings.variants[1]?.first?.name != "Next" { await Task.yield() }
            #expect(engine.settings.variants[1]?.first?.name == "Next")
        }
        release.resume()
        await settle(engine)
        for _ in 0..<10_000 where engine.queuedEventCount > 0 { await Task.yield() }
        await engine.settingsWriting?.value
        #expect(engine.queuedEventCount == 0)
        engine.finish()

        var disk = try settings()
        #expect(disk.variants[1]?.first?.name == "Code")
        #expect(disk.focusBorderWidth == 8)
        #expect(disk.variantMirrorReceipt == receipt)
        disk.variants[1]?[0].name = "Dev"
        try SettingsCodec.encode(disk).write(to: preferences.url)
        let restarted = try await launch()
        await restarted.quit()
        #expect(try persisted().workspaces[0].variants[0].name == "Dev")
    }

}
