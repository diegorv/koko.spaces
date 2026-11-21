import KokoCore
import KokoPlatform
import Testing

/// The Settings window's border and inset fields: the settings they change
/// and the file they write.
@MainActor
struct EngineSettingsTests {
    private let orange = FocusBorderSettings.Color(red: 1, green: 128 / 255, blue: 0, alpha: 1)
    private let blue = FocusBorderSettings.Color(red: 0, green: 0, blue: 1, alpha: 0.5)

    /// The settings each save was handed, in order.
    @MainActor
    private final class SavedSettings {
        var all: [UserSettings] = []
    }

    /// An Engine holding `settings`, its saves recorded in `saved`. The
    /// fields work before the grant, so it is never started.
    private func engine(settings: UserSettings = UserSettings(), saved: SavedSettings) -> Engine {
        Engine(
            displayProvider: FakeDisplayProvider(displays: []), windowSystem: FakeWindowSystem(),
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: false),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: FakeScheduler(), settings: settings,
            saveSettings: { saved.all.append($0) })
    }

    @Test func `a colour turns the border on and is written, keeping the other settings`() async {
        let saved = SavedSettings()
        let engine = engine(settings: UserSettings(focusBorderWidth: 6, barTopInset: 54), saved: saved)

        engine.setFocusBorderColor(orange)
        await engine.settingsWriting?.value

        let expected = UserSettings(focusBorderColor: orange, focusBorderWidth: 6, barTopInset: 54)
        #expect(engine.settings == expected)
        #expect(engine.settings.focusBorder == FocusBorderSettings.Style(color: orange, width: 6))
        #expect(saved.all == [expected])
    }

    @Test func `a new colour and a new width give the new border, each written in turn`() async {
        let saved = SavedSettings()
        let engine = engine(settings: UserSettings(focusBorderColor: orange), saved: saved)

        engine.setFocusBorderColor(blue)
        engine.setFocusBorderWidth(2.5)
        await engine.settingsWriting?.value

        #expect(engine.settings.focusBorder == FocusBorderSettings.Style(color: blue, width: 2.5))
        #expect(
            saved.all == [
                UserSettings(focusBorderColor: blue),
                UserSettings(focusBorderColor: blue, focusBorderWidth: 2.5),
            ])
    }

    @Test func `clearing the colour removes the border and is written`() async {
        let saved = SavedSettings()
        let engine = engine(settings: UserSettings(focusBorderColor: orange, focusBorderWidth: 6), saved: saved)

        engine.setFocusBorderColor(nil)
        await engine.settingsWriting?.value

        #expect(engine.settings.focusBorder == nil)
        #expect(saved.all == [UserSettings(focusBorderWidth: 6)])
    }

    @Test(arguments: [0, -3, Double.nan, .infinity])
    func `a width that is not finite and positive changes and writes nothing`(width: Double) async {
        let saved = SavedSettings()
        let engine = engine(settings: UserSettings(focusBorderColor: orange, focusBorderWidth: 6), saved: saved)

        engine.setFocusBorderWidth(width)
        await engine.settingsWriting?.value

        #expect(engine.settings.focusBorderWidth == 6)
        #expect(saved.all.isEmpty)
    }

    @Test func `the inset is written`() async {
        let saved = SavedSettings()
        let engine = engine(settings: UserSettings(focusBorderColor: orange), saved: saved)

        engine.setBarTopInset(54)
        await engine.settingsWriting?.value

        let expected = UserSettings(focusBorderColor: orange, barTopInset: 54)
        #expect(engine.settings == expected)
        #expect(saved.all == [expected])
    }

    @Test(arguments: [-1, Double.nan, .infinity, -.infinity])
    func `a negative or non-finite inset changes and writes nothing`(inset: Double) async {
        let saved = SavedSettings()
        let engine = engine(settings: UserSettings(barTopInset: 54), saved: saved)

        engine.setBarTopInset(inset)
        await engine.settingsWriting?.value

        #expect(engine.settings.barTopInset == 54)
        #expect(saved.all.isEmpty)
    }
}
