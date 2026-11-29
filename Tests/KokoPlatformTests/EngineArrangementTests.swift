import Foundation
import KokoCore
import KokoPlatform
import Testing

/// `koko arrangement` from the command line to the running app and back:
/// save, list, apply and remove for the active profile and the connected
/// combination, and `koko state` saying whether that combination has one;
/// and the Settings window's buttons and the status menu's Save
/// Arrangement, on the same path.
@MainActor
struct EngineArrangementTests {
    private let app = "0.4.0 (57)"
    private let macBook: Display
    private let dell: Display
    private let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
    private let both = "built-in,externo 01"
    /// The Engine's `state.json`.
    private let file = FakeRuntimeStateFile(log: CallLog())
    /// The Engine's wall clock, at 2026-11-28T23:20:05Z until a test moves it.
    private let clock = WallClock()

    init() {
        var macBook = OwnerDisplays.arrangementA[0]
        macBook.name = "Built-in Retina Display"
        macBook.isBuiltIn = true
        var dell = OwnerDisplays.arrangementA[1]
        dell.name = "DELL P2725HE"
        (self.macBook, self.dell) = (macBook, dell)
    }

    /// Terminal with window 11 on the MacBook.
    private static let terminal = ObservedApp(
        bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010, activationPolicy: .regular,
        isKoko: false,
        answer: .answered([
            WindowCandidate(
                role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                frame: Frame(x: 40, y: 60, width: 800, height: 500))
        ]))

