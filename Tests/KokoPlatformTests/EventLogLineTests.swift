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
                == "#10 rename queued 0 effects 0")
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

    @Test func `a switch is kept at notice even when it changes nothing`() {
        #expect(
            EventLogLine.level(for: .switchToNumber(9, display: above), shownChanged: false, displaysChanged: false)
                == .default)
    }

    @Test func `an observation with the same displays and shown unchanged is debug`() {
        #expect(
            EventLogLine.level(for: .observed(Observation(displays: [])), shownChanged: false, displaysChanged: false)
                == .debug)
    }

    @Test func `an observation that saw the displays change is kept at notice`() {
        #expect(
            EventLogLine.level(for: .observed(Observation(displays: [])), shownChanged: false, displaysChanged: true)
                == .default)
    }

    @Test func `an activation that changes shown is kept at notice`() {
        #expect(
            EventLogLine.level(
                for: .activated(pid: 412, focusedWindow: 31), shownChanged: true, displaysChanged: false)
                == .default)
    }

    @Test func `an activation or a pointer event that changes nothing is debug`() {
        #expect(
            EventLogLine.level(
                for: .activated(pid: 412, focusedWindow: 31), shownChanged: false, displaysChanged: false)
                == .debug)
        #expect(
            EventLogLine.level(
                for: .pointer(.down(location: CGPoint(x: 10, y: 10), window: nil)), shownChanged: false,
                displaysChanged: false) == .debug)
    }

    @Test func `a park that landed is debug`() {
        #expect(
            EventLogLine.level(
                for: .parkLanded(window: WindowKey(rawValue: 7), topLeft: CGPoint(x: 0, y: 0)), shownChanged: false,
                displaysChanged: false) == .debug)
    }

    @Test func `a renumber and an app rule change are kept at notice`() {
        #expect(
            EventLogLine.level(
                for: .renumberWorkspace(WorkspaceID(rawValue: 4), to: 2), shownChanged: false, displaysChanged: false)
                == .default)
        #expect(
            EventLogLine.level(
                for: .appRulesChanged(rules: [], preferredDisplays: [:]), shownChanged: false, displaysChanged: false)
                == .default)
    }

    @Test func `a launch is debug and a quit is kept at notice`() {
        #expect(
            EventLogLine.level(
                for: .launched(
                    persisted: nil, observation: Observation(displays: []), bootSession: BootSessionID(rawValue: 1)),
                shownChanged: false, displaysChanged: false) == .debug)
        #expect(EventLogLine.level(for: .quit, shownChanged: false, displaysChanged: false) == .default)
    }

    @Test func `displays changed counts only for an observation`() {
        #expect(
            EventLogLine.level(
                for: .activated(pid: 412, focusedWindow: 31), shownChanged: false, displaysChanged: true)
                == .debug)
    }
}
