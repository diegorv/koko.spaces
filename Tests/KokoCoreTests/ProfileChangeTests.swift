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

    // MARK: Renaming a slot rule

    private let mesa = SlotRule(slot: "Mesa", nameContains: "LG")

    /// `externo 01` preferred by 2, `externo 01#1` by 3, and `Mesa` by 4.
    private var trabalhoPreferring: DisplayProfile {
        DisplayProfile(
            name: "trabalho", rules: [dell, mesa], preferredDisplays: [2: "externo 01", 3: "externo 01#1", 4: "Mesa"])
    }

    /// Another profile with a rule and a preference of the same slot.
    private var casa: DisplayProfile {
        DisplayProfile(name: "casa", rules: [dell], preferredDisplays: [2: "externo 01"])
    }

    @Test func `renaming a slot rule renames its preferences in that profile only, and keeps its match`() throws {
        let change = ProfileChange.renameRule(profile: "TRABALHO", slot: "EXTERNO 01", to: " Alienware ")

        let changed = try change.applied(to: [trabalhoPreferring, casa], active: "trabalho").get()

        let renamed = DisplayProfile(
            name: "trabalho", rules: [SlotRule(slot: "Alienware", nameContains: "DELL"), mesa],
            preferredDisplays: [2: "Alienware", 3: "Alienware#1", 4: "Mesa"])
        #expect(changed.profiles == [renamed, casa])
        #expect(changed.active == "trabalho")
    }

    @Test func `a rename to the rule's own slot in another case is made, and to the same slot changes nothing`()
        throws
    {
        let recased = try ProfileChange.renameRule(profile: "trabalho", slot: "externo 01", to: "Externo 01")
            .applied(to: [trabalhoPreferring], active: nil).get()
        let same = try ProfileChange.renameRule(profile: "trabalho", slot: "Externo 01", to: "externo 01 ")
            .applied(to: [trabalhoPreferring], active: nil).get()

        #expect(recased.profiles[0].rules.map(\.slot) == ["Externo 01", "Mesa"])
        #expect(recased.profiles[0].preferredDisplays == [2: "Externo 01", 3: "Externo 01#1", 4: "Mesa"])
        #expect(same.profiles == [trabalhoPreferring])
    }

    @Test(arguments: [
        (ProfileChange.renameRule(profile: "trabalho", slot: "externo 01", to: "  "), "a slot name cannot be blank"),
        (
            .renameRule(profile: "trabalho", slot: "externo 01", to: "Built-in"),
            "Built-in is a slot name koko keeps for itself"
        ),
        (
            .renameRule(profile: "trabalho", slot: "externo 01", to: "unclassified"),
            "unclassified is a slot name koko keeps for itself"
        ),
        (.renameRule(profile: "trabalho", slot: "externo 01", to: "a#1"), "a slot name cannot contain #: a#1"),
        (
            .renameRule(profile: "trabalho", slot: "externo 01", to: " MESA "),
            "trabalho has a rule for MESA; choose another name"
        ),
    ])
    func `a rename to a blank or reserved name, or to another rule's slot, is refused`(
        change: ProfileChange, message: String
    ) {
        let result = change.applied(to: [trabalhoPreferring, casa], active: nil)

        #expect(throws: CommandReply.Failure(code: .refused, message: message, choices: [])) { try result.get() }
    }

    @Test(arguments: [
        (
            ProfileChange.renameRule(profile: "escritorio", slot: "externo 01", to: "Alienware"),
            CommandReply.Failure(code: .usage, message: "no profile named escritorio", choices: ["trabalho", "casa"])
        ),
        (
            .renameRule(profile: "trabalho", slot: "externo 09", to: "Alienware"),
            CommandReply.Failure(
                code: .usage, message: "trabalho has no rule for externo 09", choices: ["externo 01", "Mesa"])
        ),
    ])
    func `renaming in an unknown profile or an unknown slot is a usage failure with the names that exist`(
        change: ProfileChange, failure: CommandReply.Failure
    ) {
        let result = change.applied(to: [trabalhoPreferring, casa], active: nil)

        #expect(throws: failure) { try result.get() }
    }
}
