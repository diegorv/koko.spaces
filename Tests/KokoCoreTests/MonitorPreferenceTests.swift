import KokoCore
import Testing

/// A workspace's preferred monitor is a slot of the active profile
/// (`.scratch/display-profiles/spec.md`): it decides which hidden workspace a
/// monitor that has just arrived shows, when no saved arrangement covers the
/// new combination.
struct MonitorPreferenceTests {
    private let panel = Display(
        id: DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 0),
        frame: Frame(x: 0, y: 0, width: 1512, height: 982), visibleFrame: Frame(x: 0, y: 33, width: 1512, height: 949),
        isMain: true, name: "Built-in Retina Display", isBuiltIn: true)
    private let dell = Display(
        id: DisplayID(uuid: "5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C", index: 0),
        frame: Frame(x: 1512, y: 0, width: 2560, height: 1440),
        visibleFrame: Frame(x: 1512, y: 0, width: 2560, height: 1415), isMain: false, name: "DELL P2725HE")
    private let lg = Display(
        id: DisplayID(uuid: "A1B2C3D4-E5F6-4711-8899-AABBCCDDEEFF", index: 0),
        frame: Frame(x: 1512, y: 0, width: 3840, height: 2160),
        visibleFrame: Frame(x: 1512, y: 0, width: 3840, height: 2135), isMain: false, name: "LG HDR 4K")

    /// `trabalho` prefers `externo 01` (the DELL) for workspace 3, `casa`
    /// prefers `externo 01` (the LG) for workspace 4.
    private func profiles(trabalho: [Int: String] = [3: "externo 01"]) -> [DisplayProfile] {
        [
            DisplayProfile(
                name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")],
                preferredDisplays: trabalho),
            DisplayProfile(
                name: "casa", rules: [SlotRule(slot: "externo 01", nameContains: "LG")],
                preferredDisplays: [4: "externo 01"]),
        ]
    }

    /// Launched on the panel alone with `trabalho` active, and `extra` more
    /// empty workspaces (2, 3, …) hidden behind workspace 1.
    private func state(extra: Int = 3, profiles: [DisplayProfile]? = nil) -> WorkspaceState {
        var state = Fixtures.launchedState(displays: [panel])
        _ = state.handle(.displayProfilesChanged(profiles: profiles ?? self.profiles(), active: nil))
        _ = state.handle(.displayProfilesChanged(profiles: profiles ?? self.profiles(), active: "trabalho"))
        let first = state.shownID(on: panel.id)
        for _ in 0..<extra { _ = state.handle(.createWorkspace(name: nil, display: panel.id)) }
        _ = state.handle(.switchTo(first, display: panel.id))
        expectInvariantsHold(state)
        return state
    }

    private func id(_ number: Int, in state: WorkspaceState) throws -> WorkspaceID {
        try #require(state.workspaces.first { $0.number == number }).id
    }

    private func plug(_ displays: [Display], in state: inout WorkspaceState) {
        _ = state.handle(.observed(Fixtures.observation(displays: displays, apps: [])))
        expectInvariantsHold(state)
    }

    @Test func `a monitor arriving with no arrangement shows the hidden workspace preferring its slot`() throws {
        var state = state()
        #expect(state.workspaces.map(\.number) == [1, 2, 3, 4])
        #expect(state.preferredSlots == [3: "externo 01"])

        plug([panel, dell], in: &state)

        #expect(state.slots[dell.id] == "externo 01")
        #expect(state.desk.shown[dell.id] == (try id(3, in: state)))
        #expect(state.desk.shown[panel.id] == (try id(1, in: state)))
    }

    @Test func `with no workspace preferring the slot the lowest-numbered hidden empty workspace is used`() throws {
        var state = state(profiles: profiles(trabalho: [:]))

        plug([panel, dell], in: &state)

        #expect(state.desk.shown[dell.id] == (try id(2, in: state)))
    }

    @Test func `with no hidden empty workspace a new one is shown`() throws {
        var state = state(extra: 0)
        let before = state.workspaces.map(\.id)

        plug([panel, dell], in: &state)

        let minted = try #require(state.workspaces.first { !before.contains($0.id) })
        #expect(state.desk.shown[dell.id] == minted.id)
    }

    @Test func `a workspace another monitor shows is never taken, even when it prefers the new slot`() throws {
        var state = state()
        let three = try id(3, in: state)
        _ = state.handle(.switchTo(three, display: panel.id))

        plug([panel, dell], in: &state)

        #expect(state.desk.shown[panel.id] == three)
        // Workspace 1 is the lowest hidden empty one now.
        #expect(state.desk.shown[dell.id] == (try id(1, in: state)))
    }

    @Test func `a gone monitor's returning workspace is never taken, even when it prefers the new slot`() throws {
        var state = state()
        let three = try id(3, in: state)
        plug([panel, dell], in: &state)
        #expect(state.desk.shown[dell.id] == three)
        plug([panel], in: &state)
        // The panel took workspace 3 at the unplug; switching back hides it.
        _ = state.handle(.switchTo(try id(1, in: state), display: panel.id))
        #expect(state.desk.returning[dell.id] == three)
        #expect(!state.desk.shown.values.contains(three))
        // Only the preference may decide what the next arrival shows.
        state.savedArrangements = [:]
        // A second DELL takes the same slot while the first is unplugged.
        let otherDell = Display(
            id: DisplayID(uuid: "0C1D2E3F-4A5B-4C6D-8E7F-901A2B3C4D5E", index: 0),
            frame: dell.frame, visibleFrame: dell.visibleFrame, isMain: false, name: "DELL U2723QE")

        plug([panel, otherDell], in: &state)

        #expect(state.slots[otherDell.id] == "externo 01")
        #expect(state.desk.shown[otherDell.id] != three)
        #expect(state.desk.returning[dell.id] == three)
    }

    @Test func `a combination with a saved arrangement ignores the preference`() throws {
        var state = state()
        let two = try id(2, in: state)
        state.savedArrangements["trabalho"] = [
            "built-in,externo 01": SavedArrangement(
                shown: ["built-in": try id(1, in: state), "externo 01": two],
                displays: ["built-in": panel.id, "externo 01": dell.id], workspaces: [])
        ]

        plug([panel, dell], in: &state)

        #expect(state.desk.shown[dell.id] == two)
        // Had the preference picked workspace 3 first, the restore would
        // have made it the DELL's previous workspace, for ⌃⌥⌘B to bring back.
        #expect(state.desk.previous[dell.id] == nil)
    }

    @Test func `the LG choosing casa reads casa's preferences only`() throws {
        var state = state()

        plug([panel, lg], in: &state)

        #expect(state.activeProfile == "casa")
        #expect(state.preferredSlots == [4: "externo 01"])
        #expect(state.desk.shown[lg.id] == (try id(4, in: state)))
    }

    @Test func `the DELL choosing trabalho again reads trabalho's preferences only`() throws {
        var state = state()
        _ = state.handle(.displayProfilesChanged(profiles: profiles(), active: "casa"))

        plug([panel, dell], in: &state)

        #expect(state.activeProfile == "trabalho")
        #expect(state.desk.shown[dell.id] == (try id(3, in: state)))
    }
}
