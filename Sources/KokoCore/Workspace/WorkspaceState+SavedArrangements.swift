import Foundation

extension WorkspaceState {
    /// The HUD line of a display change to a combination the active profile
    /// has no saved arrangement for, naming it as the screen shows it
    /// (`combinationTitle`), such as `Alienware + Built-in: no saved arrangement`.
    package static func noSavedArrangementLine(_ combination: String) -> String {
        "\(combination): no saved arrangement"
    }

    /// What was saved for the active profile and the connected combination;
    /// nil with none, or with no active profile.
    package var savedArrangement: SavedArrangement? {
        activeProfile.flatMap { savedArrangements[$0]?[combination] }
    }

    /// The `saveArrangement` rule (`koko arrangement save`): for the active
    /// profile and the connected combination, the workspace each slot shows,
    /// the display that has the slot, and every workspace's active variant's
    /// arrangement for the current display configuration, replacing what was
    /// saved there. Each place, waiting or provisional, is saved as a
    /// placement of its member id in its owner workspace: the one that
    /// arrangement remembers for it, if any (ADR-0015), so a window that
    /// fills the place later goes there when the save is applied. Nothing
    /// else is saved, from this or another combination.
    /// The save is stamped with `time` to the second, as `state.json` and
    /// `koko arrangement list` keep it, so what is saved and what is read
    /// back compare equal. With no active profile nothing changes. No window
    /// moves.
    mutating func saveArrangement(at time: Date) -> [Effect] {
        guard let profile = activeProfile, !displays.isEmpty else { return [] }
        let configuration = currentConfiguration
        var shown: [String: WorkspaceID] = [:]
        var slotDisplays: [String: DisplayID] = [:]
        for (display, slot) in slotKeys {
            slotDisplays[slot] = display
            shown[slot] = desk.shown[display]
        }
        let saved = workspaces.map { workspace in
            var arrangement = workspace.arrangements[configuration] ?? Arrangement(zoneLayout: nil, placements: [:])
            for place in waitingPlaces where place.workspace == workspace.id {
                if let placement = arrangement.remembered[place.member] {
                    arrangement.placements[place.member] = placement
                }
            }
            return SavedWorkspace(
                id: workspace.id, name: workspace.name, variant: workspace.activeVariant,
                variantName: workspace.variants[workspace.activeVariant].name, arrangement: arrangement)
        }
        savedArrangements[profile, default: [:]][combination] = SavedArrangement(
            shown: shown, displays: slotDisplays, workspaces: saved,
            savedAt: Date(timeIntervalSince1970: time.timeIntervalSince1970.rounded(.down)))
        return []
    }

    /// The `removeArrangement` rule (`koko arrangement remove`): the active
    /// profile forgets what it saved for `combination`. No window moves.
    mutating func removeArrangement(for combination: String) -> [Effect] {
        guard let profile = activeProfile else { return [] }
        savedArrangements[profile]?[combination] = nil
        if savedArrangements[profile]?.isEmpty == true { savedArrangements[profile] = nil }
        return []
    }

    /// The `applyArrangement` rule (`koko arrangement apply`): what was
    /// saved for the active profile and the connected combination is
    /// restored (`restore(_:)`) and the desk is re-asserted on every display
    /// as after a display change (`reassertDeskOnNewDisplays`), so every
    /// member of a shown workspace goes to its placement and the rest are
    /// parked. The lines of the workspaces skipped end the effects as one
    /// announcement. With nothing saved there, nothing changes.
    mutating func applySavedArrangement() -> [Effect] {
        guard let saved = savedArrangement else { return [] }
        let lines = restore(saved)
        let moves = reassertDeskOnNewDisplays()
        return lines.isEmpty ? moves : moves + [.announce(lines.joined(separator: "\n"))]
    }

