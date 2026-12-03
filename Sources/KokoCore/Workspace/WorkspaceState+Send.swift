extension WorkspaceState {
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
    /// is the one with the keyboard instead, and the send ends show all
    /// (`endShowAllAfterSend()`).
    /// The guards run in `sendStep(toNumber:)`, which also gives the reason
    /// for the `did nothing` line (`frontWindowRefusal(of:)`).
    mutating func sendFrontWindow(toNumber number: Int) -> [Effect] {
        let send: (key: WindowKey, member: Member, source: Int, target: Int)
        switch sendStep(toNumber: number) {
        case .go(let plan): send = plan
        case .announce(let line): return [line]
        case .refused: return []
        }
        let move = move(send.key, member: send.member, from: send.source, to: send.target)
        workspaces[send.target].lastFocused = send.member.id
        if desk.view == .showingAll { return move + endShowAllAfterSend() }
        let focus = focusShownMember(ofWorkspaceAt: send.source, preferring: focusHistory)
        guard focus.isEmpty else { return move + focus }
        return move + [.activateKoko]
    }

    /// `sendFrontWindow`'s guards, in order: the window it sends, its
    /// workspace and the workspace numbered `number`, or why it stops.
    /// During show all (modes-and-show-all owner decision 5) every window is
    /// shown, so an activation never switches and the shown workspace's most
    /// recently focused member is not the window just clicked: the window
    /// sent is the focused window, the tracked one with the keyboard, of any
    /// workspace and on any display. With the keyboard on a window koko does
    /// not track (koko's own, a dialog, an ignored app) the HUD says so. A
    /// left-alone focused window, a number no workspace has and the window's
    /// own workspace act as for the front window, and keep show all.
    func sendStep(toNumber number: Int) -> FrontWindowStep<(key: WindowKey, member: Member, source: Int, target: Int)> {
        guard mainDisplay != nil else { return .refused(.noMainDisplay) }
        let window: (key: WindowKey, member: Member, source: Int)
        if desk.view == .showingAll {
            guard let key = focusedWindow, windows[key] != nil else { return .announce(Self.noKeyboardWindow) }
            switch sendableCheck(key) {
            case .failure(let refusal): return .refused(refusal)
            case .success(let sendable): window = (key, sendable.member, sendable.workspace)
            }
            guard isShown(key) else { return .refused(.notShown) }
        } else {
            guard let sourceDisplay = targetDisplay else { return .refused(.noTargetDisplay) }
            switch frontWindowCheck(on: sourceDisplay) {
            case .failure(let refusal): return .refused(refusal)
            case .success(let front): window = (front.window.key, front.member, front.workspace)
            }
        }
        guard let target = workspaces.firstIndex(where: { $0.number == number }) else {
            return .announce(Self.noWorkspace(number))
        }
        guard target != window.source else { return .refused(.sameWorkspace) }
        return .go((window.key, window.member, window.source, target))
    }

    /// The end of a send during show all: show all ends as ⌃⌥⌘0 ends it,
    /// with every display re-asserted, so a window sent to a hidden
    /// workspace is parked; the keyboard goes to the member of the target
    /// display's workspace first in the focus history, else to koko, never
    /// to a window just parked.
    private mutating func endShowAllAfterSend() -> [Effect] {
        desk.view = .normal
        let reassert = reassertEveryDisplay()
        guard let display = targetDisplay, let shown = workspaces.firstIndex(where: { $0.id == desk.shown[display] })
        else { return reassert }
        let focus = focusShownMember(ofWorkspaceAt: shown, preferring: focusHistory)
        return reassert + (focus.isEmpty ? [.activateKoko] : focus)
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
    /// `putWindowInZone` act on (`sendableCheck(_:)`). The CLI's refusals
    /// check the same.
    func sendable(_ key: WindowKey) -> (workspace: Int, member: Member)? {
        try? sendableCheck(key).get()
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

    /// "No workspace n", for a digit with no workspace behind it (story 53).
    static func noWorkspace(_ number: Int) -> Effect {
        .announce("No workspace \(number)")
    }

    /// The HUD line of a send during show all with the keyboard on a window
    /// koko does not track.
    private static let noKeyboardWindow = Effect.announce("No koko window has the keyboard")
}
