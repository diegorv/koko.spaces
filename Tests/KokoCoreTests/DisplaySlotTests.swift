import KokoCore
import Testing

/// Each connected display's slot, from the active profile's rules
/// (`.scratch/display-profiles/spec.md`).
struct DisplaySlotTests {
    private let builtInUUID = "37D8832A-2D66-02CA-B9F7-8F30A301B230"
    private let dellUUID = "5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C"
    private let portableUUID = "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"

    private func display(_ uuid: String, index: Int = 0, x: Double, name: String?, isBuiltIn: Bool = false)
        -> Display
    {
        let frame = Frame(x: x, y: 0, width: 1512, height: 982)
        return Display(
            id: DisplayID(uuid: uuid, index: index), frame: frame, visibleFrame: frame, isMain: x == 0,
            name: name, isBuiltIn: isBuiltIn)
    }

    /// The launched state with `displays` connected once `profiles` reached
    /// the core, `active` the active one.
    private func state(_ displays: [Display], profiles: [DisplayProfile], active: String?) -> WorkspaceState {
        var state = Fixtures.launchedState(displays: displays)
        let effects = state.handle(.displayProfilesChanged(profiles: profiles, active: active))
        #expect(effects == [])
        return state
    }

    @Test func `a monitor whose name contains a rule's text gets its slot, and the built-in panel is built-in`() {
        let panel = display(builtInUUID, x: 0, name: "DELL Built-in Retina Display", isBuiltIn: true)
        let dell = display(dellUUID, x: 1512, name: "DELL P2725HE")
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])

        let slots = state([panel, dell], profiles: [trabalho], active: "trabalho").slots

        #expect(slots == [panel.id: "built-in", dell.id: "externo 01"])
    }

    @Test func `a monitor whose UUID is in a rule's list takes that rule over a rule its name matches`() {
        let dell = display(dellUUID, x: 0, name: "DELL P2725HE")
        let trabalho = DisplayProfile(
            name: "trabalho",
            rules: [
                SlotRule(slot: "externo 01", nameContains: "DELL"),
                SlotRule(slot: "externo 02", uuids: [dellUUID]),
            ])

        #expect(state([dell], profiles: [trabalho], active: "trabalho").slots == [dell.id: "externo 02"])
    }

    @Test func `two monitors matching one rule are told apart by position`() {
        let right = display(dellUUID, index: 1, x: 3024, name: "DELL P2725HE")
        let left = display(dellUUID, index: 0, x: 1512, name: "DELL P2725HE")
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])

        let slots = state([right, left], profiles: [trabalho], active: "trabalho").slots

        #expect(slots == [left.id: "externo 01#0", right.id: "externo 01#1"])
    }

    @Test(arguments: [nil, ""])
    func `a monitor with no name yet matches only UUID rules`(name: String?) {
        let unnamed = display(dellUUID, x: 0, name: name)
        let portable = display(portableUUID, x: 1512, name: name)
        let trabalho = DisplayProfile(
            name: "trabalho",
            rules: [
                SlotRule(slot: "externo 01", nameContains: "DELL"),
                SlotRule(slot: "externo 02", uuids: [portableUUID]),
            ])

        #expect(
            state([unnamed, portable], profiles: [trabalho], active: "trabalho").slots == [portable.id: "externo 02"])
    }

    @Test func `the same monitor takes the slot the active profile gives it`() {
        let dell = display(dellUUID, x: 0, name: "DELL P2725HE")
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        let estudio = DisplayProfile(name: "estudio", rules: [SlotRule(slot: "externo 03", nameContains: "DELL")])

        #expect(state([dell], profiles: [trabalho, estudio], active: "trabalho").slots == [dell.id: "externo 01"])
        #expect(state([dell], profiles: [trabalho, estudio], active: "estudio").slots == [dell.id: "externo 03"])
        #expect(state([dell], profiles: [trabalho, estudio], active: nil).slots == [:])
    }

    @Test func `with no rules every monitor but the built-in panel is unclassified`() {
        let panel = display(builtInUUID, x: 0, name: "Built-in Retina Display", isBuiltIn: true)
        let dell = display(dellUUID, x: 1512, name: "DELL P2725HE")

        #expect(Fixtures.launchedState(displays: [panel, dell]).slots == [panel.id: "built-in"])
        #expect(
            state([panel, dell], profiles: [DisplayProfile(name: "casa")], active: "casa").slots
                == [panel.id: "built-in"])
    }
}
