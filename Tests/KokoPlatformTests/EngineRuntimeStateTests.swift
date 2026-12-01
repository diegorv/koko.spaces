import Foundation
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct EngineRuntimeStateTests {
    private let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)
    private let bootSession = BootSessionID(rawValue: 1_763_337_600_000_000)
    private let scheduler = FakeScheduler()
    private let file = FakeRuntimeStateFile()
    /// Terminal with windows 11 and 12 on the laptop's display.
    private let windowSystem = FakeWindowSystem(apps: [terminal(title: "~")])

    private static func terminal(title: String) -> ObservedApp {
        ObservedApp(
            bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
            activationPolicy: .regular, isKoko: false,
            answer: .answered([
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                    frame: Frame(x: 40, y: 60, width: 800, height: 500), title: title),
                WindowCandidate(
                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 12,
                    frame: Frame(x: 600, y: 200, width: 800, height: 500)),
            ]))
    }

    private func makeEngine(
        file: FakeRuntimeStateFile, trustSource: FakeTrustSource = FakeTrustSource(initial: true),
        settings: UserSettings = UserSettings(),
        saveSettings: @escaping @MainActor (UserSettings, Set<SettingsField>) async -> Void = { _, _ in }
    ) -> Engine {
        Engine(
            displayProvider: FakeDisplayProvider(displays: [laptop]), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: bootSession, trustSource: trustSource,
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: scheduler, settings: settings, saveSettings: saveSettings)
    }

    /// An Engine trusted from the start, run until its launch is handled.
    private func launch(
        with file: FakeRuntimeStateFile, settings: UserSettings = UserSettings(),
        saveSettings: @escaping @MainActor (UserSettings, Set<SettingsField>) async -> Void = { _, _ in }
    ) async -> Engine {
        let engine = makeEngine(file: file, settings: settings, saveSettings: saveSettings)
        engine.watchTrustAndTiling()
        await engine.launching?.value
        engine.finish()
        await engine.run()
        return engine
    }

    private func observation(isSessionLocked: Bool = false) async -> Observation {
        var observation = await windowSystem.observe(displays: [laptop], time: scheduler.now)
        observation.isSessionLocked = isSessionLocked
        return observation
    }

    /// Sends a first launch with `launched`, then `observations` and `last`,
    /// and runs the Engine until all are handled.
    private func run(
        _ engine: Engine, launched: Observation, after observations: [Observation] = [], then last: [Event] = []
    ) async {
        engine.send(.launched(persisted: nil, observation: launched, bootSession: bootSession))
        for observation in observations { engine.send(.observed(observation)) }
        for event in last { engine.send(event) }
        engine.finish()
        await engine.run()
    }

    // MARK: Reading at launch

    @Test
    func
        `a relaunch in the same boot reads the runtime state, keeps every window's key and membership, and the menu shows the same counts`()
        async throws
    {
        let first = await launch(with: file)
        let second = await launch(with: file)

        #expect(file.readCount == 2)
        #expect(first.state.windows.count == 2)
        #expect(second.state.windows == first.state.windows)
        #expect(second.state.workspaces == first.state.workspaces)
        #expect(second.state.invariantViolations() == [])
        func menu(_ engine: Engine) -> StatusMenuModel {
            StatusMenuModel(state: engine.state, trust: .trusted, isNativeTilingOn: false)
        }
        #expect(menu(second) == menu(first))
    }

    /// A complete runtime state from a newer koko: only its schema version makes it undecodable.
    private nonisolated static let newerSchemaVersion: Data = {
        let current = (try? RuntimeStateCodec.encode(WorkspaceState())) ?? Data()
        let text = String(decoding: current, as: UTF8.self)
        let version = RuntimeStateCodec.currentSchemaVersion
        return Data(
            text.replacingOccurrences(of: "\"schemaVersion\" : \(version)", with: "\"schemaVersion\" : \(version + 1)")
                .utf8)
    }()

    @Test(arguments: [Data("not a runtime state".utf8), newerSchemaVersion])
    func `a runtime state that cannot be decoded is set aside under the bad name and koko launches as on first launch`(
        bytes: Data
    ) async throws {
        let file = FakeRuntimeStateFile(contents: bytes)

        let engine = await launch(with: file)

        #expect(file.badContents == bytes)
        var expected = WorkspaceState()
        _ = expected.handle(
            .launched(persisted: nil, observation: try #require(windowSystem.lastObservation), bootSession: bootSession)
        )
        #expect(engine.state == expected)
        #expect(try file.writtenState()?.workspaces == expected.workspaces)
    }

    @Test
    func `an MVP 02 runtime state, schema 1, is set aside and koko starts from zero with every window in Workspace 1`()
        async throws
    {
        _ = await launch(with: file)
        let written = try #require(file.contents)
        var root = try #require(try JSONSerialization.jsonObject(with: written) as? [String: Any])
        root["schemaVersion"] = 1
        root["desk"] = ["active": 1, "view": "normal"]
        let bytes = try JSONSerialization.data(withJSONObject: root)
        let version1 = FakeRuntimeStateFile(contents: bytes)

        let engine = await launch(with: version1)

        #expect(version1.badContents == bytes)
        let workspace = try #require(engine.state.workspaces.first)
        #expect(engine.state.workspaces.map(\.name) == ["Workspace 1"])
        #expect(engine.state.windows.count == 2)
        #expect(Set(workspace.members.values.compactMap(\.window)) == Set(engine.state.windows.keys))
        #expect(engine.state.desk.shown == [laptop.id: workspace.id])
    }

    @Test
    func `an Issue 02 to 11 runtime state, schema 2, is set aside and koko runs a first launch`() async throws {
        _ = await launch(with: file)
        let written = try #require(file.contents)
        var root = try #require(try JSONSerialization.jsonObject(with: written) as? [String: Any])
        root["schemaVersion"] = 2
        let bytes = try JSONSerialization.data(withJSONObject: root)
        let version2 = FakeRuntimeStateFile(contents: bytes)

        let engine = await launch(with: version2)

        #expect(version2.badContents == bytes)
        var expected = WorkspaceState()
        _ = expected.handle(
            .launched(persisted: nil, observation: try #require(windowSystem.lastObservation), bootSession: bootSession)
        )
        #expect(engine.state == expected)
        #expect(try version2.writtenState()?.workspaces == expected.workspaces)
    }

    @Test
    func `a runtime state from before accordion zones, schema 4, is set aside and koko runs a first launch`()
        async throws
    {
        _ = await launch(with: file)
        let written = try #require(file.contents)
        var root = try #require(try JSONSerialization.jsonObject(with: written) as? [String: Any])
        root["schemaVersion"] = 4
        let bytes = try JSONSerialization.data(withJSONObject: root)
        let version4 = FakeRuntimeStateFile(contents: bytes)

        let engine = await launch(with: version4)

        #expect(version4.badContents == bytes)
        var expected = WorkspaceState()
        _ = expected.handle(
            .launched(persisted: nil, observation: try #require(windowSystem.lastObservation), bootSession: bootSession)
        )
        #expect(engine.state == expected)
        #expect(try version4.writtenState()?.workspaces == expected.workspaces)
    }

    @Test
    func `a runtime state from before seats, schema 5, is set aside and koko runs a first launch`() async throws {
        _ = await launch(with: file)
        let written = try #require(file.contents)
        var root = try #require(try JSONSerialization.jsonObject(with: written) as? [String: Any])
        root["schemaVersion"] = 5
        let bytes = try JSONSerialization.data(withJSONObject: root)
        let version5 = FakeRuntimeStateFile(contents: bytes)

        let engine = await launch(with: version5)

        #expect(version5.badContents == bytes)
        var expected = WorkspaceState()
        _ = expected.handle(
            .launched(persisted: nil, observation: try #require(windowSystem.lastObservation), bootSession: bootSession)
        )
        #expect(engine.state == expected)
        #expect(try version5.writtenState()?.workspaces == expected.workspaces)
    }

    @Test
    func `a runtime state with no variants, schema 3, is set aside and koko runs a first launch`() async throws {
        _ = await launch(with: file)
        let written = try #require(file.contents)
        var root = try #require(try JSONSerialization.jsonObject(with: written) as? [String: Any])
        root["schemaVersion"] = 3
        var workspaces = try #require(root["workspaces"] as? [[String: Any]])
        for index in workspaces.indices {
            let variants = try #require(workspaces[index]["variants"] as? [[String: Any]])
            workspaces[index]["arrangements"] = variants.first?["arrangements"]
            workspaces[index]["variants"] = nil
            workspaces[index]["activeVariant"] = nil
        }
        root["workspaces"] = workspaces
        let bytes = try JSONSerialization.data(withJSONObject: root)
        let version3 = FakeRuntimeStateFile(contents: bytes)
        let settings = UserSettings(barTopInset: 30, templates: [Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])])
        final class Saves {
            var fields: [Set<SettingsField>] = []
        }
        let saves = Saves()

        let engine = await launch(with: version3, settings: settings) { _, fields in saves.fields.append(fields) }
        await engine.settingsWriting?.value

        #expect(version3.badContents == bytes)
        // settings.json is kept: only the variants copy of the first launch is written.
        #expect(engine.settings.templates == settings.templates)
        #expect(engine.settings.barTopInset == 30)
        #expect(saves.fields == [[.variants]])
        var expected = WorkspaceState()
        _ = expected.handle(
            .launched(persisted: nil, observation: try #require(windowSystem.lastObservation), bootSession: bootSession)
        )
        #expect(engine.state == expected)
        #expect(try version3.writtenState()?.workspaces == expected.workspaces)
    }

    // MARK: Writing after each event

    @Test func `a membership change is written once per event`() async throws {
        let engine = makeEngine(file: file)
        let launched = await observation()
        windowSystem.apps.append(
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Notes"), pid: 502, processStart: 5_020,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 21,
                        frame: Frame(x: 100, y: 100, width: 600, height: 400))
                ])))
        let notesOpened = await observation()
        windowSystem.apps.removeFirst()
        let terminalQuit = await observation()

        await run(engine, launched: launched, after: [notesOpened, notesOpened, terminalQuit])

        #expect(file.writeCount == 3)
        #expect(try file.writtenState()?.windows.values.map(\.binding.windowID) == [21])
    }

    @Test func `the state written for an observation in which an app quits holds its waiting places`() async throws {
        let engine = makeEngine(file: file)
        let launched = await observation()
        windowSystem.apps.removeAll()
        let terminalQuit = await observation()

        await run(engine, launched: launched, after: [terminalQuit])

        let written = try #require(try file.writtenState())
        #expect(written.windows.isEmpty)
        #expect(written.waitingPlaces.map(\.member) == [MemberID(rawValue: 1), MemberID(rawValue: 2)])
        #expect(written.waitingPlaces.allSatisfy { !$0.isProvisional && $0.bundleID.rawValue == "com.apple.Terminal" })
        #expect(written.placeClock == PlaceClock())
    }

    /// The eligibility decisions are part of the state's `==` but not of the
    /// runtime state, so they alone never cause a write.
    @Test func `an observation that changes only the eligibility decisions is not written`() async throws {
        let engine = makeEngine(file: file)
        let launched = await observation()
        windowSystem.apps.append(
            ObservedApp(
                bundleID: BundleID(rawValue: "com.example.Palette"), pid: 503, processStart: 5_030,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 31,
                        frame: Frame(x: 100, y: 100, width: 40, height: 30))
                ])))
        let paletteSeen = await observation()

        await run(engine, launched: launched, after: [paletteSeen, paletteSeen])

        #expect(file.writeCount == 1)
        #expect(engine.state.eligibility != Eligibility())
    }

    // MARK: Title-only changes

    @Test func `a title-only change is written once, after the debounce`() async throws {
        let engine = makeEngine(file: file)
        let launched = await observation()
        windowSystem.apps = [Self.terminal(title: "make")]
        let retitled = await observation()
        windowSystem.apps = [Self.terminal(title: "make test")]
        let retitledAgain = await observation()

        await run(engine, launched: launched, after: [retitled, retitledAgain])
        #expect(file.writeCount == 1)
        #expect(try file.writtenState()?.windows.values.compactMap(\.fingerprint.title) == ["~"])

        scheduler.advance(by: Engine.titleWriteDelay - .milliseconds(1))
        await engine.writing?.value
        #expect(file.writeCount == 1)

        scheduler.advance(by: .milliseconds(1))
        await engine.writing?.value
        #expect(file.writeCount == 2)
        #expect(try file.writtenState()?.windows.values.compactMap(\.fingerprint.title) == ["make test"])

        scheduler.advance(by: Engine.titleWriteDelay * 2)
        await engine.writing?.value
        #expect(file.writeCount == 2)
    }

    @Test func `a pending title change is written at once on quit, with the clean-shutdown flag set`() async throws {
        let engine = makeEngine(file: file)
        let launched = await observation()
        windowSystem.apps = [Self.terminal(title: "make")]
        let retitled = await observation()

        await run(engine, launched: launched, after: [retitled], then: [.quit(at: .distantPast)])

        #expect(file.writeCount == 2)
        let written = try #require(try file.writtenState())
        #expect(written.cleanShutdown)
        #expect(written.windows.values.compactMap(\.fingerprint.title) == ["make"])

        scheduler.advance(by: Engine.titleWriteDelay)
        await engine.writing?.value
        #expect(file.writeCount == 2)
    }

    @Test func `a pending title change is written at once when the session locks`() async throws {
        let engine = makeEngine(file: file)
        let launched = await observation()
        windowSystem.apps = [Self.terminal(title: "make")]
        let retitled = await observation()
        let locked = await observation(isSessionLocked: true)

        await run(engine, launched: launched, after: [retitled, locked])

        #expect(file.writeCount == 2)
        #expect(try file.writtenState()?.windows.values.compactMap(\.fingerprint.title) == ["make"])
        #expect(try file.writtenState()?.cleanShutdown == false)
    }

    @Test func `a locked session with nothing pending writes nothing`() async {
        let engine = makeEngine(file: file)
        let launched = await observation()
        let locked = await observation(isSessionLocked: true)

        await run(engine, launched: launched, after: [locked])

        #expect(file.writeCount == 1)
    }

    // MARK: Quit

    @Test func `quit handles every queued event, then writes the clean-shutdown flag as true`() async throws {
        let engine = makeEngine(file: file)
        engine.start()
        await engine.launching?.value

        await engine.quit()

        #expect(file.writeCount == 2)
        let written = try #require(try file.writtenState())
        #expect(written.cleanShutdown)
        #expect(written.windows.count == 2)
        #expect(engine.state.cleanShutdown)
    }
}
