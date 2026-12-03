// koko's events-log lines, copied from the merged Swift tests (copy, never invent), and one line for each
// event kind cli-evolution added to `EventLogLine.kind`. For a fixture built from a source file (under
// `Sources/`), `test` holds the source text it was built from; fixtures.test.ts checks that text is still there.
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

/** Tests/KokoPlatformTests/EventChangeLinesTests.swift: one line per shape of what an event changed, each `<n> …` with no `#`. */
const changeTests = "Tests/KokoPlatformTests/EventChangeLinesTests.swift";
const change = (test: string, text: string): SwiftFixture => ({ file: changeTests, test, literal: true, text });

export const changed = {
  joined: change("a window new in the state joined its workspace, its bundle id private", "12 window 8 joined ws 2 member 5 display 9C1F04B2#0 pid 502 cg 41"),
  goneWaiting: change("a gone window names the place it left, waiting or provisional", "12 window 7 gone -> place 4 ws 1 waiting"),
  goneProvisional: change("a gone window names the place it left, waiting or provisional", "12 window 7 gone -> place 4 ws 1 provisional"),
  goneForgotten: change("a gone window that left no place is forgotten", "12 window 7 gone -> forgotten"),
  goneFilled: change("a gone window whose place another window filled in the same event names it", "12 window 7 gone -> filled by window 8 ws 1"),
  cgChanged: change("a window that keeps its key while its CoreGraphics id changes says so", "12 window 7 cg 306 -> 307"),
  movedWorkspace: change("a window kept by the event in another workspace moved from one to the other", "12 window 7 ws 1 -> 2"),
  leftAlone: change("a window left alone, then back", "12 window 7 left alone"),
  back: change("a window left alone, then back", "12 window 7 back"),
  zoneFromFree: change("a window put in a zone, in another zone, then back to free writes one zone line each", "12 window 7 ws 1 zone free -> 3"),
  zoneToZone: change("a window put in a zone, in another zone, then back to free writes one zone line each", "12 window 7 ws 1 zone 3 -> 4"),
  number: change("an exchange of numbers writes one number line per workspace, its name private", "12 ws 1 number 1 -> 2"),
  numberNone: change("an exchange of numbers writes one number line per workspace, its name private", "12 ws 2 number 2 -> none"),
  appRules: change("changed app rules give their numbers, the apps private", "12 app rules 1,2 -> 2,1"),
  preferred: change("changed preferred displays are written, their slots private", "12 preferred displays changed"),
  focus: change("a mouse-down that moves the focused display names the event kind", "12 focus display 37D8832A#0 -> 9C1F04B2#0 by pointer"),
  settled: change("a provisional place settles into a waiting one", "12 place 4 settled ws 1"),
  expired: change("a waiting place that ended with no window in it expired", "12 place 4 expired ws 1"),
  droppedClosed: change("a provisional place that ended with no window in it was dropped because the window closed", "12 place 4 dropped ws 1: window closed"),
  droppedWorkspaceGone: change("a place whose workspace went with the event was dropped, waiting or provisional", "12 place 5 dropped ws 3: workspace gone"),
  filled: change("a place a window filled names that window", "12 place 4 filled by window 8 ws 1"),
  burstStarted: change("a burst started, a process excluded, and a burst closed", "12 burst pid 501 started"),
  burstExcluded: change("a burst started, a process excluded, and a burst closed", "12 burst pid 502 excluded"),
  burstClosed: change("a burst started, a process excluded, and a burst closed", "12 burst pid 501 closed"),
  displayChange: change(
    "an unplug writes the change, the display gone and its returning workspace, the combination private",
    "12 display change: displays 2 -> 1 configuration 37D8832A#0,9C1F04B2#0 -> 37D8832A#0 arrangement reused ws none seeded ws 1,2",
  ),
  displayGone: change("an unplug writes the change, the display gone and its returning workspace, the combination private", "12 display gone 9C1F04B2#0: ws 2 returning"),
  displayGoneHeld: change("a display that took the gone display's workspace holds it, shown via held", "12 display gone 9C1F04B2#0: ws 2 returning held by display 37D8832A#0"),
  viaHeld: change("a display that took the gone display's workspace holds it, shown via held", "12 display 37D8832A#0 shows ws 2 via held from 9C1F04B2#0"),
  viaReturning: change("a replug shows the returning workspace via returning, its arrangement reused", "12 display 9C1F04B2#0 shows ws 2 via returning"),
  viaPrevious: change("a display shows its previous workspace via previous", "12 display 37D8832A#0 shows ws 1 via previous"),
  viaNew: change("a display shows a workspace minted for it via new, and another hidden one via hidden", "12 display 9C1F04B2#0 shows ws 4 via new"),
  viaHidden: change("a display shows a workspace minted for it via new, and another hidden one via hidden", "12 display 9C1F04B2#0 shows ws 3 via hidden"),
  reassertPending: change("the desk re-assert pending, then done", "12 desk reassert pending"),
  reassertDone: change("the desk re-assert pending, then done", "12 desk reassert done"),
  profile: change("a profile change gives the indexes, the names private", "12 profile 0 -> 1"),
  notAnswering: change("an app that stays not answering writes one line, then one when it answers again", "12 app pid 501 not answering"),
  answeringAgain: change("an app that stays not answering writes one line, then one when it answers again", "12 app pid 501 answering again"),
  ignored: change("a stretch of ignored observations writes one line on entering and one on leaving", "1 observation ignored: locked"),
  handledAgain: change("a stretch of ignored observations writes one line on entering and one on leaving", "4 observation handled again"),
  ignoredNoMain: change("observations with no displays or no main display after are ignored for that reason", "2 observation ignored: no main display"),
  deferred: change("a stretch of deferred observations writes one line on entering and one on leaving", "1 observation deferred: mouse down"),
  noLongerDeferred: change("a stretch of deferred observations writes one line on entering and one on leaving", "3 observation no longer deferred"),
  deferredUnsettled: change("an observation after a display change or with a re-assert pending is deferred for that reason", "1 observation deferred: displays unsettled"),
  workspaceCreated: change("a workspace created, deleted or renamed writes its line, the name private", "12 workspace 3 created"),
  workspaceDeleted: change("a workspace created, deleted or renamed writes its line, the name private", "12 workspace 3 deleted"),
  workspaceRenamed: change("a workspace created, deleted or renamed writes its line, the name private", "12 workspace 2 renamed"),
  variants: change("a variant added, chosen, renamed or removed gives the counts and active index, the names private", "12 variants ws 1 1 active 0 -> 2 active 0"),
  arrangementSaved: change("an arrangement saved, replaced or removed gives the profile's index, its names private", "12 arrangement saved profile 1 workspaces 2"),
  arrangementReplaced: change("an arrangement saved, replaced or removed gives the profile's index, its names private", "12 arrangement replaced profile 1 workspaces 1"),
  arrangementRemoved: change("an arrangement saved, replaced or removed gives the profile's index, its names private", "12 arrangement removed profile 1 workspaces 2"),
  arrangementNoProfile: change("an arrangement saved, replaced or removed gives the profile's index, its names private", "12 arrangement saved profile none workspaces 1"),
  profiles: change("profiles added, removed and edited give the counts, the names private", "12 profiles 0 -> 2: added 2 removed 0 changed 0"),
  view: change("build mode and show all write the view line, and the build display line when it changes", "12 view normal -> building"),
  buildDisplay: change("build mode and show all write the view line, and the build display line when it changes", "12 build display none -> 9C1F04B2#0"),
  launchResumed: change(
    "a resumed launch names the place a saved window that did not re-match left",
    "12 launch resumed boot same previous run quit displays 2 -> 2 windows rematched 1 places 1 forgotten 0",
  ),
  launchGonePlace: change("a resumed launch names the place a saved window that did not re-match left", "12 window 8 gone -> place 5 ws 2 waiting"),
  launchJoined: change("a resumed launch names the window that filled a saved window's place, which joined", "12 window 12 joined ws 2 member 5 display 9C1F04B2#0 pid 502 cg 41"),
  launchGoneFilled: change("a resumed launch names the window that filled a saved window's place, which joined", "12 window 8 gone -> filled by window 12 ws 2"),
  launchGoneForgotten: change("a resumed launch writes a saved window that left no place as forgotten", "12 window 8 gone -> forgotten"),
  launchPlaceDropped: change("a resumed launch writes a saved provisional place it dropped and a display gone while stopped", "12 place 6 dropped ws 1: window closed"),
  launchDisplayGone: change("a resumed launch writes a saved provisional place it dropped and a display gone while stopped", "12 display gone 9C1F04B2#0: ws 2 returning"),
  launchFresh: change(
    "a fresh launch with no state writes only its line, boot unknown and no previous run",
    "12 launch fresh: no state boot unknown displays 0 -> 2 windows rematched 0 places 0 forgotten 0",
  ),
};

