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

    /// Puts the desk in step with the ruled newcomers, which joined their
    /// rule's workspace as shown on the display they opened on, in
    /// observation order. A newcomer a seat sent to the workspace another
    /// display shows (`seatingWorkspace`) counts as one: its workspace is
    /// shown, so when it decides no display changes workspace, it is
    /// restored into the seat's zone there and takes the keyboard. The last
    /// one not left alone decides: it becomes
    /// its workspace's most recently focused member, and the display T that
    /// shows its workspace, else the workspace's preferred display
    /// (`preferredDisplays`) when connected, else `targetDisplay`, switches
    /// to it (`switchDesk`). The switch re-asserts every display: a newcomer
    /// on the display that shows its workspace stays, one on another display
    /// is restored there, one whose workspace stays hidden parks. When T
    /// showed the workspace already the switch focuses nothing, so the
    /// decider is focused here. With no decider (all left alone) nothing
    /// moves; the comeback rule shows the workspace when one comes back.
    ///
    /// Each ruled newcomer whose app is seated in its workspace goes to that
    /// zone: one that opened on T for the decider's workspace stays in place
    /// through the switch and is then snapped there (`seatNewcomer`); any
    /// other, a left-alone one included, takes the zone placement before the
    /// switch, naming the display that will show its workspace, else its
    /// own, so the switch (or its comeback) restores it into the zone or
    /// parks it.
    ///
    /// Returns the seat restores and the switch's moves, and the focus; nil
    /// focus when no rule switched.
    mutating func followAppRules(_ ruled: [WindowKey]) -> (moves: [Effect], focus: [Effect]?) {
        let decider = ruled.last(where: { windows[$0]?.isLeftAlone == false })
        let owner = decider.flatMap { self.owner(of: $0) }
        let target = owner.flatMap { owner -> DisplayID? in
            let workspace = workspaces[owner].id
            let preferred = workspaces[owner].number.flatMap { preferredDisplays[$0] }
            return desk.shown.first(where: { $0.value == workspace })?.key
                ?? preferred.flatMap({ id in displays.contains { $0.id == id } ? id : nil }) ?? targetDisplay
        }

        var inPlace: [WindowKey] = []
        for key in ruled {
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
        else { return ([], nil) }
        let workspace = workspaces[owner].id
        markFocused(decider)
        let isShownThere = desk.shown[target] == workspace
        let (moves, focus) = switchDesk(to: workspace, on: target)
        let seated = inPlace.flatMap { seatNewcomer($0, on: targetScreen) }
        return (seated + moves, isShownThere ? focusEffect(on: target) : focus)
    }
}
