import CoreGraphics

extension WorkspaceState {
    /// The `observed` rule (the spec's "Core rules"): diffs the observation
    /// against the state. Restore bursts start and extend
    /// (`followRestoreBursts`). New managed windows fill the waiting places
    /// of their apps (`fillPlaces`), or join the workspace shown on the
    /// display that holds their centre, once the left mouse button is up,
    /// provisional places are settled and expired places dropped
    /// (`settlePlaces`), gone windows leave a place (`leavePlace`), shown windows another app or macOS moved to a
    /// display other than their own (`TrackedWindow.display`) are put back
    /// (`putBack`), or in a few cases take that display (`keepsCrossing`),
    /// unless at their own park point, still being moved by koko or
    /// held by koko's drag, a native-tab swap re-binds its window
    /// key (ADR-0004), and titles and left-alone states refresh. A window
    /// whose left-alone state ends out of place takes the desk with it (see
    /// `followComebacks`). A parked window seen centred on a display away
    /// from its park point (`isParkPoint`) escaped, and is parked again at
    /// its own display's corner once the left mouse button is up. Returns
    /// the comeback's restores and parks, then those re-parks, then the comeback's focus.
    /// After a display change the state takes the new displays
    /// (`adoptDisplays`), and once the left mouse button is up the desk
    /// re-assert's restores and parks (`reassertDeskOnNewDisplays`) take the
    /// place of the comeback's. New managed windows that lie on no display
    /// (strays) fill waiting places too; the others are not joined here:
    /// `handle` rescues them after this rule.
    ///
    /// A locked session, an observation with no display (sleep and wake
    /// glitches) or one before the first launch is ignored entirely. Without
    /// `allowsCrossings` (a relaunch's) no window crosses: the relaunch puts
    /// it back on the display that shows its workspace. Without
    /// `seatsNewcomers` (a relaunch's, which drops the effects) a newcomer
    /// keeps its free placement instead of going to its app's seat.
    ///
    /// It first decides what each sighting means (`decide`), then applies
    /// that decision (`apply`). The effects end with one announcement when
    /// any window filled a place, a rule or a seat announced a new window,
    /// any window was put back or any zoned window answered koko's restore
    /// larger than the frame koko asked for (`Refresh.doesNotFit`), or a
    /// change of the connected displays has a saved arrangement line
    /// (`restoreSavedArrangementOnDisplayChange`): the fill line first
    /// (`fillLine`), then the seat and rule lines, then the put-back lines,
    /// then one size line per window, each in window-key order, then the
    /// saved arrangement's, identical lines once. Each announcement replaces
    /// the one before it on the HUD, so no line may go out alone.
    mutating func observe(_ observation: Observation, allowsCrossings: Bool = true, seatsNewcomers: Bool = true)
        -> [Effect]
    {
        observeFilling(observation, allowsCrossings: allowsCrossings, seatsNewcomers: seatsNewcomers).effects
    }

    /// `observe`, also returning the windows that filled waiting places
    /// (`fillPlaces`), in the order their pairs were taken, for a relaunch,
    /// which drops the effects and places and announces its fills itself.
    mutating func observeFilling(_ observation: Observation, allowsCrossings: Bool, seatsNewcomers: Bool)
        -> (effects: [Effect], fills: [Fill])
    {
        let gate = observationGate(for: observation)
        guard isLaunched, gate.ignored == nil else { return ([], []) }
        guard let decision = decide(observation, gate: gate, allowsCrossings: allowsCrossings) else { return ([], []) }
        let (effects, appliedLines, fills) = apply(decision, of: observation, seatsNewcomers: seatsNewcomers)
        var lines: [String] = []
        let misfitLines = decision.misfits.keys.sorted(by: { $0.rawValue < $1.rawValue }).compactMap {
            decision.misfits[$0]
        }
        for line in appliedLines + misfitLines + [decision.arrangementLine].compactMap(\.self)
        where !lines.contains(line) {
            lines.append(line)
        }
        return (lines.isEmpty ? effects : effects + [.announce(lines.joined(separator: "\n"))], fills)
    }

    /// What an observation means for the tracked windows and for the new
    /// ones, as `decide` finds it and `apply` carries it out.
    private struct Decision {
        /// The main display once the observation's displays are adopted.
        let main: Display
        /// `observationGate(for:)`, asked before the displays were adopted.
        let gate: ObservationGate
        /// Whether windows may cross at all (`observe`).
        let allowsCrossings: Bool
        /// The windows left alone before the observation refreshed them.
        let wasLeftAlone: [WindowKey]
        /// Tracked windows CoreGraphics no longer lists, or whose app is no
        /// longer running, or that their app said were destroyed and answers
        /// without, that no tab swap explains.
        let gone: Set<WindowKey>
        /// Tracked windows now centred on a display other than their own
        /// (`Refresh.crosses`), with that display, their frame there and
        /// whether it answers koko's put-back.
        let crossings: [WindowKey: (display: Display, frame: Frame, isAnswer: Bool)]
        /// A gone window and the one new window of its app that is the same
        /// window with a new id (ADR-0004).
        let tabSwaps: [(window: WindowKey, candidate: WindowCandidate)]
        /// New managed windows centred on a display, with that display, in
        /// observation order; tab swaps are not among them.
        let newcomers: [Newcomer]
        /// New managed windows `rescue` would move, arriving now, in
        /// observation order; a tab swap is not among them. While koko runs
        /// they lie on no display (`liesOnNoDisplay`); at a relaunch (no
        /// crossings) their centre is on no display.
        let strays: [(app: ObservedApp, candidate: WindowCandidate)]
        /// Parked windows seen centred on a display away from their park
        /// point. A tab swap's escape is not here: `apply` finds it when it
        /// refreshes the swapped window.
        let escaped: Set<WindowKey>
        /// Zoned windows that answered koko's restore larger than asked
        /// (`Refresh.doesNotFit`), each with its line of the size report.
        let misfits: [WindowKey: String]
        /// The saved arrangement's HUD line after a change of the connected
        /// displays (`restoreSavedArrangementOnDisplayChange`).
        let arrangementLine: String?
    }

