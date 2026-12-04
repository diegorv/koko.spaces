// koko's events-log lines, copied from the merged Swift tests (copy, never invent), and one line for each
// event kind cli-evolution added to `EventLogLine.kind`. For a fixture built from a source file (under
// `Sources/`), `test` holds the source text it was built from; fixtures.test.ts checks that text is still there.
// A fixture is for a line the events oracle parses, for an `events` line that shares a prefix with one, or for
// one of the `EventLogLineTests` texts kept in `tested`. A line the oracle cannot read by construction (one that
// starts with a digit, or one in a category other than `events`, which the oracle never streams) gets no fixture.
import type { SwiftFixture } from "./koko-state";

const tests = "Tests/KokoPlatformTests/EventLogLineTests.swift";
const source = "Sources/KokoPlatform/Engine/EventLogLine.swift";

const literal = (test: string, text: string): SwiftFixture => ({ file: tests, test, literal: true, text });
/** Built: the `#n <kind> queued … effects …` shape of `EventLogLine.processed`, with the kind `kind` writes. */
const kind = (from: string, text: string): SwiftFixture => ({ file: source, test: from, literal: false, text });

/** Tests/KokoPlatformTests/EventLogLineTests.swift, every expected string, test by test. */
export const tested = {
  // `a switch that changes shown gives shown before and after, sorted by display key`
  switchShown: literal(
    "a switch that changes shown gives shown before and after, sorted by display key",
    "#12 switchToNumber 3 queued 1 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:1 9C1F04B2#0:3] effects 4",
  ),
  // `a switch that changes nothing still gives shown before and after`
  switchSame: literal(
    "a switch that changes nothing still gives shown before and after",
    "#0 switchToNumber 9 display 9C1F04B2#0 queued 0 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:1 9C1F04B2#0:2] effects 1",
  ),
  // `the other switch events give shown before and after`
  switchTo: literal("the other switch events give shown before and after", "#3 switchTo 2 queued 0 shown [37D8832A#0:1] -> [37D8832A#0:2] effects 2"),
  switchToPrevious: literal("the other switch events give shown before and after", "#4 switchToPrevious queued 0 shown [37D8832A#0:1] -> [37D8832A#0:1] effects 0"),
  // `a swap gives the display it moves from and the one it moves to`
  swap: literal(
    "a swap gives the display it moves from and the one it moves to",
    "#5 swapShownWorkspaces from 9C1F04B2#0 to 37D8832A#0 queued 0 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:2 9C1F04B2#0:1] effects 3",
  ),
  // `a move gives the display it moves from and the one it moves to`
  move: literal(
    "a move gives the display it moves from and the one it moves to",
    "#6 moveWorkspaceToDisplay from 37D8832A#0 to 9C1F04B2#0 queued 0 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:3 9C1F04B2#0:1] effects 4",
  ),
  // `a focus of a display gives its key, and no shown when shown stays`
  focusDisplay: literal("a focus of a display gives its key, and no shown when shown stays", "#11 focusDisplay 9C1F04B2#0 queued 0 effects 1"),
  // `a switch or a focus naming a display that is not connected says so after its key`
  switchToNumberGone: literal(
    "a switch or a focus naming a display that is not connected says so after its key",
    "#13 switchToNumber 3 display GONE#0 not connected queued 1 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:1 9C1F04B2#0:2] effects 0",
  ),
  switchToGone: literal(
    "a switch or a focus naming a display that is not connected says so after its key",
    "#14 switchTo 3 display GONE#0 not connected queued 0 shown [37D8832A#0:1 9C1F04B2#0:2] -> [37D8832A#0:1 9C1F04B2#0:2] effects 0",
  ),
  focusDisplayGone: literal("a switch or a focus naming a display that is not connected says so after its key", "#15 focusDisplay GONE#0 not connected queued 0 effects 0"),
  // `an observation with a display change says so, and gives no shown when shown stays`
  observedChanged: literal("an observation with a display change says so, and gives no shown when shown stays", "#7 observed queued 2 displays changed effects 6"),
  // `an observation with the same displays says so`
  observedSame: literal("an observation with the same displays says so", "#8 observed queued 0 displays same effects 0"),
  // `another event gives shown only when it changed`
  activated: literal("another event gives shown only when it changed", "#9 activated queued 0 shown [9C1F04B2#0:3] -> [9C1F04B2#0:2] effects 3"),
  rename: literal("another event gives shown only when it changed", "#10 rename 1 queued 0 effects 0"),
  // `a URL switch gives its number and the display it names`
  urlDisplay: literal("a URL switch gives its number and the display it names", "url switchToNumber 9 display 9C1F04B2#0"),
  url: literal("a URL switch gives its number and the display it names", "url switchToNumber 2"),
  // `a hotkey gives its event's kind`
  hotkey: literal("a hotkey gives its event's kind", "hotkey switchToNumber 3"),
  hotkeyBuild: literal("a hotkey gives its event's kind", "hotkey toggleBuildMode"),
  // `an announcement gives the screen it is placed on, not its text`
  announce: literal("an announcement gives the screen it is placed on, not its text", "announce on AW2724HF"),
  announceNowhere: literal("an announcement gives the screen it is placed on, not its text", "announce on no screen"),
  // `a multi-line HUD text becomes one line for its private part`: a HUD text, logged only privately.
  hudText: literal(
    "a multi-line HUD text becomes one line for its private part",
    "Mail doesn't fit its zone: 812 × 640 pt in 800 × 600 / Notes doesn't fit its zone: 500 × 400 pt in 480 × 400",
  ),
  // `a dropped park gives the window key and why`
  droppedPending: literal("a dropped park gives the window key and why", "dropped park of window 7: move pending"),
  droppedLanded: literal("a dropped park gives the window key and why", "dropped park of window 7: landed after the observation"),
  // `the effects line names each kind in Effect's order, with its window keys, never the HUD text`
  effectsOf: literal(
    "the effects line names each kind in Effect's order, with its window keys, never the HUD text",
    "effects of 412: restore 12 park 41,42 focus 12 activateKoko movePointer announce",
  ),
  // `the effects line leaves out the kinds the event did not ask for`
  effectsOfKoko: literal("the effects line leaves out the kinds the event did not ask for", "effects of 8: activateKoko"),
  // `the dropped-effects line names the event and how many effects the stopped dispatcher dropped`
  effectsDropped: literal(
    "the dropped-effects line names the event and how many effects the stopped dispatcher dropped",
    "effects of 412 dropped: dispatcher stopped (4)",
  ),
  // `a broken invariant names the invariant, the event's number and kind, and the detail`
  invariantObserved: literal(
    "a broken invariant names the invariant, the event's number and kind, and the detail",
    "invariant broken everyWindowInExactlyOneWorkspace at #812 observed: 306 is in 0 workspaces",
  ),
  invariantSwitch: literal(
    "a broken invariant names the invariant, the event's number and kind, and the detail",
    "invariant broken numbersUniqueAndInRange at #9 switchToNumber 3: numbers [1, 1] repeat",
  ),
  // `an activation names its pid and the tracked window's key`
  activationTracked: literal("an activation names its pid and the tracked window's key", "activation 20 pid 501 window 7"),
  // `an activation of a window koko does not track names its CoreGraphics id`
  activationUntracked: literal("an activation of a window koko does not track names its CoreGraphics id", "activation 21 pid 501 window untracked cg 306"),
  // `an activation that names no window says none`
  activationNone: literal("an activation that names no window says none", "activation 22 pid 501 window none"),
  // `a window refused for good writes its pid, id and reason once, its bundle id private`
  unmanagedSettled: literal("a window refused for good writes its pid, id and reason once, its bundle id private", "12 window pid 502 cg 4711 unmanaged: settled"),
  // `an id that leaves the window list is dropped, so it is written again when it is back`
  unmanagedSubrole: literal("an id that leaves the window list is dropped, so it is written again when it is back", "14 window pid 502 cg 4711 unmanaged: subrole"),
};

