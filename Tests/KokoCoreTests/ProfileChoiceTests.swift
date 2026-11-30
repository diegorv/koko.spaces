import KokoCore
import Testing

/// The active profile chosen by the connected displays, the last one kept
/// when none or more than one matches (`.scratch/display-profiles/spec.md`).
struct ProfileChoiceTests {
    private let panel = ProfileChoiceTests.display(
        "37D8832A-2D66-02CA-B9F7-8F30A301B230", x: 0, name: "Built-in Retina Display", isBuiltIn: true)
    private let dell = ProfileChoiceTests.display("5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C", x: 1512, name: "DELL P2725HE")
    private let lg = ProfileChoiceTests.display("1A2B3C4D-5E6F-4A1B-8C2D-3E4F5A6B7C8D", x: 1512, name: "LG HDR 4K")
    private static let portableUUID = "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"
    private let portable = ProfileChoiceTests.display(portableUUID, x: 4072, name: "ASUS MB16AC")

    private let profiles = [
        DisplayProfile(
            name: "trabalho",
            rules: [
                SlotRule(slot: "externo 01", nameContains: "DELL"),
                SlotRule(slot: "externo 02", uuids: [portableUUID]),
            ]),
        DisplayProfile(
            name: "casa",
            rules: [
                SlotRule(slot: "externo 01", nameContains: "LG"),
                SlotRule(slot: "externo 02", uuids: [portableUUID]),
            ]),
    ]

    private static func display(_ uuid: String, x: Double, name: String?, isBuiltIn: Bool = false) -> Display {
        let frame = Frame(x: x, y: 0, width: 2560, height: 1440)
        return Display(
            id: DisplayID(uuid: uuid, index: 0), frame: frame, visibleFrame: frame, isMain: x == 0, name: name,
            isBuiltIn: isBuiltIn)
    }

    /// The launched state on `displays` with `active` the active profile,
    /// set after the launch's own profiles event, which chooses by the
    /// displays (`launch`), as `koko profile use` sets it.
    private func state(_ displays: [Display], active: String?, apps: [ObservedApp] = []) -> WorkspaceState {
        var state = Fixtures.launchedState(displays: displays, apps: apps)
        _ = state.handle(.displayProfilesChanged(profiles: profiles, active: nil))
        _ = state.handle(.displayProfilesChanged(profiles: profiles, active: active))
        return state
    }

    /// The launched state on `displays` the profiles first reach, the way
    /// the Engine's launch sends them, with `saved` the saved active profile,
    /// and the HUD texts that event produced.
    private func launch(on displays: [Display], saved: String?) -> (state: WorkspaceState, announcements: [String]) {
        var state = Fixtures.launchedState(displays: displays)
        let effects = state.handle(.displayProfilesChanged(profiles: profiles, active: saved))
        return (state, effects.compactMap { if case .announce(let text) = $0 { text } else { nil } })
    }

    /// The HUD texts of an observation of `displays`, without the line of a
    /// combination with no saved arrangement (`SavedArrangementTests`).
    private func observe(
        _ displays: [Display], in state: inout WorkspaceState, apps: [ObservedApp] = [], isSessionLocked: Bool = false
    ) -> [String] {
        state.handle(.observed(Fixtures.observation(displays: displays, apps: apps, isSessionLocked: isSessionLocked)))
            .compactMap { effect -> String? in
                guard case .announce(let text) = effect else { return nil }
                let lines = text.split(separator: "\n").filter { !$0.hasSuffix(": no saved arrangement") }
                return lines.isEmpty ? nil : lines.joined(separator: "\n")
            }
    }

    @Test func `the DELL connected makes trabalho active, the LG casa`() {
        var atWork = state([panel], active: "casa")
        _ = observe([panel, dell], in: &atWork)
        #expect(atWork.activeProfile == "trabalho")
        #expect(atWork.slots[dell.id] == "externo 01")

        var atHome = state([panel], active: "trabalho")
        _ = observe([panel, lg], in: &atHome)
        #expect(atHome.activeProfile == "casa")
    }

    @Test(arguments: ["trabalho", "casa"])
    func `the built-in panel alone keeps the last active profile`(last: String) {
        var state = state([panel, portable], active: last)
        _ = observe([panel], in: &state)
        #expect(state.activeProfile == last)
    }

    @Test(arguments: ["trabalho", "casa"])
    func `the portable monitor that both profiles match keeps the last active profile`(last: String) {
        var state = state([panel], active: last)
        _ = observe([panel, portable], in: &state)
        #expect(state.activeProfile == last)
    }

    @Test func `a profile change is announced once, and a profile that stays is not`() {
        var state = state([panel], active: "casa")

        #expect(observe([panel, dell], in: &state) == ["Profile: trabalho (DELL P2725HE)"])
        #expect(observe([panel, dell], in: &state) == [])
        #expect(observe([panel, dell, portable], in: &state) == [])
        #expect(observe([panel], in: &state) == [])
        #expect(state.activeProfile == "trabalho")
    }

