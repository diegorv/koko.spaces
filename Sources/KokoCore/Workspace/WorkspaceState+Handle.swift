extension WorkspaceState {
    /// The core's one entry point (SW-13): applies an event and returns the
    /// effects the Engine must carry out. Pure and deterministic (SW-43).
    /// Before the first launch only `launched`, `setAccordionPadding`,
    /// `setWaitingPlaceSettings` and `setPointerFollowsDisplay` count:
    /// hotkeys start on the grant, before the launch has read the runtime
    /// state, and a digit must not announce a missing workspace that
    /// exists. After every event the accordion pass lays out each accordion
    /// stack the event changed (`relayoutAccordions`), wherever the change
    /// came from. Any other restore koko sends for a window clears its
    /// `TrackedWindow.barMovedFrom`, so that guard covers only the app's
    /// answer to koko's own move below the bar: a window koko restored
    /// since, seen over the bar again at that frame, is moved again. Every
    /// restore koko sends for a window sets its
    /// `TrackedWindow.unansweredRestore`, so the frame macOS answers it with
    /// is compared with the frame koko asked for, not with the frame seen
    /// before the restore.
    package mutating func handle(_ event: Event) -> [Effect] {
        var placed: WindowKey?
        var dropped: DropReport?
        return handle(event, acceptedFreePlacement: &placed, dropped: &dropped)
    }

    /// Also hands out what the pointer rule decided: `acceptedFreePlacement`,
    /// a window whose physical free placement it accepted, even when the
    /// drop requires no window-system effect; and `dropped`, on a mouse-up the
    /// launched core handles, the drag it dropped and the branch it took
    /// (`DropReport`), for the drop line alone.
    package mutating func handle(
        _ event: Event, acceptedFreePlacement: inout WindowKey?, dropped: inout DropReport?
    ) -> [Effect] {
        acceptedFreePlacement = nil
        dropped = nil
        if !isLaunched {
            switch event {
            case .launched, .setAccordionPadding, .setWaitingPlaceSettings, .setPointerFollowsDisplay: break
            default: return []
            }
        }
        let before = accordionLayouts()
        let barMovedBefore = windows.mapValues(\.barMovedFrom)
        let wasShowingAll = desk.view == .showingAll
        let firstNewKey = nextIDs.nextWindowKey
        var applied = apply(event, acceptedFreePlacement: &acceptedFreePlacement, dropped: &dropped)
        if wasShowingAll, desk.view != .showingAll, announcesShowAllEnded(event) { applied.append(Self.showAllEnded) }
        // Only an observation admits windows into a running desk; a launch
        // resets the counters, so no other event names a range.
        let admitted: Range<Int> = if case .observed = event { firstNewKey..<nextIDs.nextWindowKey } else { 0..<0 }
        let effects = relayoutAccordions(since: before, effects: applied, admitted: admitted)
        // A move below the bar in this event changed the value; keep that one.
        for case .restore(let key, _, _) in effects where windows[key]?.barMovedFrom == barMovedBefore[key] ?? nil {
            windows[key]?.barMovedFrom = nil
        }
        for case .restore(let key, _, let frame) in effects {
            windows[key]?.unansweredRestore = frame
        }
        return effects
    }

    private mutating func apply(
        _ event: Event, acceptedFreePlacement: inout WindowKey?, dropped: inout DropReport?
    ) -> [Effect] {
        switch event {
        case .launched(let persisted, let observation, let bootSession, let variants):
            guard let persisted, persisted.isResumable else {
                return firstLaunch(observation: observation, bootSession: bootSession, variants: variants)
            }
            return relaunch(from: persisted, observation: observation, bootSession: bootSession, variants: variants)
        case .observed(let observation):
            // Rescue follows the observed rule here rather than inside
            // `observe`, which `relaunch` runs with its effects dropped. Like
            // a newcomer, a stray waits for the button to be up (story 55).
            // After a display change only the desk re-assert moves windows:
            // one the change left off every display (an unplug before macOS
            // moves its windows, a wake while a display is slow to return)
            // waits for a settled observation. The profile is chosen first,
            // so the rule sees the displays classified by it; its
            // line joins the batch's last announcement, so the HUD shows
            // both.
            let isSettled = hasSameDisplays(as: observation) && !isDeskReassertPending
            let profileLine = chooseProfile(for: observation)
            let effects = observe(observation)
            guard isSettled, !observation.isSessionLocked, !observation.isLeftMouseDown else {
                return Self.joining(profileLine, into: effects)
            }
            return Self.joining(profileLine, into: effects + rescue(observation, whileRunning: true))
        case .parkLanded(let window, let topLeft):
            // Whatever the window's visibility now: a switch back may have
            // been handled before the landing, and a failed restore leaves
            // the window here. Only a landing at a park point counts
            // (`isParkPoint`), as for an observation of a parked window:
            // elsewhere the app ignored the move, or applies it later.
            guard let tracked = windows[window], let main = mainDisplay else { return [] }
            let size =
                switch tracked.visibility {
                case .shown(let frame): frame
                case .parked(let lastShown): lastShown
                }
            let landed = Frame(x: topLeft.x, y: topLeft.y, width: size.width, height: size.height)
            if isParkPoint(of: tracked, at: landed, main: main) { windows[window]?.parkedTopLeft = topLeft }
            return []
        case .activated(let pid, let focusedWindow):
            return activate(pid: pid, focusedWindow: focusedWindow)
        case .switchTo, .switchToNumber, .switchToOwnDisplay, .switchToPrevious:
            switch switchRoute(of: event) {
            case .success(.on(let display, let workspace))?: return switchTo(workspace, on: display)
            case .success(.ownDisplay(let workspace, let movesPointer))?:
                return switchToOwnDisplay(workspace, movesPointer: movesPointer)
            case .success(.previous(let display))?: return switchToPrevious(on: display)
            case .failure(.noWorkspace)?:
                guard case .switchToNumber(let number, _) = event else { return [] }
                return [Self.noWorkspace(number)]
            case .failure?, nil: return []
            }
        case .cycleZone:
            return cycleZone()
        case .putFrontWindowInZone(let number, let seats):
            return putFrontWindowInZone(number, seats: seats)
        case .sendFrontWindow(let number):
            return sendFrontWindow(toNumber: number)
        case .sendWindow(let key, let workspace):
            return sendWindow(key, to: workspace)
        case .putWindowInZone(let key, let number, let seats):
            return putWindowInZone(key, zone: number, seats: seats)
        case .focusWindow(let key):
            return focusWindow(key)
        case .focusDisplay(let display):
            return connected(display).map { focusDisplay($0) } ?? []
        case .newWorkspace:
            return newWorkspace()
        case .createWorkspace(let name, let display):
            guard case .success(let display) = displayActedOn(naming: display) else { return [] }
            return createWorkspace(named: name, on: display)
        case .cancelNewWorkspace:
            return cancelNewWorkspace()
        case .setBuildMode(let isOn):
            return setBuildMode(isOn)
        case .toggleBuildMode:
            return setBuildMode(desk.view != .building)
        case .chooseTemplate(let template, let display):
            return chooseTemplate(template, on: display)
        case .applyTemplate(let template, let workspace):
            return applyTemplate(template, to: workspace)
        case .setAccordion(let direction, let zone, let display):
            return setAccordion(direction, zone: zone, on: display)
        case .setAccordionPadding(let points):
            return setAccordionPadding(points)
        case .setWaitingPlaceSettings(let settings):
            waitingPlaceSettings = settings
            return []
        case .setPointerFollowsDisplay(let isOn):
            pointerFollowsDisplay = isOn
            return []
        case .appRulesChanged(let rules):
            appRules = rules
            return []
        case .displayProfilesChanged(let profiles, let active):
            // Profiles reaching a state that held none are the launch's (a
            // profile has no rules until added, so `koko profile add` cannot
            // match): they choose by the connected displays too, so a boot
            // with another profile's monitor connected starts with that
            // profile. Later events (`koko profile use`, a rule change) only
            // set them.
            let isFirst = displayProfiles.isEmpty
            // A profile removed (`koko profile remove`) takes its saved
            // arrangements with it. Only a name the core held and lost goes:
            // the launch's first event, from no profiles, deletes nothing.
            let names = Set(profiles.map(\.name))
            for removed in displayProfiles.map(\.name) where !names.contains(removed) {
                savedArrangements[removed] = nil
            }
            // A rule whose slot changed in place, in a profile kept with as
            // many rules, is a rename (`koko display-rule rename`): the
            // profile's saved arrangements follow the new name. Every other
            // change adds or removes a rule, or keeps every slot.
            for profile in profiles {
                guard let old = displayProfiles.first(where: { $0.name == profile.name }),
                    old.rules.count == profile.rules.count
                else { continue }
                for (before, after) in zip(old.rules.map(\.slot), profile.rules.map(\.slot)) where before != after {
                    savedArrangements[profile.name] = savedArrangements[profile.name].map {
                        SavedArrangement.renamingSlot(before, to: after, in: $0)
                    }
                }
            }
            displayProfiles = profiles
            activeProfile = active
            guard isFirst else { return [] }
            return chooseProfile(among: displays).map { [.announce($0)] } ?? []
        case .saveArrangement(let time):
            return saveArrangement(at: time)
        case .applyArrangement:
            return applySavedArrangement()
        case .removeArrangement(let combination):
            return removeArrangement(for: combination)
        case .cycleVariant:
            return cycleVariant()
        case .moveShownWorkspace(let direction):
            return moveShownWorkspace(direction)
        case .reorderWorkspace(let direction):
            return reorderWorkspace(direction)
        case .renumberWorkspace(let workspace, let number):
            return renumberWorkspace(workspace, to: number)
        case .moveWorkspaceToDisplay(let source, let destination):
            return moveWorkspaceToDisplay(from: source, to: destination)
        case .swapShownWorkspaces(let source, let destination):
            return swapShownWorkspaces(from: source, to: destination)
        case .chooseVariant(let index, let display):
            return chooseVariant(index, on: display)
        case .applyVariant(let index, let workspace):
            return applyVariant(index, to: workspace)
        case .gather(let display):
            return gather(on: display)
        case .addVariant(let name, let display):
            return addVariant(named: name, on: display)
        case .renameVariant(let index, let name, let display):
            return renameVariant(index, to: name, on: display)
        case .deleteVariant(let index, let display):
            return deleteVariant(index, on: display)
        case .createVariant(let name, let workspace):
            return createVariant(named: name, in: workspace)
        case .nameVariant(let index, let name, let workspace):
            return nameVariant(index, to: name, in: workspace)
        case .removeVariant(let index, let workspace):
            return removeVariant(index, in: workspace)
        case .seatApp(let app, let zone, let variant, let workspace):
            return seat(app, inZone: zone, ofVariant: variant, in: workspace)
        case .unseatApp(let app, let variant, let workspace):
            return unseat(app, ofVariant: variant, in: workspace)
        case .rename(let workspace, let name):
            return rename(workspace, to: name)
        case .showAll:
            return desk.view == .showingAll ? endShowAll() : showAll()
        case .delete(let workspace, let display, let into):
            let connected = display.flatMap { id in displays.contains { $0.id == id } ? id : nil }
            return (connected ?? targetDisplay).map { delete(workspace, into: into, on: $0) } ?? []
        case .pointer(let pointer):
            return track(pointer, acceptedFreePlacement: &acceptedFreePlacement, dropped: &dropped)
        case .quit(let time):
            return quit(at: time)
        }
    }

    /// `effects` with `line` added to their last announcement, else after
    /// them: an announcement replaces the one before it on the HUD.
    private static func joining(_ line: String?, into effects: [Effect]) -> [Effect] {
        guard let line else { return effects }
        guard let index = effects.lastIndex(where: { if case .announce = $0 { true } else { false } }),
            case .announce(let text) = effects[index]
        else { return effects + [.announce(line)] }
        var joined = effects
        joined[index] = .announce(text + "\n" + line)
        return joined
    }

    /// Whether `event`, when it took the desk out of show all, says so in
    /// the HUD: every hotkey, menu row and URL that ends it as a by-product
    /// does (the CLI refuses those during show all). The toggle itself, a
    /// launch and a display change end it on their own terms, silently.
    private func announcesShowAllEnded(_ event: Event) -> Bool {
        switch event {
        case .showAll, .launched, .observed: false
        default: true
        }
    }

    /// `display` when it is connected; nil for a display that is gone, which
    /// is no display to write `shown` for.
    func connected(_ display: DisplayID?) -> DisplayID? {
        display.flatMap { id in displays.contains { $0.id == id } ? id : nil }
    }

    /// The display a switch by workspace or `koko new` acts on: the one it
    /// names, or the target display when it names none (a menu row). A
    /// switch by number that names none goes to the workspace's own display
    /// instead (`switchRoute(of:)`). A named display that is not connected
    /// is `displayGone`: the event then changes nothing, never the focused
    /// display instead; no display named and no target display is
    /// `noTargetDisplay`.
    func displayActedOn(naming display: DisplayID?) -> Result<DisplayID, SwitchRefusal> {
        guard let display else { return targetDisplay.map { .success($0) } ?? .failure(.noTargetDisplay) }
        return connected(display).map { .success($0) } ?? .failure(.displayGone)
    }

    /// Workspace 1, shown on the main display in the normal view, with a
    /// copy of the default template there (OQ-6); with no main display it
    /// is shown nowhere until one is observed (`adoptDisplays`). Every other
    /// display gets an empty workspace (`assignWorkspacesToDisplays`). Each
    /// numbered workspace takes its `variants` entry (`adoptVariantDefinitions`)
    /// and starts on its first variant. Every
    /// managed window whose centre is on a display becomes a tracked, shown
    /// member of the workspace shown there, with a free placement on that
    /// display at its observed frame, and nothing on screen moves; managed
    /// windows centred on no display are rescued.
    private mutating func firstLaunch(
        observation: Observation, bootSession: BootSessionID, variants: [Int: [VariantDefinition]]
    ) -> [Effect] {
        let padding = accordionPadding
        let placeSettings = waitingPlaceSettings
        let followsDisplay = pointerFollowsDisplay
        self = WorkspaceState()
        accordionPadding = padding
        waitingPlaceSettings = placeSettings
        pointerFollowsDisplay = followsDisplay
        self.bootSession = bootSession
        displays = observation.displays.filter(\.isMain) + observation.displays.filter { !$0.isMain }

        let arrangement = mintDefaultArrangement()
        let workspace = Workspace(
            id: nextIDs.mintWorkspaceID(), number: 1, name: "Workspace 1",
            arrangements: [currentConfiguration: arrangement])
        workspaces = [workspace]

        if let main = mainDisplay { desk.shown[main.id] = workspace.id }
        assignWorkspacesToDisplays()
        adoptVariantDefinitions(variants, savedIn: nil)
        // No member yet, so nothing is placed by the variant left.
        for index in workspaces.indices { workspaces[index].activeVariant = 0 }
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates where eligibility.isManaged(candidate, of: app, at: observation.time) {
                guard let display = displays.first(where: { $0.frame.rect.contains(candidate.frame.center) }) else {
                    continue
                }
                joinWorkspace(shownOn: display, candidate, of: app)
            }
        }
        return rescue(observation)
    }
}
