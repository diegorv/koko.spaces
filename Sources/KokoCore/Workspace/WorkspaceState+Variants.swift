import Foundation

extension WorkspaceState {
    /// The one entry point for a variant change: the workspace at
    /// `workspace` is arranged by its variant at `index` from now on, for
    /// the current display configuration.
    ///
    /// 1. Each member the incoming variant places keeps that placement: the
    ///    variant's memory.
    /// 2. A member it does not place whose app it seats takes that seat's
    ///    zone, on its window's display.
    /// 3. Every other member it does not place (it joined while another
    ///    variant was active, or the variant is new), oldest first (ascending
    ///    member id, so the result does not depend on dictionary order),
    ///    takes its placement in `outgoing` (by default the active variant's
    ///    arrangement), mapped: a zone goes to the incoming zone not yet
    ///    taken that overlaps it most, the first in layout order when
    ///    overlaps are equal within a tolerance or none overlaps
    ///    (`ZoneLayout.zone(overlappingMost:)`); with every zone taken, to the
    ///    zone that overlaps it most. A zone is taken when a member is placed
    ///    in it (by steps 1 and 2, or earlier in this step, on any display) or
    ///    it seats an app: an explicit gather (`gather(on:)`) would fill it. A free
    ///    placement stays as it is. With no zones in the incoming variant, or
    ///    no placement to map, it gets a free placement at its window's
    ///    current frame (shown, else last shown) on its window's display. No
    ///    step records a seat.
    /// 4. The variant becomes the active one. When a display shows the
    ///    workspace, every shown member that is not left alone is restored,
    ///    in window-key order, to its placement in that display's visible
    ///    frame; a left-alone member gets its placement and is not moved. A
    ///    hidden workspace gets no effect: its next switch restores its
    ///    windows at the new placements.
    /// 5. Focus, `lastFocused` and every other display stay as they are, and
    ///    nothing is gathered: a seated app's window in a hidden workspace
    ///    stays there until an explicit `gather(on:)`.
    ///
    /// An index the workspace has no variant at changes nothing.
    mutating func activateVariant(
        _ index: Int, ofWorkspaceAt workspace: Int, outgoing: Arrangement? = nil
    ) -> [Effect] {
        guard workspaces[workspace].variants.indices.contains(index) else { return [] }
        let configuration = currentConfiguration
        let outgoing = outgoing ?? workspaces[workspace].arrangements[configuration]
        var incoming =
            workspaces[workspace].variants[index].arrangements[configuration]
            ?? Arrangement(zoneLayout: nil, placements: [:])
        for (id, member) in workspaces[workspace].members where incoming.placements[id] == nil {
            if let seat = incoming.zoneLayout?.zones.first(where: {
                incoming.seats[$0.id]?.contains(member.app) == true
            }),
                let display = member.window.flatMap({ windows[$0]?.display })
            {
                incoming.placements[id] = .zone(id: seat.id, display: display)
            }
        }
        var taken = Set(incoming.seats.keys)
        for case .zone(let zone, _) in incoming.placements.values { taken.insert(zone) }
        let unplaced = workspaces[workspace].members.values.filter { incoming.placements[$0.id] == nil }
        for member in unplaced.sorted(by: { $0.id.rawValue < $1.id.rawValue }) {
            let id = member.id
            switch outgoing?.placements[id] {
            case .zone(let zone, let display)?:
                if let from = outgoing?.zoneLayout?.zones.first(where: { $0.id == zone }),
                    let layout = incoming.zoneLayout,
                    let to = Self.zone(in: layout, overlappingMost: from.rect, notIn: taken)
                {
                    incoming.placements[id] = .zone(id: to.id, display: display)
                    taken.insert(to.id)
                }
            case .free(let frame, let display)?:
                incoming.placements[id] = .free(frame: frame, display: display)
            case nil:
                break
            }
            guard incoming.placements[id] == nil, let key = member.window, let window = windows[key] else { continue }
            let frame =
                switch window.visibility {
                case .shown(let frame): frame
                case .parked(let lastShown): lastShown
                }
            incoming.placements[id] = .free(frame: frame, display: window.display)
        }
        workspaces[workspace].variants[index].arrangements[configuration] = incoming
        workspaces[workspace].activeVariant = index

        guard let shownOn = desk.shown.first(where: { $0.value == workspaces[workspace].id })?.key,
            let display = displays.first(where: { $0.id == shownOn })
        else { return [] }
        var restores: [Effect] = []
        let members = workspaces[workspace].members.values.compactMap { member in
            member.window.map { (key: $0, id: member.id) }
        }
        for (key, id) in members.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            guard let window = windows[key], !window.isLeftAlone, case .shown = window.visibility,
                let placement = incoming.placements[id],
                let frame = frame(of: placement, window: key, in: workspaces[workspace], on: display)
            else { continue }
            windows[key]?.visibility = .shown(frame: frame)
            windows[key]?.display = display.id
            restores.append(.restore(window: key, binding: window.binding, frame: frame))
        }
        return restores
    }

    /// The zone of `layout` not in `taken` that overlaps `rect` most, by
    /// `ZoneLayout.zone(overlappingMost:)`; with every zone taken, the zone
    /// of all that overlaps it most.
    private static func zone(in layout: ZoneLayout, overlappingMost rect: ZoneRect, notIn taken: Set<ZoneID>)
        -> Zone?
    {
        ZoneLayout(zones: layout.zones.filter { !taken.contains($0.id) }).zone(overlappingMost: rect)
            ?? layout.zone(overlappingMost: rect)
    }

    /// The `cycleVariant` rule (⌃⌥⌘L): the workspace shown on the target
    /// display, in the normal and building views, is arranged by its next
    /// variant, the first after the last (`activateVariant`). With one
    /// variant, in show all, or with no workspace there, nothing changes.
    mutating func cycleVariant() -> [Effect] {
        guard desk.view != .showingAll, let display = targetDisplay,
            let workspace = workspaces.firstIndex(where: { $0.id == desk.shown[display] }),
            workspaces[workspace].variants.count > 1
        else { return [] }
        let next = (workspaces[workspace].activeVariant + 1) % workspaces[workspace].variants.count
        return activateVariant(next, ofWorkspaceAt: workspace)
    }

    /// The `chooseVariant` rule: the workspace shown on the build display
    /// `display` is arranged by its variant at `index`. Choosing the active
    /// one again restores its windows to their placements, as choosing the
    /// current template does. Any other display, or an index with no
    /// variant, changes nothing.
    mutating func chooseVariant(_ index: Int, on display: DisplayID) -> [Effect] {
        guard let workspace = workspaceOnBuildDisplay(display) else { return [] }
        return activateVariant(index, ofWorkspaceAt: workspace)
    }

    /// The `applyVariant` rule (`koko variant`): workspace `id`, shown on
    /// any display or hidden, is arranged by its variant at `index`
    /// (`activateVariant`), as `chooseVariant` does, with no build display
    /// needed and build mode not entered. A workspace that does not exist,
    /// an index with no variant, or show all while a display shows the
    /// workspace, changes nothing.
    mutating func applyVariant(_ index: Int, to id: WorkspaceID) -> [Effect] {
        guard let workspace = workspaces.firstIndex(where: { $0.id == id }),
            isHidden(id) || desk.view != .showingAll
        else { return [] }
        return activateVariant(index, ofWorkspaceAt: workspace)
    }

    /// The `addVariant` rule: a copy of the active variant of the workspace
    /// on the build display `display`, in every display configuration with
    /// its placements, named `name` without its surrounding whitespace, is
    /// added last and becomes the active one. No window moves. A refused
    /// name (`Workspace.refusal(forVariantName:renaming:)`), a tenth variant
    /// or any other display changes nothing. `createVariant`, the CLI's
    /// twin, shares the body.
    mutating func addVariant(named name: String, on display: DisplayID) -> [Effect] {
        guard let workspace = workspaceOnBuildDisplay(display) else { return [] }
        return addVariant(named: name, toWorkspaceAt: workspace)
    }

    /// The `createVariant` rule (`koko variant-add`): the CLI's unguarded
    /// twin of `addVariant`, for workspace `id`, shown or hidden, with no
    /// build display needed and build mode not entered. A workspace that
    /// does not exist changes nothing.
    mutating func createVariant(named name: String, in id: WorkspaceID) -> [Effect] {
        guard let workspace = workspaces.firstIndex(where: { $0.id == id }) else { return [] }
        return addVariant(named: name, toWorkspaceAt: workspace)
    }

    /// The `renameVariant` rule: the variant at `index` of the workspace on
    /// the build display `display` takes `name` without its surrounding
    /// whitespace and keeps its place. The name rules of `addVariant` apply,
    /// but the variant may keep its own name in another case. Nothing moves.
    /// `nameVariant`, the CLI's twin, shares the body.
    mutating func renameVariant(_ index: Int, to name: String, on display: DisplayID) -> [Effect] {
        guard let workspace = workspaceOnBuildDisplay(display) else { return [] }
        return renameVariant(index, to: name, ofWorkspaceAt: workspace)
    }

    /// The `nameVariant` rule (`koko variant-rename`): the CLI's unguarded
    /// twin of `renameVariant`, for workspace `id`, shown or hidden, with no
    /// build display needed.
    mutating func nameVariant(_ index: Int, to name: String, in id: WorkspaceID) -> [Effect] {
        guard let workspace = workspaces.firstIndex(where: { $0.id == id }) else { return [] }
        return renameVariant(index, to: name, ofWorkspaceAt: workspace)
    }

    /// The `deleteVariant` rule: the variant at `index` of the workspace on
    /// the build display `display` is removed, with its zones and
    /// placements. Deleting the active variant activates the first one
    /// after the removal (`activateVariant`), with the deleted variant's
    /// arrangement as the outgoing one, so a member only it placed is mapped
    /// from there. Deleting another keeps the active one. The last variant,
    /// an index with no variant or any other display changes nothing.
    /// `removeVariant`, the CLI's twin, shares the body.
    mutating func deleteVariant(_ index: Int, on display: DisplayID) -> [Effect] {
        guard let workspace = workspaceOnBuildDisplay(display) else { return [] }
        return deleteVariant(index, ofWorkspaceAt: workspace)
    }

    /// The `removeVariant` rule (`koko variant-delete`): the CLI's unguarded
    /// twin of `deleteVariant`, for workspace `id`, shown or hidden, with no
    /// build display needed. During show all, deleting the active variant
    /// of a workspace a display shows changes nothing, as `applyVariant`
    /// does, since it would arrange the windows; deleting another one, or
    /// one of a hidden workspace, moves no window and goes ahead.
    mutating func removeVariant(_ index: Int, in id: WorkspaceID) -> [Effect] {
        guard let workspace = workspaces.firstIndex(where: { $0.id == id }),
            isHidden(id) || desk.view != .showingAll || index != workspaces[workspace].activeVariant
        else { return [] }
        return deleteVariant(index, ofWorkspaceAt: workspace)
    }

    /// True while `display` shows the workspace `id` and its variant at
    /// `index` is still named exactly `name`: the panel's delete alert
    /// sends its delete only then, since a command can move or rename the
    /// variant while the alert is open.
    package func isVariant(
        _ index: Int, named name: String, ofWorkspace id: WorkspaceID, shownOn display: DisplayID
    ) -> Bool {
        guard desk.shown[display] == id, let workspace = shownWorkspace(on: display),
            workspace.variants.indices.contains(index)
        else { return false }
        return workspace.variants[index].name == name
    }

    private mutating func addVariant(named name: String, toWorkspaceAt workspace: Int) -> [Effect] {
        guard workspaces[workspace].variants.count < Workspace.maximumVariants,
            workspaces[workspace].refusal(forVariantName: name) == nil
        else { return [] }
        let copy = Variant(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines), arrangements: workspaces[workspace].arrangements
        )
        workspaces[workspace].variants.append(copy)
        workspaces[workspace].activeVariant = workspaces[workspace].variants.count - 1
        return []
    }

    private mutating func renameVariant(_ index: Int, to name: String, ofWorkspaceAt workspace: Int) -> [Effect] {
        guard workspaces[workspace].variants.indices.contains(index),
            workspaces[workspace].refusal(forVariantName: name, renaming: index) == nil
        else { return [] }
        workspaces[workspace].variants[index].name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return []
    }

    private mutating func deleteVariant(_ index: Int, ofWorkspaceAt workspace: Int) -> [Effect] {
        guard workspaces[workspace].variants.count > 1, workspaces[workspace].variants.indices.contains(index) else {
            return []
        }
        let active = workspaces[workspace].activeVariant
        let deleted = workspaces[workspace].variants.remove(at: index)
        guard index == active else {
            if index < active { workspaces[workspace].activeVariant = active - 1 }
            return []
        }
        workspaces[workspace].activeVariant = 0
        return activateVariant(0, ofWorkspaceAt: workspace, outgoing: deleted.arrangements[currentConfiguration])
    }

    /// The index of the workspace shown on `display` when it is the build
    /// display; nil outside build mode or for any other display.
    private func workspaceOnBuildDisplay(_ display: DisplayID) -> Int? {
        guard display == desk.buildDisplay else { return nil }
        return workspaceIndex(shownOn: display)
    }

    /// The index of the workspace shown on `display`; nil when it shows none.
    private func workspaceIndex(shownOn display: DisplayID) -> Int? {
        workspaces.firstIndex { $0.id == desk.shown[display] }
    }
}
