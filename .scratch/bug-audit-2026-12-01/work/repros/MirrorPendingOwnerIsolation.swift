import Foundation
import KokoCore
import KokoPlatform

@main @MainActor enum MirrorPendingOwnerIsolation {
    static func main() async throws {
        let files = FileManager.default
        let dir = files.temporaryDirectory.appending(path: UUID().uuidString)
        try files.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: dir) }
        let settingsFile = LiveSettingsFile(folder: dir)
        let runtime = LiveRuntimeStateFile(folder: dir)
        let displays = [OwnerDisplays.arrangementA[0]]
        let windows = FakeWindowSystem()
        let boot = BootSessionID(rawValue: 1)
        let one = WorkspaceID(rawValue: 1), two = WorkspaceID(rawValue: 2)
        let obs = await windows.observe(displays: displays, time: .zero)
        var seeded = WorkspaceState()
        _ = seeded.handle(.launched(persisted: nil, observation: obs, bootSession: boot))
        _ = seeded.handle(.createWorkspace(name: "Review", display: displays[0].id))
        let offline = DisplayConfigurationID(displays: OwnerDisplays.arrangementA.map(\.id))
        let layout = ZoneLayout(copying: BuiltInTemplates.all[0], ids: &seeded.nextIDs)
        let remembered = Arrangement(zoneLayout: layout, placements: [:])
        seeded.workspaces[1].arrangements[offline] = remembered
        let original = seeded.variantDefinitions
        precondition(original[1] == original[2])
        try await runtime.write(RuntimeStateCodec.encode(seeded))
        try SettingsCodec.encode(UserSettings(variants: original)).write(to: settingsFile.url)
        var attempts = 0
        func launch(failMirror: Bool = false) async throws -> Engine {
            let settings = settingsFile.load { _ in nil }
            let engine = Engine(
                displayProvider: FakeDisplayProvider(displays: displays), windowSystem: windows,
                runtimeStateFile: runtime, bootSession: boot, trustSource: FakeTrustSource(initial: true),
                nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
                scheduler: FakeScheduler(), settings: settings, variantRecoveryFiles: settingsFile,
                saveSettings: { output, fields in
                    if failMirror && fields.contains(.variants) {
                        attempts += 1
                        throw CocoaError(.fileWriteNoPermission)
                    }
                    try await settingsFile.save(output, fields: fields)
                })
            engine.start()
            await engine.launching?.value
            _ = await engine.read { _, _ in 0 }
            await engine.settingsWriting?.value
            return engine
        }
        let engine = try await launch(failMirror: true)
        engine.send(.nameVariant(0, to: "Temporary", in: one))
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        precondition(attempts > 0)
        engine.send(.renumberWorkspace(two, to: 1))
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        engine.send(.nameVariant(0, to: "Variant 1", in: one))
        _ = await engine.read { _, _ in 0 }
        await engine.settingsWriting?.value
        await engine.quit()
        print("settings mirror attempts failed: \(attempts)")
        // At this point Koko is quit. Only now is the settings file edited.
        var edited = settingsFile.load { _ in nil }
        precondition(edited.variants == original)
        edited.variants[1]?[0].name = "Layout for original workspace"
        try SettingsCodec.encode(edited).write(to: settingsFile.url)
        let beforeRestart = try RuntimeStateCodec.decode(Data(contentsOf: runtime.url))
        precondition(beforeRestart.workspaces.first { $0.id == two }?.arrangements[offline] == remembered)
        let restarted = try await launch()
        let first = restarted.state.workspaces.first { $0.id == one }!
        let second = restarted.state.workspaces.first { $0.id == two }!
        print("original owner (now #\(first.number!)): \(first.variants[0].name), other owner (now #\(second.number!)): \(second.variants[0].name)")
        let afterRestart = try RuntimeStateCodec.decode(Data(contentsOf: runtime.url))
        let diskOther = afterRestart.workspaces.first { $0.id == two }!
        print("unplugged monitor layout in state.json before restart: present, after restart: \(diskOther.arrangements[offline] == nil ? "absent" : "present")")
        restarted.finish()
        guard second.variants[0].name != "Layout for original workspace" else { exit(1) }
    }
}
