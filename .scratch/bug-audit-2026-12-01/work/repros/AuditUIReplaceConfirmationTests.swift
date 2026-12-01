import Foundation
import KokoCore
import KokoPlatform
import Testing

@MainActor
struct AuditUIReplaceConfirmationTests {
    @Test(.timeLimit(.minutes(1)))
    func replaceConfirmedForOneProfileNeverOverwritesAnother() async throws {
        let profiles = [DisplayProfile(name: "A"), DisplayProfile(name: "B")]
        var screen = OwnerDisplays.arrangementA[0]
        screen.isBuiltIn = true
        let window = WindowCandidate(role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
            frame: Frame(x: 40, y: 60, width: 800, height: 500))
        let app = ObservedApp(bundleID: BundleID(rawValue: "test.app"), pid: 501, processStart: 5010,
            activationPolicy: .regular, isKoko: false, answer: .answered([window]))
        let engine = Engine(displayProvider: FakeDisplayProvider(displays: [screen]), windowSystem: FakeWindowSystem(apps: [app]),
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1), trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(), scheduler: FakeScheduler(),
            settings: UserSettings(profiles: profiles, activeProfile: "B"))
        engine.start()
        defer { engine.finish() }
        await engine.launching?.value
        _ = await engine.read { _, _ in 0 }
        let workspace = try #require(engine.state.targetWorkspace?.id)
        try #require(await engine.changeArrangement(.save) == nil)
        let originalB = try #require(engine.state.savedArrangement)
        try #require(await engine.changeProfile(.use(name: "A")) == nil)
        engine.send(.createVariant(named: "Writing", in: workspace))
        try #require(await engine.changeArrangement(.save) == nil)
        let originalA = try #require(engine.state.savedArrangement)
        try #require(originalA.workspaces[0].variantName != originalB.workspaces[0].variantName)
        let confirmedProfile = engine.state.activeProfile
        let confirmedCombination = engine.state.combination
        // A profile change has been submitted, but the event loop has not reached it yet.
        engine.send(.displayProfilesChanged(profiles: profiles, active: "B"))
        try #require(engine.state.activeProfile == confirmedProfile && engine.state.combination == confirmedCombination)
        // This is the request sent by the Replace button once the preceding check passes.
        _ = await engine.changeArrangement(.save)
        #expect(engine.state.activeProfile == "B")
        let last = try #require(engine.state.savedArrangement)
        #expect(last.workspaces[0].variantName == originalB.workspaces[0].variantName)
        #expect(engine.state.savedArrangements["A"]?[confirmedCombination] == originalA)
    }
}