    /// A new managed window and the display that holds its centre.
    struct Newcomer {
        let app: ObservedApp
        let candidate: WindowCandidate
        let display: Display
    }

    /// The first step of `observe`: adopts the observation's displays,
    /// updates eligibility, refreshes every tracked window the observation
    /// sees (titles, left-alone states, shown frames) and sorts the
    /// sightings into a `Decision`. Not pure: those changes happen here, in
    /// this order, and `apply` reads the refreshed left-alone states. Nil
    /// when no main display remains.
    private mutating func decide(_ observation: Observation, gate: ObservationGate, allowsCrossings: Bool)
        -> Decision?
    {
        // A plug, an unplug, a closed lid, another main display, or a known
        // display's frame changing alone (a resolution change): every frame
        // the state keeps follows the new displays first, no window leaves
        // for being on another display, and the desk is re-asserted on every
        // display in `apply`.
        let isSameConfiguration = !gate.isDisplayChange
        let outgoing = currentConfiguration
        if isSameConfiguration {
            displays = observation.displays.filter(\.isMain) + observation.displays.filter { !$0.isMain }
        } else {
            adoptDisplays(observation.displays)
        }
        assignWorkspacesToDisplays()
        guard let main = mainDisplay else { return nil }
        let isSettled = gate.isSettled

        let wasLeftAlone = windows.values.filter(\.isLeftAlone).map(\.key)
        let listed = Set(observation.windowList.map(\.windowID))
        eligibility.forgetWindows(notListedIn: listed, running: observation.runningPIDs)
        firstSightings = firstSightings.filter {
            listed.contains($0.key.windowID) && observation.runningPIDs.contains($0.key.pid)
        }

        // A tracked window is gone on CoreGraphics' or the process's word, or
        // when its app said it was destroyed and answers without it: Chrome's
        // last window, once closed, keeps its CoreGraphics id. An answer that
        // only leaves a window out never counts, since apps leave out their
        // windows on another macOS Space and their background native tabs.
        // It is gone too when its running app is no longer a regular app:
        // Tailscale's Settings window, once closed, keeps its CoreGraphics id
        // while Tailscale turns back into a menu-bar app, which is not read.
        let regularPIDs = Set(observation.apps.filter { $0.activationPolicy == .regular }.map(\.pid))
        let answered = Dictionary(
            observation.apps.compactMap { app -> (Int32, Set<UInt32>)? in
                guard case .answered(let candidates) = app.answer else { return nil }
                return (app.pid, Set(candidates.map(\.windowID)))
            }, uniquingKeysWith: { first, _ in first })
        let goneWindows = windows.values.filter {
            !listed.contains($0.binding.windowID) || !observation.runningPIDs.contains($0.binding.pid)
                || !regularPIDs.contains($0.binding.pid)
                || (observation.destroyedWindows.contains($0.binding.windowID)
                    && answered[$0.binding.pid]?.contains($0.binding.windowID) == false)
        }
        var gone = Set(goneWindows.map(\.key))
        let tracked = Dictionary(
            windows.values.map { (Sighting(pid: $0.binding.pid, windowID: $0.binding.windowID), $0.key) },
            uniquingKeysWith: { first, _ in first })

        var joining: [Newcomer] = []
        var strays: [(app: ObservedApp, candidate: WindowCandidate)] = []
        // The windows `rescue` would move, which fill places first.
        var fillStrays: [(app: ObservedApp, candidate: WindowCandidate)] = []
        var crossings: [WindowKey: (display: Display, frame: Frame, isAnswer: Bool)] = [:]
        var escaped: Set<WindowKey> = []
        var misfits: [WindowKey: String] = [:]
        func record(_ outcome: Refresh, of key: WindowKey, app: ObservedApp, answer: Frame) {
            switch outcome {
            case .stays: break
            case .crosses(let display, let frame, let isAnswer): crossings[key] = (display, frame, isAnswer)
            case .escaped: escaped.insert(key)
            case .doesNotFit(let asked):
                misfits[key] = Self.zoneSizeLine(app: app.name ?? app.bundleID.rawValue, answer: answer, asked: asked)
            }
        }
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates {
                if let key = tracked[Sighting(pid: app.pid, windowID: candidate.windowID)] {
                    guard !gone.contains(key), crossings[key] == nil else { continue }
                    record(
                        refresh(
                            key, from: candidate, main: main, observation: observation,
                            isSettled: isSettled, allowsCrossings: allowsCrossings),
                        of: key, app: app, answer: candidate.frame)
                    continue
                }
                // Managed or not: Chrome can report a torn tab unmanaged while it settles.
                let sighting = RestoreBursts.Sighting(pid: app.pid, windowID: candidate.windowID)
                if firstSightings[sighting] == nil { firstSightings[sighting] = observation.isLeftMouseDown }
                if eligibility.isManaged(candidate, of: app, at: observation.time) {
                    if let display = displays.first(where: { $0.frame.rect.contains(candidate.frame.center) }) {
                        joining.append(Newcomer(app: app, candidate: candidate, display: display))
                    } else if Self.liesOnNoDisplay(candidate.frame, among: observation.displays) {
                        strays.append((app, candidate))
                        fillStrays.append((app, candidate))
                    } else if !allowsCrossings {
                        // At launch a stray is one whose centre is on no display, rescue's own test.
                        fillStrays.append((app, candidate))
                    }
                }
            }
        }

