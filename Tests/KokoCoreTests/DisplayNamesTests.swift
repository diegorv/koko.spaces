import KokoCore
import Testing

/// What the screen shows for a slot and a combination
/// (`.scratch/settings-ux-redesign/spec.md`, "Words").
struct DisplayNamesTests {
    private let home = DisplayProfile(
        name: "home", rules: [SlotRule(slot: "Alienware", nameContains: "AW2724HF")])

    /// `displays` with the MacBook's panel built in and named, and the
    /// external display named `external` (nil for one macOS has not named).
    private func named(_ displays: [Display], external: String? = "AW2724HF") -> [Display] {
        displays.map { display in
            var display = display
            display.isBuiltIn = display.id == Fixtures.macBookID
            display.name = display.isBuiltIn ? "Built-in Retina Display" : external
            return display
        }
    }

    /// The launched state with `displays` connected and `profile` active.
    private func state(_ displays: [Display], profile: DisplayProfile?) -> WorkspaceState {
        var state = Fixtures.launchedState(displays: displays)
        _ = state.handle(.displayProfilesChanged(profiles: profile.map { [$0] } ?? [], active: profile?.name))
        return state
    }

    @Test func `built-in reads Built-in and any other slot reads as written`() {
        #expect(DisplayNames.slot("built-in") == "Built-in")
        #expect(DisplayNames.slot("Alienware") == "Alienware")
        #expect(DisplayNames.slot("Alienware#0") == "Alienware#0")
    }

    @Test func `the connected combination reads its displays joined by a plus in reading order`() {
        let awMain = state(named(Fixtures.arrangementB), profile: home)
        let panelMain = state(named(Fixtures.arrangementA), profile: home)

        #expect(awMain.combination == "Alienware,built-in")
        #expect(awMain.combinationTitle == "Alienware + Built-in")
        #expect(panelMain.combinationTitle == "Built-in + Alienware")
    }

    @Test func `a combination that is not connected reads in stored order`() {
        let connected = named(Fixtures.arrangementB)
        let slots = state(connected, profile: home).slots

        #expect(
            DisplayNames.combination("built-in,externo 01", connected: connected, slots: slots)
                == "Built-in + externo 01")
        #expect(DisplayNames.combination("", connected: connected, slots: slots) == "")
    }

    @Test func `an unclassified display reads by the name macOS gives it`() {
        let state = state(named(Fixtures.arrangementB, external: "DELL P2725HE"), profile: home)

        #expect(state.combinationTitle == "DELL P2725HE + Built-in")
        #expect(state.displayTitle(Fixtures.externalID) == "DELL P2725HE")
    }

    @Test func `a display macOS has not named reads Unnamed display, never its key`() {
        let state = state(named(Fixtures.arrangementB, external: nil), profile: home)

        #expect(state.combinationTitle == "Unnamed display + Built-in")
        #expect(state.displayTitle(Fixtures.externalID) == "Unnamed display")
    }

    @Test func `a stored display key reads Unnamed display and a duplicate-rule slot reads as written`() {
        let stored = "\(Fixtures.externalID.key),Alienware#0,built-in"

        #expect(
            DisplayNames.combination(stored, connected: [], slots: [:])
                == "Unnamed display + Alienware#0 + Built-in")
    }

    @Test func `a connected display reads by its slot`() {
        let state = state(named(Fixtures.arrangementB), profile: home)

        #expect(state.displayTitle(Fixtures.externalID) == "Alienware")
        #expect(state.displayTitle(Fixtures.macBookID) == "Built-in")
    }
}
