/// Why a send or zone hotkey (`sendFrontWindow`, `putFrontWindowInZone`)
/// returned no effects: the guard of its rule that stopped it, or why
/// `frontWindowCheck(on:)` found no front window. A digit or zone number
/// with nothing behind it is announced instead, so it is no refusal.
package enum FrontWindowRefusal: String, Error, Equatable, Sendable {
    /// Before the first launch, when `handle(_:)` answers no hotkey.
    case notLaunched = "not launched"
    case noMainDisplay = "no main display"
    case noTargetDisplay = "no target display"
    /// A zone hotkey during show all.
    case showingAll = "showing all"
    case displayShowsNothing = "display shows nothing"
    case noFocusedMember = "no focused member"
    /// The workspace's most recently focused member is not one of its members.
    case memberGone = "focused member gone"
    case windowGone = "window not tracked"
    case leftAlone = "window left alone"
    case notShown = "window parked"
    /// During show all, the window with the keyboard is in no workspace.
    case noWorkspace = "window has no workspace"
    /// A send to the workspace the window is in.
    case sameWorkspace = "same workspace"
}

/// What a send or zone rule's guards decided: act on `Plan`, announce
/// that the number has nothing behind it, or stop.
enum FrontWindowStep<Plan> {
    case go(Plan)
    case announce(Effect)
    case refused(FrontWindowRefusal)

    var refusal: FrontWindowRefusal? {
        if case .refused(let refusal) = self { refusal } else { nil }
    }
}

extension WorkspaceState {
    /// For a `sendFrontWindow` or `putFrontWindowInZone` event, why its rule
    /// returns no effects, read from the guards the rule itself runs
    /// (`sendStep(toNumber:)`, `zoneStep(_:)`); nil when it acts or
    /// announces, and for any other event.
    package func frontWindowRefusal(of event: Event) -> FrontWindowRefusal? {
        switch event {
        case .sendFrontWindow(let number):
            guard isLaunched else { return .notLaunched }
            return sendStep(toNumber: number).refusal
        case .putFrontWindowInZone(let number, _):
            guard isLaunched else { return .notLaunched }
            return zoneStep(number).refusal
        default:
            return nil
        }
    }

    /// The front window of the workspace shown on `display`: its most
    /// recently focused member, with that workspace's index, when the
    /// member's window is shown, at `frame`, and not left alone; otherwise
    /// why there is none. A send outside show all, ⌃⌥⌘F-n and the CLI's
    /// `send` and `zone` checks all go through it (`frontWindow(on:)`), so
    /// the rules, the CLI's refusals and the `did nothing` line agree.
    package func frontWindowCheck(on display: DisplayID) -> Result<
        (workspace: Int, member: Member, window: TrackedWindow, frame: Frame), FrontWindowRefusal
    > {
        guard let index = workspaces.firstIndex(where: { $0.id == desk.shown[display] }) else {
            return .failure(.displayShowsNothing)
        }
        guard let memberID = workspaces[index].lastFocused else { return .failure(.noFocusedMember) }
        guard let member = workspaces[index].members[memberID] else { return .failure(.memberGone) }
        guard let window = windows[member.window] else { return .failure(.windowGone) }
        guard !window.isLeftAlone else { return .failure(.leftAlone) }
        guard case .shown(let frame) = window.visibility else { return .failure(.notShown) }
        return .success((index, member, window, frame))
    }

    /// `frontWindowCheck(on:)`'s front window, nil when there is none.
    func frontWindow(on display: DisplayID) -> (
        workspace: Int, member: Member, window: TrackedWindow, frame: Frame
    )? {
        try? frontWindowCheck(on: display).get()
    }

    /// The workspace index and member of the window `key`, when it is
    /// tracked and not left alone: the windows `sendWindow` and
    /// `putWindowInZone` act on (`sendable(_:)`), and a send during show all.
    func sendableCheck(_ key: WindowKey) -> Result<(workspace: Int, member: Member), FrontWindowRefusal> {
        guard let window = windows[key] else { return .failure(.windowGone) }
        guard !window.isLeftAlone else { return .failure(.leftAlone) }
        guard let index = owner(of: key),
            let member = workspaces[index].members.values.first(where: { $0.window == key })
        else { return .failure(.noWorkspace) }
        return .success((index, member))
    }
}
