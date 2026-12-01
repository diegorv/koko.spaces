import Foundation

/// A named, numbered group of windows and how they are arranged on each
/// display configuration, in each of its variants. Live state: there is no
/// save step.
package struct Workspace: Codable, Equatable, Identifiable, Sendable {
    /// The most variants a workspace has.
    package static let maximumVariants = 9

    package let id: WorkspaceID
    /// 1...9, given at creation and changed only by a reorder; nil when all
    /// nine were taken.
    package var number: Int?
    package var name: String
    package var members: [MemberID: Member]
    /// 1 to `maximumVariants`, in the order the build-mode panel lists them;
    /// the first is the default, the one a new workspace and a relaunch
    /// start on.
    package var variants: [Variant]
    /// The index in `variants` of the one the workspace is arranged by now.
    package var activeVariant: Int
    package var lastFocused: MemberID?

    /// `arrangements` is computed from the active variant, so it is not a
    /// key (state.json schema 4).
    private enum CodingKeys: String, CodingKey {
        case id, number, name, members, variants, activeVariant, lastFocused
    }

    /// Writes the constant `"closedAppPolicy": "showMissing"` besides the
    /// stored keys, which decoding ignores: older builds require the key and
    /// would set state.json aside as `.bad` without it (ADR-0015). A later
    /// release removes it.
    package func encode(to encoder: any Encoder) throws {
        enum LegacyKeys: String, CodingKey {
            case closedAppPolicy
        }
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(number, forKey: .number)
        try container.encode(name, forKey: .name)
        try container.encode(members, forKey: .members)
        try container.encode(variants, forKey: .variants)
        try container.encode(activeVariant, forKey: .activeVariant)
        try container.encodeIfPresent(lastFocused, forKey: .lastFocused)
        var legacy = encoder.container(keyedBy: LegacyKeys.self)
        try legacy.encode("showMissing", forKey: .closedAppPolicy)
    }

    /// The active variant's arrangements: every rule that reads or writes
    /// the workspace's arrangement acts on the active variant, which is how
    /// a variant always holds the current state.
    package var arrangements: [DisplayConfigurationID: Arrangement] {
        get { variants[activeVariant].arrangements }
        set { variants[activeVariant].arrangements = newValue }
    }

    /// A workspace with one variant, "Variant 1", holding `arrangements`.
    package init(
        id: WorkspaceID, number: Int?, name: String, members: [MemberID: Member] = [:],
        arrangements: [DisplayConfigurationID: Arrangement], lastFocused: MemberID? = nil
    ) {
        self.id = id
        self.number = number
        self.name = name
        self.members = members
        self.variants = [Variant(name: "Variant 1", arrangements: arrangements)]
        self.activeVariant = 0
        self.lastFocused = lastFocused
    }

    /// Clears `member`'s placements, and what the workspace remembers of
    /// it, in every variant and every display configuration, for a member
    /// that leaves the workspace other than by a crossing, or is closed.
    package mutating func forgetPlacements(of member: MemberID) {
        for variant in variants.indices {
            for configuration in variants[variant].arrangements.keys {
                variants[variant].arrangements[configuration]?.placements[member] = nil
                variants[variant].arrangements[configuration]?.remembered[member] = nil
            }
        }
    }

    /// For a member that leaves by a crossing: its placement in the active
    /// variant for `configuration` goes, and every other one, in every
    /// variant and configuration, is remembered for its return (`recall`).
    package mutating func remember(_ member: MemberID, except configuration: DisplayConfigurationID? = nil) {
        for variant in variants.indices {
            for key in variants[variant].arrangements.keys {
                let placement = variants[variant].arrangements[key]?.placements.removeValue(forKey: member)
                let isActive = variant == activeVariant && key == configuration
                variants[variant].arrangements[key]?.remembered[member] = isActive ? nil : placement
            }
        }
    }

    /// For a member that comes back: every placement `remember` kept for it
    /// is its placement again, except one in a zone its arrangement's
    /// layout no longer has (its zones were removed while it was away; a
    /// zone edit remaps it, `Arrangement.replaceZones`), which is dropped,
    /// so that variant places it as one it does not place yet.
    package mutating func recall(_ member: MemberID) {
        for variant in variants.indices {
            for key in variants[variant].arrangements.keys {
                guard let arrangement = variants[variant].arrangements[key],
                    let placement = arrangement.remembered[member]
                else { continue }
                variants[variant].arrangements[key]?.remembered[member] = nil
                if case .zone(let zone, _) = placement,
                    arrangement.zoneLayout?.zones.contains(where: { $0.id == zone }) != true
                {
                    continue
                }
                variants[variant].arrangements[key]?.placements[member] = placement
            }
        }
    }

    /// Why `name` cannot be given to a variant of this workspace, nil when
    /// it can. The name counts without its surrounding whitespace and
    /// newlines; one another variant has, ignoring case, is taken. The
    /// variant at `renaming` may keep its own name, in another case too.
    package func refusal(forVariantName name: String, renaming: Int? = nil) -> TemplateNameRefusal? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .blank }
        let isTaken = variants.indices.contains { index in
            index != renaming && variants[index].name.caseInsensitiveCompare(trimmed) == .orderedSame
        }
        return isTaken ? .taken : nil
    }

    /// The lowest "Variant n" no variant of this workspace is named,
    /// ignoring case: what "New variant…" offers.
    package var nextVariantName: String {
        var number = 1
        while refusal(forVariantName: "Variant \(number)") != nil { number += 1 }
        return "Variant \(number)"
    }
}
