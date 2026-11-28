import KokoCore
import Testing

/// `koko profile` and `koko display-rule` edits of the settings' profiles.
struct ProfileChangeTests {
    private let dell = SlotRule(slot: "externo 01", nameContains: "DELL")
    private let portableUUID = "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"

    private var trabalho: DisplayProfile { DisplayProfile(name: "trabalho", rules: [dell]) }

    @Test func `a new profile goes last with no rules and is not made active`() throws {
        let changed = try ProfileChange.add(name: " casa ").applied(to: [trabalho], active: nil).get()

        #expect(changed.profiles == [trabalho, DisplayProfile(name: "casa")])
        #expect(changed.active == nil)
    }

    @Test func `use finds the profile without case, and removing the active profile leaves none active`() throws {
        let used = try ProfileChange.use(name: "TRABALHO").applied(to: [trabalho], active: nil).get()
        let removed = try ProfileChange.remove(name: "trabalho").applied(to: [trabalho], active: "trabalho").get()

        #expect(used.active == "trabalho")
        #expect(removed.profiles == [])
        #expect(removed.active == nil)
    }

    @Test func `add-uuid adds a UUID once, in capitals, to the slot's rule`() throws {
        let change = ProfileChange.addUUID(profile: "trabalho", slot: "Externo 01", uuid: portableUUID.lowercased())

        let once = try change.applied(to: [trabalho], active: nil).get()
        let twice = try change.applied(to: once.profiles, active: nil).get()

        let expected = SlotRule(slot: "externo 01", nameContains: "DELL", uuids: [portableUUID])
        #expect(once.profiles == [DisplayProfile(name: "trabalho", rules: [expected])])
        #expect(twice.profiles == once.profiles)
    }

    @Test(arguments: [
        (ProfileChange.add(name: "Trabalho"), "a profile named Trabalho exists"),
        (
            .addRule(profile: "trabalho", rule: SlotRule(slot: "EXTERNO 01", nameContains: "LG")),
            "trabalho has a rule for EXTERNO 01; use koko display-rule add-uuid, or remove it first"
        ),
        (
            .addRule(profile: "trabalho", rule: SlotRule(slot: "unclassified")),
            "unclassified is a slot name koko keeps for itself"
        ),
        (
            .addRule(profile: "trabalho", rule: SlotRule(slot: "externo 02")),
            "a slot rule needs name text that is not blank or a UUID"
        ),
        (
            .addRule(profile: "trabalho", rule: SlotRule(slot: "externo 02", nameContains: "  ")),
            "a slot rule needs name text that is not blank or a UUID"
        ),
        (
            .addRule(profile: "trabalho", rule: SlotRule(slot: "externo 02", uuids: ["not-a-uuid"])),
            "not a UUID: not-a-uuid"
        ),
        (.addUUID(profile: "trabalho", slot: "externo 01", uuid: "not-a-uuid"), "not a UUID: not-a-uuid"),
    ])
    func `a profile or slot rule that exists, a reserved slot name, a rule with no match or a bad UUID is refused`(
        change: ProfileChange, message: String
    ) {
        let result = change.applied(to: [trabalho], active: nil)

        #expect(throws: CommandReply.Failure(code: .refused, message: message, choices: [])) { try result.get() }
    }
}