        // A native-tab swap: exactly one window of an app gone and exactly one
        // new in the same observation, with the gone one's size, is the same
        // window with a new id: a tab shows at its tab group's frame. A launch
        // panel that closes as the app's next window opens (TextEdit's Open
        // panel and ⌘N) differs in size, so that window is a newcomer and
        // goes to its app's seat. A parked window's new id sits at its park
        // point, on no display: with no new window of the app on a display,
        // its one stray is the swap, which stays parked instead of being rescued.
        let goneByPID = Dictionary(grouping: goneWindows.filter { observation.runningPIDs.contains($0.binding.pid) }) {
            $0.binding.pid
        }
        let joiningByPID = Dictionary(grouping: joining.indices) { joining[$0].app.pid }
        let straysByPID = Dictionary(grouping: strays) { $0.app.pid }
        var tabSwaps: [(window: WindowKey, candidate: WindowCandidate)] = []
        var swapped: Set<Int> = []
        for (pid, goneOfApp) in goneByPID {
            guard goneOfApp.count == 1, let goneWindow = goneOfApp.first else { continue }
            if let indices = joiningByPID[pid] {
                let known =
                    switch goneWindow.visibility {
                    case .shown(let frame): frame
                    case .parked(let lastShown): lastShown
                    }
                guard indices.count == 1, let index = indices.first,
                    joining[index].candidate.frame.width == known.width,
                    joining[index].candidate.frame.height == known.height
                else { continue }
                gone.remove(goneWindow.key)
                swapped.insert(index)
                tabSwaps.append((goneWindow.key, joining[index].candidate))
            } else if case .parked = goneWindow.visibility, let straysOfApp = straysByPID[pid],
                straysOfApp.count == 1, let stray = straysOfApp.first
            {
                gone.remove(goneWindow.key)
                tabSwaps.append((goneWindow.key, stray.candidate))
            }
        }

        // Every new managed window but a tab swap arrives, whatever then
        // routes it (the spec's "The fill gate").
        let swappedIDs = Set(tabSwaps.map(\.candidate.windowID))
        // A stray is a fill candidate on its arrival only: one an unsettled
        // observation left unrescued is seen again.
        let arrivedBefore = restoreBursts.counted
        let arrivingStrays = fillStrays.filter { !swappedIDs.contains($0.candidate.windowID) }
        followRestoreBursts(
            through: observation,
            arrivals: joining.filter { !swappedIDs.contains($0.candidate.windowID) }.map { ($0.app, $0.candidate) }
                + arrivingStrays)

        // Another set of displays: the combination's saved arrangement is
        // the desk before newcomers join it, and the re-assert in `apply`
        // moves the windows once.
        let arrangementLine = currentConfiguration != outgoing ? restoreSavedArrangementOnDisplayChange() : nil

