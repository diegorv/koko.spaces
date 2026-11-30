extension WorkspaceState {
    /// Chooses the active profile for an observation whose displays differ
    /// from the state's by key or by name (`DisplayProfile.chosen(by:among:)`),
    /// before the `observed` rule adopts them, so the new displays are
    /// classified by the new profile's rules. A name counts because it can
    /// arrive on a later observation, and only then can a name rule match; a
    /// frame change alone does not, so it keeps a profile `koko profile use`
    /// set. Returns the announcement line of a change of profile, else nil.
    /// A locked session or an observation with no display chooses nothing, as
    /// the `observed` rule ignores it.
    mutating func chooseProfile(for observation: Observation) -> String? {
        guard !observation.isSessionLocked, !observation.displays.isEmpty else { return nil }
        func named(_ displays: [Display]) -> Set<[String?]> { Set(displays.map { [$0.id.key, $0.name] }) }
        guard named(observation.displays) != named(displays) else { return nil }
        return chooseProfile(among: observation.displays)
    }

    /// Makes active the one profile that `displays` choose, and returns the
    /// announcement line; nil when none or several match or it is already
    /// active.
    mutating func chooseProfile(among displays: [Display]) -> String? {
        guard let chosen = DisplayProfile.chosen(by: displays, among: displayProfiles),
            chosen.name != activeProfile
        else { return nil }
        activeProfile = chosen.name
        return "Profile: \(chosen.name) (\(DisplayNames.display(chosen.display, slot: nil)))"
    }
}
