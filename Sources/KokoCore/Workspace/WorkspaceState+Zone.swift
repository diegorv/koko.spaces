extension WorkspaceState {
    /// The `putFrontWindowInZone` rule: ⌃⌥⌘ and F-n snap the front window to
    /// zone n of the workspace shown on the target display, as a drop on that
    /// zone would. Zone n is the n-th zone of the layout, the number build
    /// mode draws on it. During show all nothing happens. A layout with fewer
    /// than n zones, or none, is announced and nothing changes, whether or
    /// not there is a front window. The front window is the most recently
    /// focused member of that workspace, as for a send and ⌃⌥⌘C; when it is
    /// not a shown window that is not left alone, nothing changes. Otherwise
    /// it is snapped to the zone, joining any windows stacked there, and
    /// focused, so it comes in front of them. Its app is seated there only
    /// with `seats` or while building on that display (`seatsOnSnap`). The
    /// guards run in `zoneStep(_:)`, which also gives the reason for the
    /// `did nothing` line (`frontWindowRefusal(of:)`).
    mutating func putFrontWindowInZone(_ number: Int, seats: Bool = false) -> [Effect] {
        let plan: (display: DisplayID, zone: (id: ZoneID, frame: Frame), key: WindowKey, member: MemberID, index: Int)
        switch zoneStep(number) {
        case .go(let step): plan = step
        case .announce(let line): return [line]
        case .refused: return []
        }
        let restore = snap(
            plan.key, member: plan.member, ofWorkspaceAt: plan.index, to: plan.zone, on: plan.display,
            seatsApp: seats || seatsOnSnap(on: plan.display))
        return restore + focusShownMember(ofWorkspaceAt: plan.index, preferring: [plan.member])
    }

    /// `putFrontWindowInZone`'s guards, in order: the target display, show
    /// all, zone `number` there, then its front window (`frontWindowCheck(on:)`).
    func zoneStep(
        _ number: Int
    ) -> FrontWindowStep<
        (display: DisplayID, zone: (id: ZoneID, frame: Frame), key: WindowKey, member: MemberID, index: Int)
    > {
        guard let display = targetDisplay else { return .refused(.noTargetDisplay) }
        guard desk.view != .showingAll else { return .refused(.showingAll) }
        guard let zone = zone(number, on: display) else { return .announce(Self.noZone(number)) }
        switch frontWindowCheck(on: display) {
        case .failure(let refusal): return .refused(refusal)
        case .success(let front): return .go((display, zone, front.window.key, front.member.id, front.workspace))
        }
    }

    /// The `putWindowInZone` rule, from `koko zone --window`: the window
    /// `key` is snapped to zone n of its own workspace's layout on the
    /// display that shows that workspace (`zoneTarget(of:)`), as ⌃⌥⌘F-n
    /// does (OQ-12); its app is seated there with `seats` (`--seat`) or
    /// while building on that display. Nothing is focused, so a window
    /// joining a stack is not raised. During show all, for a window that is
    /// not tracked or is left alone, and for one whose workspace no display
    /// shows, nothing changes. A layout with fewer than n zones is announced,
    /// as for the hotkey.
    mutating func putWindowInZone(_ key: WindowKey, zone number: Int, seats: Bool = false) -> [Effect] {
        guard let target = zoneTarget(of: key) else { return [] }
        guard let zone = zone(number, on: target.display) else { return [Self.noZone(number)] }
        return snap(
            key, member: target.member, ofWorkspaceAt: target.workspace, to: zone, on: target.display,
            seatsApp: seats || seatsOnSnap(on: target.display))
    }

    /// Whether a snap or a free drop on `display` edits seats: only while
    /// building with `display` as the build display, since build mode is
    /// the seat editor (`.scratch/explicit-seats/spec.md`, owner decisions).
    /// Anywhere else a snap only places the window.
    func seatsOnSnap(on display: DisplayID) -> Bool {
        desk.view == .building && desk.buildDisplay == display
    }

    /// Where `putWindowInZone` snaps the window `key`: its workspace's
    /// index, its member and the display that shows that workspace. Nil
    /// during show all, for a window that is not tracked or is left alone
    /// (`sendable(_:)`), and when no display shows its workspace.
    func zoneTarget(of key: WindowKey) -> (workspace: Int, member: MemberID, display: DisplayID)? {
        guard desk.view != .showingAll, let (index, member) = sendable(key),
            let display = desk.shown.first(where: { $0.value == workspaces[index].id })?.key
        else { return nil }
        return (index, member.id, display)
    }

    /// Zone `number` (1-based, layout order) of the layout on `display`, or
    /// nil when it has fewer zones: the hotkey, `putWindowInZone` and the
    /// CLI's `no_such_zone` all count the same zones.
    func zone(_ number: Int, on display: DisplayID) -> (id: ZoneID, frame: Frame)? {
        let zones = zones(on: display)
        // `number >= 1` first: the socket decodes any Int, and `Int.min - 1` traps.
        guard number >= 1, zones.indices.contains(number - 1) else { return nil }
        return zones[number - 1]
    }

    /// "No zone n", for a zone number past the layout.
    private static func noZone(_ number: Int) -> Effect {
        .announce("No zone \(number)")
    }

    /// Snaps the window `key`, member `member` of the workspace at `index`,
    /// to `zone` of `display`'s layout: its placement for the current display
    /// configuration becomes that zone, naming `display`, and it is shown and
    /// restored at its `zoneFrame` there, which in an accordion zone is its
    /// place in the stack it joins. A drop on a zone and ⌃⌥⌘F-n both snap
    /// here, and `seatsApp` seats the member's app in the zone (`seatApp`);
    /// a window that goes to its app's seat already keeps the seat as it is.
    mutating func snap(
        _ key: WindowKey, member: MemberID, ofWorkspaceAt index: Int, to zone: (id: ZoneID, frame: Frame),
        on display: DisplayID, seatsApp: Bool
    ) -> [Effect] {
        guard let binding = windows[key]?.binding else { return [] }
        workspaces[index].arrangements[currentConfiguration]?.placements[member] = .zone(id: zone.id, display: display)
        if seatsApp, let app = workspaces[index].members[member]?.app {
            seatApp(app, in: zone.id, ofWorkspaceAt: index)
        }
        let frame =
            workspaces[index].arrangements[currentConfiguration]?.zoneLayout?.zones.first { $0.id == zone.id }
            .flatMap { placed in
                displays.first { $0.id == display }.map {
                    zoneFrame(of: key, in: placed, of: workspaces[index], on: $0)
                }
            } ?? zone.frame
        windows[key]?.visibility = .shown(frame: frame)
        return [.restore(window: key, binding: binding, frame: frame)]
    }
}
