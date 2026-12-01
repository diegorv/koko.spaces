extension WorkspaceState {
    /// A window that filled a waiting place, as the match took its pair.
    struct Fill {
        /// The window's index among the observation's newcomers.
        let newcomer: Int
        /// The window's new key.
        let window: WindowKey
        /// The place's workspace, which the window joined.
        let workspace: WorkspaceID
        /// The app's name as the observation gives it, else its bundle id.
        let app: String
    }

    /// Starts the restore bursts of a relaunch at the launch observation's
    /// time, one per process whose app answers in it. A process with a
    /// window record re-matched by live binding (`reMatched`, by pid) gets
    /// none, and that is recorded whether or not it answers: koko knew it
    /// before the relaunch. A process that does not answer gets nothing.
    mutating func startRestoreBursts(at observation: Observation, reMatched: Set<Int32>) {
        for app in observation.apps {
            let process = RestoreBursts.Key(pid: app.pid, processStart: app.processStart)
            if reMatched.contains(app.pid) {
                restoreBursts.none.insert(process)
            } else if case .answered = app.answer {
                restoreBursts.startedAt[process] = observation.time
            }
        }
    }

    /// The fill (`.scratch/apps-come-back/spec.md`, "The fill gate", "The
    /// match", "Where a filled window goes"): `newcomers` fill the waiting
    /// places of their apps. Nothing fills outside the normal view or while
    /// the name prompt is open. A newcomer is a candidate when its app has a
    /// bundle id, it is not left alone and its process is inside its restore
    /// burst; a place, when it is waiting, not provisional, and still valid
    /// at the observation's time. A pair is a candidate and a place of its
    /// app whose process differs from the window's (`isOtherProcess`).
    ///
    /// Pairs are taken greedily, best first, ordered by these keys in turn
    /// (`MatchKey`): the window's frame within
    /// `WaitingPlaceSettings.frameTolerance` of the place's last shown frame
    /// (each of x, y, width and height), its width and height within it, a
    /// non-empty title equal to the place's, the lower member id, then
    /// observation order. A pair whose window or place is
    /// taken is skipped. In the order taken, each window joins the place's
    /// workspace on the display it opened on, with the place's member id and
    /// a new window key (`joinWorkspace(at:on:_:of:reusing:)`), gets back
    /// the placements the workspace remembers for it (`Workspace.recall`),
    /// and the place goes (`removePlace`). Nothing moves here: the caller
    /// places the filled windows. Returns the fills in the order taken.
    mutating func fillPlaces(from newcomers: [Newcomer], of observation: Observation) -> [Fill] {
        guard desk.view == .normal, namePrompt == nil else { return [] }
        let tolerance = waitingPlaceSettings.frameTolerance
        let places = waitingPlaces.filter { place in
            guard !place.isProvisional, let end = placeClock.validUntil[place.member] else { return false }
            return end > observation.time
        }
        var pairs: [(key: MatchKey, newcomer: Int, place: WaitingPlace)] = []
        for (index, newcomer) in newcomers.enumerated() {
            let app = newcomer.app
            let candidate = newcomer.candidate
            guard !app.bundleID.rawValue.isEmpty, !candidate.isLeftAlone,
                restoreBursts.hasStarted(RestoreBursts.Key(pid: app.pid, processStart: app.processStart))
            else { continue }
            for place in places
            where place.bundleID == app.bundleID
                && Self.isOtherProcess(pid: app.pid, processStart: app.processStart, than: place)
            {
                pairs.append((MatchKey(candidate, place, tolerance: tolerance), index, place))
            }
        }
        pairs.sort { ($0.key, $0.newcomer) < ($1.key, $1.newcomer) }

        var takenWindows: Set<Int> = []
        var takenPlaces: Set<MemberID> = []
        var fills: [Fill] = []
        for pair in pairs where !takenWindows.contains(pair.newcomer) && !takenPlaces.contains(pair.place.member) {
            guard let index = workspaces.firstIndex(where: { $0.id == pair.place.workspace }) else { continue }
            takenWindows.insert(pair.newcomer)
            takenPlaces.insert(pair.place.member)
            let newcomer = newcomers[pair.newcomer]
            let key = joinWorkspace(
                at: index, on: newcomer.display, newcomer.candidate, of: newcomer.app, reusing: pair.place.member)
            workspaces[index].recall(pair.place.member)
            removePlace(pair.place.member)
            fills.append(
                Fill(
                    newcomer: pair.newcomer, window: key, workspace: pair.place.workspace,
                    app: newcomer.app.name ?? newcomer.app.bundleID.rawValue))
        }
        return fills
    }

    /// The HUD line of `fills`, in their order: `<app> → <workspace name>`,
    /// with ` (hidden)` when no display shows that workspace, identical
    /// entries once, joined by ", ". Nil when nothing filled.
    func fillLine(_ fills: [Fill]) -> String? {
        var entries: [String] = []
        for fill in fills {
            guard let workspace = workspaces.first(where: { $0.id == fill.workspace }) else { continue }
            let entry = "\(fill.app) → \(workspace.name)\(isHidden(workspace.id) ? " (hidden)" : "")"
            if !entries.contains(entry) { entries.append(entry) }
        }
        return entries.isEmpty ? nil : entries.joined(separator: ", ")
    }

    /// Whether the process `pid` started at `processStart` is not the one
    /// that owned `place`'s window: the pids differ, or the starts differ by
    /// more than `processStartTolerance`, since pids repeat across boots.
    static func isOtherProcess(pid: Int32, processStart: Double, than place: WaitingPlace) -> Bool {
        pid != place.pid || abs(processStart - place.processStart) > processStartTolerance
    }

    /// How well a candidate matches a place, compared key by key, lower
    /// first: whether its frame misses the place's, whether its size does,
    /// whether its title does, then the place's member id.
    private struct MatchKey: Comparable {
        let missesFrame: Int
        let missesSize: Int
        let missesTitle: Int
        let member: Int

        init(_ candidate: WindowCandidate, _ place: WaitingPlace, tolerance: Double) {
            let frame = candidate.frame
            let isSize =
                abs(frame.width - place.frame.width) <= tolerance
                && abs(frame.height - place.frame.height) <= tolerance
            let isFrame =
                isSize && abs(frame.x - place.frame.x) <= tolerance && abs(frame.y - place.frame.y) <= tolerance
            let isTitle = candidate.title.map { !$0.isEmpty && $0 == place.title } ?? false
            missesFrame = isFrame ? 0 : 1
            missesSize = isSize ? 0 : 1
            missesTitle = isTitle ? 0 : 1
            member = place.member.rawValue
        }

        static func < (lhs: MatchKey, rhs: MatchKey) -> Bool {
            (lhs.missesFrame, lhs.missesSize, lhs.missesTitle, lhs.member)
                < (rhs.missesFrame, rhs.missesSize, rhs.missesTitle, rhs.member)
        }
    }
}