/** Sources/KokoPlatform/HUD/LiveHUD.swift, built: the announce line as logged, its text private. */
export const announceLogged: SwiftFixture = {
  file: "Sources/KokoPlatform/HUD/LiveHUD.swift",
  test: 'EventLogLine.announced(on: screen?.localizedName), private: EventLogLine.oneLine(text), separator: ": ")',
  literal: false,
  text: "announce on AW2724HF: <private>",
};

/** Sources/KokoPlatform/Engine/EventLogLine.swift, `kind(_:)`, built: one line per kind cli-evolution added. */
export const added = {
  switchToDisplay: kind('"switchTo \\(workspace.rawValue) display \\(display.key)"', "#21 switchTo 2 display 37D8832A#0 queued 0 shown [37D8832A#0:1] -> [37D8832A#0:2] effects 2"),
  createWorkspace: kind('"createWorkspace display \\(display?.key ?? "none")"', "#22 createWorkspace display 37D8832A#0 queued 0 shown [37D8832A#0:1] -> [37D8832A#0:4] effects 3"),
  applyTemplate: kind('"applyTemplate to \\(workspace.rawValue) zones \\(template.zones.count)"', "#23 applyTemplate to 2 zones 3 queued 0 effects 2"),
  applyVariant: kind('"applyVariant \\(index) to \\(workspace.rawValue)"', "#24 applyVariant 1 to 2 queued 0 effects 2"),
  sendWindow: kind('"sendWindow \\(key.rawValue) to \\(workspace.rawValue)"', "#25 sendWindow 3 to 2 queued 0 effects 1"),
  putWindowInZone: kind('"putWindowInZone \\(key.rawValue) zone \\(zone)\\(seats ? " seat" : "")"', "#26 putWindowInZone 3 zone 2 queued 0 effects 1"),
  putWindowInZoneSeat: kind('"putWindowInZone \\(key.rawValue) zone \\(zone)\\(seats ? " seat" : "")"', "#33 putWindowInZone 3 zone 2 seat queued 0 effects 1"),
  createVariant: kind('"createVariant in \\(workspace.rawValue)"', "#27 createVariant in 2 queued 0 effects 0"),
  nameVariant: kind('"nameVariant \\(index) in \\(workspace.rawValue)"', "#28 nameVariant 1 in 2 queued 0 effects 0"),
  removeVariant: kind('"removeVariant \\(index) in \\(workspace.rawValue)"', "#29 removeVariant 0 in 2 queued 0 effects 0"),
  seatApp: kind('"seatApp zone \\(zone) variant \\(variant) in \\(workspace.rawValue)"', "#30 seatApp zone 2 variant 0 in 2 queued 0 effects 0"),
  unseatApp: kind('"unseatApp variant \\(variant) in \\(workspace.rawValue)"', "#31 unseatApp variant 0 in 2 queued 0 effects 0"),
  focusWindow: kind('"focusWindow \\(key.rawValue)"', "#32 focusWindow 3 queued 0 effects 1"),
};

export const eventFixtures = [...Object.values(tested), announceLogged, ...Object.values(added)];

export const defaultTimestamp = "2026-11-23 14:25:01.123456+0100";

/** One `log stream --style ndjson` line carrying `line`, with the keys a live run's stream prints. */
export function envelope(line: string, timestamp = defaultTimestamp): string {
  return JSON.stringify({ timestamp, eventMessage: line, subsystem: "dev.diegorv.koko-spaces", category: "events", messageType: "Info" });
}
