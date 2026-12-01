import Foundation
import KokoCore
import KokoPlatform
import Testing

/// `koko profile`, `koko display-rule` and `koko prefer` from the command
/// line to `settings.json` and back, and the slots `koko rules` then lists;
/// the Settings window's changes, which take the same paths.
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

    private var settingsFile: URL { folder.appending(path: "settings.json") }

    private func onDisk() throws -> UserSettings {
        try SettingsCodec.decode(Data(contentsOf: settingsFile))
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
        #expect(hud.announcements == ["Built-in + externo 01: no saved arrangement\nProfile: trabalho (DELL P2725HE)"])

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

    /// A display or app notification can ask for a scan while the launch
    /// waits for its own observation; that scan's `observed` then reaches the
    /// unlaunched core first, which chooses no profile.
    @Test(.timeLimit(.minutes(1)))
    func `a scan that finishes before the launch keeps the saved profile in the Engine and in settings.json`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let casa = DisplayProfile(name: "casa", rules: [SlotRule(slot: "externo 01", nameContains: "LG")])
        let disk = LiveSettingsFile(folder: folder)
        try await disk.save(
            UserSettings(profiles: [trabalho, casa], activeProfile: "casa"), fields: Set(SettingsField.allCases))
        var writes: [(settings: UserSettings, fields: Set<SettingsField>)] = []
        var handled: [String] = []
        let windowSystem = FakeWindowSystem(apps: [])
        windowSystem.holdsObservations = true
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [macBook]), windowSystem: windowSystem,
            runtimeStateFile: file, bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: true), nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: FakeScheduler(), pid: 68_444, settings: try onDisk(),
            saveSettings: { settings, fields in
                writes.append((settings, fields))
                try await disk.save(settings, fields: fields)
            })
        engine.didHandle = { event, _ in
            switch event {
            case .observed: handled.append("observed")
            case .launched: handled.append("launched")
            default: break
            }
        }
        engine.start()
        defer {
            for index in 0..<windowSystem.heldCount { windowSystem.releaseObservation(index) }
            engine.finish()
        }

        // The launch holds observation 0; the notification's scan is observation 1.
        for _ in 0..<10_000 where windowSystem.heldCount == 0 { await Task.yield() }
        try #require(windowSystem.heldCount == 1)
        engine.requestScan()
        for _ in 0..<10_000 where windowSystem.heldCount == 1 { await Task.yield() }
        try #require(windowSystem.heldCount == 2)
        windowSystem.releaseObservation(1)
        await engine.scanning?.value
        #expect(await engine.read { state, _ in state.isLaunched } == false)
        #expect(handled == ["observed"])

        await engine.settingsWriting?.value
        #expect(engine.settings.activeProfile == "casa")
        #expect(try onDisk().activeProfile == "casa")
        #expect(!writes.contains { $0.fields.contains(.activeProfile) && $0.settings.activeProfile == nil })

        windowSystem.holdsObservations = false
        windowSystem.releaseObservation(0)
        await engine.launching?.value
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        #expect(handled == ["observed", "launched"])
        #expect(engine.state.activeProfile == "casa")
        #expect(engine.settings.activeProfile == "casa")
        #expect(try onDisk().activeProfile == "casa")
        #expect(try onDisk().profiles == [trabalho, casa])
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

    /// The Settings window's change, once its settings write is on disk.
    private func change(_ change: ProfileChange, on engine: Engine) async -> String? {
        let refusal = await engine.changeProfile(change)
        await engine.settingsWriting?.value
        return refusal
    }

    @Test(.timeLimit(.minutes(1)))
    func `the window's profile picker makes pessoal active and writes it to settings.json, as koko profile use does`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let profiles = [DisplayProfile(name: "trabalho"), DisplayProfile(name: "pessoal")]
        let engine = await launchedEngine(settings: UserSettings(profiles: profiles, activeProfile: "trabalho"))
        defer { engine.finish() }

        #expect(await change(.use(name: "pessoal"), on: engine) == nil)

        #expect(try onDisk().activeProfile == "pessoal")
        #expect(try onDisk().profiles == profiles)
        #expect(engine.settings.activeProfile == "pessoal")
        #expect(engine.state.activeProfile == "pessoal")
    }

    @Test(.timeLimit(.minutes(1)))
    func `adding a profile in the window writes it to settings.json, last`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let engine = await launchedEngine(settings: UserSettings(profiles: [trabalho]))
        defer { engine.finish() }

        #expect(await change(.add(name: " casa "), on: engine) == nil)

        #expect(try onDisk().profiles == [trabalho, DisplayProfile(name: "casa")])
        #expect(engine.state.displayProfiles == [trabalho, DisplayProfile(name: "casa")])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a duplicate name added in the window is refused with the CLI's text and writes nothing`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let casa = DisplayProfile(name: "casa")
        let engine = await launchedEngine(settings: UserSettings(profiles: [casa]))
        defer { engine.finish() }
        // The launch writes the settings; with the file gone, any later write shows.
        await engine.settingsWriting?.value
        try FileManager.default.removeItem(at: settingsFile)

        let refusal = await change(.add(name: "Casa"), on: engine)

        guard case .failure(let failure, _, _) = try await run(["profile", "add", "Casa"], on: engine).outcome else {
            Issue.record("koko profile add Casa was not refused")
            return
        }
        #expect(refusal == failure.message)
        #expect(refusal == "a profile named Casa exists")
        #expect(engine.settings.profiles == [casa])
        #expect(!FileManager.default.fileExists(atPath: settingsFile.path))
    }

    @Test(.timeLimit(.minutes(1)))
    func `a blank name added in the window is refused and writes nothing`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = await launchedEngine()
        defer { engine.finish() }
        // The launch writes the settings; with the file gone, any later write shows.
        await engine.settingsWriting?.value
        try FileManager.default.removeItem(at: settingsFile)

        #expect(await change(.add(name: "  "), on: engine) == "a profile name cannot be blank")
        #expect(engine.settings.profiles == [])
        #expect(!FileManager.default.fileExists(atPath: settingsFile.path))
    }

    @Test(.timeLimit(.minutes(1)))
    func `removing the active profile in the window removes it from settings.json and leaves none active`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "LG")])
        let casa = DisplayProfile(name: "casa", preferredDisplays: [2: "built-in"])
        let engine = await launchedEngine(settings: UserSettings(profiles: [trabalho, casa], activeProfile: "casa"))
        defer { engine.finish() }

        #expect(await change(.remove(name: "casa"), on: engine) == nil)

        #expect(try onDisk().profiles == [trabalho])
        #expect(try onDisk().activeProfile == nil)
        #expect(engine.settings.activeProfile == nil)
        #expect(engine.state.activeProfile == nil)
    }

    // MARK: Slot rules in the window

    /// The owner's external monitor, in the DELL's place.
    private var aw2724hf: Display {
        var display = dell
        display.name = "AW2724HF"
        return display
    }

    /// The Settings window's rows for the Engine's workspaces, displays and settings now.
    private func windowModel(of engine: Engine) -> SettingsWindowModel {
        SettingsWindowModel(
            loginItem: .notRegistered, version: AppVersion(shortVersion: "0.4.0", build: "57"),
            appRules: engine.settings.appRules, state: engine.state,
            connectedDisplays: engine.state.displaysInReadingOrder, profiles: engine.settings.profiles,
            activeProfile: engine.settings.activeProfile)
    }

    @Test(.timeLimit(.minutes(1)))
    func `naming the AW2724HF externo 01 by name in the window writes the rule koko display-rule add writes`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let display = aw2724hf
        let engine = await launchedEngine(
            settings: UserSettings(profiles: [DisplayProfile(name: "pessoal")], activeProfile: "pessoal"),
            displays: [macBook, display])
        defer { engine.finish() }
        let model = windowModel(of: engine)
        let action = try #require(model.connectedDisplays.first { $0.id == display.id }?.nameAction)

        let refusal = await change(
            SettingsWindowModel.addRuleChange(
                profile: try #require(model.activeProfile), slot: action.suggestedSlot,
                match: try #require(action.nameText), isUUID: false),
            on: engine)

        #expect(refusal == nil)
        let byWindow = try onDisk().profiles
        #expect(
            byWindow == [
                DisplayProfile(name: "pessoal", rules: [SlotRule(slot: "externo 01", nameContains: "AW2724HF")])
            ])
        #expect(engine.state.slots == [macBook.id: "built-in", display.id: "externo 01"])
        #expect(windowModel(of: engine).connectedDisplays.map(\.kind) == [.builtIn, .named(slot: "externo 01")])
        _ = try await run(["display-rule", "remove", "pessoal", "externo 01"], on: engine)
        _ = try await run(["display-rule", "add", "pessoal", "externo 01", "--name", "AW2724HF"], on: engine)
        #expect(try onDisk().profiles == byWindow)
    }

    @Test(.timeLimit(.minutes(1)))
    func `removing a rule in the window removes it from settings.json and the AW2724HF becomes unclassified`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let display = aw2724hf
        let pessoal = DisplayProfile(name: "pessoal", rules: [SlotRule(slot: "externo 01", nameContains: "AW2724HF")])
        let engine = await launchedEngine(
            settings: UserSettings(profiles: [pessoal], activeProfile: "pessoal"), displays: [macBook, display])
        defer { engine.finish() }
        #expect(engine.state.slots[display.id] == "externo 01")

        #expect(await change(.removeRule(profile: "pessoal", slot: "externo 01"), on: engine) == nil)

        #expect(try onDisk().profiles == [DisplayProfile(name: "pessoal")])
        #expect(engine.state.slots == [macBook.id: "built-in"])
        #expect(windowModel(of: engine).connectedDisplays.map(\.name) == ["Built-in", "AW2724HF"])
        #expect(windowModel(of: engine).connectedDisplays.last?.nameAction != nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a duplicate slot added in the window is refused with the CLI's text and writes nothing`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let pessoal = DisplayProfile(name: "pessoal", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let engine = await launchedEngine(
            settings: UserSettings(profiles: [pessoal], activeProfile: "pessoal"), displays: [macBook, aw2724hf])
        defer { engine.finish() }
        // The launch writes the settings; with the file gone, any later write shows.
        await engine.settingsWriting?.value
        try FileManager.default.removeItem(at: settingsFile)

        let refusal = await change(
            SettingsWindowModel.addRuleChange(
                profile: "pessoal", slot: "Externo 01", match: "AW2724HF", isUUID: false),
            on: engine)

        guard
            case .failure(let failure, _, _) = try await run(
                ["display-rule", "add", "pessoal", "Externo 01", "--name", "AW2724HF"], on: engine
            ).outcome
        else {
            Issue.record("koko display-rule add pessoal \"Externo 01\" was not refused")
            return
        }
        #expect(refusal == failure.message)
        #expect(refusal == "pessoal has a rule for Externo 01; use koko display-rule add-uuid, or remove it first")
        #expect(engine.settings.profiles == [pessoal])
        #expect(!FileManager.default.fileExists(atPath: settingsFile.path))
    }

    // MARK: Preferred slots in the window

    /// The Settings window's preferred-slot picker, once its settings write is on disk.
    private func prefer(_ slot: String?, for number: Int, on engine: Engine) async -> String? {
        let refusal = await engine.setPreferredSlot(slot, for: number)
        await engine.settingsWriting?.value
        return refusal
    }

    /// pessoal, active, naming the AW2724HF `externo 01`, on the MacBook
    /// and the AW2724HF, with a third workspace made so `koko prefer 3` has one.
    private func engineWithThreeWorkspaces() async throws -> (Engine, DisplayProfile) {
        let pessoal = DisplayProfile(name: "pessoal", rules: [SlotRule(slot: "externo 01", nameContains: "AW2724HF")])
        let engine = await launchedEngine(
            settings: UserSettings(profiles: [pessoal], activeProfile: "pessoal"), displays: [macBook, aw2724hf])
        await engine.process(.newWorkspace)
        try #require(engine.state.workspaces.contains { $0.number == 3 })
        return (engine, pessoal)
    }

    @Test(.timeLimit(.minutes(1)))
    func `setting workspace 3 to externo 01 in the window writes what koko prefer writes, and None removes it`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (engine, pessoal) = try await engineWithThreeWorkspaces()
        defer { engine.finish() }

        #expect(await prefer("externo 01", for: 3, on: engine) == nil)

        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: settingsFile)) as? [String: Any]
        let written = try #require((json?["profiles"] as? [[String: Any]])?.first)
        #expect(written["name"] as? String == "pessoal")
        #expect(written["preferredDisplays"] as? [String: String] == ["3": "externo 01"])
        #expect(engine.state.preferredSlots == [3: "externo 01"])
        #expect(windowModel(of: engine).workspaceItems[2].preferred?.preferredSlot == "externo 01")
        let byWindow = try onDisk().profiles
        _ = try await run(["prefer", "3", "--clear"], on: engine)
        _ = try await run(["prefer", "3", "externo 01"], on: engine)
        #expect(try onDisk().profiles == byWindow)

        #expect(await prefer(nil, for: 3, on: engine) == nil)

        #expect(try onDisk().profiles == [pessoal])
        #expect(engine.state.preferredSlots == [:])
        #expect(windowModel(of: engine).workspaceItems[2].preferred?.preferredSlot == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a slot the active profile does not have is refused in the window with the CLI's text and writes nothing`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (engine, pessoal) = try await engineWithThreeWorkspaces()
        defer { engine.finish() }
        // The launch writes the settings; with the file gone, any later write shows.
        await engine.settingsWriting?.value
        try FileManager.default.removeItem(at: settingsFile)

        let refusal = await prefer("externo 09", for: 3, on: engine)

        guard case .failure(let failure, _, _) = try await run(["prefer", "3", "externo 09"], on: engine).outcome
        else {
            Issue.record("koko prefer 3 \"externo 09\" was not refused")
            return
        }
        #expect(refusal == failure.message)
        #expect(refusal == "pessoal has no slot externo 09")
        #expect(engine.settings.profiles == [pessoal])
        #expect(!FileManager.default.fileExists(atPath: settingsFile.path))
    }

    @Test(.timeLimit(.minutes(1)))
    func `with no active profile the window's preference is refused as koko prefer refuses it`() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = await launchedEngine(settings: UserSettings(profiles: [DisplayProfile(name: "pessoal")]))
        defer { engine.finish() }

        let refusal = await prefer("built-in", for: 1, on: engine)

        guard case .failure(let failure, _, _) = try await run(["prefer", "1", "built-in"], on: engine).outcome else {
            Issue.record("koko prefer 1 built-in was not refused")
            return
        }
        #expect(refusal == failure.message)
        #expect(refusal == "no active profile; koko profile use <name> chooses one")
        #expect(engine.settings.profiles == [DisplayProfile(name: "pessoal")])
    }

    // MARK: The Workspaces page

    /// The Workspaces page's `request`, sent as the page sends it, once its settings write is on disk.
    private func send(_ request: CommandRequest, on engine: Engine) async {
        if case .failure(let failure, _, _) = await engine.reply(to: request, app: "").outcome {
            Issue.record("the page's \(request) was refused: \(failure.message)")
        }
        await engine.settingsWriting?.value
    }

    @Test(.timeLimit(.minutes(1)))
    func `the Workspaces page's switch, rename, renumber and remove write what their CLI commands write`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (engine, _) = try await engineWithThreeWorkspaces()
        defer { engine.finish() }
        // Ends the new workspace's build mode and name prompt, keeping it.
        await engine.process(.setBuildMode(false))
        let chrome = BundleID(rawValue: "com.google.Chrome")
        let three = try #require(windowModel(of: engine).workspaceItems.first { $0.number == 3 })

        await send(three.ruleSetRequest(app: chrome, switch: true), on: engine)

        #expect(try onDisk().appRules == [AppRule(app: chrome, workspace: 3, switch: true)])
        let byPage = try onDisk()
        _ = try await run(["rule-remove", "com.google.Chrome"], on: engine)
        _ = try await run(["rule-set", "com.google.Chrome", "3", "--switch"], on: engine)
        #expect(try onDisk() == byPage)

        await send(three.renameRequest(to: "Web"), on: engine)
        await send(three.renumberRequest(to: 4), on: engine)

        let renumbered = try #require(engine.state.workspaces.first { $0.id == three.id })
        #expect(renumbered.name == "Web")
        #expect(renumbered.number == 4)
        #expect(try onDisk().appRules == [AppRule(app: chrome, workspace: 4, switch: true)])
        #expect(windowModel(of: engine).workspaceItems.first { $0.id == three.id }?.rules.map(\.app) == [chrome])

        await send(SettingsWindowModel.ruleRemoveRequest(app: chrome), on: engine)

        #expect(try onDisk().appRules == [])
    }

    @Test(.timeLimit(.minutes(1)))
    func `the Workspaces page's delete removes the workspace and its rules into the workspace the alert names`()
        async throws
    {
        defer { try? FileManager.default.removeItem(at: folder) }
        let (engine, _) = try await engineWithThreeWorkspaces()
        defer { engine.finish() }
        // Ends the new workspace's build mode and name prompt, keeping it.
        await engine.process(.setBuildMode(false))
        let chrome = BundleID(rawValue: "com.google.Chrome")
        let hidden = try #require(windowModel(of: engine).workspaceItems.first { $0.display == nil })
        await send(hidden.ruleSetRequest(app: chrome, switch: false), on: engine)
        let confirmation = try #require(DeleteConfirmationModel(engine.state, deleting: hidden.id))

        await send(SettingsWindowModel.deleteRequest(confirmation), on: engine)

        #expect(!engine.state.workspaces.contains { $0.id == hidden.id })
        #expect(try onDisk().appRules == [])
    }
}
