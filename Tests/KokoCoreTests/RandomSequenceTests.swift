import KokoCore
import Testing

struct RandomSequenceTests {

    @Test(arguments: [1, 42, 20_261_117] as [UInt64])
    func `a thousand random events keep every invariant and the same seed replays to the same state`(seed: UInt64)
        throws
    {
        let first = try run(seed: seed)
        let second = try run(seed: seed)

        #expect(first == second, "seed \(seed)")
    }

    @Test(arguments: [1, 42, 20_261_117] as [UInt64])
    func `random first launches track windows, some of them left alone`(seed: UInt64) {
        var events = RandomEvents(seed: seed)
        var tracked: [TrackedWindow] = []
        for _ in 1...1_000 {
            var state = WorkspaceState()
            _ = state.handle(events.nextLaunched())
            tracked += state.windows.values
        }

        #expect(tracked.contains { !$0.isLeftAlone }, "seed \(seed)")
        #expect(tracked.contains { $0.isLeftAlone }, "seed \(seed)")
    }

    /// Guards the generator: a sequence in which no window ever joined, on
    /// the main display or another one, left,
    /// swapped a tab, got focus, was parked and restored by a switch, was
    /// sent to another workspace, hidden or shown on another display, or
    /// sent there by its key (`koko send --window`),
    /// escaped and was parked again, was seen
    /// parked on a display other than the main one and kept its workspace, appeared off
    /// every display and was rescued, survived a crash, a quit or a reboot,
    /// or was dragged, snapped, put in a zone by a hotkey or by its key
    /// (`koko zone --window`) or placed freely, changed workspace by
    /// crossing to another display dropped there, was put back from
    /// another display it was seen on,
    /// or moved by a new template, in which no workspace changed its active
    /// variant, none gained, renamed or lost a variant by the CLI's twins
    /// (`koko variant-add`, `variant-rename`, `variant-delete`), no app was
    /// seated or unseated by `seatApp` or `unseatApp` (`koko seat`,
    /// `koko unseat`), no window was focused by key (`koko focus`), no
    /// display was focused by `focusDisplay` (`koko focus-display`), no
    /// workspace moved to another display by ⌃⌥⌘⇧→ or ⌃⌥⌘⇧← or by
    /// `moveWorkspaceToDisplay` (`koko move-workspace`), no two displays
    /// swapped their workspaces by `swapShownWorkspaces` (`koko swap`), no
    /// workspace took another number by ⌃⌥⌘→ or ⌃⌥⌘← (`reorderWorkspace`), no
    /// accordion stack was laid out, in which no digit switched or found no
    /// workspace, or in which build mode was never entered and left, never
    /// entered on a display other than the main one, never kept through a
    /// switch of another display, no
    /// workspace renamed, no new workspace cancelled or none created without
    /// the prompt (`koko new`), or in which show all
    /// never restored a window and never ended, or no workspace, active or
    /// not, was deleted and no delete refused for want of a spare workspace,
    /// or in which no display was plugged in or unplugged, no lid closed and
    /// no other display made main while windows were tracked, no unplug hid
    /// a shown workspace with members and no replug showed it again, or no
    /// display but the main one was ever given a workspace, or no switch
    /// with two displays or more left the other displays untouched, or no
    /// new window joined its app's rule's workspace and switched a display
    /// to it, or no zoned window was reported for not fitting its zone, or
    /// no variant change sent a window to an empty zone other than the one
    /// that overlaps its old zone most, or no switch or `koko new` named a
    /// display that is gone,
    /// would keep the invariants without testing them. Such an event must
    /// change nothing.
    @Test(arguments: [1, 42, 20_261_117] as [UInt64])
    func
        `random events make windows join, leave, swap tabs, get focus, switch workspaces, by number too, get sent, escape, come back after a crash, a quit or a reboot, drop where they are dragged and follow a new template`(
            seed: UInt64
        ) throws
    {
        var events = RandomEvents(seed: seed)
        var state = WorkspaceState()
        var joins = 0
        var joinsOnAnotherDisplay = 0
        var leaves = 0
        var tabSwaps = 0
        var focuses = 0
        var quits = 0
        var rematched = 0
        var crashRelaunches = 0
        var quitRelaunches = 0
        var rebootRelaunches = 0
        var reparks = 0
        var parkedSeenOnAnotherDisplay = 0
        var rescues = 0
        var switches = 0
        var numberSwitches = 0
        var missingNumbers = 0
        var sends = 0
        var crossDisplaySends = 0
        var windowSends = 0
        var newWorkspaces = 0
        var createWorkspaces = 0
        var cancels = 0
        var buildModeEntries = 0
        var buildModeExits = 0
        var buildModeOffMain = 0
        var templateMoves = 0
        var templateApplies = 0
        var renames = 0
        var showAlls = 0
        var showAllEnds = 0
        var deletes = 0
        var activeDeletes = 0
        var refusedLastDeletes = 0
        var parks = 0
        var restores = 0
        var arms = 0
        var snaps = 0
        var zonePuts = 0
        var windowZonePuts = 0
        var variantChanges = 0
        var cliVariantAdds = 0
        var cliVariantRenames = 0
        var cliVariantDeletes = 0
        var seatChanges = 0
        var unseatChanges = 0
        var windowFocuses = 0
        var displayFocuses = 0
        var variantApplies = 0
        var spreads = 0
        var accordionRelayouts = 0
        var seatedJoins = 0
        var gathers = 0
        var freeDrops = 0
        var putBacks = 0
        var crossingsByDrop = 0
        var plugs = 0
        var unplugs = 0
        var lidCloses = 0
        var mainDisplayChanges = 0
        var unplugHides = 0
        var replugRestores = 0
        var otherDisplayWorkspaces = 0
        var switchesLeavingTheOtherDisplays = 0
        var ruledJoins = 0
        var ruledSwitches = 0
        var seatsOnTheOtherDisplay = 0
        var workspaceMoves = 0
        var displaySwaps = 0
        var displayMoves = 0
        var reorders = 0
        var zoneSizeReports = 0
        var goneDisplayEvents = 0
        var switchesBesideTheBuildDisplay = 0
        var placesFromQuits = 0
        var expiredPlaces = 0
        var placesAtSameBootLaunches = 0
        // Twenty times the other tests' length: crossings by a drop need a
        // second display and a drag that ends there, a template that moves
        // a window needs a member in a zone, a new window seated on the
        // other display needs both, and a variant change that spreads a
        // window needs a zoned member and a variant without its placement,
        // which a thousand events do not reach for every seed.
        for step in 1...20_000 {
            let event = try events.next(after: state)
            let before = state
            let effects = state.handle(event)
            events.apply(effects)
            let violations = state.invariantViolations()
            if !violations.isEmpty {
                Issue.record("seed \(seed), step \(step), \(event): \(violations)")
                break
            }
            // A snap's restore is counted as a snap, not as a switch's restore.
            let switchEffects = if case .pointer = event { [Effect]() } else { effects }
            for effect in switchEffects {
                switch effect {
                case .park: parks += 1
                case .restore: restores += 1
                case .focus, .activateKoko, .movePointer, .announce: break
                }
            }
            switch event {
            case .observed(let observation):
                let lines = effects.compactMap { effect -> String? in
                    if case .announce(let line) = effect { line } else { nil }
                }
                if lines.contains(where: { $0.contains("doesn't fit its zone") }) { zoneSizeReports += 1 }
                if lines.contains(where: { $0.contains(" moved back to ") }) { putBacks += 1 }
                reparks += effects.count { if case .park = $0 { true } else { false } }
                parkedSeenOnAnotherDisplay += Self.parkedWindowsKept(
                    onAnotherDisplayIn: observation, before: before, after: state)
                rescues += effects.count {
                    if case .restore(let window, _, _) = $0 { before.windows[window] == nil } else { false }
                }
                joins += state.windows.keys.count { before.windows[$0] == nil }
                seatedJoins += Self.newWindowsInAZone(before: before, after: state)
                joinsOnAnotherDisplay += state.windows.values.count {
                    before.windows[$0.key] == nil && $0.display != state.mainDisplay?.id
                }
                leaves += before.windows.keys.count { state.windows[$0] == nil }
                placesFromQuits += state.waitingPlaces.count { place in
                    !place.isProvisional && !before.waitingPlaces.contains { $0.member == place.member }
                }
                expiredPlaces += before.waitingPlaces.count { place in
                    !place.isProvisional && !state.waitingPlaces.contains { $0.member == place.member }
                }
                tabSwaps += state.windows.values.count {
                    before.windows[$0.key].map(\.binding.windowID) ?? $0.binding.windowID != $0.binding.windowID
                }
                // Display changes that met tracked windows.
                if !before.windows.isEmpty, let oldMain = before.mainDisplay, let main = state.mainDisplay {
                    if state.displays.count > before.displays.count { plugs += 1 }
                    if state.displays.count < before.displays.count { unplugs += 1 }
                    if oldMain.id != main.id {
                        if state.displays.contains(where: { $0.id == oldMain.id }) {
                            mainDisplayChanges += 1
                        } else {
                            lidCloses += 1
                        }
                    }
                }
                let ruled = Self.ruledJoins(in: observation, before: before, after: state)
                ruledJoins += ruled
                if ruled > 0, state.desk.shown != before.desk.shown { ruledSwitches += 1 }
                seatsOnTheOtherDisplay += Self.seatsOnTheOtherDisplay(in: observation, before: before, after: state)
                unplugHides += Self.workspacesHiddenAsReturning(before: before, after: state)
                replugRestores += Self.returningWorkspacesShownAgain(before: before, after: state)
            case .activated:
                if state.workspaces.map(\.lastFocused) != before.workspaces.map(\.lastFocused) { focuses += 1 }
            case .launched(let persisted, _, let bootSession, _):
                guard persisted != nil else { break }
                let kept = state.windows.keys.count { before.windows[$0] != nil }
                if bootSession == before.bootSession {
                    rematched += kept
                    if before.cleanShutdown { quitRelaunches += 1 } else { crashRelaunches += 1 }
                    placesAtSameBootLaunches += state.waitingPlaces.count { place in
                        !before.waitingPlaces.contains { $0.member == place.member }
                    }
                } else {
                    rebootRelaunches += 1
                    #expect(kept == 0, "seed \(seed): a window record survived a reboot")
                    // Each record is a waiting place of its workspace, or a
                    // window of the launch observation filled it there.
                    let records = before.workspaces.flatMap { workspace in
                        workspace.members.values.filter { before.windows[$0.window] != nil }
                            .map { (workspace: workspace.id, member: $0.id) }
                    }
                    #expect(
                        records.allSatisfy { record in
                            state.waitingPlaces.contains {
                                $0.member == record.member && $0.workspace == record.workspace
                            }
                                || state.workspaces.first { $0.id == record.workspace }?.members[record.member] != nil
                        },
                        "seed \(seed), step \(step): a window record is neither waiting nor filled after a reboot")
                }
            case .quit:
                quits += 1
            case .switchTo:
                if Self.shownOnTheMainDisplay(state) != Self.shownOnTheMainDisplay(before) { switches += 1 }
            case .switchToNumber:
                if effects.contains(where: { if case .announce = $0 { true } else { false } }) {
                    missingNumbers += 1
                } else if Self.shownOnTheMainDisplay(state) != Self.shownOnTheMainDisplay(before) {
                    numberSwitches += 1
                }
            case .sendFrontWindow:
                Self.expectSeatsUntouched(by: event, before: before, after: state, seed: seed, step: step)
                if effects.contains(where: { if case .park = $0 { true } else { false } }) { sends += 1 }
                // Only a send to a workspace another display shows restores the window, or
                // during show all one of a hidden workspace's window to the workspace its display shows.
                if effects.contains(where: { if case .restore = $0 { true } else { false } }) { crossDisplaySends += 1 }
            case .sendWindow(let key, _):
                Self.expectSeatsUntouched(by: event, before: before, after: state, seed: seed, step: step)
                if Self.windowsThatChangedWorkspace(before: before, after: state) > 0 { windowSends += 1 }
                Self.expectFocusUntouched(by: key, effects: effects, before: before, after: state, seed: seed)
            case .newWorkspace:
                newWorkspaces += 1
            case .createWorkspace:
                if state.workspaces.count > before.workspaces.count, state.desk.view != .building,
                    state.namePrompt == nil
                {
                    createWorkspaces += 1
                }
            case .cancelNewWorkspace:
                if state.workspaces.count < before.workspaces.count { cancels += 1 }
            case .setBuildMode, .toggleBuildMode:
                if before.desk.view != .building, state.desk.view == .building { buildModeEntries += 1 }
                if before.desk.view == .building, state.desk.view == .normal { buildModeExits += 1 }
            case .chooseTemplate:
                if !effects.isEmpty { templateMoves += 1 }
            case .applyTemplate:
                if state.workspaces.map(\.arrangements) != before.workspaces.map(\.arrangements) {
                    templateApplies += 1
                }
            case .rename:
                if state.workspaces.map(\.name) != before.workspaces.map(\.name) { renames += 1 }
            case .pointer(.down):
                if state.drag != .idle { arms += 1 }
            case .pointer(.up):
                if !effects.isEmpty {
                    snaps += 1
                } else if Self.windowsThatChangedWorkspace(before: before, after: state) > 0 {
                    crossingsByDrop += 1
                } else if state.workspaces != before.workspaces {
                    freeDrops += 1
                }
            case .showAll:
                if before.desk.view == .building, state != before {
                    Issue.record("seed \(seed), step \(step): show all while building changed something")
                }
                if state.desk.view == .showingAll, !effects.isEmpty { showAlls += 1 }
            case .delete(let workspace, _, _):
                if state.workspaces.count < before.workspaces.count {
                    deletes += 1
                    if workspace == Self.shownOnTheMainDisplay(before) { activeDeletes += 1 }
                } else if before.workspaces.count <= before.displays.count,
                    workspace == Self.shownOnTheMainDisplay(before)
                {
                    refusedLastDeletes += 1
                }
            case .putFrontWindowInZone(_, let seats):
                if !seats, before.desk.view != .building {
                    Self.expectSeatsUntouched(by: event, before: before, after: state, seed: seed, step: step)
                }
                if state.workspaces.map(\.arrangements) != before.workspaces.map(\.arrangements) { zonePuts += 1 }
            case .putWindowInZone(let key, _, let seats):
                if !seats, before.desk.view != .building {
                    Self.expectSeatsUntouched(by: event, before: before, after: state, seed: seed, step: step)
                }
                if state.workspaces.map(\.arrangements) != before.workspaces.map(\.arrangements) {
                    windowZonePuts += 1
                }
                Self.expectFocusUntouched(by: key, effects: effects, before: before, after: state, seed: seed)
            case .cycleVariant, .chooseVariant, .addVariant, .renameVariant, .deleteVariant:
                let active = { (state: WorkspaceState) in state.workspaces.map { [$0.id.rawValue, $0.activeVariant] } }
                if active(state) != active(before) { variantChanges += 1 }
                if Self.spreadAWindow(before: before, after: state) { spreads += 1 }
                #expect(
                    Self.windowsThatChangedWorkspace(before: before, after: state) == 0,
                    "seed \(seed), step \(step): \(event) gathered")
            case .applyVariant:
                let active = { (state: WorkspaceState) in state.workspaces.map { [$0.id.rawValue, $0.activeVariant] } }
                if active(state) != active(before) { variantApplies += 1 }
                #expect(
                    Self.windowsThatChangedWorkspace(before: before, after: state) == 0,
                    "seed \(seed), step \(step): \(event) gathered")
            case .gather:
                if Self.windowsThatChangedWorkspace(before: before, after: state) > 0 { gathers += 1 }
            case .createVariant, .nameVariant, .removeVariant:
                let total = { (state: WorkspaceState) in state.workspaces.reduce(0) { $0 + $1.variants.count } }
                let names = { (state: WorkspaceState) in state.workspaces.map { $0.variants.map(\.name) } }
                if case .createVariant = event, total(state) > total(before) { cliVariantAdds += 1 }
                if case .nameVariant = event, total(state) == total(before), names(state) != names(before) {
                    cliVariantRenames += 1
                }
                if case .removeVariant = event, total(state) < total(before) { cliVariantDeletes += 1 }
                #expect(
                    Self.windowsThatChangedWorkspace(before: before, after: state) == 0,
                    "seed \(seed), step \(step): \(event) gathered")
            case .seatApp, .unseatApp:
                var others = state
                others.workspaces = before.workspaces
                if !effects.isEmpty || others != before {
                    Issue.record("seed \(seed), step \(step), \(event): a seat event moved something besides seats")
                }
                if state.workspaces != before.workspaces {
                    if case .seatApp = event { seatChanges += 1 } else { unseatChanges += 1 }
                }
            case .focusWindow:
                if state != before {
                    Issue.record("seed \(seed), step \(step), \(event): focusWindow changed the state")
                }
                if effects.count == 1, case .focus = effects[0] { windowFocuses += 1 }
            case .focusDisplay(let display):
                var others = state
                others.focusedDisplay = before.focusedDisplay
                others.desktopClickDisplay = before.desktopClickDisplay
                others.focusHistory = before.focusHistory
                for index in others.workspaces.indices where before.workspaces.indices.contains(index) {
                    others.workspaces[index].lastFocused = before.workspaces[index].lastFocused
                }
                let movesAWindow = effects.contains {
                    switch $0 {
                    case .park, .restore, .announce: true
                    case .focus, .activateKoko, .movePointer: false
                    }
                }
                if others != before || movesAWindow {
                    Issue.record("seed \(seed), step \(step), \(event): focusDisplay changed more than the focus")
                }
                if before.focusedDisplay != display, state.focusedDisplay == display { displayFocuses += 1 }
            case .moveShownWorkspace:
                if before.desk.shown.keys.contains(where: { source in
                    before.desk.shown.keys.contains {
                        Self.workspaceMoved(from: source, to: $0, before: before, after: state)
                    }
                }) {
                    workspaceMoves += 1
                }
            case .moveWorkspaceToDisplay(let source, let destination):
                if Self.workspaceMoved(from: source, to: destination, before: before, after: state) {
                    displayMoves += 1
                }
            case .swapShownWorkspaces:
                if Self.twoDisplaysSwapped(before: before, after: state) { displaySwaps += 1 }
            case .reorderWorkspace, .renumberWorkspace:
                // Apart from numbers, names and order, the workspaces stay as they were.
                let unnumbered = { (state: WorkspaceState) in
                    state.workspaces.sorted { $0.id.rawValue < $1.id.rawValue }.map { workspace in
                        var workspace = workspace
                        workspace.number = nil
                        workspace.name = ""
                        return workspace
                    }
                }
                var others = state
                others.workspaces = before.workspaces
                others.appRules = before.appRules
                others.displayProfiles = before.displayProfiles
                let isAnnounceOnly = effects.allSatisfy { if case .announce = $0 { true } else { false } }
                if others != before || unnumbered(state) != unnumbered(before) || !isAnnounceOnly {
                    Issue.record("seed \(seed), step \(step), \(event): a reorder changed more than the numbers")
                }
                let numbers = { (state: WorkspaceState) in Set(state.workspaces.map { [$0.id.rawValue, $0.number] }) }
                if numbers(state) != numbers(before) { reorders += 1 }
            case .pointer(.dragged), .pointer(.shiftChanged), .parkLanded, .switchToOwnDisplay, .switchToPrevious,
                .cycleZone,
                .setAccordion, .setAccordionPadding, .setWaitingPlaceSettings, .setPointerFollowsDisplay,
                .appRulesChanged, .displayProfilesChanged,
                .saveArrangement, .applyArrangement, .removeArrangement:
                break
            }
            if let gone = Self.goneDisplay(namedBy: event, in: before) {
                if !effects.isEmpty || state != before {
                    Issue.record(
                        "seed \(seed), step \(step), \(event): naming \(gone.key), which is gone, changed something")
                }
                goneDisplayEvents += 1
            }
            if Self.relaysOutAnAccordionStack(effects, before: before, after: state) { accordionRelayouts += 1 }
            if let build = before.desk.buildDisplay, case .switchTo(_, let display?) = event, display != build,
                before.displays.contains(where: { $0.id == display })
            {
                if state.desk.view != .building || state.desk.buildDisplay != build
                    || state.namePrompt != before.namePrompt
                {
                    Issue.record(
                        "seed \(seed), step \(step), \(event): a switch beside the build display ended build mode")
                }
                switchesBesideTheBuildDisplay += 1
            }
            switch Self.switchLeftTheOtherDisplaysAlone(event: event, before: before, after: state, effects: effects) {
            case true?: switchesLeavingTheOtherDisplays += 1
            case false?: Issue.record("seed \(seed), step \(step), \(event): a switch touched another display")
            case nil: break
            }
            if before.desk.view == .showingAll, state.desk.view != .showingAll { showAllEnds += 1 }
            if let build = state.desk.buildDisplay, build != before.desk.buildDisplay, build != state.mainDisplay?.id {
                buildModeOffMain += 1
            }
            if state.desk.shown.keys.contains(where: { $0 != state.mainDisplay?.id && before.desk.shown[$0] == nil }) {
                otherDisplayWorkspaces += 1
            }
        }

        #expect(joins > 0, "seed \(seed)")
        #expect(joinsOnAnotherDisplay > 0, "seed \(seed)")
        #expect(leaves > 0, "seed \(seed)")
        #expect(tabSwaps > 0, "seed \(seed)")
        #expect(focuses > 0, "seed \(seed)")
        #expect(quits > 0, "seed \(seed)")
        #expect(rematched > 0, "seed \(seed)")
        #expect(crashRelaunches > 0, "seed \(seed)")
        #expect(quitRelaunches > 0, "seed \(seed)")
        #expect(reparks > 0, "seed \(seed)")
        #expect(parkedSeenOnAnotherDisplay > 0, "seed \(seed)")
        #expect(rescues > 0, "seed \(seed)")
        #expect(rebootRelaunches > 0, "seed \(seed)")
        #expect(switches > 0, "seed \(seed)")
        #expect(numberSwitches > 0, "seed \(seed)")
        #expect(missingNumbers > 0, "seed \(seed)")
        #expect(sends > 0, "seed \(seed)")
        #expect(crossDisplaySends > 0, "seed \(seed)")
        #expect(windowSends > 0, "seed \(seed)")
        #expect(newWorkspaces > 0, "seed \(seed)")
        #expect(createWorkspaces > 0, "seed \(seed)")
        #expect(cancels > 0, "seed \(seed)")
        #expect(buildModeEntries > 0, "seed \(seed)")
        #expect(buildModeExits > 0, "seed \(seed)")
        #expect(buildModeOffMain > 0, "seed \(seed)")
        #expect(templateMoves > 0, "seed \(seed)")
        #expect(templateApplies > 0, "seed \(seed)")
        #expect(renames > 0, "seed \(seed)")
        #expect(showAlls > 0, "seed \(seed)")
        #expect(showAllEnds > 0, "seed \(seed)")
        #expect(deletes > 0, "seed \(seed)")
        #expect(activeDeletes > 0, "seed \(seed)")
        #expect(refusedLastDeletes > 0, "seed \(seed)")
        #expect(parks > 0, "seed \(seed)")
        #expect(restores > 0, "seed \(seed)")
        #expect(arms > 0, "seed \(seed)")
        #expect(snaps > 0, "seed \(seed)")
        #expect(zonePuts > 0, "seed \(seed)")
        #expect(windowZonePuts > 0, "seed \(seed)")
        #expect(variantChanges > 0, "seed \(seed)")
        #expect(variantApplies > 0, "seed \(seed)")
        #expect(cliVariantAdds > 0, "seed \(seed)")
        #expect(cliVariantRenames > 0, "seed \(seed)")
        #expect(cliVariantDeletes > 0, "seed \(seed)")
        #expect(seatChanges > 0, "seed \(seed)")
        #expect(unseatChanges > 0, "seed \(seed)")
        #expect(windowFocuses > 0, "seed \(seed)")
        #expect(displayFocuses > 0, "seed \(seed)")
        #expect(spreads > 0, "seed \(seed)")
        #expect(goneDisplayEvents > 0, "seed \(seed)")
        #expect(switchesBesideTheBuildDisplay > 0, "seed \(seed)")
        #expect(accordionRelayouts > 0, "seed \(seed)")
        #expect(seatedJoins > 0, "seed \(seed)")
        #expect(gathers > 0, "seed \(seed)")
        #expect(freeDrops > 0, "seed \(seed)")
        #expect(putBacks > 0, "seed \(seed)")
        #expect(crossingsByDrop > 0, "seed \(seed)")
        #expect(plugs > 0, "seed \(seed)")
        #expect(unplugs > 0, "seed \(seed)")
        #expect(lidCloses > 0, "seed \(seed)")
        #expect(mainDisplayChanges > 0, "seed \(seed)")
        #expect(unplugHides > 0, "seed \(seed)")
        #expect(replugRestores > 0, "seed \(seed)")
        #expect(otherDisplayWorkspaces > 0, "seed \(seed)")
        #expect(switchesLeavingTheOtherDisplays > 0, "seed \(seed)")
        #expect(ruledJoins > 0, "seed \(seed)")
        #expect(ruledSwitches > 0, "seed \(seed)")
        #expect(seatsOnTheOtherDisplay > 0, "seed \(seed)")
        #expect(workspaceMoves > 0, "seed \(seed)")
        #expect(displaySwaps > 0, "seed \(seed)")
        #expect(displayMoves > 0, "seed \(seed)")
        #expect(reorders > 0, "seed \(seed)")
        #expect(zoneSizeReports > 0, "seed \(seed)")
        #expect(placesFromQuits > 0, "seed \(seed)")
        #expect(expiredPlaces > 0, "seed \(seed)")
        #expect(placesAtSameBootLaunches > 0, "seed \(seed)")
    }

    /// True when `effects` restore a window that stayed shown in the same
    /// accordion zone, with the same placement, on the same display, while
    /// that zone's stack, mark or the padding changed: only the accordion
    /// pass restores such a window. A window that joined, left, was parked
    /// or shown, or got a zone of a new template brings its own restore, and
    /// a variant change restores every member of the variant it activates,
    /// so neither counts.
    private static func relaysOutAnAccordionStack(
        _ effects: [Effect], before: WorkspaceState, after: WorkspaceState
    ) -> Bool {
        struct Place: Equatable {
            let workspace: WorkspaceID
            let activeVariant: Int
            let display: Display
            let placement: Placement
            let zone: Zone
            let stack: Set<WindowKey>
        }
        func places(_ state: WorkspaceState) -> [WindowKey: Place] {
            var places: [WindowKey: Place] = [:]
            for display in state.displays {
                guard let workspace = state.shownWorkspace(on: display.id),
                    let arrangement = workspace.arrangements[state.currentConfiguration]
                else { continue }
                for zone in arrangement.zoneLayout?.zones ?? [] {
                    let stack = Set(
                        workspace.members.values.compactMap { member -> WindowKey? in
                            guard case .zone(zone.id, _)? = arrangement.placements[member.id],
                                state.windows[member.window]?.isLeftAlone == false
                            else { return nil }
                            return member.window
                        })
                    for member in workspace.members.values {
                        let key = member.window
                        guard stack.contains(key),
                            case .shown? = state.windows[key]?.visibility,
                            let placement = arrangement.placements[member.id]
                        else { continue }
                        places[key] = Place(
                            workspace: workspace.id, activeVariant: workspace.activeVariant, display: display,
                            placement: placement, zone: zone, stack: stack)
                    }
                }
            }
            return places
        }
        let old = places(before)
        let new = places(after)
        return effects.contains { effect in
            guard case .restore(let window, _, _) = effect, let was = old[window], let now = new[window],
                was.workspace == now.workspace, was.activeVariant == now.activeVariant,
                was.display == now.display, was.placement == now.placement, was.zone.id == now.zone.id,
                was.zone.accordion != nil || now.zone.accordion != nil
            else { return false }
            return was.stack != now.stack || was.zone.accordion != now.zone.accordion
                || before.accordionPadding != after.accordionPadding
        }
    }

    /// What an `activated` or `observed` event did, as the guard below counts it.
    private enum Outcome: Hashable {
        /// An activation of a window the core does not track, of a shown one
        /// or of a parked one, in the view the desk was in.
        case activatedUntracked(DeskView)
        case activatedShown(DeskView)
        case activatedParked(DeskView)
        /// A parked window whose app has a shown member here: that one is focused.
        case focusedShownWindowOfTheApp
        case broughtIntoBuild
        case activationSwitch
        /// A left-alone window back out of place in another workspace switched the desk.
        case comebackSwitch
        /// A left-alone parked member of the active workspace back: restored.
        case comebackRestore
    }

    /// Guards the generator for the ⌘Tab and Dock rules: a sequence in which
    /// shown, parked or untracked windows were never activated in the normal
    /// and building views, an activation branch never ran, or no left-alone
    /// window came back out of place, would keep the invariants without
    /// testing those rules.
    @Test(arguments: [1, 42, 20_261_117] as [UInt64])
    func `random events activate shown, parked and untracked windows in both views and bring left-alone windows back`(
        seed: UInt64
    ) throws {
        var events = RandomEvents(seed: seed)
        var state = WorkspaceState()
        var outcomes: [Outcome: Int] = [:]
        // Building views are short and few windows are parked while left
        // alone, so this takes longer than the other sequences.
        for step in 1...8_000 {
            let event = try events.next(after: state)
            let before = state
            let effects = state.handle(event)
            events.apply(effects)
            let violations = state.invariantViolations()
            if !violations.isEmpty {
                Issue.record("seed \(seed), step \(step), \(event): \(violations)")
                break
            }
            let view = before.desk.view
            let switched = Self.shownOnTheMainDisplay(state) != Self.shownOnTheMainDisplay(before)
            switch event {
            case .activated(let pid, let focusedWindow):
                let window = before.windows.values.first {
                    $0.binding.pid == pid && $0.binding.windowID == focusedWindow
                }
                guard let window else {
                    outcomes[.activatedUntracked(view), default: 0] += 1
                    break
                }
                guard case .parked = window.visibility else {
                    outcomes[.activatedShown(view), default: 0] += 1
                    break
                }
                outcomes[.activatedParked(view), default: 0] += 1
                if switched {
                    outcomes[.activationSwitch, default: 0] += 1
                } else if effects.count == 1, case .focus = effects[0] {
                    outcomes[.focusedShownWindowOfTheApp, default: 0] += 1
                } else if effects.count == 2, case .restore = effects[0], case .announce = effects[1] {
                    outcomes[.broughtIntoBuild, default: 0] += 1
                }
            case .observed:
                if switched {
                    outcomes[.comebackSwitch, default: 0] += 1
                } else if effects.contains(where: {
                    // A rescue restores a window the state did not track before.
                    if case .restore(let window, _, _) = $0 { before.windows[window] != nil } else { false }
                }) {
                    outcomes[.comebackRestore, default: 0] += 1
                }
            case .launched, .switchTo, .switchToNumber, .switchToOwnDisplay, .switchToPrevious, .cycleZone,
                .putFrontWindowInZone,
                .sendFrontWindow, .sendWindow, .putWindowInZone, .focusWindow, .focusDisplay, .newWorkspace,
                .createWorkspace,
                .cancelNewWorkspace, .setBuildMode, .toggleBuildMode, .chooseTemplate, .applyTemplate, .cycleVariant,
                .chooseVariant,
                .applyVariant, .gather, .addVariant, .renameVariant, .deleteVariant, .createVariant, .nameVariant,
                .removeVariant, .seatApp, .unseatApp,
                .rename, .showAll, .delete, .pointer, .quit,
                .parkLanded, .setAccordion, .setAccordionPadding, .setWaitingPlaceSettings, .setPointerFollowsDisplay,
                .appRulesChanged,
                .displayProfilesChanged, .saveArrangement, .applyArrangement, .removeArrangement, .moveShownWorkspace,
                .reorderWorkspace, .renumberWorkspace, .moveWorkspaceToDisplay, .swapShownWorkspaces:
                break
            }
        }

        let expected: [Outcome] = [
            .activatedUntracked(.normal), .activatedUntracked(.building), .activatedShown(.normal),
            .activatedShown(.building), .activatedParked(.normal), .activatedParked(.building),
            .focusedShownWindowOfTheApp, .broughtIntoBuild, .activationSwitch, .comebackSwitch, .comebackRestore,
        ]
        for outcome in expected {
            #expect(outcomes[outcome, default: 0] > 0, "seed \(seed): no \(outcome)")
        }
    }

    /// The workspace shown on `state`'s main display, whichever display that is.
    private static func shownOnTheMainDisplay(_ state: WorkspaceState) -> WorkspaceID? {
        state.mainDisplay.flatMap { state.desk.shown[$0.id] }
    }

    /// The display a switch or `createWorkspace` names when it is not
    /// connected in `state`, which then changes nothing; nil otherwise.
    private static func goneDisplay(namedBy event: Event, in state: WorkspaceState) -> DisplayID? {
        let named: DisplayID? =
            switch event {
            case .switchTo(_, let display), .switchToNumber(_, let display), .createWorkspace(_, let display): display
            default: nil
            }
        return named.flatMap { id in state.displays.contains { $0.id == id } ? nil : id }
    }

    /// For a switch event, or a `createWorkspace`, which switches to the
    /// workspace it creates, outside show all, with two displays or more, that
    /// changed `desk.shown`: whether it changed one display's entry alone and
    /// left every window shown on another display where it was, with no
    /// effect. Nil for any other step. Show all is left out: ending it parks
    /// the windows it restored on every display. So is a switch while a desk
    /// re-assert is pending after a display change: its re-assert of every
    /// display puts in place the windows macOS moved onto another display.
    private static func switchLeftTheOtherDisplaysAlone(
        event: Event, before: WorkspaceState, after: WorkspaceState, effects: [Effect]
    ) -> Bool? {
        switch event {
        case .switchTo, .switchToNumber, .switchToPrevious, .createWorkspace: break
        default: return nil
        }
        guard before.desk.view != .showingAll, !before.isDeskReassertPending, before.displays.count > 1,
            after.desk.shown != before.desk.shown
        else { return nil }
        let changed = after.desk.shown.keys.filter { after.desk.shown[$0] != before.desk.shown[$0] }
        guard changed.count == 1, let switched = changed.first else { return false }
        let touched = Set(
            effects.compactMap { effect -> WindowKey? in
                switch effect {
                case .restore(let window, _, _), .park(let window, _, _), .focus(let window, _): window
                case .activateKoko, .movePointer, .announce: nil
                }
            })
        return before.windows.values.allSatisfy { window in
            guard window.display != switched, case .shown = window.visibility else { return true }
            return !touched.contains(window.key) && after.windows[window.key]?.visibility == window.visibility
                && after.windows[window.key]?.display == window.display
        }
    }

    /// True when `destination` shows in `after` the workspace `source`
    /// showed in `before`, and `source` then shows one that was hidden in
    /// `before` or is new: a workspace move, never a swap.
    private static func workspaceMoved(
        from source: DisplayID, to destination: DisplayID, before: WorkspaceState, after: WorkspaceState
    ) -> Bool {
        guard source != destination, let moved = before.desk.shown[source], after.desk.shown[destination] == moved,
            let filler = after.desk.shown[source]
        else { return false }
        return !before.desk.shown.values.contains(filler)
    }

    /// True when two displays' `desk.shown` entries in `before` are swapped
    /// in `after`: a workspace swap.
    private static func twoDisplaysSwapped(before: WorkspaceState, after: WorkspaceState) -> Bool {
        before.desk.shown.contains { display, workspace in
            before.desk.shown.contains { other, otherWorkspace in
                other != display && after.desk.shown[display] == otherWorkspace && after.desk.shown[other] == workspace
            }
        }
    }

    /// The workspaces with members that a display gone in `after` showed in
    /// `before` and that `after` holds hidden as that display's returning
    /// workspace: an unplug hid a shown workspace.
    private static func workspacesHiddenAsReturning(before: WorkspaceState, after: WorkspaceState) -> Int {
        before.desk.shown.count { display, workspace in
            after.desk.returning[display] == workspace && !after.desk.shown.values.contains(workspace)
                && after.workspaces.first { $0.id == workspace }?.members.isEmpty == false
        }
    }

    /// The displays that came back in `after` showing the workspace with
    /// members `before` held as their returning one: a replug restored it.
    private static func returningWorkspacesShownAgain(before: WorkspaceState, after: WorkspaceState) -> Int {
        before.desk.returning.count { display, workspace in
            after.desk.shown[display] == workspace
                && after.workspaces.first { $0.id == workspace }?.members.isEmpty == false
        }
    }

    /// The windows `after` tracks and `before` did not whose member is
    /// placed in a zone: a newcomer that went to its app's seat.
    private static func newWindowsInAZone(before: WorkspaceState, after: WorkspaceState) -> Int {
        after.workspaces.reduce(0) { count, workspace in
            count
                + workspace.members.values.count { member in
                    guard before.windows[member.window] == nil,
                        case .zone? = workspace.arrangements[after.currentConfiguration]?.placements[member.id]
                    else { return false }
                    return true
                }
        }
    }

    /// The windows `observation` saw for the first time that joined their
    /// app's rule's workspace while the display holding their centre showed
    /// another one: a ruled join.
    private static func ruledJoins(in observation: Observation, before: WorkspaceState, after: WorkspaceState) -> Int {
        after.windows.values.count { window in
            guard before.windows[window.key] == nil,
                let rule = after.appRules.first(where: { $0.app == window.fingerprint.app }),
                let owner = after.workspaces.first(where: { $0.members.values.contains { $0.window == window.key } }),
                owner.number == rule.workspace,
                let candidate = observation.apps.first(where: { $0.pid == window.binding.pid }).flatMap({ app in
                    if case .answered(let candidates) = app.answer {
                        candidates.first { $0.windowID == window.binding.windowID }
                    } else {
                        nil
                    }
                }),
                let display = before.displays.first(where: { $0.frame.rect.contains(candidate.frame.center) })
            else { return false }
            return before.desk.shown[display.id] != owner.id
        }
    }

    /// The windows `observation` saw for the first time, of an app with no
    /// rule, that joined a workspace in a zone while the display holding
    /// their centre showed another one: a seat on the other display.
    private static func seatsOnTheOtherDisplay(
        in observation: Observation, before: WorkspaceState, after: WorkspaceState
    )
        -> Int
    {
        after.windows.values.count { window in
            guard before.windows[window.key] == nil,
                !after.appRules.contains(where: { $0.app == window.fingerprint.app }),
                let owner = after.workspaces.first(where: { $0.members.values.contains { $0.window == window.key } }),
                let member = owner.members.values.first(where: { $0.window == window.key }),
                case .zone? = owner.arrangements[after.currentConfiguration]?.placements[member.id],
                let candidate = observation.apps.first(where: { $0.pid == window.binding.pid }).flatMap({ app in
                    if case .answered(let candidates) = app.answer {
                        candidates.first { $0.windowID == window.binding.windowID }
                    } else {
                        nil
                    }
                }),
                let display = before.displays.first(where: { $0.frame.rect.contains(candidate.frame.center) })
            else { return false }
            return before.desk.shown[display.id] != owner.id
        }
    }

    /// True when a workspace changed variant and a member the incoming
    /// variant neither placed nor seated in `before`, in a zone of the
    /// outgoing one, ended in a zone other than the incoming zone that
    /// overlaps its old zone most: that zone was taken. Variants are matched
    /// by name, which a workspace's variants never share.
    private static func spreadAWindow(before: WorkspaceState, after: WorkspaceState) -> Bool {
        let configuration = after.currentConfiguration
        return after.workspaces.contains { workspace in
            let name = workspace.variants[workspace.activeVariant].name
            guard let old = before.workspaces.first(where: { $0.id == workspace.id }),
                old.variants[old.activeVariant].name != name,
                let outgoing = old.arrangements[configuration],
                let arrangement = workspace.arrangements[configuration],
                let incoming = arrangement.zoneLayout
            else { return false }
            let previous =
                old.variants.first(where: { $0.name == name })?.arrangements[configuration]
                ?? Arrangement(zoneLayout: nil, placements: [:])
            return workspace.members.values.contains { member in
                guard previous.placements[member.id] == nil,
                    !previous.seats.values.contains(where: { $0.contains(member.app) }),
                    case .zone(let zone, _)? = outgoing.placements[member.id],
                    let from = outgoing.zoneLayout?.zones.first(where: { $0.id == zone }),
                    case .zone(let landed, _)? = arrangement.placements[member.id],
                    let overlapping = incoming.zone(overlappingMost: from.rect)
                else { return false }
                return landed != overlapping.id
            }
        }
    }

    /// Seats change only when asked: a send, and a snap without `--seat`
    /// outside build mode, keep every seat of every variant and configuration.
    private static func expectSeatsUntouched(
        by event: Event, before: WorkspaceState, after: WorkspaceState, seed: UInt64, step: Int
    ) {
        let seats = { (state: WorkspaceState) in
            state.workspaces.map { $0.variants.map { $0.arrangements.mapValues(\.seats) } }
        }
        if seats(after) != seats(before) {
            Issue.record("seed \(seed), step \(step), \(event): the seats changed")
        }
    }

    /// Moving window `key` by its key never touches focus: no focus effect,
    /// the same focus history and focused display, and each workspace keeps
    /// its last focused member, except the source losing the moved window.
    private static func expectFocusUntouched(
        by key: WindowKey, effects: [Effect], before: WorkspaceState, after: WorkspaceState, seed: UInt64
    ) {
        #expect(
            !effects.contains { if case .focus = $0 { true } else if case .activateKoko = $0 { true } else { false } },
            "seed \(seed): moving window \(key.rawValue) by its key focused something")
        #expect(after.focusHistory == before.focusHistory, "seed \(seed): focus history changed")
        #expect(after.focusedDisplay == before.focusedDisplay, "seed \(seed): focused display changed")
        for (old, new) in zip(before.workspaces, after.workspaces) where new.lastFocused != old.lastFocused {
            let movedWindow = old.lastFocused.flatMap { old.members[$0]?.window }
            let lostTheMovedWindow = new.lastFocused == nil && movedWindow == key
            #expect(lostTheMovedWindow, "seed \(seed): last focused of workspace \(old.id.rawValue) changed")
        }
    }

    /// The windows tracked in `before` and `after` under the same key whose
    /// workspace differs between them: a crossing to another display.
    private static func windowsThatChangedWorkspace(before: WorkspaceState, after: WorkspaceState) -> Int {
        func owners(_ state: WorkspaceState) -> [WindowKey: WorkspaceID] {
            var owners: [WindowKey: WorkspaceID] = [:]
            for workspace in state.workspaces {
                for member in workspace.members.values { owners[member.window] = workspace.id }
            }
            return owners
        }
        let (old, new) = (owners(before), owners(after))
        return new.count { key, workspace in old[key].map { $0 != workspace } ?? false }
    }

    /// The windows parked in `before` that `observation` sees centred on a
    /// display other than the main one and that `after` still holds in the
    /// same workspace: at a neighbour's park point, or escaped there.
    private static func parkedWindowsKept(
        onAnotherDisplayIn observation: Observation, before: WorkspaceState, after: WorkspaceState
    ) -> Int {
        func owner(of key: WindowKey, in state: WorkspaceState) -> WorkspaceID? {
            state.workspaces.first { $0.members.values.contains { $0.window == key } }?.id
        }
        var count = 0
        for app in observation.apps {
            guard case .answered(let candidates) = app.answer else { continue }
            for candidate in candidates {
                guard
                    let window = before.windows.values.first(where: {
                        $0.binding.pid == app.pid && $0.binding.windowID == candidate.windowID
                    }),
                    case .parked = window.visibility,
                    observation.displays.contains(where: {
                        !$0.isMain && $0.frame.rect.contains(candidate.frame.center)
                    }),
                    after.windows[window.key] != nil,
                    owner(of: window.key, in: after) == owner(of: window.key, in: before)
                else { continue }
                count += 1
            }
        }
        return count
    }

    private func run(seed: UInt64) throws -> WorkspaceState {
        var events = RandomEvents(seed: seed)
        var state = WorkspaceState()
        for step in 1...1_000 {
            let event = try events.next(after: state)
            events.apply(state.handle(event))
            let violations = state.invariantViolations()
            if !violations.isEmpty {
                Issue.record("seed \(seed), step \(step), \(event): \(violations)")
                break
            }
        }
        return state
    }
}