    /// A display change that changed which displays are connected, with a
    /// profile active, once the new displays are adopted: the saved
    /// arrangement of the new combination is restored (`restore(_:)`), and
    /// the re-assert that follows the change moves the windows. Returns the
    /// HUD line: the workspaces skipped, or with nothing saved there
    /// `noSavedArrangementLine(_:)`, and then nothing moves but what a display
    /// change moves. Nil with no active profile, or nothing skipped.
    mutating func restoreSavedArrangementOnDisplayChange() -> String? {
        guard activeProfile != nil else { return nil }
        guard let saved = savedArrangement else { return Self.noSavedArrangementLine(combinationTitle) }
        let lines = restore(saved)
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    /// Makes `saved` the desk, with no effect: the caller's re-assert moves
    /// the windows.
    ///
    /// Each connected display, main first, shows the workspace its slot
    /// showed, as a switch would: the one it showed becomes its `previous`,
    /// and a display that showed the saved workspace takes that one instead.
    /// Then each saved workspace's arrangement becomes the arrangement of
    /// the variant that was active at the save, for the current display
    /// configuration, and that variant becomes the active one; the other
    /// variants stay as they are. The arrangement has the
    /// placements of members no longer in it dropped, each placement moved
    /// to the display that now has the slot of the display it named, a free
    /// frame centred on that display when it is off it, and what the
    /// workspace remembers of members away kept; `activateVariant` then
    /// places the members it has no placement for. The modes a switch on the
    /// changed displays ends end (`endModes(changing:)`). Returns one line
    /// per saved workspace that no longer exists, or whose saved variant no
    /// longer exists under its saved name, in saved order: it is skipped,
    /// and its slot keeps the workspace it shows, which no other display
    /// takes from it, and a display whose saved workspace is the one a
    /// skipped slot shows keeps what it shows too. The saved layouts of the
    /// other workspaces still
    /// come back.
    mutating func restore(_ saved: SavedArrangement) -> [String] {
        guard let main = mainDisplay else { return [] }
        var lines: [String] = []
        var resolved: [(entry: SavedWorkspace, index: Int, variant: Int)] = []
        for entry in saved.workspaces {
            guard let index = workspaces.firstIndex(where: { $0.id == entry.id }) else {
                lines.append("Saved arrangement: \(entry.name) no longer exists, skipped")
                continue
            }
            // Variant names are unique per workspace, and deleting an earlier
            // variant shifts the indices, so the saved name finds the variant.
            guard let variant = workspaces[index].variants.firstIndex(where: { $0.name == entry.variantName })
            else {
                lines.append(
                    "Saved arrangement: \(entry.name) variant \(entry.variantName) no longer exists, skipped")
                continue
            }
            resolved.append((entry, index, variant))
        }

        let slots = slotKeys
        let existing = Set(workspaces.map(\.id))
        let skipped = Set(saved.workspaces.map(\.id)).subtracting(resolved.map(\.entry.id))
        // A display whose saved workspace is skipped keeps the one it shows,
        // so no other display may take that one from it either.
        let kept = Set(
            displays.compactMap { display -> DisplayID? in
                guard let target = slots[display.id].flatMap({ saved.shown[$0] }) else { return nil }
                return existing.contains(target) && !skipped.contains(target) ? nil : display.id
            })
        var changed: [DisplayID] = []
        for display in displays {
            guard !kept.contains(display.id), let slot = slots[display.id], let target = saved.shown[slot],
                let current = desk.shown[display.id], current != target
            else { continue }
            let other = desk.shown.first(where: { $0.value == target })?.key
            if let other, kept.contains(other) { continue }
            if let other {
                desk.shown[other] = current
                desk.held[other] = nil
                changed.append(other)
            }
            desk.previous[display.id] = current
            desk.shown[display.id] = target
            desk.held[display.id] = nil
            changed.append(display.id)
        }
        endModes(changing: changed)

        let slotOfSaved = Dictionary(saved.displays.map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let displayOfSlot = Dictionary(slots.map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        func display(for saved: DisplayID) -> Display {
            let id = slotOfSaved[saved].flatMap { displayOfSlot[$0] } ?? saved
            return displays.first { $0.id == id } ?? main
        }
        func moved(_ placement: Placement) -> Placement {
            switch placement {
            case .zone(let id, let named):
                return .zone(id: id, display: display(for: named).id)
            case .free(let frame, let named):
                let own = display(for: named)
                return .free(frame: Self.frame(frame, keptOn: own), display: own.id)
            }
        }
        let configuration = currentConfiguration
        for (entry, index, variant) in resolved {
            let variants = workspaces[index].variants
            let live = workspaces[index].arrangements[configuration]
            var incoming = entry.arrangement
            let members = workspaces[index].members
            incoming.placements = incoming.placements.filter { members[$0.key] != nil }.mapValues(moved)
            incoming.remembered = variants[variant].arrangements[configuration]?.remembered ?? [:]
            workspaces[index].variants[variant].arrangements[configuration] = incoming
            _ = activateVariant(variant, ofWorkspaceAt: index, outgoing: live)
        }
        return lines
    }
}
