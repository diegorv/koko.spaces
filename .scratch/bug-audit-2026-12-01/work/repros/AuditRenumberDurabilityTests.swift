import Foundation
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct AuditRenumberDurabilityTests {
    @Test func rulesAndDisplayPreferencesKeepTheirWorkspaceAfterAnInterruptedExchange() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let preferences = LiveSettingsFile(folder: folder)
        let screens = [OwnerDisplays.arrangementA[0]]
        let windows = FakeWindowSystem()
        let boot = BootSessionID(rawValue: 1)
        var state = WorkspaceState()
        _ = state.handle(.launched(persisted: nil, observation: await windows.observe(displays: screens, time: .zero), bootSession: boot))
        let work = try #require(state.shownWorkspace(on: screens[0].id)).id
        _ = state.handle(.rename(work, to: "Work"))
        _ = state.handle(.createWorkspace(name: "Private", display: screens[0].id))
        let app = BundleID(rawValue: "com.example.Work")
        let settings = UserSettings(variants: state.variantDefinitions, appRules: [AppRule(app: app, workspace: 1)],
            profiles: [DisplayProfile(name: "Office", preferredDisplays: [1: "built-in"])], activeProfile: "Office")
        try SettingsCodec.encode(settings).write(to: preferences.url)
        let runtime = FakeRuntimeStateFile(contents: try RuntimeStateCodec.encode(state))
        func launch(_ file: FakeRuntimeStateFile) async throws -> Engine {
            let settings = try SettingsCodec.decode(Data(contentsOf: preferences.url))
            let engine = Engine(displayProvider: FakeDisplayProvider(displays: screens), windowSystem: windows,
                runtimeStateFile: file, bootSession: boot, trustSource: FakeTrustSource(initial: true),
                nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
                scheduler: FakeScheduler(), settings: settings, variantRecoveryFiles: preferences,
                saveSettings: { try await preferences.save($0, fields: $1) })
            engine.start()
            await engine.launching?.value
            _ = await engine.read { _, _ in true }
            await engine.settingsWriting?.value
            return engine
        }
        let first = try await launch(runtime)
        let baseline = runtime.writeCount
        runtime.holdsWrites = true
        first.send(.renumberWorkspace(work, to: 2))
        while runtime.writeCount == baseline { await Task.yield() }
        // Capture the two files at one ordinary interruption point.
        let interrupted = FakeRuntimeStateFile(contents: runtime.contents)
        let interruptedSettings = try Data(contentsOf: preferences.url)
        runtime.release()
        _ = await first.read { _, _ in true }
        await first.settingsWriting?.value
        first.finish()

        try interruptedSettings.write(to: preferences.url)
        let restarted = try await launch(interrupted)
        let num = try #require(restarted.state.appRules.first(where: { $0.app == app })?.workspace)
        let owner = restarted.state.workspaces.first { $0.number == num }
        let preferredNumber = restarted.settings.profiles.first?.preferredDisplays.first(where: { $0.value == "built-in" })?.key
        let preferredOwner = restarted.state.workspaces.first { $0.number == preferredNumber }
        restarted.finish()
        #expect(owner?.id == work)
        #expect(preferredOwner?.id == work)
    }
}
