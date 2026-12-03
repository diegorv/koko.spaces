import Foundation
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct EngineTrustTests {
    private let trustSource = FakeTrustSource(initial: false)
    private let tilingDetector = FakeNativeTilingDetector(initial: false)
    private let observers = FakeService()
    private let hotkeys = FakeService()
    private let hud = FakeHUD()

    private func makeEngine(eventLog: EventLog = EventLog(.events)) -> Engine {
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: []), windowSystem: FakeWindowSystem(),
            runtimeStateFile: FakeRuntimeStateFile(),
            bootSession: BootSessionID(rawValue: 1), trustSource: trustSource, nativeTilingDetector: tilingDetector,
            services: [observers, hotkeys], hud: hud, scheduler: FakeScheduler(), eventLog: eventLog)
        engine.watchTrustAndTiling()
        return engine
    }

    @Test func `a grant and a revocation each reach the day file in category trust`() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "koko-trust-log-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = EventLogFile(folder: folder)
        let engine = makeEngine(eventLog: EventLog(.events, file: file))

        trustSource.report(true)
        trustSource.report(false)
        #expect(engine.trust == .revoked)
        await file.finish()

        let records = EventLogRecord.records(in: try #require(try EventLogFile.read(folder: folder)))
            .filter { $0.category != .app }
        #expect(
            records.map(\.text) == ["Accessibility granted; services start", "Accessibility revoked; services stop"])
        #expect(records.map(\.category) == [.trust, .trust])
        #expect(records.map(\.level) == [.notice, .notice])
    }

    @Test func `the first native tiling reading and each change reach the day file in category app`() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "koko-tiling-log-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = EventLogFile(folder: folder)
        let engine = makeEngine(eventLog: EventLog(.events, file: file))

        tilingDetector.report(true)
        #expect(engine.isNativeTilingOn)
        await file.finish()

        let records = EventLogRecord.records(in: try #require(try EventLogFile.read(folder: folder)))
            .filter { $0.category != .trust }
        #expect(records.map(\.text) == ["native tiling off", "native tiling on"])
        #expect(records.map(\.category) == [.app, .app])
        #expect(records.map(\.level) == [.notice, .notice])
    }

    @Test func `no service starts while untrusted`() {
        let engine = makeEngine()
        trustSource.report(false)

        #expect(engine.trust == .untrusted)
        #expect(observers.calls == [])
        #expect(hotkeys.calls == [])
        #expect(hud.announcements == [])
    }

    @Test func `services start exactly once on the grant edge`() {
        let engine = makeEngine()

        trustSource.report(true)
        trustSource.report(true)

        #expect(engine.trust == .trusted)
        #expect(observers.calls == [.start])
        #expect(hotkeys.calls == [.start])
    }

    @Test func `services stop on revocation and start again on a second grant`() {
        let engine = makeEngine()

        trustSource.report(true)
        trustSource.report(false)
        #expect(engine.trust == .revoked)
        #expect(observers.calls == [.start, .stop])
        #expect(hud.announcements == [Engine.grantTip])

        trustSource.report(false)
        trustSource.report(true)
        #expect(engine.trust == .trusted)
        #expect(observers.calls == [.start, .stop, .start])
        #expect(hotkeys.calls == [.start, .stop, .start])
        #expect(hud.announcements == [Engine.grantTip, Engine.grantTip])
    }

    @Test func `the grant edge produces exactly one announcement with the tip's exact text`() {
        let engine = makeEngine()

        trustSource.report(true)
        trustSource.report(true)

        #expect(engine.trust == .trusted)
        #expect(hud.announcements == ["Drag a window to see zones. Hold ⇧ to place it freely."])
    }

    @Test func `launching already trusted starts the services without the tip`() {
        trustSource.initial = true
        let engine = makeEngine()

        #expect(engine.trust == .trusted)
        #expect(observers.calls == [.start])
        #expect(hud.announcements == [])
    }

    @Test func `the native-tiling state follows the detector`() {
        tilingDetector.initial = true
        let engine = makeEngine()
        #expect(engine.isNativeTilingOn)

        tilingDetector.report(false)
        #expect(!engine.isNativeTilingOn)
    }
}