/** Tests/KokoPlatformTests/EngineDispatchTests.swift: the quit-timeout line, in category `termination`. */
export const quitTimeout: SwiftFixture = {
  file: "Tests/KokoPlatformTests/EngineDispatchTests.swift",
  test: "a quit cut short by a hung app names the windows still queued or in flight and the time it waited",
  literal: true,
  text: "quit restores unfinished at the timeout after 3000 ms, windows 1,2 queued or in flight; terminating",
};

/** Tests/KokoPlatformTests/DragLinesTests.swift: one line per shape of a drag and its drop, each `<n> …` with no `#`. */
const dragTests = "Tests/KokoPlatformTests/DragLinesTests.swift";
const drag = (test: string, text: string): SwiftFixture => ({ file: dragTests, test, literal: true, text });

export const dragged = {
  armedMoving: drag("an armed drag that becomes a move or a resize writes the change of case", "12 drag window 7 armed -> moving"),
  armedResizing: drag("an armed drag that becomes a move or a resize writes the change of case", "12 drag window 7 armed -> resizing"),
  snapped: drag("a move dropped on a highlighted zone snapped there", "12 drop window 7 move shift n highlight 4 zones 2 -> snapped zone 4 display 37D8832A#0"),
  crossed: drag("a move that changed the window's display and workspace crossed", "12 drop window 7 move shift n highlight none zones 2 -> crossed display 9C1F04B2#0 ws 2"),
  dividers: drag(
    "a resize that changed the zone layout moved the dividers",
    "12 drop window 7 resize shift n highlight none zones 2 -> dividers moved layout [3:0,0,0.5,1 4:0.5,0,0.5,1] -> [3:0,0,0.6,1 4:0.6,0,0.4,1]",
  ),
  free: drag("a drop recorded free on the window's own display is free", "12 drop window 7 move shift y highlight 4 zones 2 -> free"),
  nothing: drag("a drop that changed nothing did nothing", "12 drop window 7 move shift n highlight none zones 2 -> nothing"),
  stayedShowAll: drag("a drop the guard refused stayed, for the guard's reason", "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: show all"),
  stayedNotShown: drag("a drop the guard refused stayed, for the guard's reason", "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: not shown"),
  stayedNoOwner: drag("a drop the guard refused stayed, for the guard's reason", "12 drop window 7 move shift n highlight 4 zones 2 -> stayed: no owner"),
  stayedHidden: drag("a drop the guard refused stayed, for the guard's reason", "12 drop window 7 move shift n highlight 4 zones 0 -> stayed: hidden workspace"),
  notRecorded: drag(
    "a free drop into a workspace with no arrangement for the configuration is an error",
    "12 drop window 7 free placement not recorded: ws 1 has no arrangement for 37D8832A#0,9C1F04B2#0; highlight none zones 0",
  ),
};