    @Test func `a profile chosen by a display macOS has not named announces it as Unnamed display`() {
        let unnamed = Self.display("7C1D2E3F-4A5B-4C6D-8E7F-9A0B1C2D3E4F", x: 1512, name: nil)
        let viagem = DisplayProfile(name: "viagem", rules: [SlotRule(slot: "externo 03", uuids: [unnamed.id.uuid])])
        var state = Fixtures.launchedState(displays: [panel])
        _ = state.handle(.displayProfilesChanged(profiles: profiles + [viagem], active: "casa"))

        #expect(observe([panel, unnamed], in: &state) == ["Profile: viagem (Unnamed display)"])
    }

    @Test func `plugging in the DELL while trabalho is active announces nothing`() {
        var state = state([panel], active: "trabalho")

        #expect(observe([panel, dell], in: &state) == [])
        #expect(state.activeProfile == "trabalho")
    }

    @Test func `the portable monitor leaving while the DELL stays announces nothing`() {
        var state = state([panel, dell, portable], active: "trabalho")

        #expect(observe([panel, dell], in: &state) == [])
        #expect(state.activeProfile == "trabalho")
    }

    @Test func `a profile change joins the observation's put-back line in one announcement`() {
        let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
        let onSide = Frame(x: 2000, y: 200, width: 800, height: 500)
        func terminal(secondWindowAt frame: Frame) -> ObservedApp {
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [Fixtures.window(11, terminalFrame), Fixtures.window(12, frame)])
        }
        var side = Fixtures.sideDisplay
        side.name = nil
        var state = state(
            [Fixtures.mainDisplay, side], active: "casa",
            apps: [terminal(secondWindowAt: Frame(x: 700, y: 300, width: 600, height: 400))])
        side.name = "DELL P2725HE"

        let texts = observe(
            [Fixtures.mainDisplay, side], in: &state,
            apps: [terminal(secondWindowAt: onSide)])

        #expect(state.activeProfile == "trabalho")
        #expect(
            texts == [
                "com.apple.Terminal moved back to \(Fixtures.mainDisplay.id.key)\nProfile: trabalho (DELL P2725HE)"
            ])
    }

    @Test func `a launch with the LG connected makes casa active, though trabalho was saved`() {
        let (state, announcements) = launch(on: [panel, lg], saved: "trabalho")

        #expect(state.activeProfile == "casa")
        #expect(state.slots[lg.id] == "externo 01")
        #expect(announcements == ["Profile: casa (LG HDR 4K)"])
    }

    @Test(arguments: ["trabalho", "casa"])
    func `a launch on the built-in panel alone keeps the saved profile`(saved: String) {
        let (state, announcements) = launch(on: [panel], saved: saved)

        #expect(state.activeProfile == saved)
        #expect(announcements == [])
    }

    @Test func `a launch on the DELL with trabalho saved announces nothing`() {
        let (state, announcements) = launch(on: [panel, dell], saved: "trabalho")

        #expect(state.activeProfile == "trabalho")
        #expect(announcements == [])
    }

    @Test func `koko profile use after the launch does not choose by the displays`() {
        var (state, _) = launch(on: [panel, lg], saved: "casa")

        let effects = state.handle(.displayProfilesChanged(profiles: profiles, active: "trabalho"))

        #expect(state.activeProfile == "trabalho")
        #expect(effects == [])
    }

    @Test func `koko profile use holds until the next display change, which follows the rules again`() {
        var state = state([panel], active: nil)
        _ = observe([panel, dell], in: &state)
        #expect(state.activeProfile == "trabalho")

        // What `koko profile use casa` sends.
        _ = state.handle(.displayProfilesChanged(profiles: profiles, active: "casa"))
        _ = observe([panel, dell], in: &state)
        #expect(state.activeProfile == "casa")
        _ = observe([panel], in: &state)
        #expect(state.activeProfile == "casa")

        #expect(observe([panel, dell], in: &state) == ["Profile: trabalho (DELL P2725HE)"])
        #expect(state.activeProfile == "trabalho")
    }

    @Test func `a monitor's name arriving on a later observation lets a name rule choose`() {
        var nameless = dell
        nameless.name = nil
        var state = state([panel], active: "casa")

        _ = observe([panel, nameless], in: &state)
        #expect(state.activeProfile == "casa")
        _ = observe([panel, dell], in: &state)
        #expect(state.activeProfile == "trabalho")
    }

    @Test func `a frame change alone keeps a profile set by hand`() {
        var state = state([panel, dell], active: "casa")
        var moved = dell
        moved.frame.y = -1440
        moved.visibleFrame = moved.frame

        _ = observe([panel, moved], in: &state)
        #expect(state.activeProfile == "casa")
    }

    @Test func `a locked session chooses no profile`() {
        var state = state([panel], active: "casa")
        _ = observe([panel, dell], in: &state, isSessionLocked: true)
        #expect(state.activeProfile == "casa")
    }
}