    /// A trusted Engine on the MacBook and the DELL with `trabalho` active
    /// unless `settings` say otherwise, whose loop has handled its launch,
    /// with `apps` running, announcing on `hud`.
    private func launchedEngine(
        apps: [ObservedApp] = [terminal], settings: UserSettings? = nil, hud: FakeHUD = FakeHUD()
    ) async -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [macBook, dell]),
            windowSystem: FakeWindowSystem(apps: apps), runtimeStateFile: file,
            bootSession: BootSessionID(rawValue: 1), trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: hud,
            scheduler: FakeScheduler(), pid: 68_444,
            settings: settings ?? UserSettings(profiles: [trabalho], activeProfile: "trabalho"),
            wallClock: { [clock] in clock.now })
        engine.start()
        await engine.launching?.value
        _ = await engine.read { _, _ in 0 }
        return engine
    }

    /// The reply to `koko <arguments>`, its request and reply each through
    /// their wire line, as the client and the socket send them.
    private func run(_ arguments: [String], on engine: Engine) async throws -> CommandReply {
        guard case .socket(let parsed, _) = CommandParser.parse(arguments) else {
            Issue.record("koko \(arguments.joined(separator: " ")) is not a socket request")
            throw CancellationError()
        }
        guard case .request(let request) = CommandRequest.decode(line: try parsed.line()) else {
            Issue.record("koko \(arguments.joined(separator: " ")) does not decode")
            throw CancellationError()
        }
        #expect(request == parsed)
        let reply = await engine.reply(to: request, app: app)
        return try CommandReply.decode(line: reply.line())
    }

    private func mutation(_ arguments: [String], on engine: Engine) async throws -> CommandReply.Mutation? {
        let reply = try await run(arguments, on: engine)
        guard case .mutation(let mutation) = reply.outcome else {
            Issue.record("koko \(arguments.joined(separator: " ")) replied \(reply.outcome)")
            return nil
        }
        return mutation
    }

    private func failure(_ arguments: [String], on engine: Engine) async throws -> CommandReply.Failure? {
        let reply = try await run(arguments, on: engine)
        guard case .failure(let failure, _, _) = reply.outcome else {
            Issue.record("koko \(arguments.joined(separator: " ")) replied \(reply.outcome)")
            return nil
        }
        return failure
    }

    /// The workspace `display` shows; an id no workspace has when it shows none.
    private func shown(on display: Display, in engine: Engine) -> WorkspaceID {
        engine.state.desk.shown[display.id] ?? WorkspaceID(rawValue: -1)
    }

    /// `koko state`'s `arrangement` object, as JSON.
    private func stateArrangement(on engine: Engine) async throws -> [String: Any]? {
        guard case .state(let text) = try await run(["state"], on: engine).outcome else { return nil }
        let object = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any]
        return object?["arrangement"] as? [String: Any]
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko arrangement save, list, apply and remove round-trip through the CLI`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        let onMacBook = shown(on: macBook, in: engine)
        let onDell = shown(on: dell, in: engine)
        #expect(try await stateArrangement(on: engine)?["saved"] as? Bool == false)

        let saved = try await mutation(["arrangement", "save"], on: engine)
        #expect(saved?.changed == true)
        #expect(saved?.messages == ["Saved the arrangement of \(both) in profile trabalho"])
        #expect(
            engine.state.savedArrangements["trabalho"]?[both]?.shown == ["built-in": onMacBook, "externo 01": onDell])

        #expect(
            try await run(["arrangement", "list"], on: engine).outcome
                == .arrangements(
                    CommandReply.ArrangementsListing(
                        active: "trabalho", combination: both,
                        arrangements: [
                            CommandReply.SavedArrangementEntry(
                                profile: "trabalho", combination: both,
                                shown: ["built-in": onMacBook.rawValue, "externo 01": onDell.rawValue],
                                workspaces: engine.state.workspaces.map(\.id.rawValue), savedAt: clock.now)
                        ])))
        let state = try await stateArrangement(on: engine)
        #expect(state?["combination"] as? String == both)
        #expect(state?["profile"] as? String == "trabalho")
        #expect(state?["saved"] as? Bool == true)

        _ = try await mutation(["swap", "id:\(onDell.rawValue)", "--display", macBook.id.key], on: engine)
        #expect(engine.state.desk.shown == [macBook.id: onDell, dell.id: onMacBook])
        let applied = try await mutation(["arrangement", "apply", both], on: engine)
        #expect(applied?.changed == true)
        #expect(engine.state.desk.shown == [macBook.id: onMacBook, dell.id: onDell])

        let notConnected = try await failure(["arrangement", "apply", "built-in"], on: engine)
        #expect(notConnected?.code == .usage)
        #expect(notConnected?.choices == [both])

        let removed = try await mutation(["arrangement", "remove"], on: engine)
        #expect(removed?.changed == true)
        #expect(engine.state.savedArrangements == [:])
        #expect(try await stateArrangement(on: engine)?["saved"] as? Bool == false)
        let gone = try await failure(["arrangement", "remove", both], on: engine)
        #expect(gone?.code == .usage)
        #expect(gone?.choices == [])
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko arrangement save on an empty desk is refused as a usage error`() async throws {
        let engine = await launchedEngine(apps: [])
        defer { engine.finish() }

        let reply = try await run(["arrangement", "save"], on: engine)

        guard case .failure(let failure, _, _) = reply.outcome else {
            Issue.record("save on an empty desk replied \(reply.outcome)")
            return
        }
        #expect(failure.code == .usage)
        #expect(CommandTransportResult.reply(reply).exitStatus == 2)
        #expect(engine.state.savedArrangements == [:])
    }

    @Test(.timeLimit(.minutes(1)))
    func `a dry-run save replies changed true and saves nothing`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }

        let reply = try await mutation(["arrangement", "save", "--dry-run"], on: engine)

        #expect(reply?.changed == true)
        #expect(reply?.isDryRun == true)
        #expect(engine.state.savedArrangements == [:])
    }

    /// The saved arrangements in `state.json` once its last write has landed.
    private func written(by engine: Engine) async throws -> [String: [String: SavedArrangement]]? {
        await engine.writing?.value
        return try file.writtenState()?.savedArrangements
    }

    @Test(.timeLimit(.minutes(1)))
    func `the window's Save writes to state.json what koko arrangement save writes, and its Remove forgets it`()
        async throws
    {
        let engine = await launchedEngine()
        defer { engine.finish() }
        _ = try await mutation(["arrangement", "save"], on: engine)
        let byCLI = try #require(try await written(by: engine))
        #expect(byCLI["trabalho"]?[both] != nil)
        _ = try await mutation(["arrangement", "remove"], on: engine)
        #expect(try await written(by: engine) == [:])

        #expect(await engine.changeArrangement(.save) == nil)

        #expect(try await written(by: engine) == byCLI)
        #expect(engine.state.savedArrangements == byCLI)

        #expect(await engine.changeArrangement(.remove(combination: both)) == nil)

        #expect(try await written(by: engine) == [:])
        #expect(engine.state.savedArrangements == [:])
    }

    @Test(.timeLimit(.minutes(1)))
    func `the window's Apply restores the saved desk as koko arrangement apply does`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        let onMacBook = shown(on: macBook, in: engine)
        let onDell = shown(on: dell, in: engine)
        #expect(await engine.changeArrangement(.save) == nil)
        _ = try await mutation(["swap", "id:\(onDell.rawValue)", "--display", macBook.id.key], on: engine)
        #expect(engine.state.desk.shown == [macBook.id: onDell, dell.id: onMacBook])

        #expect(await engine.changeArrangement(.apply(combination: nil)) == nil)

        #expect(engine.state.desk.shown == [macBook.id: onMacBook, dell.id: onDell])
    }

    @Test(.timeLimit(.minutes(1)))
    func `with no active profile the window's Save is refused with the CLI's text and saves nothing`() async throws {
        let engine = await launchedEngine(settings: UserSettings(profiles: [DisplayProfile(name: "pessoal")]))
        defer { engine.finish() }
        #expect(engine.state.activeProfile == nil)

        let refusal = await engine.changeArrangement(.save)

        let cli = try await failure(["arrangement", "save"], on: engine)
        #expect(refusal == cli?.message)
        #expect(refusal == "no active profile; koko profile use <name> chooses one")
        #expect(engine.state.savedArrangements == [:])
        #expect(try await written(by: engine) ?? [:] == [:])
    }

    @Test(.timeLimit(.minutes(1)))
    func `removing the profile in the window deletes its saved arrangements from state.json`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        #expect(await engine.changeArrangement(.save) == nil)
        #expect(try await written(by: engine)?["trabalho"]?[both] != nil)

        #expect(await engine.changeProfile(.remove(name: "trabalho")) == nil)

        #expect(try await written(by: engine) == [:])
        #expect(await engine.changeProfile(.add(name: "trabalho")) == nil)
        #expect(await engine.changeProfile(.use(name: "trabalho")) == nil)
        #expect(engine.state.savedArrangement == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func `the menu's Save Arrangement writes what the window's Save writes and announces it on the HUD`() async throws {
        let hud = FakeHUD()
        let engine = await launchedEngine(hud: hud)
        defer { engine.finish() }
        #expect(await engine.changeArrangement(.save) == nil)
        let byWindow = try #require(try await written(by: engine))
        #expect(await engine.changeArrangement(.remove(combination: both)) == nil)
        #expect(try await written(by: engine) == [:])

        await engine.saveArrangementFromMenu()

        #expect(try await written(by: engine) == byWindow)
        #expect(engine.state.savedArrangements == byWindow)
        #expect(hud.announcements == ["Saved the arrangement of \(both) in profile trabalho"])
    }

    @Test(.timeLimit(.minutes(1)))
    func `the menu's Save Arrangement over a saved one replaces it without asking`() async throws {
        let hud = FakeHUD()
        let engine = await launchedEngine(hud: hud)
        defer { engine.finish() }
        let onMacBook = shown(on: macBook, in: engine)
        let onDell = shown(on: dell, in: engine)
        await engine.saveArrangementFromMenu()
        _ = try await mutation(["swap", "id:\(onDell.rawValue)", "--display", macBook.id.key], on: engine)

        await engine.saveArrangementFromMenu()

        #expect(
            engine.state.savedArrangements["trabalho"]?[both]?.shown == ["built-in": onDell, "externo 01": onMacBook])
        #expect(hud.announcements == Array(repeating: "Saved the arrangement of \(both) in profile trabalho", count: 2))
    }

    @Test(.timeLimit(.minutes(1)))
    func `the menu's Save Arrangement over a saved one stamps the Engine's wall clock into state.json`() async throws {
        let engine = await launchedEngine()
        defer { engine.finish() }
        await engine.saveArrangementFromMenu()
        #expect(try await written(by: engine)?["trabalho"]?[both]?.savedAt == clock.now)
        let later = clock.now.addingTimeInterval(90)
        clock.now = later

        await engine.saveArrangementFromMenu()

        #expect(try await written(by: engine)?["trabalho"]?[both]?.savedAt == later)
        await engine.writing?.value
        let data = try #require(file.contents)
        #expect(String(decoding: data, as: UTF8.self).contains(#""savedAt" : "2026-11-28T23:21:35Z""#))
    }

    @Test(.timeLimit(.minutes(1)))
    func `koko arrangement show prints what the connected combination saved, and refuses one not saved`()
        async throws
    {
        let engine = await launchedEngine()
        defer { engine.finish() }
        let onMacBook = shown(on: macBook, in: engine)
        _ = try await mutation(["arrangement", "save"], on: engine)

        let reply = try await run(["arrangement", "show"], on: engine)

        guard case .arrangement(let detail) = reply.outcome else {
            Issue.record("koko arrangement show replied \(reply.outcome)")
            return
        }
        #expect(detail.combination == both)
        #expect(detail.profile == "trabalho")
        #expect(detail.savedAt == clock.now)
        #expect(detail.shown["built-in"]??.id == onMacBook.rawValue)
        #expect(detail.workspaces.map(\.id) == engine.state.workspaces.map(\.id.rawValue))
        let unsaved = try await failure(["arrangement", "show", "built-in"], on: engine)
        #expect(unsaved?.code == .usage)
        #expect(unsaved?.choices == [both])
    }

    @Test(.timeLimit(.minutes(1)))
    func `the menu's Save Arrangement on an empty desk announces the CLI's refusal and saves nothing`() async throws {
        let hud = FakeHUD()
        let engine = await launchedEngine(apps: [], hud: hud)
        defer { engine.finish() }

        await engine.saveArrangementFromMenu()

        let cli = try await failure(["arrangement", "save"], on: engine)
        #expect(hud.announcements == [cli?.message].compactMap { $0 })
        #expect(hud.announcements == ["the desk is empty: there is no window to save"])
        #expect(engine.state.savedArrangements == [:])
    }
}

/// A wall clock a test sets.
@MainActor
private final class WallClock {
    var now = Date(timeIntervalSince1970: 1_795_908_005)
}
