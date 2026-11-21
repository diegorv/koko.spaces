extension WorkspaceState {
    /// The `switchToNumber` rule: a switch to the workspace numbered
    /// `number`; with no such workspace, the announcement alone (story 53).
    mutating func switchTo(number: Int) -> [Effect] {
        guard let workspace = workspaces.first(where: { $0.number == number }) else {
            return [Self.noWorkspace(number)]
        }
        return switchTo(workspace.id)
    }

    /// The `sendFrontWindow` rule (the spec's "Core rules"). The front window
    /// is the active workspace's most recently focused member; when it is
    /// not a shown window, nothing changes. A number no workspace has is
    /// announced, and the active workspace's own number changes nothing.
    /// Otherwise the member moves to the workspace numbered `number` with a
    /// free placement at its current frame and becomes that workspace's most
    /// recently focused member, as it was the front window. The window is
    /// parked, and the next most recently focused member of the active
    /// workspace is focused. With no shown member left, the desktop is
    /// focused rather than leave the keyboard with the parked window.
    /// The membership is per window, so another window of the same app stays.
    /// During show all nothing is parked (invariant 5) and nothing is
    /// focused: the window stays shown until show all ends.
    mutating func sendFrontWindow(toNumber number: Int) -> [Effect] {
        guard let main = mainDisplay,
            let source = workspaces.firstIndex(where: { $0.id == desk.active }),
            let memberID = workspaces[source].lastFocused,
            let member = workspaces[source].members[memberID],
            let key = member.window, let window = windows[key], !window.isLeftAlone,
            case .shown(let frame) = window.visibility
        else { return [] }
        guard let target = workspaces.firstIndex(where: { $0.number == number }) else {
            return [Self.noWorkspace(number)]
        }
        guard target != source else { return [] }

        workspaces[source].members[memberID] = nil
        for configuration in workspaces[source].arrangements.keys {
            workspaces[source].arrangements[configuration]?.placements[memberID] = nil
        }
        workspaces[source].lastFocused = nil
        workspaces[target].members[memberID] = member
        workspaces[target].lastFocused = memberID
        workspaces[target].arrangements[currentConfiguration, default: Arrangement(zoneLayouts: [:], placements: [:])]
            .placements[memberID] = .free(frame: frame, display: main.id)
        guard desk.view != .showingAll else { return [] }
        windows[key]?.visibility = .parked(lastShown: frame)
        let park = Effect.park(window: key, binding: window.binding, position: parkPosition(of: window, on: main))
        let focus = focusShownMember(ofWorkspaceAt: source, preferring: focusHistory)
        guard focus.isEmpty else { return [park] + focus }
        return [park] + focusDesktop(leaving: window)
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

    /// The focus when the active workspace has no shown member left, after a
    /// send or a switch: the desktop, so the keyboard never stays with a
    /// window just parked. `front` is the window that had focus, when koko
    /// knows it. When it is not Finder's, Finder's next activation is most
    /// likely the one the desktop focus causes, and is marked pending. A
    /// Finder window in front means Finder is already active: no `activated`
    /// follows, and a pending flag would swallow the user's next one.
    mutating func focusDesktop(leaving front: TrackedWindow?) -> [Effect] {
        if let front, front.fingerprint.app != .finder { isFinderActivationPending = true }
        return [.focusDesktop]
    }

    /// "No workspace n", for a digit with no workspace behind it.
    private static func noWorkspace(_ number: Int) -> Effect {
        .announce("No workspace \(number)")
    }
}
