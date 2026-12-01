extension WorkspaceState {
    /// The index of the workspace an app rule sends a new window of `app`
    /// that opened on `display` to: in the normal view with no name prompt
    /// open, when `app` has a bundle id and a rule (`appRules`), a workspace
    /// has the rule's number and `display` does not show it. Nil otherwise:
    /// the window joins where it opened. The caller checks that the
    /// observation is settled.
    func ruledWorkspace(of app: ObservedApp, openedOn display: Display) -> Int? {
        guard desk.view == .normal, namePrompt == nil, !app.bundleID.rawValue.isEmpty,
            let rule = appRules.first(where: { $0.app == app.bundleID }),
            let index = workspaces.firstIndex(where: { $0.number == rule.workspace }),
            workspaces[index].id != desk.shown[display.id]
        else { return nil }
        return index
    }

    /// The app rules a save of an arrangement writes
    /// (`.scratch/arrangement-app-rules/spec.md`, amended by
    /// settings-ux-redesign Issue 02): `current`, the settings' list
    /// (`appRules` can lag behind it), merged with the rules the desk gives.
    /// The desk gives one per app with a bundle id whose windows, left-alone
    /// and parked ones included, and places, waiting and provisional
    /// (ADR-0015), are all in one numbered workspace, naming its number. A
    /// place alone gives no rule: the app needs a window. A ruled app's rule
    /// is updated in place, keeping its `switch`; a new one is appended with
    /// `switch` false, the new ones sorted by workspace number, then bundle
    /// id, since `members` has no order. Every other rule (an app with no
    /// window, in two workspaces or in an unnumbered one) is kept as it is,
    /// so merging into `[]` gives exactly the desk's rules.
    package func appRulesFromDesk(mergedInto current: [AppRule]) -> [AppRule] {
        var numbers: [BundleID: Set<Int?>] = [:]
        for workspace in workspaces {
            for member in workspace.members.values where !member.app.rawValue.isEmpty {
                guard let key = member.window, windows[key] != nil else { continue }
                numbers[member.app, default: []].insert(workspace.number)
            }
        }
        for place in waitingPlaces where numbers[place.bundleID] != nil {
            numbers[place.bundleID]?.insert(workspaces.first { $0.id == place.workspace }?.number)
        }
        let desk = numbers.compactMap { app, numbers -> (app: BundleID, number: Int)? in
            guard numbers.count == 1, let number = numbers.first ?? nil else { return nil }
            return (app, number)
        }
        return desk.sorted { ($0.number, $0.app.rawValue) < ($1.number, $1.app.rawValue) }.reduce(current) {
            AppRule.rules($0, setting: $1.app, to: $1.number)
        }
    }

    /// Puts the desk in step with the ruled newcomers, which joined their
    /// rule's workspace as shown on the display they opened on, in
    /// observation order. A rule without `switch` (crossings-and-rules
    /// owner decision 4) switches no display and focuses nothing: the
    /// re-assert of every display (`reassertEveryDisplay`) restores its
    /// newcomer onto the display that shows its workspace, or parks it when
    /// its workspace is hidden.
    ///
    /// Among the newcomers of `switch` rules, the last one not left alone
    /// decides: it becomes its workspace's most recently focused member, and
    /// the display T that shows its workspace, else the workspace's
    /// preferred display (`preferredDisplays`) when connected, else
    /// `targetDisplay`, switches to it (`switchDesk`). That switch re-asserts
    /// every display for every newcomer: one on the display that shows its
    /// workspace stays, one on another display is restored there, one whose
    /// workspace stays hidden parks. When T showed the workspace already the
    /// switch focuses nothing, so the decider is focused here.
    ///
    /// A left-alone newcomer is neither moved nor announced; the comeback
    /// rule shows its workspace when it comes back.
    ///
    /// Each ruled newcomer whose app is seated in its workspace goes to that
    /// zone: one that opened on T for the decider's workspace stays in place
    /// through the switch and is then snapped there (`seatNewcomer`); any
    /// other, a left-alone one included, takes the zone placement before the
    /// re-assert, naming the display that will show its workspace, else its
    /// own, so the re-assert (or its comeback) restores it into the zone or
    /// parks it.
    ///
    /// Each newcomer of a rule without `switch` that is not left alone is
    /// then announced, "<app> opened in <workspace name>", with " (hidden)"
    /// when no display shows that workspace; an app with no name is named
    /// by its bundle id.
    ///
    /// Returns the seat restores, the re-assert's moves and the announces,
    /// and the focus; nil focus when no rule switched.
    mutating func followAppRules(_ ruled: [(window: WindowKey, app: ObservedApp)]) -> (
        moves: [Effect], focus: [Effect]?
    ) {
        let joined = ruled.filter { windows[$0.window]?.isLeftAlone == false }
        let rules = appRules
        let switches = { (app: ObservedApp) in rules.first { $0.app == app.bundleID }?.switch == true }
        let quiet = joined.filter { !switches($0.app) }
        let decider = joined.last(where: { switches($0.app) })?.window
        let owner = decider.flatMap { self.owner(of: $0) }
        let target = owner.flatMap { owner -> DisplayID? in
            let workspace = workspaces[owner].id
            let preferred = workspaces[owner].number.flatMap { preferredDisplays[$0] }
            return desk.shown.first(where: { $0.value == workspace })?.key
                ?? preferred.flatMap({ id in displays.contains { $0.id == id } ? id : nil }) ?? targetDisplay
        }

        var inPlace: [WindowKey] = []
        for key in ruled.map(\.window) {
            guard let index = self.owner(of: key), let own = windows[key]?.display else { continue }
            if index == owner, own == target {
                inPlace.append(key)
                continue
            }
            guard let member = workspaces[index].members.values.first(where: { $0.window == key }),
                let zone = seatedZone(of: member.app, inWorkspaceAt: index)
            else { continue }
            let shownOn =
                index == owner
                ? target : desk.shown.first { $0.key != target && $0.value == workspaces[index].id }?.key
            workspaces[index].arrangements[currentConfiguration]?.placements[member.id] = .zone(
                id: zone, display: shownOn ?? own)
        }

        guard let decider, let owner, let target, let targetScreen = displays.first(where: { $0.id == target })
        else { return (quiet.isEmpty ? [] : reassertEveryDisplay() + announce(quiet), nil) }
        let workspace = workspaces[owner].id
        markFocused(decider)
        let isShownThere = desk.shown[target] == workspace
        let (moves, focus) = switchDesk(to: workspace, on: target)
        let seated = inPlace.flatMap { seatNewcomer($0, on: targetScreen) }
        return (seated + moves + announce(quiet), isShownThere ? focusEffect(on: target) : focus)
    }

    /// "<app> opened in <workspace name>" for each ruled newcomer, with
    /// " (hidden)" when no display shows its workspace.
    private func announce(_ ruled: [(window: WindowKey, app: ObservedApp)]) -> [Effect] {
        ruled.compactMap { newcomer in
            guard let index = owner(of: newcomer.window) else { return nil }
            let hidden = isHidden(workspaces[index].id) ? " (hidden)" : ""
            return .announce(
                "\(newcomer.app.name ?? newcomer.app.bundleID.rawValue) opened in \(workspaces[index].name)\(hidden)")
        }
    }
}
