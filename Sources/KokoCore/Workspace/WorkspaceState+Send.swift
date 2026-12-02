extension WorkspaceState {
    /// The `switchToNumber` rule for a switch that names `display`: a switch
    /// of `display` to the workspace numbered `number`; with no such
    /// workspace, the announcement alone (story 53).
    mutating func switchTo(number: Int, on display: DisplayID) -> [Effect] {
        guard let workspace = workspaces.first(where: { $0.number == number }) else {
            return [Self.noWorkspace(number)]
        }
        return switchTo(workspace.id, on: display)
    }

    /// The `switchToNumber` rule for a switch that names no display, a
    /// pill's or a number hotkey's: the workspace numbered `number` on its own display
    /// (`switchToOwnDisplay(_:)`); with no such workspace, the announcement
    /// alone, even with no display to switch.
    mutating func switchToOwnDisplay(number: Int) -> [Effect] {
        guard let workspace = workspaces.first(where: { $0.number == number }) else {
            return [Self.noWorkspace(number)]
        }
        return switchToOwnDisplay(workspace)
    }

    /// The `sendFrontWindow` rule (the spec's "Core rules"). The front window
    /// is the most recently focused member of the workspace shown on the
    /// target display (`targetDisplay`); when it is not a shown window,
    /// nothing changes. A number no workspace has is announced, and the
    /// source workspace's own number changes nothing.
    /// Otherwise the member moves to the workspace numbered `number`
    /// (`move(_:member:from:to:)`) and becomes that workspace's most
    /// recently focused member, as it was the front window. Then the next
    /// most recently focused member of the source workspace is focused; with
    /// no shown member left, koko is activated rather than leave the
    /// keyboard with the window sent away. The focused display stays the
    /// source display (owner question 5). During show all the window sent
    /// is the one with the keyboard instead (`sendKeyboardWindowDuringShowAll`).
    mutating func sendFrontWindow(toNumber number: Int) -> [Effect] {
        guard mainDisplay != nil else { return [] }
        if desk.view == .showingAll { return sendKeyboardWindowDuringShowAll(toNumber: number) }
        guard let sourceDisplay = targetDisplay, let front = frontWindow(on: sourceDisplay) else { return [] }
        let (source, member) = (front.workspace, front.member)
        guard let target = workspaces.firstIndex(where: { $0.number == number }) else {
            return [Self.noWorkspace(number)]
        }
        guard target != source else { return [] }

        let move = move(front.window.key, member: member, from: source, to: target)
        workspaces[target].lastFocused = member.id
        let focus = focusShownMember(ofWorkspaceAt: source, preferring: focusHistory)
        guard focus.isEmpty else { return move + focus }
        return move + [.activateKoko]
    }

    /// `sendFrontWindow` during show all (modes-and-show-all owner decision
    /// 5): every window is shown then, so an activation never switches and
    /// the shown workspace's most recently focused member is not the window
    /// just clicked. The window sent is the focused window, the tracked one
    /// with the keyboard, of any workspace and on any display. With the
    /// keyboard on a window koko does not track (koko's own, a dialog, an
    /// ignored app) nothing changes and the HUD says so. A left-alone
    /// focused window, a number no workspace has and the window's own
    /// workspace act as for the front window, and keep show all. Otherwise
    /// the window moves as a send moves the front window, then show all
    /// ends as ⌃⌥⌘0 ends it, with every display re-asserted, so a window
    /// sent to a hidden workspace is parked; the keyboard goes to the member
    /// of the target display's workspace first in the focus history, else
    /// to koko, never to a window just parked.
    private mutating func sendKeyboardWindowDuringShowAll(toNumber number: Int) -> [Effect] {
        guard let key = focusedWindow, windows[key] != nil else { return [Self.noKeyboardWindow] }
        guard let (source, member) = sendable(key), isShown(key) else { return [] }
        guard let target = workspaces.firstIndex(where: { $0.number == number }) else {
            return [Self.noWorkspace(number)]
        }
        guard target != source else { return [] }

        let move = move(key, member: member, from: source, to: target)
        workspaces[target].lastFocused = member.id
        desk.view = .normal
        let reassert = reassertEveryDisplay()
        guard let display = targetDisplay, let shown = workspaces.firstIndex(where: { $0.id == desk.shown[display] })
        else { return move + reassert }
        let focus = focusShownMember(ofWorkspaceAt: shown, preferring: focusHistory)
        return move + reassert + (focus.isEmpty ? [.activateKoko] : focus)
    }

    /// The `sendWindow` rule, from `koko send --window`: the window `key`,
    /// shown or parked, moves to `workspace` as a send moves the front
    /// window (`move(_:member:from:to:)`), with no focus step: nothing is
    /// focused, no workspace's most recently focused member is set, and the
    /// focus history and focused display stay as they are, so the caller
    /// keeps the keyboard, even when it sent its own window away. A window
    /// that is not tracked or is left alone, an unknown workspace and the
    /// window's own workspace change nothing.
    mutating func sendWindow(_ key: WindowKey, to workspace: WorkspaceID) -> [Effect] {
        guard let (source, member) = sendable(key), let target = workspaces.firstIndex(where: { $0.id == workspace }),
            target != source
        else { return [] }
        return move(key, member: member, from: source, to: target)
    }

    /// The workspace index and member of the window `key`, when it is
    /// tracked and not left alone: the windows `sendWindow` and
    /// `putWindowInZone` act on. The CLI's refusals check the same.
    func sendable(_ key: WindowKey) -> (workspace: Int, member: Member)? {
        guard let window = windows[key], !window.isLeftAlone, let index = owner(of: key),
            let member = workspaces[index].members.values.first(where: { $0.window == key })
        else { return nil }
        return (index, member)
    }

    /// The display that shows the window `key` once `sendWindow` moved it to
    /// the workspace at `target`: the display that shows that workspace, the
    /// window's own display during show all, when it stays shown, and nil
    /// when it ends up parked.
    func displayAfterSend(of key: WindowKey, toWorkspaceAt target: Int) -> DisplayID? {
        if let shownOn = desk.shown.first(where: { $0.value == workspaces[target].id })?.key { return shownOn }
        return desk.view == .showingAll ? windows[key]?.display : nil
    }

    /// Moves `member`, whose window is `key`, from the workspace at `source`
    /// to the one at `target`, as a send does, and returns the window's one
    /// move, if any. The window's frame is its shown frame, or its last
    /// shown frame when parked. To a hidden workspace it takes a free
    /// placement at that frame on its own display; a shown window is parked
    /// at that display's corner, and a parked one stays parked with no
    /// effect. To the workspace a display shows it is restored there, at its
    /// frame mapped into that display (`frame(_:mappedOnto:)`), with a free
    /// placement there, and it takes that display as its own (ADR-0010).
    /// When that display is not the window's own (`TrackedWindow.display`
    /// before the move), it announces "<app> moved to <display name>" after
    /// the restore (explicit-cli owner decision on default 8), the display
    /// named by `Display.name`, else its key. When the target workspace
    /// seats the window's app, the placement is that zone instead, and a
    /// restore puts it at its `zoneFrame` there; a parked one is restored to
    /// the zone by the next switch. Such a send also announces "<app> went
    /// to zone <n> (seat) of <workspace name>" after those (explicit-seats
    /// owner decision 5), n counted as `zone(_:on:)` counts. Both name the
    /// app by its bundle id, since the state keeps no app name. No seat
    /// changes (`moveMember`). The
    /// membership is per window, so another window of the same app stays.
    /// During show all nothing is parked (invariant 5): a window sent to a
    /// hidden workspace stays shown until show all ends, and one sent to a
    /// shown workspace is still restored there. It focuses nothing.
    private mutating func move(_ key: WindowKey, member: Member, from source: Int, to target: Int) -> [Effect] {
        guard let main = mainDisplay, let window = windows[key] else { return [] }
        let (frame, isShown) =
            switch window.visibility {
            case .shown(let frame): (frame, true)
            case .parked(let lastShown): (lastShown, false)
            }
        let shownOn = displays.first { desk.shown[$0.id] == workspaces[target].id }
        var placed = shownOn.map { self.frame(frame, mappedOnto: $0) } ?? frame
        let display = shownOn?.id ?? window.display
        let seat = seatedZone(of: member.app, inWorkspaceAt: target)
        let placement = seat.map { Placement.zone(id: $0, display: display) } ?? .free(frame: placed, display: display)
        let seatLine: [Effect] =
            seat.flatMap { zone in
                workspaces[target].arrangements[currentConfiguration]?.zoneLayout?.zones.firstIndex { $0.id == zone }
            }
            .map { [.announce("\(member.app.rawValue) went to zone \($0 + 1) (seat) of \(workspaces[target].name)")] }
            ?? []
        moveMember(member.id, from: source, to: target, placement: placement, display: display)
        if let shownOn, case .zone = placement,
            let zoned = self.frame(of: placement, window: key, in: workspaces[target], on: shownOn)
        {
            placed = zoned
        }
        if let shownOn {
            windows[key]?.visibility = .shown(frame: placed)
            let movedLine: [Effect] =
                shownOn.id == window.display
                ? [] : [.announce("\(member.app.rawValue) moved to \(shownOn.name ?? shownOn.id.key)")]
            return [.restore(window: key, binding: window.binding, frame: placed)] + movedLine + seatLine
        }
        guard desk.view != .showingAll, isShown else { return seatLine }
        windows[key]?.visibility = .parked(lastShown: frame)
        return [
            .park(
                window: key, binding: window.binding,
                position: parkPosition(of: window, on: parkingDisplay(of: window, main: main)))
        ] + seatLine
    }

    /// The front window of the workspace shown on `display`: its most
    /// recently focused member, with that workspace's index, when the
    /// member's window is shown, at `frame`, and not left alone; nil
    /// otherwise. A send outside show all, ⌃⌥⌘F-n and the CLI's `send` and
    /// `zone` checks all go through it, so the rules and the CLI's refusals
    /// agree.
    func frontWindow(on display: DisplayID) -> (
        workspace: Int, member: Member, window: TrackedWindow, frame: Frame
    )? {
        guard let index = workspaces.firstIndex(where: { $0.id == desk.shown[display] }),
            let memberID = workspaces[index].lastFocused, let member = workspaces[index].members[memberID],
            let window = windows[member.window], !window.isLeftAlone,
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
            guard let window = windows[member.window], !window.isLeftAlone,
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

    /// The HUD line of a send during show all with the keyboard on a window
    /// koko does not track.
    private static let noKeyboardWindow = Effect.announce("No koko window has the keyboard")
}