/**
 * The mouse tap's re-enable (category `mouse-tap`), a hotkey recording's start and end and a refused hotkey
 * (category `hotkeys`): none starts with `hotkey `, the press line the oracle reads.
 */
export const tapAndHotkeys = {
  tapTimeout: {
    file: "Tests/KokoPlatformTests/LiveMouseTapTests.swift",
    test: "a tap the system disables writes why, once per disable, at error",
    literal: true,
    text: "mouse tap disabled by timeout; re-enabled",
  },
  tapUserInput: {
    file: "Tests/KokoPlatformTests/LiveMouseTapTests.swift",
    test: "a tap the system disables writes why, once per disable, at error",
    literal: true,
    text: "mouse tap disabled by user input; re-enabled",
  },
  recordingOff: {
    file: "Tests/KokoPlatformTests/EngineHotkeyTests.swift",
    test: "a recording's start and end each write one hotkeys line, and a repeated start writes none",
    literal: true,
    text: "hotkeys off: recording",
  },
  recordingOn: {
    file: "Tests/KokoPlatformTests/EngineHotkeyTests.swift",
    test: "a recording's start and end each write one hotkeys line, and a repeated start writes none",
    literal: true,
    text: "hotkeys on: recording ended",
  },
  refusedSwitch: {
    file: "Tests/KokoPlatformTests/CarbonHotkeyRegistryTests.swift",
    test: "a refused switch and a refused send on the same digit write different lines",
    literal: true,
    text: "Hotkey 18 modifiers ⌃⌥⌘ not registered: status -9878",
  },
  refusedSend: {
    file: "Tests/KokoPlatformTests/CarbonHotkeyRegistryTests.swift",
    test: "a refused switch and a refused send on the same digit write different lines",
    literal: true,
    text: "Hotkey 18 modifiers ⌃⌥⌘⇧ not registered: status -9878",
  },
} satisfies Record<string, SwiftFixture>;

