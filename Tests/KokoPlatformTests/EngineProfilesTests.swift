import Foundation
import KokoCore
import KokoPlatform
import Testing

/// `koko profile`, `koko display-rule` and `koko prefer` from the command
/// line to `settings.json` and back, and the slots `koko rules` then lists.
@MainActor
struct EngineProfilesTests {
    private let app = "0.4.0 (57)"
    private let macBook: Display
    private let dell: Display
    private let file = FakeRuntimeStateFile(log: CallLog())
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    init() {
        var macBook = OwnerDisplays.arrangementA[0]
        macBook.name = "Built-in Retina Display"
        macBook.isBuiltIn = true
        var dell = OwnerDisplays.arrangementA[1]
        dell.name = "DELL P2725HE"
        (self.macBook, self.dell) = (macBook, dell)
    }

    /// A trusted Engine on `displays` (the MacBook and the DELL unless
    /// given) whose loop has handled its launch, writing its settings to a
    /// real `settings.json` in `folder`.
    private func launchedEngine(
        settings: UserSettings = UserSettings(), displays: [Display]? = nil, hud: FakeHUD = FakeHUD()
    ) async -> Engine {
        let disk = LiveSettingsFile(folder: folder)
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: displays ?? [macBook, dell]),
            windowSystem: FakeWindowSystem(apps: []), runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: hud, scheduler: FakeScheduler(), pid: 68_444, settings: settings,
            saveSettings: { try await disk.save($0, fields: $1) })
        engine.start()
        await engine.launching?.value
        _ = await engine.read { _, _ in 0 }
        return engine
    }

    /// What `koko <arguments>` asks the running app, as the parser reads it.
    private func request(_ arguments: [String]) throws -> CommandRequest {
        guard case .socket(let request, _) = CommandParser.parse(arguments) else {
            Issue.record("koko \(arguments.joined(separator: " ")) is not a socket request")
            throw CancellationError()
        }
        return request
    }

    /// The reply to `koko <arguments>`, once its settings write is on disk.
    private func run(_ arguments: [String], on engine: Engine) async throws -> CommandReply {
        let reply = await engine.reply(to: try request(arguments), app: app)
        await engine.settingsWriting?.value
        return reply
    }

    private func onDisk() throws -> UserSettings {
        try SettingsCodec.decode(Data(contentsOf: folder.appending(path: "settings.json")))
    }

    @Test(.timeLimit(.minutes(1)))
    func `profile and display-rule commands round-trip through settings.json and give the DELL its slot`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = await launchedEngine()
        defer { engine.finish() }

        for arguments in [
            ["profile", "add", "trabalho"], ["profile", "add", "casa"],
            ["display-rule", "add", "trabalho", "externo 01", "--name", "DELL"],
            ["display-rule", "add", "trabalho", "externo 02", "--uuid", "aaaaaaaa-0000-4000-8000-000000000001"],
            ["display-rule", "add-uuid", "trabalho", "externo 02", "AAAAAAAA-0000-4000-8000-000000000002"],
            ["profile", "use", "trabalho"],
        ] {
            let reply = try await run(arguments, on: engine)
            guard case .mutation(let mutation) = reply.outcome else {
                Issue.record("koko \(arguments.joined(separator: " ")) replied \(reply.outcome)")
                return
            }
            #expect(mutation.changed)
        }

        let trabalho = DisplayProfile(
            name: "trabalho",
            rules: [
                SlotRule(slot: "externo 01", nameContains: "DELL"),
                SlotRule(
                    slot: "externo 02",
                    uuids: ["AAAAAAAA-0000-4000-8000-000000000001", "AAAAAAAA-0000-4000-8000-000000000002"]),
            ])
        let casa = DisplayProfile(name: "casa")
        #expect(try onDisk().profiles == [trabalho, casa])
        #expect(try onDisk().activeProfile == "trabalho")
        #expect(
            try await run(["profile", "list"], on: engine).outcome
                == .profiles(CommandReply.ProfilesListing(active: "trabalho", profiles: [trabalho, casa])))
        #expect(
            try await run(["display-rule", "list", "trabalho"], on: engine).outcome
                == .profiles(CommandReply.ProfilesListing(active: "trabalho", profiles: [trabalho])))
        #expect(engine.state.slots == [macBook.id: "built-in", dell.id: "externo 01"])
        guard case .rules(let rules) = try await run(["rules"], on: engine).outcome else {
            Issue.record("koko rules replied with no rules")
            return
        }
        #expect(
            rules.displays == [
                CommandReply.DisplaySlot(display: macBook.id.key, slot: "built-in", uuid: macBook.id.uuid),
                CommandReply.DisplaySlot(display: dell.id.key, slot: "externo 01", uuid: dell.id.uuid),
            ])

        for arguments in [
            ["display-rule", "remove", "trabalho", "externo 01"], ["profile", "remove", "casa"],
        ] {
            _ = try await run(arguments, on: engine)
        }
        #expect(try onDisk().profiles == [DisplayProfile(name: "trabalho", rules: [trabalho.rules[1]])])
        #expect(engine.state.slots == [macBook.id: "built-in"])
        guard case .rules(let unclassified) = try await run(["rules"], on: engine).outcome else { return }
        #expect(
            unclassified.displays.last
                == CommandReply.DisplaySlot(display: dell.id.key, slot: "unclassified", uuid: dell.id.uuid))
    }

    @Test(.timeLimit(.minutes(1)))
    func `the active profile of the settings gives the displays their slots right after launch`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let engine = await launchedEngine(settings: UserSettings(profiles: [trabalho], activeProfile: "trabalho"))
        defer { engine.finish() }

        #expect(engine.state.slots == [macBook.id: "built-in", dell.id: "externo 01"])
    }

    @Test(.timeLimit(.minutes(1)))
    func `the profile the DELL chooses is written to settings.json, and a relaunch on the panel alone keeps it`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let casa = DisplayProfile(name: "casa", rules: [SlotRule(slot: "externo 01", nameContains: "LG")])
        let hud = FakeHUD()
        let engine = await launchedEngine(
            settings: UserSettings(profiles: [trabalho, casa], activeProfile: "casa"), displays: [macBook], hud: hud)

        await engine.process(.observed(Observation(displays: [macBook, dell])))
        await engine.settingsWriting?.value
        engine.finish()

        #expect(engine.settings.activeProfile == "trabalho")
        #expect(try onDisk().activeProfile == "trabalho")
        #expect(hud.announcements == ["\(WorkspaceState.noSavedArrangementLine)\nProfile: trabalho (DELL P2725HE)"])

        let relaunched = await launchedEngine(settings: try onDisk(), displays: [macBook])
        defer { relaunched.finish() }
        #expect(relaunched.state.activeProfile == "trabalho")
        #expect(relaunched.settings.activeProfile == "trabalho")
    }

    @Test(.timeLimit(.minutes(1)))
    func `a launch with the DELL connected makes trabalho active and writes it to settings.json`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let casa = DisplayProfile(name: "casa", rules: [SlotRule(slot: "externo 01", nameContains: "LG")])
        let hud = FakeHUD()
        let engine = await launchedEngine(
            settings: UserSettings(profiles: [trabalho, casa], activeProfile: "casa"), hud: hud)
        defer { engine.finish() }
        await engine.settingsWriting?.value

        #expect(engine.state.activeProfile == "trabalho")
        #expect(engine.state.slots[dell.id] == "externo 01")
        #expect(engine.settings.activeProfile == "trabalho")
        #expect(try onDisk().activeProfile == "trabalho")
        #expect(hud.announcements == ["Profile: trabalho (DELL P2725HE)"])
    }

    @Test(
        .timeLimit(.minutes(1)),
        arguments: [
            ["profile", "use", "escritorio"], ["profile", "remove", "escritorio"],
            ["display-rule", "list", "escritorio"],
            ["display-rule", "add", "escritorio", "externo 01", "--name", "DELL"],
            ["display-rule", "remove", "trabalho", "externo 09"],
            ["display-rule", "add-uuid", "trabalho", "externo 09", "AAAAAAAA-0000-4000-8000-000000000001"],
        ])
    func `an unknown profile or slot is a usage error that changes nothing`(arguments: [String]) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let engine = await launchedEngine(settings: UserSettings(profiles: [trabalho], activeProfile: "trabalho"))
        defer { engine.finish() }

        let reply = try await run(arguments, on: engine)

        guard case .failure(let failure, _, _) = reply.outcome else {
            Issue.record("koko \(arguments.joined(separator: " ")) replied \(reply.outcome)")
            return
        }
        #expect(failure.code == .usage)
        #expect(CommandTransportResult.reply(reply).exitStatus == 2)
        // A known profile with an unknown slot lists its slots, else the profiles.
        #expect(failure.choices == (arguments.contains("trabalho") ? ["externo 01"] : ["trabalho"]))
        #expect(engine.settings.profiles == [trabalho])
        #expect(engine.settings.activeProfile == "trabalho")
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko prefer by slot and --clear round-trip through the active profile in settings.json`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let casa = DisplayProfile(name: "casa", preferredDisplays: [2: "built-in"])
        let engine = await launchedEngine(
            settings: UserSettings(profiles: [trabalho, casa], activeProfile: "trabalho"))
        defer { engine.finish() }

        let set = try await run(["prefer", "2", "Externo 01"], on: engine)

        guard case .mutation(let mutation) = set.outcome else {
            Issue.record("koko prefer replied \(set.outcome)")
            return
        }
        #expect(mutation.changed)
        var preferring = trabalho
        preferring.preferredDisplays = [2: "externo 01"]
        #expect(try onDisk().profiles == [preferring, casa])
        #expect(engine.state.preferredSlots == [2: "externo 01"])
        #expect(engine.state.preferredDisplays == [2: dell.id])
        guard case .rules(let rules) = try await run(["rules"], on: engine).outcome else {
            Issue.record("koko rules replied with no rules")
            return
        }
        #expect(rules.preferredDisplays == [CommandReply.PreferredDisplay(slot: "externo 01", workspace: 2)])
        let state = try #require(await engine.read { state, _ in ReadModel(state: state, appName: { _ in nil }) })
        #expect(state.workspaces.map(\.preferredDisplay) == [nil, "externo 01"])

        let cleared = try await run(["prefer", "2", "--clear"], on: engine)

        guard case .mutation(let clearing) = cleared.outcome else {
            Issue.record("koko prefer --clear replied \(cleared.outcome)")
            return
        }
        #expect(clearing.changed)
        #expect(try onDisk().profiles == [trabalho, casa])
        #expect(engine.state.preferredSlots == [:])
        guard case .rules(let none) = try await run(["rules"], on: engine).outcome else { return }
        #expect(none.preferredDisplays == [])
    }

    @Test(.timeLimit(.minutes(1)), arguments: [["prefer", "2", "externo 09"], ["prefer", "2", "unclassified"]])
    func `koko prefer with a slot the active profile does not have is a usage error that changes nothing`(
        arguments: [String]
    ) async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let engine = await launchedEngine(settings: UserSettings(profiles: [trabalho], activeProfile: "trabalho"))
        defer { engine.finish() }

        let reply = try await run(arguments, on: engine)

        guard case .failure(let failure, _, _) = reply.outcome else {
            Issue.record("koko \(arguments.joined(separator: " ")) replied \(reply.outcome)")
            return
        }
        #expect(failure.code == .usage)
        #expect(CommandTransportResult.reply(reply).exitStatus == 2)
        #expect(failure.choices == ["built-in", "externo 01"])
        #expect(engine.settings.profiles == [trabalho])
        #expect(engine.state.preferredSlots == [:])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a dry-run profile command replies changed true and changes and writes nothing`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = await launchedEngine()
        defer { engine.finish() }

        let reply = try await run(["profile", "add", "trabalho", "--dry-run"], on: engine)

        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("a dry run replied \(reply.outcome)")
            return
        }
        #expect(mutation.changed)
        #expect(mutation.isDryRun)
        #expect(engine.settings.profiles == [])
        #expect(engine.state.displayProfiles == [])
        #expect((try? onDisk())?.profiles ?? [] == [])
    }
}
