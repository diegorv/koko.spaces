import Foundation

/// One `koko profile` or `koko display-rule` edit of the settings' display
/// profiles. Names are as typed: `applied(to:active:)` trims them and finds
/// a profile or a slot by its name without case.
package enum ProfileChange: Equatable, Sendable {
    /// `koko profile add`: a new profile, with no rules, last.
    case add(name: String)
    /// `koko profile remove`; removing the active profile leaves none active.
    case remove(name: String)
    /// `koko profile use`: the profile whose rules give the slots.
    case use(name: String)
    /// `koko display-rule add`: `rule` goes last in the profile's rules.
    case addRule(profile: String, rule: SlotRule)
    /// `koko display-rule remove`.
    case removeRule(profile: String, slot: String)
    /// `koko display-rule add-uuid`: `uuid` joins the UUIDs of the slot's rule.
    case addUUID(profile: String, slot: String, uuid: String)
    /// `koko display-rule rename`: the slot's rule takes the name `to`, and
    /// the profile's preferences of the slot (`slot#n` too) follow it. The
    /// core re-keys the profile's saved arrangements when the profiles
    /// arrive (`SavedArrangement.renamingSlot`).
    case renameRule(profile: String, slot: String, to: String)

    /// What a slot name cannot be, nil for a name it can: blank, with a `#`
    /// (which tells monitors of one rule apart), or a name koko prints for
    /// itself, `built-in` or `unclassified`.
    package static func slotNameProblem(_ slot: String) -> String? {
        let trimmed = slot.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "a slot name cannot be blank" }
        if trimmed.contains("#") { return "a slot name cannot contain #: \(trimmed)" }
        if [SlotRule.builtIn, SlotRule.unclassified].contains(trimmed.lowercased()) {
            return "\(trimmed) is a slot name koko keeps for itself"
        }
        return nil
    }

    /// The profiles and active profile once the change is made. An unknown
    /// profile or slot is a `usage` failure whose choices are the names that
    /// exist; a profile or a slot rule that exists already (for a rename,
    /// another rule's slot), a name `slotNameProblem` refuses, a rule with neither name text nor a UUID,
    /// and a UUID that does not read as one are `refused`. The parser checks
    /// these too, but a socket request reaches here without it.
    package func applied(
        to profiles: [DisplayProfile], active: String?
    ) -> Result<(profiles: [DisplayProfile], active: String?), CommandReply.Failure> {
        var profiles = profiles
        var active = active
        switch self {
        case .add(let name):
            let name = Self.trimmed(name)
            guard !name.isEmpty else { return .failure(Self.refused("a profile name cannot be blank")) }
            guard Self.index(of: name, in: profiles) == nil else {
                return .failure(Self.refused("a profile named \(name) exists"))
            }
            profiles.append(DisplayProfile(name: name))
        case .remove(let name):
            let index: Int
            switch Self.profile(name, in: profiles) {
            case .success(let found): index = found
            case .failure(let failure): return .failure(failure)
            }
            if profiles[index].name == active { active = nil }
            profiles.remove(at: index)
        case .use(let name):
            switch Self.profile(name, in: profiles) {
            case .success(let index): active = profiles[index].name
            case .failure(let failure): return .failure(failure)
            }
        case .addRule(let name, let rule):
            if let problem = Self.slotNameProblem(rule.slot) { return .failure(Self.refused(problem)) }
            guard !Self.trimmed(rule.nameContains ?? "").isEmpty || !rule.uuids.isEmpty else {
                return .failure(Self.refused("a slot rule needs name text that is not blank or a UUID"))
            }
            if let bad = rule.uuids.first(where: { UUID(uuidString: $0) == nil }) {
                return .failure(Self.refused("not a UUID: \(bad)"))
            }
            let index: Int
            switch Self.profile(name, in: profiles) {
            case .success(let found): index = found
            case .failure(let failure): return .failure(failure)
            }
            var rule = rule
            rule.slot = Self.trimmed(rule.slot)
            rule.uuids = rule.uuids.map { $0.uppercased() }
            guard Self.index(of: rule.slot, in: profiles[index].rules.map(\.slot)) == nil else {
                return .failure(
                    Self.refused(
                        "\(profiles[index].name) has a rule for \(rule.slot); use koko display-rule add-uuid, or remove it first"
                    ))
            }
            profiles[index].rules.append(rule)
        case .removeRule(let name, let slot):
            switch Self.rule(slot, ofProfile: name, in: profiles) {
            case .success(let (profile, rule)): profiles[profile].rules.remove(at: rule)
            case .failure(let failure): return .failure(failure)
            }
        case .addUUID(let name, let slot, let uuid):
            guard UUID(uuidString: uuid) != nil else { return .failure(Self.refused("not a UUID: \(uuid)")) }
            switch Self.rule(slot, ofProfile: name, in: profiles) {
            case .success(let (profile, rule)):
                let uuid = uuid.uppercased()
                if !profiles[profile].rules[rule].uuids.contains(uuid) {
                    profiles[profile].rules[rule].uuids.append(uuid)
                }
            case .failure(let failure): return .failure(failure)
            }
        case .renameRule(let name, let slot, let new):
            if let problem = Self.slotNameProblem(new) { return .failure(Self.refused(problem)) }
            let (profile, rule): (Int, Int)
            switch Self.rule(slot, ofProfile: name, in: profiles) {
            case .success(let found): (profile, rule) = found
            case .failure(let failure): return .failure(failure)
            }
            let new = Self.trimmed(new)
            var others = profiles[profile].rules.map(\.slot)
            others.remove(at: rule)
            guard Self.index(of: new, in: others) == nil else {
                return .failure(Self.refused("\(profiles[profile].name) has a rule for \(new); choose another name"))
            }
            let old = profiles[profile].rules[rule].slot
            profiles[profile].rules[rule].slot = new
            profiles[profile].preferredDisplays = profiles[profile].preferredDisplays.mapValues {
                SlotRule.renamed($0, from: old, to: new)
            }
        }
        return .success((profiles, active))
    }

    private static func trimmed(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The index of the name in `names` equal to `name` without case.
    private static func index(of name: String, in names: [String]) -> Int? {
        names.firstIndex { $0.caseInsensitiveCompare(trimmed(name)) == .orderedSame }
    }

    private static func index(of name: String, in profiles: [DisplayProfile]) -> Int? {
        index(of: name, in: profiles.map(\.name))
    }

    /// The index of the profile named `name`, without case; an unknown one
    /// is a `usage` failure whose choices are the profiles' names.
    package static func profile(_ name: String, in profiles: [DisplayProfile]) -> Result<Int, CommandReply.Failure> {
        guard let index = index(of: name, in: profiles) else {
            return .failure(
                CommandReply.Failure(
                    code: .usage, message: "no profile named \(trimmed(name))", choices: profiles.map(\.name)))
        }
        return .success(index)
    }

    private static func rule(
        _ slot: String, ofProfile name: String, in profiles: [DisplayProfile]
    ) -> Result<(profile: Int, rule: Int), CommandReply.Failure> {
        switch profile(name, in: profiles) {
        case .success(let profile):
            let slots = profiles[profile].rules.map(\.slot)
            guard let rule = index(of: slot, in: slots) else {
                return .failure(
                    CommandReply.Failure(
                        code: .usage, message: "\(profiles[profile].name) has no rule for \(trimmed(slot))",
                        choices: slots))
            }
            return .success((profile, rule))
        case .failure(let failure): return .failure(failure)
        }
    }

    private static func refused(_ message: String) -> CommandReply.Failure {
        CommandReply.Failure(code: .refused, message: message, choices: [])
    }
}
