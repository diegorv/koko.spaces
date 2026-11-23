extension WorkspaceState {
    /// The `switchToNumber` rule: a switch of `display` to the workspace
    /// numbered `number`; with no such workspace, the announcement alone
    /// (story 53), even with no display to switch (nil).
    mutating func switchTo(number: Int, on display: DisplayID?) -> [Effect] {
        guard let workspace = workspaces.first(where: { $0.number == number }) else {
            return [Self.noWorkspace(number)]
        }
        guard let display else { return [] }
        return switchTo(workspace.id, on: display)
    }

    /// The `sendFrontWindow` rule (the spec's "Core rules"). The front window
    /// is the most recently focused member of the workspace shown on the
    /// target display (`targetDisplay`); when it is not a shown window,
    /// nothing changes. A number no workspace has is announced, and the
    /// source workspace's own number changes nothing.
    /// Otherwise the member moves to the workspace numbered `number` and
    /// becomes that workspace's most recently focused member, as it was the
    /// front window. To a hidden workspace it takes a free placement at its
    /// frame on its own display and is parked at that display's corner. To
    /// the workspace shown on another display it is restored there, at its
    /// frame mapped into that display (`frame(_:mappedOnto:)`), with a free
    /// placement there, and stays shown. When the target workspace seats the
    /// window's app, the placement is that zone instead, and a restore on
    /// another display puts it at its `zoneFrame` there; a parked one is
    /// restored to the zone by the next switch. The app's seat in the source
    /// goes when this was its last window in a zone there (`moveMember`).
    /// Then the next most recently focused member of the source workspace is
    /// focused; with no shown member left, koko is activated rather than
    /// leave the keyboard with the window sent away. The focused display
    /// stays the source display (owner question 5).
    /// The membership is per window, so another window of the same app stays.
    /// During show all nothing is parked (invariant 5) and nothing is
    /// focused: a window sent to a hidden workspace stays shown until show
    /// all ends, and one sent to another display is still restored there.
    mutating func sendFrontWindow(toNumber number: Int) -> [Effect] {
        guard let main = mainDisplay, let sourceDisplay = targetDisplay, let front = frontWindow(on: sourceDisplay)
        else { return [] }
        let (source, member, window, frame) = (front.workspace, front.member, front.window, front.frame)
        let (memberID, key) = (member.id, window.key)
        guard let target = workspaces.firstIndex(where: { $0.number == number }) else {
            return [Self.noWorkspace(number)]
        }
        guard target != source else { return [] }

        let shownOn = displays.first { desk.shown[$0.id] == workspaces[target].id }
        var placed = shownOn.map { self.frame(frame, mappedOnto: $0) } ?? frame
        let display = shownOn?.id ?? window.display
        let placement =
            seatedZone(of: member.app, inWorkspaceAt: target).map { Placement.zone(id: $0, display: display) }
            ?? .free(frame: placed, display: display)
        moveMember(memberID, from: source, to: target, placement: placement, display: display)
        if let shownOn, case .zone = placement,
            let zoned = self.frame(of: placement, window: key, in: workspaces[target], on: shownOn)
        {
            placed = zoned
        }
        workspaces[target].lastFocused = memberID
        let move: Effect
        if shownOn != nil {
            windows[key]?.visibility = .shown(frame: placed)
            move = .restore(window: key, binding: window.binding, frame: placed)
            guard desk.view != .showingAll else { return [move] }
        } else {
            guard desk.view != .showingAll else { return [] }
            windows[key]?.visibility = .parked(lastShown: frame)
            move = .park(
                window: key, binding: window.binding,
                position: parkPosition(of: window, on: parkingDisplay(of: window, main: main)))
        }
        let focus = focusShownMember(ofWorkspaceAt: source, preferring: focusHistory)
        guard focus.isEmpty else { return [move] + focus }
        return [move, .activateKoko]
    }

    /// The front window of the workspace shown on `display`: its most
    /// recently focused member, with that workspace's index, when the
    /// member's window is shown, at `frame`, and not left alone; nil
    /// otherwise. A send, ⌃⌥⌘F-n and the CLI's `send` and `zone` checks all
    /// go through it, so the rules and the CLI's refusals agree.
    func frontWindow(on display: DisplayID) -> (
        workspace: Int, member: Member, window: TrackedWindow, frame: Frame
    )? {
        guard let index = workspaces.firstIndex(where: { $0.id == desk.shown[display] }),
            let memberID = workspaces[index].lastFocused, let member = workspaces[index].members[memberID],
            let key = member.window, let window = windows[key], !window.isLeftAlone,
            case .shown(let frame) = window.visibility
        else { return nil }
        return (index, member, window, frame)
    }

    /// Focuses the workspace's shown member (not left alone) that comes first
    /// in `preferred`, which becomes its most recently focused member and the
    /// head of the focus history. With none of them shown, the shown member
    /// with the lowest window key is taken, so focus never stays on a parked
    /// window (story 60). With no shown member, nothing is focused.
    mutating func focusShownMember(ofWorkspaceAt index: Int, preferring preferred: [MemberID]) -> [Effect] {
        var shown: [MemberID: TrackedWindow] = [:]
        for member in workspaces[index].members.values {
            guard let key = member.window, let window = windows[key], !window.isLeftAlone,
                case .shown = window.visibility
            else { continue }
            shown[member.id] = window
        }
        guard
            let next = preferred.first(where: { shown[$0] != nil })
                ?? shown.min(by: { $0.value.key.rawValue < $1.value.key.rawValue })?.key,
            let window = shown[next]
        else { return [] }
        workspaces[index].lastFocused = next
        focusHistory.removeAll { $0 == next }
        focusHistory.insert(next, at: 0)
        return [.focus(window: window.key, binding: window.binding)]
    }

    /// "No workspace n", for a digit with no workspace behind it.
    private static func noWorkspace(_ number: Int) -> Effect {
        .announce("No workspace \(number)")
    }
}
