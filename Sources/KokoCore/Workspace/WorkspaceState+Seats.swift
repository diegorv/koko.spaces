extension WorkspaceState {
    /// Seats `app` in `zone` of the arrangement in use of the workspace at
    /// `index`: it leaves every other list and goes last in that zone's, so
    /// an app sits in one zone per arrangement and the last snap wins. Only
    /// the arrangement in use changes; the variant's other configurations and
    /// the other variants keep their seats.
    mutating func seatApp(_ app: BundleID, in zone: ZoneID, ofWorkspaceAt index: Int) {
        let configuration = currentConfiguration
        guard var arrangement = workspaces[index].arrangements[configuration] else { return }
        arrangement.seat(app, in: zone)
        workspaces[index].arrangements[configuration] = arrangement
    }

    /// The `seatApp` event's rule (`koko seat`): seats `app` in zone
    /// `number`, from 1 in layout order, of the variant at `variant` of the
    /// workspace shown on `display`, as a snap seats it, in that variant's
    /// arrangement of the current display configuration only; the variant
    /// need not be active. No window moves and nothing is focused. A
    /// display that shows no workspace, an index with no variant, a variant
    /// with no layout here or a number past its zones changes nothing.
    mutating func seat(_ app: BundleID, inZone number: Int, ofVariant variant: Int, on display: DisplayID) -> [Effect] {
        guard let index = workspaces.firstIndex(where: { $0.id == desk.shown[display] }),
            let zones = variantZones(ofWorkspaceAt: index, variant: variant), zones.indices.contains(number - 1)
        else { return [] }
        workspaces[index].variants[variant].arrangements[currentConfiguration]?.seat(app, in: zones[number - 1].id)
        return []
    }

    /// The `unseatApp` event's rule (`koko unseat`): takes `app` out of
    /// every zone of the variant at `variant` of the workspace shown on
    /// `display`, in its arrangement of the current display configuration
    /// only. No window moves. Anything that names nothing changes nothing.
    mutating func unseat(_ app: BundleID, ofVariant variant: Int, on display: DisplayID) -> [Effect] {
        guard let index = workspaces.firstIndex(where: { $0.id == desk.shown[display] }),
            workspaces[index].variants.indices.contains(variant)
        else { return [] }
        workspaces[index].variants[variant].arrangements[currentConfiguration]?.unseat(app)
        return []
    }

    /// The zones, in layout order, of the variant at `variant` of the
    /// workspace at `index` for the current display configuration: what
    /// `koko seat` counts its zone number in. Empty when that variant has no
    /// layout here; nil when there is no such variant. For the active
    /// variant these are the zones `zones(on:)` frames.
    func variantZones(ofWorkspaceAt index: Int, variant: Int) -> [Zone]? {
        guard workspaces[index].variants.indices.contains(variant) else { return nil }
        return workspaces[index].variants[variant].arrangements[currentConfiguration]?.zoneLayout?.zones ?? []
    }

    /// After a window of `app` takes a free placement by a drop in build mode
    /// on the build display, in the workspace at `index`: when another member
    /// of `app` there sits in a zone of the arrangement in use, the app's
    /// seat becomes that member's zone (the lowest member id's), keeping its
    /// place in the list when it is seated there already; otherwise the app
    /// is unseated. An app the arrangement does not seat stays unseated. A
    /// send, a crossing, a bring-in, a gather, a closed window or a quit app
    /// never comes here: those keep every seat.
    mutating func reseat(_ app: BundleID, ofWorkspaceAt index: Int) {
        let configuration = currentConfiguration
        guard var arrangement = workspaces[index].arrangements[configuration],
            arrangement.seats.values.contains(where: { $0.contains(app) })
        else { return }
        let layout = Set(arrangement.zoneLayout?.zones.map(\.id) ?? [])
        let zone = workspaces[index].members.values.filter { $0.app == app }
            .sorted { $0.id.rawValue < $1.id.rawValue }
            .lazy.compactMap { member -> ZoneID? in
                guard case .zone(let id, _)? = arrangement.placements[member.id], layout.contains(id) else {
                    return nil
                }
                return id
            }
            .first
        if let zone, arrangement.seats[zone]?.contains(app) == true { return }
        arrangement.unseat(app)
        if let zone { arrangement.seats[zone, default: []].append(app) }
        workspaces[index].arrangements[configuration] = arrangement
    }

    /// The zone of the arrangement in use of the workspace at `index` that
    /// seats `app`, when that zone is in its layout.
    func seatedZone(of app: BundleID, inWorkspaceAt index: Int) -> ZoneID? {
        guard let arrangement = workspaces[index].arrangements[currentConfiguration] else { return nil }
        return arrangement.zoneLayout?.zones.first { arrangement.seats[$0.id]?.contains(app) == true }?.id
    }

    /// The index of the workspace a seat sends a new window `candidate` of
    /// `app` that opened on `display` to (daily-workflow-gaps Issue 18): the
    /// first, in `workspaces` order, shown on another display whose
    /// arrangement in use seats `app` and that has no member of `app` yet.
    /// Only in the normal view with no name prompt open, for an app with a
    /// bundle id and no app rule (the rule decides, whatever its number), a
    /// window not left alone, and when the workspace shown on `display` does
    /// not seat `app`. Nil otherwise: the window joins where it opened. A
    /// hidden workspace is never named: only an app rule brings a window
    /// there. The caller checks that the observation is settled and that it
    /// is not a relaunch's.
    func seatingWorkspace(of app: ObservedApp, _ candidate: WindowCandidate, openedOn display: Display) -> Int? {
        let bundleID = app.bundleID
        guard desk.view == .normal, namePrompt == nil, !bundleID.rawValue.isEmpty, !candidate.isLeftAlone,
            !appRules.contains(where: { $0.app == bundleID })
        else { return nil }
        if let opened = workspaces.firstIndex(where: { $0.id == desk.shown[display.id] }),
            seatedZone(of: bundleID, inWorkspaceAt: opened) != nil
        {
            return nil
        }
        return workspaces.indices.first { index in
            let workspace = workspaces[index].id
            return desk.shown.contains { $0.key != display.id && $0.value == workspace }
                && seatedZone(of: bundleID, inWorkspaceAt: index) != nil
                && !workspaces[index].members.values.contains { $0.app == bundleID }
        }
    }

    /// A window that just joined the workspace shown on `display` with a free
    /// placement goes to its app's seat there: its placement becomes that
    /// zone, and a shown window that is not left alone is snapped there
    /// (`snap`), which returns its restore. A left-alone window gets the
    /// placement and no effect. With no seat for its app it keeps its free
    /// placement and gets no effect.
    mutating func seatNewcomer(_ key: WindowKey, on display: Display) -> [Effect] {
        guard let index = workspaces.firstIndex(where: { $0.id == desk.shown[display.id] }),
            let member = workspaces[index].members.values.first(where: { $0.window == key }),
            let zone = seatedZone(of: member.app, inWorkspaceAt: index), let window = windows[key]
        else { return [] }
        guard !window.isLeftAlone, case .shown = window.visibility,
            let target = zones(on: display.id).first(where: { $0.id == zone })
        else {
            workspaces[index].arrangements[currentConfiguration]?.placements[member.id] = .zone(
                id: zone, display: display.id)
            return []
        }
        return snap(key, member: member.id, ofWorkspaceAt: index, to: target, on: display.id, seatsApp: false)
    }

    /// The gather of a variant change into the workspace at `index`, shown on
    /// `display`: for each app its arrangement in use seats, in layout and
    /// seat order, that has no member in this workspace, one window of that
    /// app is taken from a hidden workspace (shown on no display; a gone
    /// display's `returning` one counts): parked, not left alone, the lowest
    /// window key. Never from the workspace another display shows. It moves
    /// here with its member id (`moveMember`), placed in the seat's zone on
    /// `display`, and is snapped there. Nothing is focused. Returns the
    /// gathered windows' restores.
    mutating func gatherSeatedApps(intoWorkspaceAt index: Int, on display: Display) -> [Effect] {
        guard let arrangement = workspaces[index].arrangements[currentConfiguration],
            let layout = arrangement.zoneLayout
        else { return [] }
        let present = Set(workspaces[index].members.values.map(\.app))
        let targets = zones(on: display.id)
        var restores: [Effect] = []
        for zone in layout.zones {
            guard let target = targets.first(where: { $0.id == zone.id }) else { continue }
            for app in arrangement.seats[zone.id] ?? [] where !present.contains(app) {
                let candidates = workspaces.indices.filter { isHidden(workspaces[$0].id) }.flatMap { source in
                    workspaces[source].members.values.compactMap { member -> (WindowKey, Int, MemberID)? in
                        guard member.app == app, let key = member.window, let window = windows[key],
                            !window.isLeftAlone, case .parked = window.visibility
                        else { return nil }
                        return (key, source, member.id)
                    }
                }
                guard let (key, source, member) = candidates.min(by: { $0.0.rawValue < $1.0.rawValue }) else {
                    continue
                }
                moveMember(
                    member, from: source, to: index, placement: .zone(id: zone.id, display: display.id),
                    display: display.id)
                restores += snap(
                    key, member: member, ofWorkspaceAt: index, to: target, on: display.id, seatsApp: false)
            }
        }
        return restores
    }
}
