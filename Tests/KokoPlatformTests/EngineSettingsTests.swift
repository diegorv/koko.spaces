import Foundation
import KokoCore
import KokoPlatform
import Testing

/// The Settings window's hotkeys, border and inset fields and its Restore
/// defaults: the settings they change and the file they write.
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
            saveSettings: { settings, _ in saved.all.append(settings) })
    }

    /// A Settings window change, made through the Engine's setter.
    enum Change: CaseIterable {
        case width, colour, off, inset, padding, hotkeys, restoreDefaults
    }

    private static let green = FocusBorderSettings.Color(red: 0, green: 1, blue: 0, alpha: 1)
    private static let purple = FocusBorderSettings.Color(red: 1, green: 0, blue: 1, alpha: 1)
    private static let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
    private static let handEditedHotkeys = HotkeySettings(switchModifiers: [.control, .option])
    private static let recordedHotkeys = HotkeySettings(sendModifiers: [.option, .shift])
    /// `settings.json` as edited by hand after launch: every field differs
    /// from what koko read.
    private static let handEdited = UserSettings(
        focusBorderColor: purple, focusBorderWidth: 8, barTopInset: 40, accordionPadding: 12, templates: [mine],
        hotkeys: handEditedHotkeys)

    /// The file after `change`: its own value, and the hand edit to every other field.
    private static func written(by change: Change) -> UserSettings {
        var file = handEdited
        switch change {
        case .width: file.focusBorderWidth = 2.5
        case .colour: file.focusBorderColor = green
        case .off: file.focusBorderColor = nil
        case .inset: file.barTopInset = 54
        case .padding: file.accordionPadding = 18
        case .hotkeys: file.hotkeys = recordedHotkeys
        case .restoreDefaults: file = UserSettings(templates: [mine])
        }
        return file
    }

    @Test(arguments: Change.allCases)
    func `each change is written to settings.json, keeping a hand edit made after launch to the other fields`(
        change: Change
    ) async throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "koko-settings-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = LiveSettingsFile(folder: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try SettingsCodec.encode(UserSettings(focusBorderColor: orange, focusBorderWidth: 6, barTopInset: 30))
            .write(to: file.url)
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: []), windowSystem: FakeWindowSystem(),
            runtimeStateFile: FakeRuntimeStateFile(), bootSession: BootSessionID(rawValue: 1),
            trustSource: FakeTrustSource(initial: false),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false),
            services: [], hud: FakeHUD(), scheduler: FakeScheduler(), settings: file.load { _ in nil },
            saveSettings: { await file.save($0, fields: $1) })
        try SettingsCodec.encode(Self.handEdited).write(to: file.url)

        switch change {
        case .width: engine.setFocusBorderWidth(2.5)
        case .colour: engine.setFocusBorderColor(Self.green)
        case .off: engine.setFocusBorderColor(nil)
        case .inset: engine.setBarTopInset(54)
        case .padding: engine.setAccordionPadding(18)
        case .hotkeys: engine.setHotkeys(Self.recordedHotkeys)
        case .restoreDefaults: engine.restoreDefaults()
        }
        await engine.settingsWriting?.value

        #expect(try SettingsCodec.decode(Data(contentsOf: file.url)) == Self.written(by: change))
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

    @Test func `new hotkeys are written, keeping the other settings`() async {
        let saved = SavedSettings()
        let engine = engine(settings: UserSettings(focusBorderColor: orange), saved: saved)
        let hotkeys = HotkeySettings(switchModifiers: [.control, .option])

        engine.setHotkeys(hotkeys)
        await engine.settingsWriting?.value

        let expected = UserSettings(focusBorderColor: orange, hotkeys: hotkeys)
        #expect(engine.settings == expected)
        #expect(saved.all == [expected])
    }

    @Test func `hotkeys that cannot all be registered change and write nothing`() async {
        let saved = SavedSettings()
        let engine = engine(saved: saved)
        let hyper: KeyCombination.Modifiers = [.control, .option, .command]

        engine.setHotkeys(HotkeySettings(switchModifiers: hyper, sendModifiers: hyper))
        await engine.settingsWriting?.value

        #expect(engine.settings == UserSettings())
        #expect(saved.all.isEmpty)
    }

    @Test func `restoring defaults writes the built-in hotkeys, border and inset and keeps the templates`() async {
        let saved = SavedSettings()
        let mine = Template(name: "Mine", zones: [ZoneRect(0, 0, 1, 1)])
        let engine = engine(
            settings: UserSettings(
                focusBorderColor: orange, focusBorderWidth: 6, barTopInset: 54, templates: [mine],
                hotkeys: HotkeySettings(sendModifiers: [.option, .shift])),
            saved: saved)

        engine.restoreDefaults()
        await engine.settingsWriting?.value

        #expect(engine.settings == UserSettings(templates: [mine]))
        #expect(saved.all == [UserSettings(templates: [mine])])
    }

    /// The laptop display of the Engine tests.
    private static let laptop = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true)

    /// An Engine launched on `AccordionStack`'s state, its saves after the
    /// launch recorded in `fields`.
    private func stackedEngine(windowSystem: FakeWindowSystem, fields: FieldLog) async throws -> Engine {
        let bootSession = BootSessionID(rawValue: 1)
        let observation = await windowSystem.observe(displays: [Self.laptop], time: .zero)
        let persisted = try AccordionStack.persisted(
            on: Self.laptop, observation: observation, bootSession: bootSession)
        let engine = Engine(
            displayProvider: FakeDisplayProvider(displays: [Self.laptop]), windowSystem: windowSystem,
            runtimeStateFile: FakeRuntimeStateFile(contents: try RuntimeStateCodec.encode(persisted)),
            bootSession: bootSession, trustSource: FakeTrustSource(initial: true),
            nativeTilingDetector: FakeNativeTilingDetector(initial: false), services: [], hud: FakeHUD(),
            scheduler: FakeScheduler(), settings: UserSettings(),
            saveSettings: { _, written in fields.all.append(written) })
        engine.watchTrustAndTiling()
        await engine.launching?.value
        return engine
    }

    @MainActor
    private final class FieldLog {
        var all: [Set<SettingsField>] = []
    }

    private static func terminalWindows() -> FakeWindowSystem {
        FakeWindowSystem(apps: [
            ObservedApp(
                bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                activationPolicy: .regular, isKoko: false,
                answer: .answered([
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 11,
                        frame: Frame(x: 40, y: 60, width: 800, height: 500)),
                    WindowCandidate(
                        role: "AXWindow", subrole: "AXStandardWindow", windowID: 12,
                        frame: Frame(x: 600, y: 200, width: 800, height: 500)),
                ]))
        ])
    }

    @Test func `a new accordion padding writes only that field and the stacked windows are restored at it`()
        async throws
    {
        let windowSystem = Self.terminalWindows()
        let fields = FieldLog()
        let engine = try await stackedEngine(windowSystem: windowSystem, fields: fields)

        engine.setAccordionPadding(20)
        engine.finish()
        await engine.run()
        await engine.settingsWriting?.value

        #expect(engine.settings.accordionPadding == 20)
        #expect(engine.state.accordionPadding == 20)
        // The launch, handled in the same run, writes its variants copy.
        #expect(fields.all.filter { $0 != [.variants] } == [[.accordionPadding]])
        let terminal = { (windowID: UInt32) in LiveBinding(pid: 501, processStart: 5_010, windowID: windowID) }
        #expect(
            windowSystem.calls.suffix(2) == [
                .restore(terminal(11), AccordionStack.frame(0, on: Self.laptop, padding: 20)),
                .restore(terminal(12), AccordionStack.frame(1, on: Self.laptop, padding: 20)),
            ])
    }

    @Test(arguments: [-1, Double.nan, .infinity])
    func `an accordion padding that is negative or not finite changes and writes nothing`(points: Double) async {
        let saved = SavedSettings()
        let engine = engine(settings: UserSettings(accordionPadding: 18), saved: saved)

        engine.setAccordionPadding(points)
        await engine.settingsWriting?.value

        #expect(engine.settings.accordionPadding == 18)
        #expect(saved.all.isEmpty)
    }
}
