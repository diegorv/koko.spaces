import Foundation

extension WorkspaceState {
    /// The copy of the variants koko writes to `settings.json`: each
    /// numbered workspace's variants, in order, with their names, their
    /// zone rects in the current display configuration (none for a variant
    /// with no zones), those zones' accordion marks and the apps seated in
    /// them. Unnumbered workspaces keep their variants in the runtime state
    /// only.
    package var variantDefinitions: [Int: [VariantDefinition]] {
        let configuration = currentConfiguration
        var definitions: [Int: [VariantDefinition]] = [:]
        for workspace in workspaces {
            guard let number = workspace.number else { continue }
            definitions[number] = workspace.variants.map { variant in
                let arrangement = variant.arrangements[configuration]
                let zones = arrangement?.zoneLayout?.zones ?? []
                return VariantDefinition(
                    name: variant.name, zones: zones.map(\.rect), accordions: TemplateAccordion.marks(of: zones),
                    seats: arrangement.map(VariantSeat.seats(of:)) ?? [])
            }
        }
        return definitions
    }

    /// Reads back the `settings.json` copy of the variants at launch.
    /// `saved` is the display configuration the copy was written in (that
    /// of the runtime state), nil on a first launch.
    ///
    /// For each numbered workspace with an entry: definitions with a blank
    /// name, a name already seen (ignoring case), past the ninth, or a zone
    /// that is not inside the unit square with a positive size are dropped,
    /// and an entry left with none is ignored. The entry then gives the
    /// variants, their names (trimmed) and their order. A variant of the
    /// workspace with the same name, ignoring case, keeps its memory; when
    /// the definition's zones or accordion marks differ from its own in
    /// `saved`, they were edited by hand and replace its layout and marks in
    /// every configuration it has, by the overlap rule
    /// (`Arrangement.replaceZones`; no zones leave its members to be placed
    /// when it is activated). Seats that differ from its own in `saved` were
    /// edited by hand too and replace its seats in every configuration, zone
    /// n being that configuration's n-th zone (a number past its zones is
    /// dropped there). A definition no variant matches becomes a new
    /// variant, with a layout of its zones, marks and seats in the current
    /// configuration and no placements. A variant the entry does
    /// not list is removed. The matched active variant stays active;
    /// otherwise the first is. Keys outside 1...9 or with no workspace of
    /// that number are ignored, and a workspace with no entry keeps its
    /// variants.
    ///
    /// Returns each workspace whose variants the entry changed, with the
    /// removed active variant's arrangement for the current configuration
    /// when there was one, for `activateVariant` to map its members from.
    @discardableResult
    mutating func adoptVariantDefinitions(
        _ definitions: [Int: [VariantDefinition]], savedIn saved: DisplayConfigurationID?
    )
        -> [WorkspaceID: Arrangement?]
    {
        let configuration = currentConfiguration
        var adopted: [WorkspaceID: Arrangement?] = [:]
        for index in workspaces.indices {
            guard let number = workspaces[index].number, (1...9).contains(number), let entry = definitions[number]
            else { continue }
            let cleaned = Self.cleaned(entry)
            guard !cleaned.isEmpty else { continue }

            let old = workspaces[index].variants
            let active = workspaces[index].activeVariant
            var variants: [Variant] = []
            var newActive: Int?
            for definition in cleaned {
                guard
                    let match = old.firstIndex(where: {
                        $0.name.caseInsensitiveCompare(definition.name) == .orderedSame
                    })
                else {
                    let layout =
                        definition.zones.isEmpty
                        ? nil : ZoneLayout(rects: definition.zones, accordions: definition.accordions, ids: &nextIDs)
                    let seats = VariantSeat.arrangementSeats(definition.seats, on: layout?.zones ?? [])
                    variants.append(
                        Variant(
                            name: definition.name,
                            arrangements: [
                                configuration: Arrangement(zoneLayout: layout, placements: [:], seats: seats)
                            ]))
                    continue
                }
                var variant = old[match]
                variant.name = definition.name
                let savedZones = saved.flatMap { variant.arrangements[$0] }.map { $0.zoneLayout?.zones ?? [] }
                // Read before a zone edit remaps them.
                let savedSeats = saved.flatMap { variant.arrangements[$0] }.map(VariantSeat.seats(of:))
                if savedZones?.map(\.rect) != definition.zones
                    || savedZones.map(TemplateAccordion.marks(of:)) != definition.accordions
                {
                    for (key, var arrangement) in variant.arrangements {
                        if definition.zones.isEmpty {
                            arrangement.zoneLayout = nil
                            arrangement.seats = [:]
                            arrangement.placements = arrangement.placements.filter {
                                if case .free = $0.value { true } else { false }
                            }
                        } else {
                            arrangement.replaceZones(
                                with: definition.zones, accordions: definition.accordions, ids: &nextIDs)
                        }
                        variant.arrangements[key] = arrangement
                    }
                }
                if savedSeats != definition.seats {
                    for (key, var arrangement) in variant.arrangements {
                        arrangement.seats = VariantSeat.arrangementSeats(
                            definition.seats, on: arrangement.zoneLayout?.zones ?? [])
                        variant.arrangements[key] = arrangement
                    }
                }
                if match == active { newActive = variants.count }
                variants.append(variant)
            }
            guard variants != old else { continue }
            workspaces[index].variants = variants
            workspaces[index].activeVariant = newActive ?? 0
            // `updateValue`, since assigning nil would remove the entry.
            adopted.updateValue(
                newActive == nil ? old[active].arrangements[configuration] : nil, forKey: workspaces[index].id)
        }
        return adopted
    }

    /// `entry` without the definitions `adoptVariantDefinitions` drops, the
    /// names trimmed.
    private static func cleaned(_ entry: [VariantDefinition]) -> [VariantDefinition] {
        // A hair of slack, so thirds written as decimals still fit.
        let slack = 1e-9
        var seen: Set<String> = []
        var cleaned: [VariantDefinition] = []
        for definition in entry where cleaned.count < Workspace.maximumVariants {
            let name = definition.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let fits = definition.zones.allSatisfy { zone in
                zone.w > 0 && zone.h > 0 && zone.x >= -slack && zone.y >= -slack && zone.x + zone.w <= 1 + slack
                    && zone.y + zone.h <= 1 + slack
            }
            guard !name.isEmpty, fits, seen.insert(name.lowercased()).inserted else { continue }
            var kept = definition
            kept.name = name
            cleaned.append(kept)
        }
        return cleaned
    }
}
