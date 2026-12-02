extension WorkspaceState {
    /// A window that filled a waiting place, as the match took its pair.
    struct Fill {
        /// The window's index among the observation's newcomers; nil for a
        /// stray and for a window the extended give-back moved
        /// (`moveIntoReturnedPlaces`).
        let newcomer: Int?
        /// The window's new key.
        let window: WindowKey
        /// The place's workspace, which the window joined.
        let workspace: WorkspaceID
        /// The app's name as the observation gives it, else its bundle id.
        let app: String
    }

    /// At a relaunch, before the launch observation starts any burst: each
    /// process with a window record re-matched by live binding (`reMatched`,
    /// by pid) gets no burst, whether or not it answers, since koko knew it
    /// before the relaunch.
    mutating func withholdRestoreBursts(at observation: Observation, reMatched: Set<Int32>) {
        for app in observation.apps where reMatched.contains(app.pid) {
            restoreBursts.none.insert(RestoreBursts.Key(pid: app.pid, processStart: app.processStart))
        }
    }

    /// Follows the restore bursts through `observation` (the spec's "The
    /// fill gate"): the entries of processes that stopped and of windows no
    /// longer listed go, each process whose app answers is seen, then each
    /// of `arrivals`, the windows seen for the first time untracked and
    /// managed that are not a native-tab swap, starts its process's burst
    /// unless it has one or gets none, and counts once toward it while it is
    /// open (`RestoreBursts.arrive`). The burst starts at the first window,
    /// not when the app first answers: after a reboot under load an app can
    /// answer a minute before it shows a window. A first window
    /// `WaitingPlaceSettings.burstStartLimit` or more after the app first
    /// answered starts none: it is a window opened by hand, not a restore.
    /// Last, the joined windows kept for the extended give-back
    /// (`RestoreBursts.joined`) keep only those still tracked, of processes
    /// whose burst is still open: a burst never reopens, so nothing else
    /// could move.
    mutating func followRestoreBursts(
        through observation: Observation, arrivals: [(app: ObservedApp, candidate: WindowCandidate)]
    ) {
        restoreBursts.prune(
            running: observation.runningPIDs, listed: Set(observation.windowList.map(\.windowID)))
        for app in observation.apps {
            guard case .answered = app.answer else { continue }
            restoreBursts.see(RestoreBursts.Key(pid: app.pid, processStart: app.processStart), at: observation.time)
        }
        for arrival in arrivals {
            let process = RestoreBursts.Key(pid: arrival.app.pid, processStart: arrival.app.processStart)
            restoreBursts.start(process, at: observation.time, limit: waitingPlaceSettings.burstStartLimit)
            restoreBursts.arrive(
                RestoreBursts.Sighting(pid: arrival.app.pid, windowID: arrival.candidate.windowID), of: process,
                at: observation.time, burst: waitingPlaceSettings.burst, gap: waitingPlaceSettings.burstGap,
                isHeld: holdsRestoreBurst(process, at: observation.time))
        }
        for (process, joined) in restoreBursts.joined {
            let kept =
                isRestoreBurstOpen(process, at: observation.time) ? joined.filter { windows[$0.key] != nil } : [:]
            restoreBursts.joined[process] = kept.isEmpty ? nil : kept
        }
    }

    /// Whether `process`'s restore burst is open at `time`
    /// (`RestoreBursts.isOpen`), held open by any window of it that filled
    /// a place (`holdsRestoreBurst`).
    func isRestoreBurstOpen(_ process: RestoreBursts.Key, at time: Duration) -> Bool {
        restoreBursts.isOpen(
            process, at: time, burst: waitingPlaceSettings.burst, gap: waitingPlaceSettings.burstGap,
            isHeld: holdsRestoreBurst(process, at: time))
    }

    /// Whether a tracked window of `process` that filled a place in this
    /// run holds its burst open at `time`: until the place's validity
    /// before the fill passes, so no burst outlives the places it filled.
    /// A process has one burst, so the fill was in this one.
    private func holdsRestoreBurst(_ process: RestoreBursts.Key, at time: Duration) -> Bool {
        placeClock.filled.contains { key, copy in
            guard time < copy.validUntil, let window = windows[key] else { return false }
            return RestoreBursts.Key(window.binding) == process
        }
    }

    /// The fill (`.scratch/archived/apps-come-back/spec.md`, "The fill gate", "The
    /// match", "Where a filled window goes"): `newcomers` and `strays`, the
    /// windows `rescue` would move, fill the waiting places of their apps in
    /// one match. Nothing fills outside the normal view or while the name
    /// prompt is open. A window is a candidate when its app has a bundle id,
    /// it is not left alone, it was not first seen with the left mouse
    /// button down (`firstSightings`: a torn-off tab) and its process's
    /// restore burst is open at the observation's time
    /// (`isRestoreBurstOpen`); a place, when it is waiting, not provisional,
    /// and still valid at the observation's time. A pair is a candidate and
    /// a place of its app whose process differs from the window's
    /// (`isOtherProcess`).
    ///
    /// Pairs are taken greedily, best first, ordered by these keys in turn
    /// (`MatchKey`): the window's frame within
    /// `WaitingPlaceSettings.frameTolerance` of the place's last shown frame
    /// (each of x, y, width and height), its width and height within it, a
    /// non-empty title equal to the place's, the lower member id, then
    /// observation order. A stray is matched by the frame it was seen at. A
    /// pair whose window or place is taken is skipped. In the order taken,
    /// each window joins the place's workspace with the place's member id and
    /// a new window key (`joinWorkspace(at:on:_:of:reusing:)`): a newcomer on
    /// the display it opened on, a stray at its placement's frame on the
    /// display the place was left on (`strayPlacement`). It gets back the
    /// placements the workspace remembers for it (`Workspace.recall`), and
    /// the place goes (`removePlace`) once a copy of it is kept for a
    /// give-back (`keepFilledPlace`). Nothing moves here: the caller places
    /// the filled windows. Returns the fills in the order taken.
    mutating func fillPlaces(
        from newcomers: [Newcomer], strays: [(app: ObservedApp, candidate: WindowCandidate)] = [],
        of observation: Observation
    ) -> [Fill] {
        guard desk.view == .normal, namePrompt == nil, let main = mainDisplay else { return [] }
        let tolerance = waitingPlaceSettings.frameTolerance
        let places = waitingPlaces.filter { place in
            guard !place.isProvisional, let end = placeClock.validUntil[place.member] else { return false }
            return end > observation.time
        }
        // The newcomers, then the strays, which have no display yet.
        let candidates =
            newcomers.map { (app: $0.app, candidate: $0.candidate, display: Optional($0.display)) }
            + strays.map { (app: $0.app, candidate: $0.candidate, display: Display?.none) }
        var order: [RestoreBursts.Sighting: Int] = [:]
        for app in observation.apps {
            guard case .answered(let windows) = app.answer else { continue }
            for window in windows {
                order[RestoreBursts.Sighting(pid: app.pid, windowID: window.windowID)] = order.count
            }
        }
        var pairs: [(key: MatchKey, order: Int, window: Int, place: WaitingPlace)] = []
        for (index, entry) in candidates.enumerated() {
            let app = entry.app
            let candidate = entry.candidate
            let sighting = RestoreBursts.Sighting(pid: app.pid, windowID: candidate.windowID)
            guard !app.bundleID.rawValue.isEmpty, !candidate.isLeftAlone, firstSightings[sighting] != true,
                isRestoreBurstOpen(
                    RestoreBursts.Key(pid: app.pid, processStart: app.processStart), at: observation.time)
            else { continue }
            for place in places
            where place.bundleID == app.bundleID
                && Self.isOtherProcess(pid: app.pid, processStart: app.processStart, than: place)
            {
                pairs.append((MatchKey(candidate, place, tolerance: tolerance), order[sighting] ?? index, index, place))
            }
        }
        pairs.sort { ($0.key, $0.order) < ($1.key, $1.order) }

        var takenWindows: Set<Int> = []
        var takenPlaces: Set<MemberID> = []
        var fills: [Fill] = []
        for pair in pairs where !takenWindows.contains(pair.window) && !takenPlaces.contains(pair.place.member) {
            guard let index = workspaces.firstIndex(where: { $0.id == pair.place.workspace }) else { continue }
            takenWindows.insert(pair.window)
            takenPlaces.insert(pair.place.member)
            let entry = candidates[pair.window]
            var candidate = entry.candidate
            let display: Display
            if let opened = entry.display {
                display = opened
            } else {
                (candidate.frame, display) = strayPlacement(
                    filling: pair.place, inWorkspaceAt: index, size: candidate.frame, main: main)
            }
            let key = joinWorkspace(at: index, on: display, candidate, of: entry.app, reusing: pair.place.member)
            workspaces[index].recall(pair.place.member)
            keepFilledPlace(pair.place, by: key)
            removePlace(pair.place.member)
            fills.append(
                Fill(
                    newcomer: entry.display == nil ? nil : pair.window, window: key, workspace: pair.place.workspace,
                    app: entry.app.name ?? entry.app.bundleID.rawValue))
        }
        return fills
    }

    /// Where a stray filling `place` in the workspace at `index` joins: on
    /// the display the place was left on, the one its window was last shown
    /// or parked on (ADR-0010), else on `main` when that one is not
    /// connected. A placement's display is not read: showing the workspace
    /// on another display puts the placement there without changing it
    /// (`frame(of:window:in:on:)`), so the display it names can differ from
    /// the place's. The frame comes from the placement the workspace's
    /// active variant remembers for the place's member in the current
    /// configuration, read before `recall` empties it: a free placement's
    /// frame mapped onto that display (`frame(_:mappedOnto:)`); a zone's
    /// frame (`zoneFrame`) there; with no placement, or a zone the layout no
    /// longer has, the frame `rescue` gives a window of `size` on `main`
    /// (`rescueFrame`). Its observed frame, off every display, would break
    /// invariant 6.
    private func strayPlacement(filling place: WaitingPlace, inWorkspaceAt index: Int, size: Frame, main: Display)
        -> (frame: Frame, display: Display)
    {
        let workspace = workspaces[index]
        let arrangement = workspace.arrangements[currentConfiguration]
        let display = displays.first { $0.id == place.display } ?? main
        switch arrangement?.remembered[place.member] {
        case .free(let frame, _)?:
            return (self.frame(frame, mappedOnto: display), display)
        case .zone(let id, _)?:
            guard let zone = arrangement?.zoneLayout?.zones.first(where: { $0.id == id }) else { break }
            // The key the join mints, not yet in any accordion stack: the plain zone frame.
            let next = WindowKey(rawValue: nextIDs.nextWindowKey)
            return (zoneFrame(of: next, in: zone, of: workspace, on: display), display)
        case nil:
            break
        }
        return (Self.rescueFrame(of: size, on: main), main)
    }

    /// Keeps `place`, as it was before `window` filled it, with its end of
    /// validity (`placeClock.filled`): `leavePlace` gives it back from
    /// this copy.
    mutating func keepFilledPlace(_ place: WaitingPlace, by window: WindowKey) {
        guard let validUntil = placeClock.validUntil[place.member] else { return }
        placeClock.filled[window] = FilledPlace(place: place, validUntil: validUntil)
    }

    /// The extended give-back (the spec's "Give-back"): into each place of
    /// `returned`, in order, moves one window of the process whose window
    /// gave it back that joined in its burst without a place
    /// (`RestoreBursts.joined`) and is still a member of the workspace it
    /// joined. A window whose frame is within
    /// `WaitingPlaceSettings.frameTolerance` of the place's last shown frame
    /// goes first, then one whose width and height each are, then one that
    /// arrived within `WaitingPlaceSettings.burstGap` before this
    /// observation, the lowest window key breaking ties. An app can restore a
    /// window at a size of its own (Chrome, 31 pt narrower than its zone, as
    /// it closes its profile picker), but a window the owner opened minutes
    /// ago is not the one the place waited for.
    /// Nothing moves into a place no longer valid at the observation's time,
    /// as `fillPlaces` fills none. Nothing moves outside the normal view or while the name prompt is
    /// open. The move is a fill: the window keeps its key and joins the
    /// place's workspace with the place's member id
    /// (`moveWindow(_:from:into:at:)`), the place goes once a copy of it is
    /// kept (`keepFilledPlace`), and the window never moves this way again.
    /// Nothing moves on screen here: the caller places the moved windows.
    /// Returns the moves as fills, in order.
    mutating func moveIntoReturnedPlaces(_ returned: [GivenBack], of observation: Observation) -> [Fill] {
        guard desk.view == .normal, namePrompt == nil else { return [] }
        let tolerance = waitingPlaceSettings.frameTolerance
        var fills: [Fill] = []
        for given in returned {
            guard let place = waitingPlaces.first(where: { $0.member == given.place }),
                let end = placeClock.validUntil[place.member], end > observation.time,
                let target = workspaces.firstIndex(where: { $0.id == place.workspace })
            else { continue }
            var best: (misses: Int, key: WindowKey, source: Int)?
            for (key, joinedWorkspace) in restoreBursts.joined[given.process] ?? [:] {
                guard let window = windows[key], let source = owner(of: key), workspaces[source].id == joinedWorkspace
                else { continue }
                let frame =
                    switch window.visibility {
                    case .shown(let frame): frame
                    case .parked(let lastShown): lastShown
                    }
                let fit = Self.fit(of: frame, to: place.frame, tolerance: tolerance)
                let sighting = RestoreBursts.Sighting(pid: window.binding.pid, windowID: window.binding.windowID)
                let arrivedJustNow = restoreBursts.arrivedAt[sighting].map {
                    observation.time - $0 <= waitingPlaceSettings.burstGap
                }
                guard fit.isSize || arrivedJustNow == true else { continue }
                let rank = (misses: fit.isFrame ? 0 : fit.isSize ? 1 : 2, key: key, source: source)
                if let current = best, (current.misses, current.key.rawValue) < (rank.misses, key.rawValue) {
                    continue
                }
                best = rank
            }
            guard let best else { continue }
            restoreBursts.joined[given.process]?[best.key] = nil
            moveWindow(best.key, from: best.source, into: place, at: target)
            keepFilledPlace(place, by: best.key)
            removePlace(place.member)
            let app = observation.apps.first { $0.pid == given.process.pid }
            fills.append(
                Fill(
                    newcomer: nil, window: best.key, workspace: place.workspace,
                    app: app?.name ?? place.bundleID.rawValue))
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

    /// Whether `frame` is within `tolerance` of a place's last shown
    /// `placeFrame`: each of x, y, width and height (`isFrame`), or width
    /// and height (`isSize`).
    static func fit(of frame: Frame, to placeFrame: Frame, tolerance: Double) -> (isFrame: Bool, isSize: Bool) {
        let isSize =
            abs(frame.width - placeFrame.width) <= tolerance && abs(frame.height - placeFrame.height) <= tolerance
        let isFrame =
            isSize && abs(frame.x - placeFrame.x) <= tolerance && abs(frame.y - placeFrame.y) <= tolerance
        return (isFrame, isSize)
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
            let fit = WorkspaceState.fit(of: candidate.frame, to: place.frame, tolerance: tolerance)
            let isTitle = candidate.title.map { !$0.isEmpty && $0 == place.title } ?? false
            missesFrame = fit.isFrame ? 0 : 1
            missesSize = fit.isSize ? 0 : 1
            missesTitle = isTitle ? 0 : 1
            member = place.member.rawValue
        }

        static func < (lhs: MatchKey, rhs: MatchKey) -> Bool {
            (lhs.missesFrame, lhs.missesSize, lhs.missesTitle, lhs.member)
                < (rhs.missesFrame, rhs.missesSize, rhs.missesTitle, rhs.member)
        }
    }
}