        return Decision(
            main: main, gate: gate, allowsCrossings: allowsCrossings, wasLeftAlone: wasLeftAlone,
            gone: gone, crossings: crossings, tabSwaps: tabSwaps,
            newcomers: joining.indices.filter { !swapped.contains($0) }.map { joining[$0] },
            strays: arrivingStrays.filter {
                !arrivedBefore.contains(RestoreBursts.Sighting(pid: $0.app.pid, windowID: $0.candidate.windowID))
            },
            escaped: escaped, misfits: misfits, arrangementLine: arrangementLine)
    }

    /// Whether `observation` shows the displays the state holds: the same
    /// configuration, main display and frames. Otherwise the observation is
    /// a display change.
    func hasSameDisplays(as observation: Observation) -> Bool {
        DisplayConfigurationID(displays: observation.displays.map(\.id)) == currentConfiguration
            && observation.displays.first(where: \.isMain)?.id == mainDisplay?.id
            && observation.displays.allSatisfy { observed in
                displays.first(where: { $0.id == observed.id })?.frame == observed.frame
            }
    }

    /// The second step of `observe`: carries out `decision` and returns the
    /// effects, the HUD lines (the fill line, the seat and rule lines, then
    /// the put-back lines) and the fills. Tab swaps re-bind and refresh
    /// their window, places are settled and expired (`settlePlaces`), a
    /// gone focused window is kept as `closedFocus`, gone
    /// windows leave a place or give back the one they filled
    /// (`leavePlace`), the frontmost window takes
    /// the focus, windows on another display that keep the crossing
    /// (`keepsCrossing`) cross, comebacks are followed and, after a display
    /// change, the desk is re-asserted; then, once the left mouse button is
    /// up, the other windows on another display are put back (`putBack`),
    /// their restores right after the bar's, the places given back take a
    /// window of their process that joined elsewhere
    /// (`moveIntoReturnedPlaces`), newcomers and strays fill waiting places
    /// (`fillPlaces`), settled or not, and outside a relaunch every display
    /// is re-asserted with the filled and moved windows restored (`assertDesk`), a
    /// filled window of a hidden workspace parked; no fill switches a
    /// display or focuses. The other newcomers
    /// join and, with `seatsNewcomers`, go to their app's seat
    /// (`seatNewcomer`); with the displays settled, a ruled newcomer
    /// (`ruledWorkspace`) joins its rule's workspace instead, and the ruled
    /// ones are put in place (`followAppRules`); outside a relaunch, one
    /// with no rule whose app is seated in the workspace another display
    /// shows (`seatingWorkspace`) goes to that seat (`seatNewcomerAway`), its
    /// restore among the seat restores. Then escaped windows are
    /// parked again and, with the displays settled, windows over the bar are
    /// moved below it (`keepBelowBar`), their restores ahead of the rest. The
    /// fills' and seats' restores and parks follow the comeback's restores
    /// and come before its parks; the rule's moves follow, then the re-parks,
    /// then one focus: the rule's when it switched the desk, else the
    /// comeback's. The seats' and the rule's announces become HUD lines.
    private mutating func apply(_ decision: Decision, of observation: Observation, seatsNewcomers: Bool)
        -> (effects: [Effect], lines: [String], fills: [Fill])
    {
        let main = decision.main
        let isSettled = decision.gate.isSettled
        var escaped = decision.escaped
        var crossings = decision.crossings
        for swap in decision.tabSwaps {
            windows[swap.window]?.binding.windowID = swap.candidate.windowID
            switch refresh(
                swap.window, from: swap.candidate, main: main, observation: observation, isSettled: isSettled,
                allowsCrossings: decision.allowsCrossings)
            {
            case .stays, .doesNotFit: break
            case .crosses(let display, let frame, let isAnswer): crossings[swap.window] = (display, frame, isAnswer)
            case .escaped: escaped.insert(swap.window)
            }
        }

        settlePlaces(at: observation)
        if let focused = focusedWindow, decision.gone.contains(focused), let window = windows[focused] {
            closedFocus = ClosedFocus(window: focused, pid: window.binding.pid, display: window.display)
        }
        let givenBack = decision.gone.sorted(by: { $0.rawValue < $1.rawValue }).compactMap {
            leavePlace(for: $0, in: observation)
        }
        if isSettled {
            takeFrontmostFocus(from: observation)
            followDesktopClick(from: observation)
        }
        var outsideMoves: [WindowKey] = []
        for key in crossings.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let crossing = crossings[key] else { continue }
            if crossing.isAnswer || keepsCrossing(key, to: crossing.display) {
                cross(key, to: crossing.display, at: crossing.frame)
            } else {
                outsideMoves.append(key)
            }
        }
        // Followed whatever the button, since the left-alone states are
        // already refreshed, and before new windows join, so that they join
        // the workspace the desk switches to.
        let comeback = followComebacks(decision.wasLeftAlone.filter { windows[$0]?.isLeftAlone == false })
        // After a display change the re-assert puts every window in place,
        // the comeback's included, once the button is up (story 55); until
        // then it is pending and the comeback's moves stand.
        isDeskReassertPending = !isSettled && decision.gate.waitsForButtonUp
        let moves = isSettled || isDeskReassertPending ? comeback.moves : reassertDeskOnNewDisplays()
        // A tab torn out of a browser is a new window while the button is
        // still down; it joins on the first observation after the drop (story 68).
        // Story 55: nothing is pulled from the user's hand.
        // An outside move seen with the button down is seen again once it
        // is up, since `refresh` adopted nothing for it.
        guard !decision.gate.waitsForButtonUp else { return (moves + comeback.focus, [], []) }
        var putBacks: [Effect] = []
        var lines: [String] = []
        for key in outsideMoves {
            guard let putBack = putBack(key, of: observation) else { continue }
            putBacks.append(putBack.restore)
            lines.append(putBack.line)
        }
        // The places given back take the windows of their process that
        // joined elsewhere before any newcomer competes for them; then a
        // place, an app rule, a seat, the join where it opened.
        let fills =
            moveIntoReturnedPlaces(givenBack, of: observation)
            + fillPlaces(from: decision.newcomers, strays: decision.strays, of: observation)
        let filled = Set(fills.compactMap(\.newcomer))
        // A filled window goes to its placement on the display that shows its
        // workspace, or parks with a hidden one, before any rule or seat
        // sees the desk; a relaunch places its filled windows itself.
        var seated =
            decision.allowsCrossings && !fills.isEmpty
            ? displays.flatMap { assertDesk(on: $0, restoringShown: Set(fills.map(\.window))) } : []
        var ruled: [(window: WindowKey, app: ObservedApp)] = []
        for (index, newcomer) in decision.newcomers.enumerated() where !filled.contains(index) {
            if isSettled, let index = ruledWorkspace(of: newcomer.app, openedOn: newcomer.display) {
                ruled.append(
                    (joinWorkspace(at: index, on: newcomer.display, newcomer.candidate, of: newcomer.app), newcomer.app)
                )
                continue
            }
            // Asked after the earlier newcomers joined, so a second new
            // window of the app finds the first in the seat's workspace.
            if isSettled, seatsNewcomers,
                let index = seatingWorkspace(of: newcomer.app, newcomer.candidate, openedOn: newcomer.display)
            {
                seated += seatNewcomerAway(newcomer.candidate, of: newcomer.app, inWorkspaceAt: index)
                continue
            }
            guard let key = joinWorkspace(shownOn: newcomer.display, newcomer.candidate, of: newcomer.app),
                seatsNewcomers
            else { continue }
            seated += seatNewcomer(key, on: newcomer.display)
        }
        let rule = followAppRules(ruled)
        // A relaunch's observation (no crossings) drops its effects: the
        // relaunch moves its windows below the bar itself.
        let belowBar =
            isSettled && decision.allowsCrossings ? keepBelowBar(beingMoved: observation.windowsBeingMoved) : []
        // A comeback's switch may have restored an escaped window already.
        let reparks = escaped.sorted(by: { $0.rawValue < $1.rawValue }).compactMap { key -> Effect? in
            guard let window = windows[key], case .parked = window.visibility else { return nil }
            let display = parkingDisplay(of: window, main: main)
            return .park(window: key, binding: window.binding, position: parkPosition(of: window, on: display))
        }
        let isRestore = { (effect: Effect) in if case .restore = effect { true } else { false } }
        let isAnnounce = { (effect: Effect) in if case .announce = effect { true } else { false } }
        // One announcement (`observe`): the fill line, named once a rule's
        // switch settled the desk, then the seat and rule lines.
        let announced = (seated + rule.moves).compactMap { effect -> String? in
            if case .announce(let text) = effect { text } else { nil }
        }
        let effects =
            belowBar + putBacks + moves.filter(isRestore) + seated.filter { !isAnnounce($0) }
            + moves.filter { !isRestore($0) } + rule.moves.filter { !isAnnounce($0) } + reparks
            + (rule.focus ?? comeback.focus)
        return (effects, [fillLine(fills)].compactMap(\.self) + announced + lines, fills)
    }

    /// Whether a shown window seen centred on `display`, not its own, still
    /// takes that display as a crossing (`cross`) rather than being put back
    /// (`putBack`): during show all a member of a hidden workspace, on
    /// screen only because of show all (it takes the display, not the
    /// workspace); a member of the workspace `display` already shows, whose
    /// own display only lagged behind; a window left alone, which koko never
    /// moves; and one whose own display is not connected.
    private func keepsCrossing(_ key: WindowKey, to display: Display) -> Bool {
        guard let window = windows[key], let owner = owner(of: key) else { return true }
        let workspace = workspaces[owner].id
        return (desk.view == .showingAll && isHidden(workspace)) || desk.shown[display.id] == workspace
            || window.isLeftAlone || !displays.contains { $0.id == window.display }
    }

    /// Puts back a shown window another app or macOS moved onto another
    /// display (crossings-and-rules owner decision 1): only the owner's own
    /// drag changes a window's workspace (`drop`). The window keeps its
    /// workspace, member, placements and display, and is restored to where
    /// its placement in the current configuration puts it on its own
    /// display (`frame(of:window:in:on:)`), or to its last shown frame
    /// there without one. Returns that restore and its HUD line, "<app>
    /// moved back to <display>", with the app's name as `observation`
    /// reports it, else its bundle id. Its restore in flight
    /// (`Observation.windowsBeingMoved`) makes `refresh` ignore later
    /// sightings until it lands, so one crossing gives one restore. A
    /// window that answers this restore (`TrackedWindow.putBackFrame`) still
    /// on the other display (its app refused the move or moved it back at
    /// once) crosses (`cross`) instead of being put back again, so koko
    /// does not restore and announce it on every scan.
    private mutating func putBack(_ key: WindowKey, of observation: Observation) -> (restore: Effect, line: String)? {
        guard let window = windows[key], case .shown(let last) = window.visibility,
            let own = displays.first(where: { $0.id == window.display }), let owner = owner(of: key),
            let member = workspaces[owner].members.values.first(where: { $0.window == key })?.id
        else { return nil }
        let placement = workspaces[owner].arrangements[currentConfiguration]?.placements[member]
        let frame =
            placement.flatMap { self.frame(of: $0, window: key, in: workspaces[owner], on: own) }
            ?? self.frame(last, mappedOnto: own)
        windows[key]?.visibility = .shown(frame: frame)
        windows[key]?.putBackFrame = frame
        let app = observation.apps.first { $0.pid == window.binding.pid }?.name ?? window.fingerprint.app.rawValue
        return (
            .restore(window: key, binding: window.binding, frame: frame),
            "\(app) moved back to \(own.name ?? own.id.key)"
        )
    }

    /// No window sits over the bar (MVP 03 Issue 24): every tracked window
    /// shown and not left alone whose top is above the visible frame of the
    /// display holding its centre, which `barTopInset` cuts below the bar,
    /// is moved down to that frame's top, keeping its x and width, and
    /// shortened when it would then run past the frame's bottom
    /// (`Display.keptBelowBar`); on a display with no inset nothing moves.
    /// Its shown frame and, when it is free, its placement take the new
    /// frame. Whatever put it there: it opened there, or another app or the
    /// user moved it. A free placement not centred on this display stays:
    /// it is the window's frame elsewhere, which a restore mapped onto this
    /// display, and the platform may have answered with a frame over the
    /// bar for a window this display cannot hold, so a move back puts the
    /// window at its own frame (daily-workflow-gaps Issue 13). Not a window
    /// koko is still moving (`beingMoved`), whose recorded frame is koko's
    /// own, nor the window koko's drag holds, even when the button is
    /// already up: its drop decides, as for crossings.
    /// Nor one seen again at the frame koko last moved it down from
    /// (`TrackedWindow.barMovedFrom`, until koko restores it again): its app
    /// put it back, and moving it again would fight the app. Returns one
    /// restore per moved window, in window-key order.
    mutating func keepBelowBar(beingMoved: Set<WindowKey>) -> [Effect] {
        let configuration = currentConfiguration
        var restores: [Effect] = []
        for key in windows.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard let window = windows[key], !window.isLeftAlone, !beingMoved.contains(key), drag.grab?.window != key,
                case .shown(let frame) = window.visibility, frame != window.barMovedFrom,
                let display = displays.first(where: { $0.frame.rect.contains(frame.center) })
            else { continue }
            let moved = display.keptBelowBar(frame)
            guard moved != frame else { continue }
            windows[key]?.visibility = .shown(frame: moved)
            windows[key]?.barMovedFrom = frame
            if let owner = owner(of: key),
                let member = workspaces[owner].members.values.first(where: { $0.window == key })?.id,
                case .free(let free, let placed)? = workspaces[owner].arrangements[configuration]?.placements[member],
                display.frame.rect.contains(free.center)
            {
                workspaces[owner].arrangements[configuration]?.placements[member] = .free(frame: moved, display: placed)
            }
            restores.append(.restore(window: key, binding: window.binding, frame: moved))
        }
        return restores
    }

    /// The desk follows windows whose left-alone state just ended (restored
    /// from the Dock, their app unhidden), so that none stays out of place
    /// (invariant 4). A window is in place when it is shown and its workspace
    /// is shown on its display, or parked and its workspace is hidden. A
    /// shown member of a hidden workspace, which a switch left in place while
    /// it was left alone, switches the target display (`targetDisplay`) to
    /// its workspace and is focused, as ⌘Tab would, wherever it is shown;
    /// with several, the lowest window key wins and
    /// the switch parks the others. Otherwise a member of a shown workspace
    /// that is parked, or shown on another display (a display change while
    /// it was left alone gave its workspace to another display), is restored
    /// on the display that shows it. Windows already in place change
    /// nothing, and during show all every window is.
    private mutating func followComebacks(_ keys: [WindowKey]) -> (moves: [Effect], focus: [Effect]) {
        guard desk.view != .showingAll else { return ([], []) }
        func isParked(_ key: WindowKey) -> Bool {
            if case .parked = windows[key]?.visibility { true } else { false }
        }
        func isOfAHiddenWorkspace(_ key: WindowKey) -> Bool {
            owner(of: key).map { isHidden(workspaces[$0].id) } ?? false
        }
        let outOfPlace = keys.sorted(by: { $0.rawValue < $1.rawValue }).filter { key in
            guard let window = windows[key], let owner = owner(of: key) else { return false }
            let workspace = workspaces[owner].id
            return isParked(key) ? !isHidden(workspace) : desk.shown[window.display] != workspace
        }
        // Out of place and shown: a member of a hidden workspace.
        if let key = outOfPlace.first(where: { !isParked($0) && isOfAHiddenWorkspace($0) }), let owner = owner(of: key)
        {
            markFocused(key)
            return targetDisplay.map { switchDesk(to: workspaces[owner].id, on: $0) } ?? ([], [])
        }
        guard !outOfPlace.isEmpty else { return ([], []) }
        return (reassertEveryDisplay(), [])
    }

    /// What an observation means for one tracked window.
    private enum Refresh {
        case stays
        /// It is shown and now centred, at `frame`, on `display`, which is
        /// not its own, with the displays settled, and not at its own park
        /// point, still being moved by koko or held by koko's drag;
        /// `isAnswer` when it is the answer to koko's put-back
        /// (`TrackedWindow.putBackFrame`).
        case crosses(Display, frame: Frame, isAnswer: Bool)
        /// It is parked, yet centred on a display away from its park point.
        case escaped
        /// It stays, and it is zoned and answered koko's restore to `asked`
        /// wider or taller than that by more than `zoneFitTolerance`.
        case doesNotFit(asked: Frame)
    }

    /// A window as macOS identifies it now: its app and its CoreGraphics id.
    private struct Sighting: Hashable {
        let pid: Int32
        let windowID: UInt32
    }

    /// Refreshes a tracked window from its app's answer and says whether it
    /// stays, crosses to another display, or escaped its parked position.
    ///
    /// A parked window keeps its visibility and last shown frame. Seen at a
    /// park point (`isParkPoint`), it records the top-left macOS reports for
    /// it (`TrackedWindow.parkedTopLeft`) when it is not left alone, koko is
    /// not still moving it and the displays are settled (unchanged, with no
    /// re-assert pending); a window seen shown on its own display forgets
    /// that position. Seen anywhere else, which centres it on a display, it
    /// escaped when it is not left alone and the displays are settled. A
    /// park whose y macOS refused on a neighbour display is still at its park
    /// point's x, so it causes no re-park loop, and after a display change
    /// only the desk re-assert moves windows. A shown window's
    /// frame follows the answer only while its centre is on its own display
    /// (`TrackedWindow.display`), so a frame on no display is never kept,
    /// and never while koko is still moving it (`Observation.windowsBeingMoved`),
    /// when it stays whatever its position. Once koko is not moving it, the
    /// first sighting after koko's restore landed is the answer to that
    /// restore (`TrackedWindow.unansweredRestore`): an answer at another
    /// frame than the one koko asked for is the frame the app settled on,
    /// and any later frame on its own display other than the one seen last
    /// is a move by another app. Its free placement follows either
    /// (`followMove`), unless the frame is the one koko moved it below the
    /// bar from (`TrackedWindow.barMovedFrom`), with the window not left
    /// alone, the left mouse button up, the displays settled, crossings
    /// allowed (not a relaunch) and koko's drag not holding it. Nothing is
    /// restored in reply, so an app that resizes the window after every
    /// restore does not make koko loop. A zoned window's answer wider or
    /// taller than the frame koko asked for by more than
    /// `zoneFitTolerance`, outside show all, with the window not left alone,
    /// the displays settled, the left mouse button up and koko's drag not
    /// holding it (the user may be resizing it), `doesNotFit`: its app keeps a minimum size
    /// larger than its zone, which koko reports and does not fight. The
    /// asked frame, not the zone, is the measure: an accordion window is
    /// asked for its offset frame.
    /// A shown window centred on another
    /// connected display crosses there, unless it is at its own park point or
    /// koko's drag holds it (`drag`), when the drop decides; `apply` puts it
    /// back or adopts its frame (`cross`), not here.
    private mutating func refresh(
        _ key: WindowKey, from candidate: WindowCandidate, main: Display, observation: Observation,
        isSettled: Bool, allowsCrossings: Bool
    ) -> Refresh {
        guard var window = windows[key] else { return .stays }
        defer { windows[key] = window }
        window.isLeftAlone = candidate.isLeftAlone
        if let title = candidate.title, !title.isEmpty { window.fingerprint.title = title }

        let centre = candidate.frame.center
        guard case .shown(let previous) = window.visibility else {
            let isParkPoint = isParkPoint(of: window, at: candidate.frame, main: main)
            // Not one read before koko's park move landed, nor one seen with
            // the old displays' park points.
            if !window.isLeftAlone, isParkPoint, isSettled, !observation.windowsBeingMoved.contains(key) {
                window.parkedTopLeft = CGPoint(x: candidate.frame.x, y: candidate.frame.y)
            }
            return isSettled && !window.isLeftAlone && !isParkPoint ? .escaped : .stays
        }
        // The answer may predate koko's move of this window: its position
        // says nothing yet, so the recorded frame stands.
        if observation.windowsBeingMoved.contains(key) { return .stays }
        let answered = window.unansweredRestore
        window.unansweredRestore = nil
        let answersPutBack = answered != nil && answered == window.putBackFrame
        if answered != nil { window.putBackFrame = nil }
        if let display = displays.first(where: { $0.id == window.display }), display.frame.rect.contains(centre) {
            window.visibility = .shown(frame: candidate.frame)
            // Out of its park position for good: a stale one must not match a later frame.
            window.parkedTopLeft = nil
            // The answer is compared with the frame koko asked for; a later
            // frame with the frame seen last, not with the placement: a free
            // placement from another display is restored mapped, and that
            // answer, seen again, is still koko's.
            let isChanged = answered.map { candidate.frame != $0 } ?? (candidate.frame != previous)
            if isChanged, candidate.frame != window.barMovedFrom, !window.isLeftAlone, isSettled, allowsCrossings,
                !observation.isLeftMouseDown, drag.grab?.window != key
            {
                followMove(of: key, to: candidate.frame, on: display, isAnswer: answered != nil)
            }
            if let asked = answered, !window.isLeftAlone, isSettled, desk.view != .showingAll, isZoned(key),
                !observation.isLeftMouseDown, drag.grab?.window != key,
                candidate.frame.width > asked.width + Self.zoneFitTolerance
                    || candidate.frame.height > asked.height + Self.zoneFitTolerance
            {
                return .doesNotFit(asked: asked)
            }
            return .stays
        }
        // A restore in flight, or one that failed, leaves the window at its
        // park point, whose centre another display can hold when no parking
        // corner is clear or macOS put the park elsewhere; it has not crossed.
        // Its frame is not adopted.
        if !window.isLeftAlone,
            isAtParkPoint(window, topLeft: CGPoint(x: candidate.frame.x, y: candidate.frame.y))
        {
            return .stays
        }
        // A tall window dragged by its title can have its centre on a
        // neighbour display before the cursor: the drop decides, by the cursor.
        if drag.grab?.window == key { return .stays }
        guard isSettled, allowsCrossings,
            let destination = displays.first(where: { $0.id != window.display && $0.frame.rect.contains(centre) })
        else { return .stays }
        return .crosses(destination, frame: candidate.frame, isAnswer: answersPutBack)
    }

    /// A free window's placement follows a move or resize koko did not make
    /// (daily-workflow-gaps Issue 14): Raycast, Rectangle, the app itself, a
    /// script, and the frame its app answers koko's restore with when it
    /// differs from the one koko asked for (`isAnswer`, Issue 16). The free
    /// placement of the member `key` is in the active variant and current
    /// configuration, and takes `frame` on `display`, the window's own. An
    /// answer counts only for a placement centred on `display`: one centred
    /// on another display was restored mapped, and macOS's answer here, clamped
    /// on a smaller display, must not replace the window's frame there
    /// (Issue 13). Not during show all, nor for a member of a hidden
    /// workspace, as for a drop; a zoned member keeps its zone and goes back
    /// to it on the next restore.
    private mutating func followMove(of key: WindowKey, to frame: Frame, on display: Display, isAnswer: Bool) {
        let configuration = currentConfiguration
        guard desk.view != .showingAll, let owner = owner(of: key), !isHidden(workspaces[owner].id),
            let member = workspaces[owner].members.values.first(where: { $0.window == key })?.id,
            case .free(let placed, _)? = workspaces[owner].arrangements[configuration]?.placements[member],
            !isAnswer || display.frame.rect.contains(placed.center)
        else { return }
        workspaces[owner].arrangements[configuration]?.placements[member] = .free(frame: frame, display: display.id)
    }

    /// Whether the member `key` is placed in a zone in its workspace's
    /// arrangement for the current configuration.
    private func isZoned(_ key: WindowKey) -> Bool {
        guard let owner = owner(of: key),
            let member = workspaces[owner].members.values.first(where: { $0.window == key })?.id,
            case .zone? = workspaces[owner].arrangements[currentConfiguration]?.placements[member]
        else { return false }
        return true
    }

    /// One line of the size report: the app's name, the size it answered
    /// with and the size koko asked for, rounded to whole points.
    private static func zoneSizeLine(app: String, answer: Frame, asked: Frame) -> String {
        func size(_ frame: Frame) -> String { "\(Int(frame.width.rounded())) × \(Int(frame.height.rounded()))" }
        return "\(app) doesn't fit its zone: \(size(answer)) pt in \(size(asked))"
    }

    /// How many points wider or taller than the frame koko asked for a
    /// zoned window's answer may be and still count as fitting its zone
    /// (aeroespace-space's tolerance).
    private static let zoneFitTolerance: Double = 4

    /// How far, in points on each axis, an observed top-left may be from a
    /// window's park point and still count as at it.
    package static let parkPointTolerance: Double = 2

    /// Whether `topLeft` is within `parkPointTolerance` of where `window` is
    /// parked: the top-left macOS reported for it once its park landed or
    /// while parked (`TrackedWindow.parkedTopLeft`), or, before either, its
    /// computed park point on any connected display. Not only its own: a
    /// restore sets `TrackedWindow.display` to the restoring display before
    /// it is known to work, so a failed one leaves the window at the corner
    /// of the display it parked on.
    func isAtParkPoint(_ window: TrackedWindow, topLeft: CGPoint) -> Bool {
        let points = window.parkedTopLeft.map { [$0] } ?? displays.map { parkPosition(of: window, on: $0) }
        return points.contains {
            abs(topLeft.x - $0.x) <= Self.parkPointTolerance && abs(topLeft.y - $0.y) <= Self.parkPointTolerance
        }
    }

    /// Whether a parked `window` seen or landed at `frame` is at a park
    /// point: its centre is on no display, or its x is within
    /// `parkPointTolerance` of its computed park point's x on its own
    /// display. macOS refuses a park's y, not its x, so a park whose y it
    /// refused stays a park point even when a neighbour display then holds
    /// its centre; anywhere else on a display, the window escaped.
    func isParkPoint(of window: TrackedWindow, at frame: Frame, main: Display) -> Bool {
        guard displays.contains(where: { $0.frame.rect.contains(frame.center) }) else { return true }
        let point = parkPosition(of: window, on: parkingDisplay(of: window, main: main))
        return abs(frame.x - point.x) <= Self.parkPointTolerance
    }

    /// The tracked windows an app answered with in `observation`, under the
    /// same conditions as `windowsLeftAtParkPoint`: none while the session is
    /// locked or with no display, and not those koko is still moving. A window
    /// of an app that did not answer is not seen anywhere.
    package func windowsSeen(in observation: Observation) -> Set<WindowKey> {
        guard !observation.isSessionLocked, !observation.displays.isEmpty, mainDisplay != nil else { return [] }
        let tracked = Dictionary(
            windows.values.map { (Sighting(pid: $0.binding.pid, windowID: $0.binding.windowID), $0.key) },
            uniquingKeysWith: { first, _ in first })
        var keys: Set<WindowKey> = []
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates {
                guard let key = tracked[Sighting(pid: app.pid, windowID: candidate.windowID)],
                    !observation.windowsBeingMoved.contains(key)
                else { continue }
                keys.insert(key)
            }
        }
        return keys
    }

    /// The windows this state holds as shown that `observation` sees at
    /// their own park point: a restore that failed or that the app ignored
    /// left them there. Not those left alone in the observation, nor those
    /// koko is still moving (`Observation.windowsBeingMoved`). Asked of the
    /// state from before the observation, so a window the observation itself
    /// restores, parked until then, is not one. Sorted by key; moves nothing.
    package func windowsLeftAtParkPoint(in observation: Observation) -> [WindowKey] {
        guard !observation.isSessionLocked, !observation.displays.isEmpty, mainDisplay != nil else { return [] }
        let tracked = Dictionary(
            windows.values.map { (Sighting(pid: $0.binding.pid, windowID: $0.binding.windowID), $0) },
            uniquingKeysWith: { first, _ in first })
        var keys: [WindowKey] = []
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates {
                guard let window = tracked[Sighting(pid: app.pid, windowID: candidate.windowID)],
                    case .shown = window.visibility, !candidate.isLeftAlone,
                    !observation.windowsBeingMoved.contains(window.key),
                    isAtParkPoint(window, topLeft: CGPoint(x: candidate.frame.x, y: candidate.frame.y))
                else { continue }
                keys.append(window.key)
            }
        }
        return keys.sorted { $0.rawValue < $1.rawValue }
    }

    /// The frontmost app's focused window, as `observation` read it, when it
    /// is a shown window koko tracks other than `focusedWindow`, takes the
    /// focus as an activation of it would (`activate`, branch 1): it becomes
    /// the focused window and its workspace's most recently focused member,
    /// and its display the focused display. No activation may ever name it:
    /// a just-launched app's first window is focused before koko watches the
    /// app, and another app's late focus change can take the focus from it
    /// (MVP 03 Issue 21). A frontmost window koko does not track, a parked
    /// one, or none (a failed read reports none) changes nothing. `apply`
    /// runs it before the crossings, so that `cross` hands the keyboard to
    /// the frontmost window on its new display.
    private mutating func takeFrontmostFocus(from observation: Observation) {
        guard let pid = observation.frontmostPID, let windowID = observation.frontmostWindow,
            let window = windows.values.first(where: { $0.binding.pid == pid && $0.binding.windowID == windowID }),
            window.key != focusedWindow, case .shown = window.visibility
        else { return }
        markFocused(window.key)
        focusedWindow = window.key
        focusedDisplay = window.display
    }

    /// Ends the bare-desktop click's readings (`desktopClickDisplay`) once
    /// `observation` names a tracked window in front after an earlier one
    /// named none: the scans the click asks for first read Finder (or
    /// whatever has no tracked window) in front, so a tracked window in
    /// front later was focused after the click. A scan before macOS reports
    /// Finder in front can still name the window that lost the keyboard; it
    /// comes before any that names Finder, so it ends nothing.
    private mutating func followDesktopClick(from observation: Observation) {
        guard desktopClickDisplay != nil else { return }
        let isTrackedInFront =
            observation.frontmostPID.flatMap { pid in
                observation.frontmostWindow.map { windowID in
                    windows.values.contains { $0.binding.pid == pid && $0.binding.windowID == windowID }
                }
            } ?? false
        if !isTrackedInFront {
            desktopClickSawNoTrackedFront = true
        } else if desktopClickSawNoTrackedFront {
            desktopClickDisplay = nil
        }
    }
}
