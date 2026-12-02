import Foundation
import KokoCore
import KokoPlatform
import Testing

/// `koko arrangement` from the command line to the running app and back:
/// save, list, apply and remove for the active profile and the connected
/// combination, and `koko state` saying whether that combination has one;
/// and the Settings window's buttons and the status menu's Save and Apply
/// Saved Arrangement, on the same path.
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
    /// The Engine's windows, which a test may add to.
    private let windowSystem = FakeWindowSystem(apps: [])
    private let terminalApp = BundleID(rawValue: "com.apple.Terminal")
    private let chrome = BundleID(rawValue: "com.google.Chrome")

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
        answer: .answered([terminalWindow(11, Frame(x: 40, y: 60, width: 800, height: 500))]))

    private static func terminalWindow(_ windowID: UInt32, _ frame: Frame) -> WindowCandidate {
        WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID, frame: frame)
    }

    /// A trusted Engine on the MacBook and the DELL with `trabalho` active
    /// unless `settings` say otherwise, whose loop has handled its launch,
    /// with `apps` running in `windowSystem`, announcing on `hud` and
    /// writing its settings with `saveSettings`.
    private func launchedEngine(
        apps: [ObservedApp] = [terminal], settings: UserSettings? = nil, hud: FakeHUD = FakeHUD(),
        saveSettings: @escaping @MainActor (UserSettings, Set<SettingsField>) async throws -> Void = { _, _ in }
    ) async -> Engine {
        windowSystem.apps = apps
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [macBook, dell]),
            windowSystem: windowSystem, runtimeStateFile: file,
            bootSession: BootSessionID(rawValue: 1), trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: hud,
            scheduler: FakeScheduler(), pid: 68_444,
            settings: settings ?? UserSettings(profiles: [trabalho], activeProfile: "trabalho"),
            saveSettings: saveSettings, wallClock: { [clock] in clock.now })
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
        #expect(
            saved?.messages == ["Saved the arrangement of \(both) in profile trabalho", "App rules: 1 from the desk"])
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
    func `the window's Remove for one profile is refused once another is active, and removes nothing`() async throws {
        let casa = DisplayProfile(name: "casa", rules: trabalho.rules)
        let engine = await launchedEngine(
            settings: UserSettings(profiles: [trabalho, casa], activeProfile: "trabalho"))
        defer { engine.finish() }
        #expect(await engine.changeArrangement(.save) == nil)
        #expect(await engine.changeProfile(.use(name: "casa")) == nil)
        #expect(await engine.changeArrangement(.save) == nil)
        let saved = engine.state.savedArrangements
        #expect(saved["trabalho"]?[both] != nil && saved["casa"]?[both] != nil)

        let refusal = await engine.changeArrangement(.remove(combination: both), inProfile: "trabalho")

        #expect(refusal == "the active profile is now casa, not trabalho; nothing changed")
        #expect(engine.state.savedArrangements == saved)
        #expect(await engine.changeArrangement(.remove(combination: both), inProfile: "casa") == nil)
        #expect(engine.state.savedArrangements["casa"]?[both] == nil)
        #expect(engine.state.savedArrangements["trabalho"] == saved["trabalho"])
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
    func `koko display-rule rename writes the new slot to settings.json and its saved arrangement to state.json`()
        async throws
    {
        let (settingsFile, folder) = settingsFile()
        defer { try? FileManager.default.removeItem(at: folder) }
        var preferring = trabalho
        preferring.preferredDisplays = [2: "externo 01"]
        let engine = await launchedEngine(
            settings: UserSettings(profiles: [preferring], activeProfile: "trabalho"),
            saveSettings: { try await settingsFile.save($0, fields: $1) })
        defer { engine.finish() }
        _ = try await mutation(["arrangement", "save"], on: engine)
        let saved = try #require(try await written(by: engine)?["trabalho"]?[both])

        let renamed = try await mutation(["display-rule", "rename", "trabalho", "externo 01", "Mesa"], on: engine)

        #expect(renamed?.changed == true)
        var rekeyed = saved
        rekeyed.shown = ["built-in": saved.shown["built-in"]!, "Mesa": saved.shown["externo 01"]!]
        rekeyed.displays = ["built-in": macBook.id, "Mesa": dell.id]
        #expect(try await written(by: engine) == ["trabalho": ["Mesa,built-in": rekeyed]])
        let written = try SettingsCodec.decode(#require(await contents(of: settingsFile, by: engine)))
        #expect(
            written.profiles == [
                DisplayProfile(
                    name: "trabalho", rules: [SlotRule(slot: "Mesa", nameContains: "DELL")],
                    preferredDisplays: [2: "Mesa"])
            ])
        #expect(engine.state.slots[dell.id] == "Mesa")
        #expect(engine.state.savedArrangement == rekeyed)
    }

    /// The Settings window's model of the Engine's state and settings now.
    private func windowModel(of engine: Engine) -> SettingsWindowModel {
        SettingsWindowModel(
            loginItem: .notRegistered, version: AppVersion(shortVersion: "0.4.0", build: "57"), state: engine.state,
            workspaces: engine.state.workspaces, connectedDisplays: engine.state.displaysInReadingOrder,
            profiles: engine.settings.profiles, activeProfile: engine.settings.activeProfile,
            arrangements: CommandReply.ArrangementsListing(state: engine.state))
    }

    @Test(.timeLimit(.minutes(1)))
    func `renaming the DELL in the Displays page's name field changes its slot and its saved arrangement row follows`()
        async throws
    {
        let engine = await launchedEngine()
        defer { engine.finish() }
        _ = try await mutation(["arrangement", "save"], on: engine)
        let item = try #require(windowModel(of: engine).connectedDisplays.first { $0.id == dell.id })
        guard case .named(let slot) = item.kind else {
            Issue.record("the DELL reads \(item.kind)")
            return
        }

        #expect(await engine.changeProfile(.renameRule(profile: "trabalho", slot: slot, to: "Mesa")) == nil)

        #expect(engine.state.slots[dell.id] == "Mesa")
        let model = windowModel(of: engine)
        #expect(model.connectedDisplays.map(\.name) == ["Built-in", "Mesa"])
        #expect(model.currentArrangement.isSaved)
        #expect(model.currentArrangement.heading == "Saved arrangement for Built-in + Mesa")
        #expect(model.currentArrangement.shown.map(\.display) == ["Built-in", "Mesa"])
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
        #expect(
            hud.announcements == [
                "Saved the arrangement of Built-in + externo 01 in profile trabalho\nApp rules: 1 from the desk"
            ])
    }

    @Test(.timeLimit(.minutes(1)))
    func `the menu's Apply Saved Arrangement restores the saved desk as the window's Apply does, silently`()
        async throws
    {
        let hud = FakeHUD()
        let engine = await launchedEngine(hud: hud)
        defer { engine.finish() }
        let onMacBook = shown(on: macBook, in: engine)
        let onDell = shown(on: dell, in: engine)
        #expect(await engine.changeArrangement(.save) == nil)
        _ = try await mutation(["swap", "id:\(onDell.rawValue)", "--display", macBook.id.key], on: engine)

        await engine.applyArrangementFromMenu()

        #expect(engine.state.desk.shown == [macBook.id: onMacBook, dell.id: onDell])
        #expect(hud.announcements == [])
    }

    @Test(.timeLimit(.minutes(1)))
    func `the menu's Apply Saved Arrangement with nothing saved announces the CLI's refusal`() async throws {
        let hud = FakeHUD()
        let engine = await launchedEngine(hud: hud)
        defer { engine.finish() }
        let before = engine.state.desk

        await engine.applyArrangementFromMenu()

        let cli = try await failure(["arrangement", "apply"], on: engine)
        #expect(hud.announcements == [cli?.message].compactMap { $0 })
        #expect(!hud.announcements.isEmpty)
        #expect(engine.state.desk == before)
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
        #expect(
            hud.announcements
                == Array(
                    repeating:
                        "Saved the arrangement of Built-in + externo 01 in profile trabalho\nApp rules: 1 from the desk",
                    count: 2))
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

    // MARK: A save writes the app rules

    /// A `LiveSettingsFile` in a new temporary folder, which the caller removes.
    private func settingsFile() -> (file: LiveSettingsFile, folder: URL) {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "koko-settings-\(UUID().uuidString)", directoryHint: .isDirectory)
        return (LiveSettingsFile(folder: folder), folder)
    }

    /// The bytes of `file` once `engine`'s last settings write has landed; nil when it was never written.
    private func contents(of file: LiveSettingsFile, by engine: Engine) async -> Data? {
        await engine.settingsWriting?.value
        return try? Data(contentsOf: file.url)
    }

    /// `trabalho` active with a hand-made rule for Chrome, which is not running.
    private var ruledSettings: UserSettings {
        UserSettings(
            appRules: [AppRule(app: chrome, workspace: 3, switch: true)], profiles: [trabalho],
            activeProfile: "trabalho")
    }

    /// A save made through one of its entry points.
    enum SaveEntry: CaseIterable {
        case menuReplace, window, cli
    }

    @Test(.timeLimit(.minutes(1)), arguments: SaveEntry.allCases)
    func `each save merges the desk's app rules into settings.json and a ruled app's new window follows its rule`(
        entry: SaveEntry
    ) async throws {
        let (settingsFile, folder) = settingsFile()
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = await launchedEngine(
            settings: ruledSettings, saveSettings: { try await settingsFile.save($0, fields: $1) })
        defer { engine.finish() }
        let onMacBook = shown(on: macBook, in: engine)
        let number = try #require(engine.state.workspaces.first { $0.id == onMacBook }?.number)
        #expect(engine.state.appRules == ruledSettings.appRules)

        var desk = ruledSettings.appRules
        switch entry {
        case .menuReplace:
            // A rule set between two saves, for an app that is not running, survives the second save.
            let slack = BundleID(rawValue: "com.tinyspeck.slackmacgap")
            await engine.saveArrangementFromMenu()
            engine.setAppRule(for: slack, workspace: 5)
            #expect(engine.settings.appRules.count == 3)
            await engine.saveArrangementFromMenu()
            desk.append(AppRule(app: slack, workspace: 5))
        case .window:
            #expect(await engine.changeArrangement(.save) == nil)
        case .cli:
            _ = try await mutation(["arrangement", "save"], on: engine)
        }

        desk.insert(AppRule(app: terminalApp, workspace: number), at: ruledSettings.appRules.count)
        let written = try #require(await contents(of: settingsFile, by: engine))
        #expect(try SettingsCodec.decode(written).appRules == desk)
        #expect(engine.settings.appRules == desk)
        #expect(engine.state.appRules == desk)

        windowSystem.apps = [
            ObservedApp(
                bundleID: terminalApp, pid: 501, processStart: 5_010, activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    Self.terminalWindow(11, Frame(x: 40, y: 60, width: 800, height: 500)),
                    Self.terminalWindow(12, Frame(x: 100, y: -900, width: 800, height: 500)),
                ]))
        ]
        engine.requestScan()
        await engine.scanning?.value
        while engine.queuedEventCount > 0 { await Task.yield() }

        let key = try #require(engine.state.windows.values.first { $0.binding.windowID == 12 }?.key)
        #expect(engine.state.workspaces.first { $0.members.values.contains { $0.window == key } }?.id == onMacBook)
        #expect(shown(on: dell, in: engine) != onMacBook)
    }

    /// A save that writes no rule.
    enum UnwrittenSave: CaseIterable {
        case dryRun, noActiveProfile, emptyDesk, staleRevision
    }

    @Test(.timeLimit(.minutes(1)), arguments: UnwrittenSave.allCases)
    func `a dry-run or refused save leaves the app rules and settings.json untouched`(save: UnwrittenSave) async throws
    {
        let (settingsFile, folder) = settingsFile()
        defer { try? FileManager.default.removeItem(at: folder) }
        var settings = ruledSettings
        if save == .noActiveProfile {
            (settings.profiles, settings.activeProfile) = ([DisplayProfile(name: "pessoal")], nil)
        }
        let engine = await launchedEngine(
            apps: save == .emptyDesk ? [] : [Self.terminal], settings: settings,
            saveSettings: { try await settingsFile.save($0, fields: $1) })
        defer { engine.finish() }
        let before = await contents(of: settingsFile, by: engine)

        switch save {
        case .dryRun:
            let reply = try await mutation(["arrangement", "save", "--dry-run"], on: engine)
            #expect(reply?.changed == true)
            #expect(
                reply?.messages == [
                    "Saved the arrangement of \(both) in profile trabalho", "App rules: 1 from the desk",
                ])
        case .noActiveProfile, .emptyDesk:
            #expect(engine.state.activeProfile == (save == .emptyDesk ? "trabalho" : nil))
            _ = try await failure(["arrangement", "save"], on: engine)
        case .staleRevision:
            let refusal = try await failure(["arrangement", "save", "--if-rev", "0:0"], on: engine)
            #expect(refusal?.code == .revisionConflict)
        }

        #expect(await contents(of: settingsFile, by: engine) == before)
        #expect(engine.settings.appRules == ruledSettings.appRules)
        #expect(engine.state.appRules == ruledSettings.appRules)
        #expect(engine.state.savedArrangements == [:])
    }

    /// Every settings write the Engine makes.
    @MainActor
    private final class SettingsWrites {
        var fields: [Set<SettingsField>] = []
    }

    @Test(.timeLimit(.minutes(1)))
    func `a save that changes only the app rules replies changed and restores them, and one more changes nothing`()
        async throws
    {
        let writes = SettingsWrites()
        let engine = await launchedEngine(saveSettings: { _, fields in writes.fields.append(fields) })
        defer { engine.finish() }
        _ = try await mutation(["arrangement", "save"], on: engine)
        let desk = engine.settings.appRules
        #expect(desk.map(\.app) == [terminalApp])
        let number = try #require(desk.first?.workspace)
        engine.setAppRule(for: terminalApp, workspace: number == 2 ? 3 : 2)
        await engine.settingsWriting?.value
        #expect(engine.settings.appRules != desk)
        let written = writes.fields.count
        let revision = try #require(await engine.read { _, revision in revision })

        let restored = try await mutation(["arrangement", "save"], on: engine)

        #expect(restored?.changed == true)
        #expect(restored?.revision == revision)
        #expect(
            restored?.messages == [
                "Saved the arrangement of \(both) in profile trabalho", "App rules: 1 from the desk",
            ])
        #expect(engine.settings.appRules == desk)
        #expect(engine.state.appRules == desk)
        await engine.settingsWriting?.value
        #expect(writes.fields.count == written + 1)
        #expect(writes.fields.last == [.appRules])

        let again = try await mutation(["arrangement", "save"], on: engine)

        #expect(again?.changed == false)
        await engine.settingsWriting?.value
        #expect(writes.fields.count == written + 1)
    }
}

/// A wall clock a test sets.
@MainActor
private final class WallClock {
    var now = Date(timeIntervalSince1970: 1_795_908_005)
}