/** Tests/KokoPlatformTests/ActionLinesTests.swift: what a switch did and why a send or zone hotkey did nothing, each `<n> …` with no `#`. */
const actionTests = "Tests/KokoPlatformTests/ActionLinesTests.swift";
const action = (test: string, text: string): SwiftFixture => ({ file: actionTests, test, literal: true, text });

export const acted = {
  switched: action("a switch that changed the target display's workspace switched", "12 switch ws 3 number 3 switched on 37D8832A#0"),
  viaPreferred: action("a hidden workspace opened by number says whether that was its preferred display", "12 switch ws 3 number 3 switched on 9C1F04B2#0 via preferred"),
  viaOther: action("a hidden workspace opened by number says whether that was its preferred display", "12 switch ws 3 number 3 switched on 37D8832A#0 via other"),
  reassert: action("a switch to the workspace the target display shows re-asserts", "12 switch ws 1 number 1 already shown on 37D8832A#0: re-assert"),
  focusOnly: action("a switch to the workspace another display shows only moves the focus", "12 switch ws 2 number 2 shown on 9C1F04B2#0: focus only"),
  refusedNoPrevious: action("a refused switch names the guard that stopped it", "12 switch refused: no previous"),
  refusedNoTarget: action("a refused switch names the guard that stopped it", "12 switch refused: no target display"),
  sendDidNothing: action("a send or zone hotkey with no effects names why", "12 send did nothing: same workspace"),
  zoneDidNothing: action("a send or zone hotkey with no effects names why", "12 zone did nothing: showing all"),
};

/** Tests/KokoPlatformTests/StackingLinesTests.swift: a display's front-to-back order, `<n> stacking …` with no `#`. */
const stackingTests = "Tests/KokoPlatformTests/StackingLinesTests.swift";
const stacking = (text: string): SwiftFixture => ({
  file: stackingTests,
  test: "the same order twice writes one line, and a changed display writes only its own",
  literal: true,
  text,
});

export const stacked = {
  windows: stacking("4 stacking display 37D8832A#0: 8 7"),
  withKoko: stacking("6 stacking display 37D8832A#0: 7 koko(layer 3) 8"),
  none: stacking("7 stacking display 37D8832A#0: none"),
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

/**
 * Tests/KokoPlatformTests/AccessibilityFailureTests.swift and AccessibilityReportsTests.swift: where a move or focus
 * failed (category `effects`), a refused observer registration and dropped windows (category `observing`).
 */
const failureTests = "Tests/KokoPlatformTests/AccessibilityFailureTests.swift";
const reportsTests = "Tests/KokoPlatformTests/AccessibilityReportsTests.swift";

export const accessibility = {
  effectAtPoint: {
    file: failureTests,
    test: "the effect line names the failure point and logs the app's error type and code",
    literal: true,
    text: "effect not carried out: restore of window 7 (com.apple.calculator) at window lookup: AccessibilityError -25202",
  },
  effectNotListed: {
    file: failureTests,
    test: "the effect line names the failure point and logs the app's error type and code",
    literal: true,
    text: "effect not carried out: focus of window 7 (com.apple.calculator) not listed by pid, 3 windows: AccessibilityError -25202",
  },
  observerFailed: {
    file: reportsTests,
    test: "an app's first registration failure in a run writes one line, a later one none",
    literal: true,
    text: "observer for pid 502 failed: AXWindowCreated -25204",
  },
  droppedWindows: {
    file: reportsTests,
    test: "dropped windows are written when their counts change, not on every scan",
    literal: true,
    text: "pid 502 dropped windows: id0 or unlisted 1, no frame 0",
  },
} satisfies Record<string, SwiftFixture>;

export const eventFixtures = [
  ...Object.values(tested),
  announceLogged,
  ...Object.values(added),
  ...Object.values(changed),
  quitTimeout,
  ...Object.values(dragged),
  ...Object.values(tapAndHotkeys),
  ...Object.values(acted),
  ...Object.values(stacked),
  ...Object.values(accessibility),
];

export const defaultTimestamp = "2026-11-23 14:25:01.123456+0100";

/** One `log stream --style ndjson` line carrying `line` (the keys are unverified until live run 1, Issue 07). */
export function envelope(line: string, timestamp = defaultTimestamp): string {
  return JSON.stringify({ timestamp, eventMessage: line, subsystem: "dev.diegorv.koko-spaces", category: "events", messageType: "Info" });
}
