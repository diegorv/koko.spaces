import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

private let laptop = DisplayID(uuid: "37D8832A", index: 0)
private let above = DisplayID(uuid: "9C1F04B2", index: 0)
private let one = WorkspaceID(rawValue: 1)
private let two = WorkspaceID(rawValue: 2)
private let three = WorkspaceID(rawValue: 3)
private let both = [laptop, above]

/// `event` handled with nothing else going on: no queue, no effects, and no
/// change to `shown`, which is empty on both sides.
private func alone(_ event: Event) -> String {
    EventLogLine.processed(
        event, index: 0, queued: 0, shownBefore: [:], shownAfter: [:], connected: both, displaysChanged: false,
        effects: 0)
}

struct EventLogLineTests {
    @Test func `a switch that changes shown gives shown before and after, sorted by display key`() {
        let line = EventLogLine.processed(
            .switchToNumber(3, display: nil), index: 12, queued: 1,
            shownBefore: [laptop: one, above: two], shownAfter: [laptop: one, above: three],
            connected: both, displaysChanged: false, effects: 4)
        #expect(
            line
                == "#12 switchToNumber 3 queued 1 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:1 9C1F04B2#0:3] effects 4"
        )
    }

    @Test func `a switch that changes nothing still gives shown before and after`() {
        let line = EventLogLine.processed(
            .switchToNumber(9, display: above), index: 0, queued: 0,
            shownBefore: [laptop: one, above: two], shownAfter: [laptop: one, above: two],
            connected: both, displaysChanged: false, effects: 1)
        #expect(
            line
                == "#0 switchToNumber 9 display 9C1F04B2#0 queued 0 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:1 9C1F04B2#0:2] effects 1"
        )
    }

    @Test func `the other switch events give shown before and after`() {
        let shown = [laptop: one]
        #expect(
            EventLogLine.processed(
                .switchTo(two), index: 3, queued: 0, shownBefore: shown, shownAfter: [laptop: two],
                connected: both, displaysChanged: false, effects: 2)
                == "#3 switchTo 2 queued 0 shown [37D8832A#0:1] -> [37D8832A#0:2] effects 2")
        #expect(
            EventLogLine.processed(
                .switchToPrevious, index: 4, queued: 0, shownBefore: shown, shownAfter: shown,
                connected: both, displaysChanged: false, effects: 0)
                == "#4 switchToPrevious queued 0 shown [37D8832A#0:1] -> [37D8832A#0:1] effects 0")
        #expect(
            EventLogLine.processed(
                .switchToOwnDisplay(three), index: 5, queued: 0, shownBefore: shown, shownAfter: shown,
                connected: both, displaysChanged: false, effects: 1)
                == "#5 switchToOwnDisplay 3 queued 0 shown [37D8832A#0:1] -> [37D8832A#0:1] effects 1")
    }

    @Test func `a swap gives the display it moves from and the one it moves to`() {
        let line = EventLogLine.processed(
            .swapShownWorkspaces(from: above, to: laptop), index: 5, queued: 0,
            shownBefore: [laptop: one, above: two], shownAfter: [laptop: two, above: one],
            connected: both, displaysChanged: false, effects: 3)
        #expect(
            line
                == "#5 swapShownWorkspaces from 9C1F04B2#0 to 37D8832A#0 queued 0 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:2 9C1F04B2#0:1] effects 3"
        )
    }

    @Test func `a reorder gives its direction, and no shown when shown stays`() {
        let shown = [laptop: one, above: two]
        #expect(
            EventLogLine.processed(
                .reorderWorkspace(.right), index: 7, queued: 0, shownBefore: shown, shownAfter: shown,
                connected: both, displaysChanged: false, effects: 1)
                == "#7 reorderWorkspace right queued 0 effects 1")
        #expect(
            EventLogLine.processed(
                .reorderWorkspace(.left), index: 8, queued: 2, shownBefore: shown, shownAfter: shown,
                connected: both, displaysChanged: false, effects: 1)
                == "#8 reorderWorkspace left queued 2 effects 1")
    }

    @Test func `a renumber gives the workspace id and the number it takes`() {
        let shown = [laptop: one, above: two]
        #expect(
            EventLogLine.processed(
                .renumberWorkspace(WorkspaceID(rawValue: 4), to: 2), index: 9, queued: 0, shownBefore: shown,
                shownAfter: shown, connected: both, displaysChanged: false, effects: 1)
                == "#9 renumberWorkspace 4 to 2 queued 0 effects 1")
    }

    @Test func `a move gives the display it moves from and the one it moves to`() {
        let line = EventLogLine.processed(
            .moveWorkspaceToDisplay(from: laptop, to: above), index: 6, queued: 0,
            shownBefore: [laptop: one, above: two], shownAfter: [laptop: three, above: one],
            connected: both, displaysChanged: false, effects: 4)
        #expect(
            line
                == "#6 moveWorkspaceToDisplay from 37D8832A#0 to 9C1F04B2#0 queued 0 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:3 9C1F04B2#0:1] effects 4"
        )
    }

    @Test func `a focus of a display gives its key, and no shown when shown stays`() {
        let line = EventLogLine.processed(
            .focusDisplay(above), index: 11, queued: 0, shownBefore: [laptop: one, above: two],
            shownAfter: [laptop: one, above: two], connected: both, displaysChanged: false, effects: 1)
        #expect(line == "#11 focusDisplay 9C1F04B2#0 queued 0 effects 1")
    }

    @Test func `an observation with a display change says so, and gives no shown when shown stays`() {
        let observation = Observation(displays: [])
        let line = EventLogLine.processed(
            .observed(observation), index: 7, queued: 2, shownBefore: [laptop: one], shownAfter: [laptop: one],
            connected: both, displaysChanged: true, effects: 6)
        #expect(line == "#7 observed queued 2 displays changed effects 6")
    }

    @Test func `an observation with the same displays says so`() {
        let observation = Observation(displays: [])
        let line = EventLogLine.processed(
            .observed(observation), index: 8, queued: 0, shownBefore: [laptop: one], shownAfter: [laptop: one],
            connected: both, displaysChanged: false, effects: 0)
        #expect(line == "#8 observed queued 0 displays same effects 0")
    }

    @Test func `another event gives shown only when it changed`() {
        #expect(
            EventLogLine.processed(
                .activated(pid: 412, focusedWindow: 31), index: 9, queued: 0, shownBefore: [above: three],
                shownAfter: [above: two], connected: both, displaysChanged: false, effects: 3)
                == "#9 activated queued 0 shown [9C1F04B2#0:3] -> [9C1F04B2#0:2] effects 3")
        #expect(
            EventLogLine.processed(
                .rename(one, to: "Mail"), index: 10, queued: 0, shownBefore: [above: three],
                shownAfter: [above: three], connected: both, displaysChanged: false, effects: 0)
                == "#10 rename 1 queued 0 effects 0")
    }

    @Test func `a switch or a focus naming a display that is not connected says so after its key`() {
        let gone = DisplayID(uuid: "GONE", index: 0)
        let shown = [laptop: one, above: two]
        #expect(
            EventLogLine.processed(
                .switchToNumber(3, display: gone), index: 13, queued: 1, shownBefore: shown, shownAfter: shown,
                connected: both, displaysChanged: false, effects: 0)
                == "#13 switchToNumber 3 display GONE#0 not connected queued 1 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:1 9C1F04B2#0:2] effects 0"
        )
        #expect(
            EventLogLine.processed(
                .switchTo(three, display: gone), index: 14, queued: 0, shownBefore: shown, shownAfter: shown,
                connected: both, displaysChanged: false, effects: 0)
                == "#14 switchTo 3 display GONE#0 not connected queued 0 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:1 9C1F04B2#0:2] effects 0"
        )
        #expect(
            EventLogLine.processed(
                .focusDisplay(gone), index: 15, queued: 0, shownBefore: shown, shownAfter: shown,
                connected: both, displaysChanged: false, effects: 0)
                == "#15 focusDisplay GONE#0 not connected queued 0 effects 0")
    }

    @Test func `a zone snap says seat only when it asks to seat the app`() {
        let shown = [laptop: one]
        let window = WindowKey(rawValue: 3)
        #expect(
            EventLogLine.processed(
                .putFrontWindowInZone(2, seats: false), index: 16, queued: 0, shownBefore: shown,
                shownAfter: shown, connected: both, displaysChanged: false, effects: 1)
                == "#16 putFrontWindowInZone 2 queued 0 effects 1")
        #expect(
            EventLogLine.processed(
                .putFrontWindowInZone(2, seats: true), index: 17, queued: 0, shownBefore: shown,
                shownAfter: shown, connected: both, displaysChanged: false, effects: 1)
                == "#17 putFrontWindowInZone 2 seat queued 0 effects 1")
        #expect(
            EventLogLine.processed(
                .putWindowInZone(window, zone: 2, seats: false), index: 18, queued: 0, shownBefore: shown,
                shownAfter: shown, connected: both, displaysChanged: false, effects: 1)
                == "#18 putWindowInZone 3 zone 2 queued 0 effects 1")
        #expect(
            EventLogLine.processed(
                .putWindowInZone(window, zone: 2, seats: true), index: 19, queued: 0, shownBefore: shown,
                shownAfter: shown, connected: both, displaysChanged: false, effects: 1)
                == "#19 putWindowInZone 3 zone 2 seat queued 0 effects 1")
    }

    @Test func `a URL switch gives its number and the display it names`() {
        #expect(EventLogLine.url(.switchToNumber(9, display: above)) == "url switchToNumber 9 display 9C1F04B2#0")
        #expect(EventLogLine.url(.switchToNumber(2, display: nil)) == "url switchToNumber 2")
    }

    @Test func `a hotkey gives its event's kind`() {
        #expect(EventLogLine.hotkey(.switchToNumber(3, display: nil)) == "hotkey switchToNumber 3")
        #expect(EventLogLine.hotkey(.toggleBuildMode) == "hotkey toggleBuildMode")
    }

    @Test func `an announcement gives the screen it is placed on, not its text`() {
        #expect(EventLogLine.announced(on: "AW2724HF") == "announce on AW2724HF")
        #expect(EventLogLine.announced(on: nil) == "announce on no screen")
    }

    @Test func `a multi-line HUD text becomes one line for its private part`() {
        let text =
            "Mail doesn't fit its zone: 812 × 640 pt in 800 × 600\nNotes doesn't fit its zone: 500 × 400 pt in 480 × 400"
        #expect(
            EventLogLine.oneLine(text)
                == "Mail doesn't fit its zone: 812 × 640 pt in 800 × 600 / Notes doesn't fit its zone: 500 × 400 pt in 480 × 400"
        )
    }

    @Test func `a dropped park gives the window key and why`() {
        #expect(
            EventLogLine.droppedPark(WindowKey(rawValue: 7), reason: .movePending)
                == "dropped park of window 7: move pending")
        #expect(
            EventLogLine.droppedPark(WindowKey(rawValue: 7), reason: .landedAfterObservation)
                == "dropped park of window 7: landed after the observation")
    }

    @Test func `a pointer move says whether it moved the pointer or found it on the display already, never where`() {
        #expect(EventLogLine.movePointer(skipped: false) == "movePointer")
        #expect(EventLogLine.movePointer(skipped: true) == "movePointer skipped: already on the display")
    }

    @Test func `a switch is kept at notice even when it changes nothing`() {
        #expect(
            EventLogLine.level(
                for: .switchToNumber(9, display: above), shownChanged: false, displaysChanged: false, hadEffects: false)
                == .default)
    }

    @Test func `an observation with the same displays and shown unchanged is debug`() {
        #expect(
            EventLogLine.level(
                for: .observed(Observation(displays: [])), shownChanged: false, displaysChanged: false,
                hadEffects: false)
                == .debug)
    }

    @Test func `an observation that saw the displays change is kept at notice`() {
        #expect(
            EventLogLine.level(
                for: .observed(Observation(displays: [])), shownChanged: false, displaysChanged: true, hadEffects: false
            )
                == .default)
    }

    @Test func `an activation that changes shown is kept at notice`() {
        #expect(
            EventLogLine.level(
                for: .activated(pid: 412, focusedWindow: 31), shownChanged: true, displaysChanged: false,
                hadEffects: false)
                == .default)
    }

    @Test func `an activation or a pointer event that changes nothing is debug`() {
        #expect(
            EventLogLine.level(
                for: .activated(pid: 412, focusedWindow: 31), shownChanged: false, displaysChanged: false,
                hadEffects: false)
                == .debug)
        #expect(
            EventLogLine.level(
                for: .pointer(.down(location: CGPoint(x: 10, y: 10), window: nil)), shownChanged: false,
                displaysChanged: false, hadEffects: false) == .debug)
    }

    @Test func `a park that landed is debug`() {
        #expect(
            EventLogLine.level(
                for: .parkLanded(window: WindowKey(rawValue: 7), topLeft: CGPoint(x: 0, y: 0)), shownChanged: false,
                displaysChanged: false, hadEffects: false) == .debug)
    }

    @Test func `a renumber and an app rule change are kept at notice`() {
        #expect(
            EventLogLine.level(
                for: .renumberWorkspace(WorkspaceID(rawValue: 4), to: 2), shownChanged: false, displaysChanged: false,
                hadEffects: false)
                == .default)
        #expect(
            EventLogLine.level(
                for: .appRulesChanged(rules: []), shownChanged: false, displaysChanged: false, hadEffects: false)
                == .default)
    }

    @Test func `a launch is debug and a quit is kept at notice`() {
        #expect(
            EventLogLine.level(
                for: .launched(
                    persisted: nil, observation: Observation(displays: []), bootSession: BootSessionID(rawValue: 1)),
                shownChanged: false, displaysChanged: false, hadEffects: false) == .debug)
        #expect(
            EventLogLine.level(
                for: .quit(at: .distantPast), shownChanged: false, displaysChanged: false, hadEffects: false)
                == .default)
    }

    @Test func `displays changed counts only for an observation`() {
        #expect(
            EventLogLine.level(
                for: .activated(pid: 412, focusedWindow: 31), shownChanged: false, displaysChanged: true,
                hadEffects: false)
                == .debug)
    }

    @Test func `an app rule change gives its rule count`() {
        let mail = AppRule(app: BundleID(rawValue: "com.apple.Mail"), workspace: 1)
        #expect(alone(.appRulesChanged(rules: [mail])) == "#0 appRulesChanged rules 1 queued 0 effects 0")
    }

    @Test func `a profiles change gives the number of profiles and whether one is active, no name`() {
        let trabalho = DisplayProfile(name: "trabalho", rules: [SlotRule(slot: "externo 01", nameContains: "DELL")])
        #expect(
            alone(.displayProfilesChanged(profiles: [trabalho], active: "trabalho"))
                == "#0 displayProfilesChanged profiles 1 active set queued 0 effects 0")
        #expect(
            alone(.displayProfilesChanged(profiles: [], active: nil))
                == "#0 displayProfilesChanged profiles 0 active none queued 0 effects 0")
    }

    @Test func `a template chosen on a display gives the display and the number of its zones`() {
        let halves = Template(name: "Halves", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)])
        #expect(
            alone(.chooseTemplate(halves, on: above))
                == "#0 chooseTemplate display 9C1F04B2#0 zones 2 queued 0 effects 0")
    }

    @Test func `a template applied to a workspace gives the workspace id and the number of its zones`() {
        let halves = Template(name: "Halves", zones: [ZoneRect(0, 0, 0.5, 1), ZoneRect(0.5, 0, 0.5, 1)])
        #expect(alone(.applyTemplate(halves, to: two)) == "#0 applyTemplate to 2 zones 2 queued 0 effects 0")
    }

    @Test func `a seat gives its zone, its variant and its workspace, never the app`() {
        let mail = BundleID(rawValue: "com.apple.Mail")
        #expect(
            alone(.seatApp(mail, zone: 2, variant: 0, in: one)) == "#0 seatApp zone 2 variant 0 in 1 queued 0 effects 0"
        )
    }

    @Test func `an unseat gives its variant and its workspace, never the app`() {
        let mail = BundleID(rawValue: "com.apple.Mail")
        #expect(alone(.unseatApp(mail, variant: 1, in: two)) == "#0 unseatApp variant 1 in 2 queued 0 effects 0")
    }

    @Test func `a delete gives its workspace, its display or none, and the workspace it moves into or auto`() {
        #expect(
            alone(.delete(two, display: above, into: one)) == "#0 delete 2 display 9C1F04B2#0 into 1 queued 0 effects 0"
        )
        #expect(alone(.delete(two, display: nil, into: nil)) == "#0 delete 2 display none into auto queued 0 effects 0")
    }

    @Test func `a new workspace gives its display or none, never its name`() {
        #expect(
            alone(.createWorkspace(name: "Mail", display: above))
                == "#0 createWorkspace display 9C1F04B2#0 queued 0 effects 0")
        #expect(
            alone(.createWorkspace(name: nil, display: nil)) == "#0 createWorkspace display none queued 0 effects 0")
    }

    @Test func `a variant chosen on a display gives its index and the display`() {
        #expect(
            alone(.chooseVariant(2, on: above)) == "#0 chooseVariant 2 display 9C1F04B2#0 queued 0 effects 0")
    }

    @Test func `a variant applied to a workspace gives its index and the workspace id`() {
        #expect(alone(.applyVariant(1, to: two)) == "#0 applyVariant 1 to 2 queued 0 effects 0")
    }

    @Test func `a variant added on a display gives the display, never its name`() {
        #expect(
            alone(.addVariant(named: "Focus", on: laptop)) == "#0 addVariant display 37D8832A#0 queued 0 effects 0")
    }

    @Test func `a variant renamed on a display gives its index and the display`() {
        #expect(
            alone(.renameVariant(0, to: "Review", on: above))
                == "#0 renameVariant 0 display 9C1F04B2#0 queued 0 effects 0")
    }

    @Test func `a variant deleted on a display gives its index and the display`() {
        #expect(alone(.deleteVariant(3, on: laptop)) == "#0 deleteVariant 3 display 37D8832A#0 queued 0 effects 0")
    }

    @Test func `a variant created in a workspace gives the workspace id, never its name`() {
        #expect(alone(.createVariant(named: "Focus", in: three)) == "#0 createVariant in 3 queued 0 effects 0")
    }

    @Test func `a variant renamed in a workspace gives its index and the workspace id`() {
        #expect(alone(.nameVariant(1, to: "Review", in: two)) == "#0 nameVariant 1 in 2 queued 0 effects 0")
    }

    @Test func `a variant removed from a workspace gives its index and the workspace id`() {
        #expect(alone(.removeVariant(0, in: one)) == "#0 removeVariant 0 in 1 queued 0 effects 0")
    }

    @Test func `a gather gives its display`() {
        #expect(alone(.gather(on: above)) == "#0 gather display 9C1F04B2#0 queued 0 effects 0")
    }

    @Test func `a move of the shown workspace gives its direction`() {
        #expect(alone(.moveShownWorkspace(.next)) == "#0 moveShownWorkspace next queued 0 effects 0")
        #expect(alone(.moveShownWorkspace(.previous)) == "#0 moveShownWorkspace previous queued 0 effects 0")
    }

    @Test func `an accordion mark gives its zone and its direction, or none when it clears the mark`() {
        #expect(
            alone(.setAccordion(.vertical, zone: ZoneID(rawValue: 3), on: laptop))
                == "#0 setAccordion zone id 3 vertical queued 0 effects 0")
        #expect(
            alone(.setAccordion(nil, zone: ZoneID(rawValue: 3), on: laptop))
                == "#0 setAccordion zone id 3 none queued 0 effects 0")
    }

    @Test func `an accordion padding gives its value`() {
        #expect(alone(.setAccordionPadding(8)) == "#0 setAccordionPadding 8.0 queued 0 effects 0")
    }

    @Test func `the waiting place settings give both times, and the line is kept`() {
        let event = Event.setWaitingPlaceSettings(
            WaitingPlaceSettings(waitingPlaceSeconds: 120, provisionalPlaceSeconds: 5))

        #expect(
            alone(event)
                == "#0 setWaitingPlaceSettings waitingPlaceSeconds 120.0 provisionalPlaceSeconds 5.0 queued 0 effects 0"
        )
        #expect(
            EventLogLine.level(for: event, shownChanged: false, displaysChanged: false, hadEffects: false) == .default)
    }

    @Test(arguments: [false, true])
    func `pointerFollowsDisplay gives its value, and the line is kept`(isOn: Bool) {
        let event = Event.setPointerFollowsDisplay(isOn)

        #expect(alone(event) == "#0 setPointerFollowsDisplay \(isOn) queued 0 effects 0")
        #expect(
            EventLogLine.level(for: event, shownChanged: false, displaysChanged: false, hadEffects: false) == .default)
    }

    @Test func `the launch line names the pid, the bundle's version, build and commit, macOS and the boot`() {
        let line = EventLogLine.launch(
            pid: 68444, version: AppVersion(shortVersion: "0.4.0", build: "57", gitCommit: "b25a154"),
            macOS: "26.1.0", boot: BootSessionID(rawValue: -7_046_029_254_386_353_131))

        #expect(
            line
                == "launch pid 68444 version 0.4.0 build 57 commit b25a154 bundled y macOS 26.1.0 boot -7046029254386353131"
        )
    }

    @Test func `the launch line under swift run says unknown for each missing value and bundled n`() {
        let line = EventLogLine.launch(
            pid: 3, version: AppVersion(infoDictionary: nil), macOS: "26.1.0", boot: BootSessionID(rawValue: 0))

        #expect(line == "launch pid 3 version unknown build unknown commit unknown bundled n macOS 26.1.0 boot 0")
    }

    @Test func `the launch line of a bundle with no commit says unknown for the commit alone`() {
        let line = EventLogLine.launch(
            pid: 3, version: AppVersion(shortVersion: "0.4.0", build: "57"), macOS: "15.6.1",
            boot: BootSessionID(rawValue: 12))

        #expect(line == "launch pid 3 version 0.4.0 build 57 commit unknown bundled y macOS 15.6.1 boot 12")
    }

    // MARK: The effects line

    private static let binding = LiveBinding(pid: 501, processStart: 5_010, windowID: 306)
    private static let frame = Frame(x: 0, y: 0, width: 800, height: 500)

    private static func park(_ key: Int) -> Effect {
        .park(window: WindowKey(rawValue: key), binding: binding, position: CGPoint(x: 1511, y: 981))
    }

    @Test func `the effects line names each kind in Effect's order, with its window keys, never the HUD text`() {
        let effects: [Effect] = [
            .announce("No workspace 4"), .movePointer(to: CGPoint(x: 400, y: 300), display: Self.frame),
            .focus(window: WindowKey(rawValue: 12), binding: Self.binding), Self.park(41), Self.park(42),
            .restore(window: WindowKey(rawValue: 12), binding: Self.binding, frame: Self.frame), .activateKoko,
        ]

        #expect(
            EventLogLine.effects(of: 412, effects)
                == "effects of 412: restore 12 park 41,42 focus 12 activateKoko movePointer announce")
    }

    @Test func `the effects line leaves out the kinds the event did not ask for`() {
        #expect(EventLogLine.effects(of: 7, [Self.park(41), .announce("Mail")]) == "effects of 7: park 41 announce")
        #expect(EventLogLine.effects(of: 8, [.activateKoko]) == "effects of 8: activateKoko")
    }

    @Test func `the effects line lists 20 keys of one kind, and past 20 the count of the rest`() {
        let twenty = (1...20).map(String.init).joined(separator: ",")

        #expect(EventLogLine.effects(of: 3, (1...20).map(Self.park)) == "effects of 3: park \(twenty)")
        #expect(EventLogLine.effects(of: 3, (1...23).map(Self.park)) == "effects of 3: park \(twenty),+3")
    }

    @Test func `the dropped-effects line names the event and how many effects the stopped dispatcher dropped`() {
        #expect(EventLogLine.effectsDropped(of: 412, count: 4) == "effects of 412 dropped: dispatcher stopped (4)")
    }

    @Test func `a broken invariant names the invariant, the event's number and kind, and the detail`() {
        let orphan = InvariantViolation(.everyWindowInExactlyOneWorkspace, "306 is in 0 workspaces")
        let repeated = InvariantViolation(.numbersUniqueAndInRange, "numbers [1, 1] repeat")

        #expect(
            EventLogLine.invariantBroken(orphan, index: 812, event: .observed(Observation(displays: [])))
                == "invariant broken everyWindowInExactlyOneWorkspace at #812 observed: 306 is in 0 workspaces")
        #expect(
            EventLogLine.invariantBroken(repeated, index: 9, event: .switchToNumber(3, display: nil))
                == "invariant broken numbersUniqueAndInRange at #9 switchToNumber 3: numbers [1, 1] repeat")
    }

    @Test func `a violation is written when it breaks, not while it stays open, and again once it clears and returns`()
    {
        let repeated = InvariantViolation(.numbersUniqueAndInRange, "numbers [1, 1] repeat")
        let twice = InvariantViolation(.noWorkspaceShownTwice, "shown [1, 1] repeat")
        let other = InvariantViolation(.numbersUniqueAndInRange, "number 10 is out of range")
        var open: Set<InvariantViolation> = []
        var written: [InvariantViolation]

        (written, open) = EventLogLine.newlyBroken([repeated, repeated], open: open)
        #expect(written == [repeated])
        (written, open) = EventLogLine.newlyBroken([repeated, twice, other], open: open)
        #expect(written == [twice, other])
        (written, open) = EventLogLine.newlyBroken([twice], open: open)
        #expect(written == [])
        (written, open) = EventLogLine.newlyBroken([repeated, twice], open: open)
        #expect(written == [repeated])
        (written, open) = EventLogLine.newlyBroken([], open: open)
        #expect(written == [] && open == [])
    }

    /// The events whose `processed` line is debug when it changed nothing.
    private static let quietEvents: [Event] = [
        .activated(pid: 412, focusedWindow: 31),
        .parkLanded(window: WindowKey(rawValue: 7), topLeft: CGPoint(x: 0, y: 0)),
        .pointer(.down(location: CGPoint(x: 10, y: 10), window: nil)),
        .launched(persisted: nil, observation: Observation(displays: []), bootSession: BootSessionID(rawValue: 1)),
        .observed(Observation(displays: [])),
    ]

    @Test(arguments: quietEvents)
    func `a quiet event with effects is kept at notice, and without effects stays debug`(event: Event) {
        #expect(
            EventLogLine.level(for: event, shownChanged: false, displaysChanged: false, hadEffects: true) == .default)
        #expect(
            EventLogLine.level(for: event, shownChanged: false, displaysChanged: false, hadEffects: false) == .debug)
    }

    // MARK: The activation line

    @Test func `an activation names its pid and the tracked window's key`() {
        #expect(
            EventLogLine.activation(20, pid: 501, focusedWindow: 306, tracked: WindowKey(rawValue: 7))
                == "activation 20 pid 501 window 7")
    }

    @Test func `an activation of a window koko does not track names its CoreGraphics id`() {
        #expect(
            EventLogLine.activation(21, pid: 501, focusedWindow: 306, tracked: nil)
                == "activation 21 pid 501 window untracked cg 306")
    }

    @Test func `an activation that names no window says none`() {
        #expect(
            EventLogLine.activation(22, pid: 501, focusedWindow: nil, tracked: nil)
                == "activation 22 pid 501 window none")
    }

    // MARK: The unmanaged line

    private static let notes = BundleID(rawValue: "com.apple.Notes")

    private static func standard(_ windowID: UInt32, width: Double = 900, isMinimized: Bool = false)
        -> WindowCandidate
    {
        WindowCandidate(
            role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID,
            frame: Frame(x: 40, y: 60, width: width, height: 600), isMinimized: isMinimized)
    }

    /// Notes (pid 502) answering with `candidates`, each listed unless in `unlisted`, at `seconds`.
    private static func observation(
        _ candidates: [WindowCandidate], unlisted: Set<UInt32> = [], answering: Bool = true, seconds: Int
    ) -> Observation {
        Observation(
            displays: [],
            windowList: candidates.filter { !unlisted.contains($0.windowID) }.map {
                WindowListEntry(windowID: $0.windowID, pid: 502, layer: 0, bounds: $0.frame)
            },
            apps: [
                ObservedApp(
                    bundleID: notes, pid: 502, processStart: 5_020, activationPolicy: .regular, isKoko: false,
                    answer: answering ? .answered(candidates) : .notAnswering)
            ],
            runningPIDs: [502], time: .seconds(seconds))
    }

    /// A state whose eligibility saw each of `observations`' candidates, in order, as the core does.
    private static func state(seeing observations: [Observation]) -> WorkspaceState {
        var state = WorkspaceState()
        for observation in observations {
            for app in observation.apps {
                guard case .answered(let candidates) = app.answer else { continue }
                for candidate in candidates {
                    _ = state.eligibility.isManaged(candidate, of: app, at: observation.time)
                }
            }
        }
        return state
    }

    @Test func `a window refused for good writes its pid, id and reason once, its bundle id private`() {
        let opening = Self.observation([Self.standard(4711, width: 60)], seconds: 10)
        let later = Self.observation([Self.standard(4711)], seconds: 15)
        let state = Self.state(seeing: [opening, later])

        let first = EventLogLine.unmanaged(12, in: later, state: state, reported: [])
        #expect(first.lines.map(\.text) == ["12 window pid 502 cg 4711 unmanaged: settled"])
        #expect(first.lines.map(\.privatePart) == ["com.apple.Notes"])
        #expect(first.reported == [4711])
        let again = EventLogLine.unmanaged(13, in: later, state: state, reported: first.reported)
        #expect(again.lines.isEmpty)
        #expect(again.reported == [4711])
    }

    @Test func `an id that leaves the window list is dropped, so it is written again when it is back`() {
        let refused = WindowCandidate(
            role: "AXWindow", subrole: "AXDialog", windowID: 4711, frame: Frame(x: 40, y: 60, width: 900, height: 600))
        // Refused for good, and still answered by its app, but no longer listed.
        let gone = Self.observation([refused], unlisted: [4711], seconds: 15)
        let refusedState = Self.state(seeing: [Self.observation([refused], seconds: 10), gone])
        #expect(EventLogLine.unmanaged(12, in: gone, state: refusedState, reported: [4711]) == ([], []))
        #expect(EventLogLine.unmanaged(13, in: gone, state: refusedState, reported: []) == ([], []))
        let back = Self.observation([refused], seconds: 30)
        let state = Self.state(seeing: [Self.observation([refused], seconds: 20), back])
        #expect(
            EventLogLine.unmanaged(14, in: back, state: state, reported: []).lines.map(\.text) == [
                "14 window pid 502 cg 4711 unmanaged: subrole"
            ])
    }

    @Test func `a managed, tracked, minimized or settling window, or one of an app not answering, writes nothing`() {
        let small = Self.standard(4711, width: 60)
        let refused = Self.state(seeing: [
            Self.observation([small], seconds: 10), Self.observation([small], seconds: 15),
        ])
        // Managed.
        let managed = Self.observation([Self.standard(4712)], seconds: 15)
        #expect(EventLogLine.unmanaged(1, in: managed, state: Self.state(seeing: [managed]), reported: []) == ([], []))
        // Tracked: a relaunch starts eligibility afresh, so a tracked window need not be in it.
        var tracked = refused
        tracked.windows[WindowKey(rawValue: 7)] = TrackedWindow(
            key: WindowKey(rawValue: 7), binding: LiveBinding(pid: 502, processStart: 5_020, windowID: 4711),
            fingerprint: Fingerprint(app: Self.notes, title: nil), display: laptop,
            visibility: .shown(frame: small.frame), isLeftAlone: false)
        let seen = Self.observation([small], seconds: 15)
        #expect(EventLogLine.unmanaged(2, in: seen, state: tracked, reported: []).lines.isEmpty)
        // Minimized until it is restored.
        let minimized = Self.observation([Self.standard(4711, width: 60, isMinimized: true)], seconds: 30)
        #expect(EventLogLine.unmanaged(3, in: minimized, state: refused, reported: []).lines.isEmpty)
        // Still within its settling time.
        let settling = Self.observation([small], seconds: 12)
        let early = Self.state(seeing: [Self.observation([small], seconds: 10), settling])
        #expect(EventLogLine.unmanaged(4, in: settling, state: early, reported: []).lines.isEmpty)
        // Its app did not answer, so the window was not seen.
        let silent = Self.observation([small], answering: false, seconds: 15)
        #expect(EventLogLine.unmanaged(5, in: silent, state: refused, reported: []).lines.isEmpty)
    }
}
