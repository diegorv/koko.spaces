# core-handle-switch audit

Slice: the reducer's entry point, the switch rules, the desk model. KokoCore is pure (ADR-0002) and imports no `os`, so every gap below says who logs (always the Engine or a platform caller) and where the data comes from.

Line numbers are the ones in the files as read today. Where I cite a file outside the slice (Engine.swift, EventLogLine.swift, Engine+RuntimeState.swift, WorkspaceState+Invariants.swift, WorkspaceState+Relaunch.swift, TrackedWindow.swift) it was read only to confirm what the Engine already logs; its own gaps belong to other auditors.

Convention used in "proposed line": a new `events` line is separate from the existing `#<index> <kind> queued ...` line (so `e2e/src/oracles/events.ts` is untouched) and starts with the same `#<index> ` so it correlates: `#<index> why <text>`. Keys are `WindowKey.rawValue`, ids are `WorkspaceID.rawValue`, display keys are `DisplayID.key`, numbers are workspace numbers. Profile names, slot names, workspace names, bundle ids, frames and positions are private (SW-28) and the day file drops them.

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoCore/Workspace/WorkspaceState+Handle.swift | 322 |
| Sources/KokoCore/Workspace/WorkspaceState+Switch.swift | 456 |
| Sources/KokoCore/Workspace/WorkspaceState.swift | 250 |
| Sources/KokoCore/Workspace/Desk.swift | 47 |
| Sources/KokoCore/Workspace/DeskView.swift | 7 |
| Sources/KokoCore/Workspace/Visibility.swift | 6 |
| Total | 1088 |

All six were read in full. Supporting reads (not slice files): Engine.swift `process` (398-470), EventLogLine.swift (whole), Engine+RuntimeState.swift (1-160), Effect.swift, Invariant.swift, WorkspaceState+Invariants.swift (head), ParkingGeometry.swift, SlotRule.slots, AppAnswer.swift, TrackedWindow.swift (head), `focusShownMember` (WorkspaceState+Send.swift 205-222).

## 2. Existing logs

There is no log call in the slice (no `os` import, no `Logger`, no `print`), as the architecture requires. What exists is indirect: the Engine writes one line per handled event, and that is the only trace of any decision in these files.

| Where | category | level | public part | private part | day file? | problem |
|---|---|---|---|---|---|---|
| Engine.swift:427-433 (`EventLogLine.processed`), the trace of everything in `apply`, `switchTo`, `switchDesk`, `assertDesk`, `focusEffect` | events | `.default` for every user event, any `shown` change and displays-changed observation; `.debug` for launched, parkLanded, activated, pointer, and observed with the same displays | `#<n> <kind ids> [not connected] queued <q> [displays changed/same] [shown <before> -> <after>] effects <count>` | none | yes at `.default`; no at `.debug` | (a) Effects are a count, never which window or which kind. (b) `not connected` is added only for `switchTo`, `switchToNumber` and `focusDisplay` (EventLogLine.swift `namedDisplay`); `createWorkspace`, `delete`, `moveWorkspaceToDisplay`, `swapShownWorkspaces` naming a gone display say nothing. (c) A refusal reads `effects 0` with an unchanged `shown`, exactly like a switch that worked and had nothing to move: the reason (unknown workspace, display shows nothing, no previous, no main display) is not there. (d) `desk.previous`, `desk.held`, `desk.returning`, `desk.view`, `buildDisplay`, `namePrompt`, `focusedDisplay`, `lastFocused`, `windows[].display` are never written. (e) `launched`, `parkLanded`, `activated` and quiet observations are `.debug`, so a launch (which can wipe the state, gap 03) and every park the scan caused is not in the day file. |
| Engine.swift:409, `for landed in effectDispatcher.takeLandedParks() { _ = state.handle(landed) }` | none | none | none | none | no | `parkLanded` events fed to the core here get no `events` line at all, although EventLogLine.swift:59 and :112 define a level and a kind for them. They go through `state.handle` directly, not through `process`, so they have no index and no line. Gap 06. |
| Engine+RuntimeState.swift:21-28 (`readRuntimeState`, the load that feeds `.launched`), `runtimeStateLogger` | runtime-state | `.error` | `runtime state unreadable, set aside: <type> <code>` | the error | no (bare Logger) | Right level and the code is there, but it never reaches the day file, and a decoded-but-damaged state (no shown workspace on the main display, Handle.swift:57) gets no line at all. Gap 03. |
| Engine+RuntimeState.swift:138-143 (same helper) | runtime-state, bar-snapshot | `.error` | message, type, code | the error | no | Out of slice; noted because gap 03 and gap 16 need the same helper to be able to reach the day file. |

Nothing else in these six files is logged by anyone. `WorkspaceState+Invariants.swift` has a full checker (`invariantViolations()`), but only `Tests/` call it; no file under `Sources/` does. That is the single biggest missing trace for "the reducer repaired or broke an invariant" (gap 01).

## 3. Gaps

How a decision can leave the pure core, in order of preference (details in section 4):
- Engine-diff: the Engine already holds `before` and `state` (Engine.swift:415, 427) and `Desk`, `TrackedWindow`, `Workspace` are Equatable; any transition of a stored field can be logged by the Engine with no change to KokoCore.
- Pure query on `before`: a `package func` on `WorkspaceState` that explains an outcome (`refusal(of:)`, `ownDisplayChoice(of:)`), called by the Engine only when the event was a no-op or on a switch. Pure, testable like the reducer.
- Decision notes: `handle(_:acceptedFreePlacement:)` already returns a second value through an `inout` (Handle.swift:25, `acceptedFreePlacement`). A second `inout [Decision]` (a closed enum of ids, numbers and reason codes, no strings that could hold a name) carries decisions made deep in `assertDesk` or `focusEffect`. The one-argument `handle(_:)` keeps its signature.

### P1

#### core-handle-switch-01 the invariant checker is never run in production
- Where: Desk.swift:3 (`Desk`), WorkspaceState.swift:3, Handle.swift:18 (`handle`); the checker is WorkspaceState+Invariants.swift:5 `invariantViolations()` (13 invariants, Invariant.swift).
- Silent today: every place in these files that assumes an invariant and resolves a violation by picking one side: `display(otherThan:showing:)` takes the first key of an unordered dictionary when two displays show the same workspace (Switch.swift:148, invariant 9); `assertDesk` keeps the first member for a window held twice (Switch.swift:319-321) and the last owner (324-326) (invariant 2); `Desk.held`/`returning` may name a connected display (invariant 1); `buildDisplay` may be set outside build mode (invariant 10); `frame(_:mappedOnto:)` can return a frame centred on no display (Switch.swift:431, invariant 6). None of this leaves a trace.
- Bug I could not diagnose: "after unplug/replug, hotkey 2 focuses the wrong display" or "a window is tracked but never parks": if a state ever shows one workspace on two displays, nothing records it, and `first` over a dictionary picks differently from run to run.
- Proposed: Engine, at the end of `process` (Engine.swift, after `state.handle`), call `state.invariantViolations()` and log each violation. Skip it for `pointer` events (per-mouse-move path); run it for every other event, and for `observed` only when `state != before`. Line: category `events`, `.error`, `#<index> invariant <n> violated: <detail>`. The `detail` strings built by the checker hold only keys and ids (`shown on [..], not on [..]`, `held 3 on <key> is no shown returning one`); confirm none carries a name before marking them public, else put the detail in the private part. Also log once per run per distinct violation, to avoid a line per event while it persists (keep a `Set<String>` on the Engine).
- Day file: yes. Volume: zero when healthy; once per distinct violation.
- Priority: P1.

#### core-handle-switch-02 events before the first launch are dropped without a trace
- Where: Handle.swift:27-32 (`if !isLaunched { switch event { ... default: return [] } }`).
- Silent today: any hotkey, URL, menu or CLI event that arrives before `.launched` (hotkeys start on the grant, before the launch has read the runtime state, per the comment at Handle.swift:4-9) returns `[]` with the state untouched. The Engine line shows `effects 0` and no `shown`.
- Bug I could not diagnose: "I pressed ⌃⌥⌘3 right after starting koko and nothing happened, no HUD". Today it looks like a switch that found nothing to do.
- Proposed: Engine, in `process`, when `!before.isLaunched` and the event is not one of the four allowed kinds (the same four as Handle.swift:29: launched, setAccordionPadding, setWaitingPlaceSettings, setPointerFollowsDisplay): `#<index> why ignored: not launched yet`. A tiny `package static func isHeldBeforeLaunch(_ event: Event) -> Bool` in KokoCore (used by `handle` itself) keeps the two lists from drifting.
- Day file: yes. Volume: rare (startup window only).
- Priority: P1.

#### core-handle-switch-03 a damaged or unusable persisted state silently becomes a first launch
- Where: Handle.swift:57-61 (the `guard let persisted, let main = persisted.mainDisplay, persisted.shownWorkspace(on: main.id) != nil else { return firstLaunch(...) }`) and Handle.swift:293 (`self = WorkspaceState()` inside `firstLaunch`).
- Silent today: three different reasons collapse into one branch: no persisted state (file absent or set aside as `.bad`), a state with no main display, a state whose main display shows no workspace. The last two discard every workspace, member, placement, variant, saved arrangement and waiting place and start from "Workspace 1" with nothing logged. Only `.bad` set-aside is logged, and only in the unified log (Engine+RuntimeState.swift:21, category `runtime-state`).
- Bug I could not diagnose: "all my workspaces were gone after a reboot/unplug". The day file has no line saying the previous state was thrown away or why.
- Proposed: Engine, in the launch path (Engine+Launch.swift, where `.launched` is built, and it knows `persisted`), log one line before sending the event: `#<index> launch persisted <absent|present> mainDisplay <yes|no> shownOnMain <yes|no> -> <firstLaunch|relaunch> workspaces <n> windows <n> places <n>`. The predicate is a one-liner on the value, so expose it as `package static func launchKind(of persisted: WorkspaceState?) -> LaunchKind` next to Handle.swift:57 and let `apply` call it too, so the Engine log and the reducer cannot disagree. After the event, `#<index> launched workspaces <n> windows <n> shown [<display>:<number> ...]` from `state`. Also raise the `runtime state unreadable, set aside` line (Engine+RuntimeState.swift:21) to `EventLog` at `.error` so it reaches the file. Also log whether the boot session matched (`isSameBoot`, WorkspaceState+Relaunch.swift:67) since it decides whether bindings are trusted.
- Day file: yes. Volume: once per run.
- Priority: P1.

#### core-handle-switch-04 first launch: windows that are never tracked, and a desk that shows nothing
- Where: Handle.swift:306 (`if let main = mainDisplay { desk.shown[main.id] = workspace.id }`), :312 (`guard case .answered(let candidates) = app.answer else { continue }`), :313 (`eligibility.isManaged`), :314-316 (`guard let display = displays.first(where:` ... `else { continue }`), :308 (result of `adoptVariantDefinitions` discarded), :320 (`rescue`).
- Silent today: (a) with no main display nothing is shown anywhere until one is observed (documented, but no line says the desk is empty). (b) An app whose AX read timed out (`.notAnswering`) is skipped entirely: none of its windows is tracked on a first launch. (c) A managed window centred on no display is skipped here and left to `rescue`. (d) An ineligible window is skipped (the Eligibility value remembers decisions, not logged). (e) Variants adopted or rejected at first launch leave no trace.
- Bug I could not diagnose: "after first launch, app X's windows never moved with workspaces": either X did not answer, or was judged unmanaged, or was off every display; the day file cannot tell which.
- Proposed: Engine, after the `launched` event, one summary line from the observation and the resulting state: `#<index> launch summary apps <n> answered <n> notAnswering <n> windows seen <n> tracked <n> rescued <n> shown [<display>:<number> ...]`, plus `#<index> launch notAnswering pids [<pid> ...]` (pids are public numbers) when any. Counting `notAnswering` needs only the `Observation`. `tracked` is `state.windows.count`, `rescued` is the count of `.restore` effects. No private part needed.
- Day file: yes. Volume: once per run.
- Priority: P1.

#### core-handle-switch-05 observation: rescue and desk re-assert deferred for a reason nobody sees
- Where: Handle.swift:73-79 (`isSettled = hasSameDisplays(as:) && !isDeskReassertPending`; `guard isSettled, !observation.isSessionLocked, !observation.isLeftMouseDown else { return ... }`); `isDeskReassertPending` is WorkspaceState.swift:84.
- Silent today: a window left off every display (unplug before macOS moves it, wake with a slow display) is rescued only on a settled observation; until then the observation returns without the rescue and nothing says which of the four conditions held it back (display set changed, a pending re-assert, a locked session, the left mouse button down). The pending flag itself (set on a display change seen with the button down, cleared on the first button-up observation) is never logged.
- Bug I could not diagnose: "a window stayed off-screen for minutes after I plugged the monitor": was the re-assert pending because the button was held, or was the session locked, or did it never get a settled observation? Observation lines are `.debug` and only say `displays same`/`changed`.
- Proposed: Engine, for `observed` events: (1) diff `before.isDeskReassertPending` vs `state.isDeskReassertPending`: `#<index> why desk re-assert pending set` / `... cleared` at `.default`. (2) When the observation has windows the core would rescue but did not because of the guard (expose `package func windowsOffEveryDisplay(in:) -> [WindowKey]`, or reuse the existing `windowsLeftAtParkPoint(in:)`): `#<index> why rescue deferred: <displaysChanged|reassertPending|sessionLocked|mouseDown> windows [<key> ...]` at `.default` only when the list is non-empty, `.debug` otherwise. `isSessionLocked` and `isLeftMouseDown` come from the `Observation` the Engine already holds.
- Day file: yes. Volume: the flag changes: rare; the deferral line repeats once per observation while the condition lasts (cap with a once-per-condition-change filter in the Engine).
- Priority: P1.

#### core-handle-switch-06 landed parks: no line at all, and three silent exits
- Where: Handle.swift:80-94 (`.parkLanded`): `guard let tracked = windows[window], let main = mainDisplay else { return [] }` (86), `if isParkPoint(...) { windows[window]?.parkedTopLeft = topLeft }` (93, else ignored); caller Engine.swift:409.
- Silent today: (a) a landing for a window the state no longer tracks, or with no main display, is dropped; (b) a landing at a point that is not a park point is ignored ("elsewhere the app ignored the move, or applies it later"); (c) an accepted landing records `parkedTopLeft`, which later decides whether an observation of a "parked" window is believed. Also, because Engine.swift:409 calls `state.handle` directly, none of these has an `events` line, not even an index.
- Bug I could not diagnose: "window was parked, then showed up on screen / the switch back restored it from the wrong place": whether the app honoured the park, ignored it, or moved it later is exactly what `parkLanded` carries, and it is invisible.
- Proposed: Engine, around Engine.swift:409, per landed event: `#<index> parkLanded window <key> <accepted|not a park point|untracked|no main display>`. Derive the outcome from `before.windows[key]?.parkedTopLeft` vs after, and from `isParkPoint` (make `package`); `accepted` at `.debug`, every other outcome at `.default`. Private part: `landed x <x> y <y> expected x <px>` (frame data).
- Day file: yes for the three non-accepted outcomes. Volume: one per park carried out (a burst of N per switch) at `.debug`; the exceptions are rare.
- Priority: P1.

#### core-handle-switch-07 refusals of a switch, a focus and a new workspace read as "0 effects"
- Where, one decision each (all return `[]` or `([], [])`):
  - Handle.swift:98 `.switchTo`: `displayActedOn(naming:)` nil (named display gone, or no display named and no main display, :272-275), then Switch.swift:34-37/115 `desk.shown[display] == nil` or unknown workspace.
  - Handle.swift:100-103 `.switchToNumber`: a named display that is gone returns `[]`.
  - Handle.swift:105 `.switchToOwnDisplay`: unknown workspace id (a pill for a deleted workspace).
  - Handle.swift:108 and Switch.swift:170 `switchToPrevious`: `targetDisplay` nil, or `desk.previous[display]` nil, or `previous` names a workspace that no longer exists (Switch.swift:115).
  - Handle.swift:122 `.focusDisplay` and :126 `.createWorkspace`: display gone (the "not connected" tag exists for focusDisplay but not for createWorkspace); Switch.swift:213 `createWorkspace` on a display that shows nothing.
  - Switch.swift:53 and :63 `switchToOwnDisplay`: `targetDisplay` nil; hidden workspace whose `ownDisplay(of:)` is nil (no main display) or whose own display shows nothing.
  - Switch.swift:187 `newWorkspace`: `targetDisplay` nil or showing nothing; :188 refused while another display builds (this one announces `finishBuildModeFirst`, the HUD text is private and not persisted); :189 `namePrompt != nil` returns `[]` (the double press is a no-op by design).
  - Handle.swift:228-229 `.delete`: a named display that is gone silently falls back to `targetDisplay`, a different display than the one named, unlike every other event here.
- Silent today: the Engine line shows the same `effects 0` for all of them.
- Bug I could not diagnose: "I clicked the pill / pressed ⌃⌥⌘`, nothing happened" with no way to say whether the workspace was deleted, the display gone, `previous` empty, or no main display known. And "delete acted on the other display" (the fallback).
- Proposed: a pure query in KokoCore, `package func refusal(of event: Event) -> Refusal?`, evaluated by the Engine on `before` when `effects.isEmpty` and `before.desk == state.desk` (cheap), returning a closed enum: `unknownWorkspace`, `displayNotConnected`, `displayShowsNothing`, `noMainDisplay`, `noPrevious`, `previousGone`, `noOwnDisplay`, `buildOnOtherDisplay`, `promptOpen`, `notLaunched`. Line: `#<index> why refused: <reason>` plus the ids (`workspace <id>`, `display <key>`). For `.delete` log the fallback as it happens: `#<index> why delete display <key> not connected, acting on <key2>`. The query shares its predicates with the rules, so write both from one helper to keep them in step.
- Day file: yes. Volume: rare (a user action that did nothing).
- Priority: P1.

#### core-handle-switch-08 switch to a workspace another display shows moves no window
- Where: Switch.swift:37 (`other = self.display(otherThan:showing:)`), :119-122 (the focus-only branch of `switchDesk`), :52-62 (`switchToOwnDisplay` for a shown workspace: acts on the *target* display, and only moves the pointer when the target is the one showing it), :124 (`target == active`, a re-assert only).
- Silent today: ADR-0010 makes "switch to a workspace shown elsewhere" a focus move (the target display's `shown` does not change). The Engine line shows `shown X -> X` and a handful of effects, and nothing names which of the four outcomes happened: focus-only on another display, re-assert of the same workspace, a real switch, or a switch whose focus fell to koko.
- Bug I could not diagnose: "I pressed 2 and windows did not move" (answer: workspace 2 was already on the other monitor and only the focus moved), or "pressing the digit of the current workspace re-laid my windows".
- Proposed: Engine, for the four switch events, derived from `before.desk.shown` and the event: `#<index> why switch <real|focusOnly display <key>|same workspace reassert>` and, from `before.desk.previous` vs `state.desk.previous`, `previous <id> -> <id>`. No Core change. Also `ended <showAll|build|prompt>` from gap 17.
- Day file: yes. Volume: per switch (a few per minute).
- Priority: P1.

#### core-handle-switch-09 which display a hidden workspace opens on, picked among three fallbacks
- Where: Switch.swift:75-80 (`ownDisplay(of:)`: preferred display, else the display the last-focused member's window parks on, else main), :374-376 (`parkingDisplay(of:main:)`: the window's own display, else main when it is not connected), WorkspaceState.swift:142-161 (`slots`, `preferredSlots`, `preferredDisplays`: `displayProfiles.first { $0.name == activeProfile }?.rules ?? []`; `compactMapValues` drops a workspace whose slot has no connected display).
- Silent today: a pill or ⌃⌥⌘N for a hidden workspace shows it on a display chosen by that chain. A missing active profile, a profile with no preferred slot for the number, a preferred slot with no connected display, a last-focused member whose window is not tracked, and a window whose display is gone each fall to the next rule silently.
- Bug I could not diagnose: "workspace 4 opened on the main display, not on the Alienware where I put it": the day file has `switchToOwnDisplay 7` and the new `shown`, but not which of the rules decided.
- Proposed: make `ownDisplay(of:)` and a sibling `package func ownDisplayChoice(of:) -> (display: DisplayID, why: OwnDisplayReason)?` (reasons: `preferred`, `preferredNotConnected`, `memberParkDisplay`, `memberDisplayGone`, `noMember`, `noActiveProfile`), pure, called by the Engine on `before` for `switchToOwnDisplay` and `switchToNumber` with no display. Line: `#<index> why own display <key> (<reason>)`. Slot names and the active profile name are private (`profile <name> slot <slot>`).
- Day file: yes. Volume: per pill/⌃⌥⌘N press.
- Priority: P1.

#### core-handle-switch-10 which window takes the focus after a switch, and the koko fallback
- Where: Switch.swift:449-455 (`focusEffect(on:)`) with `focusShownMember` (WorkspaceState+Send.swift:205-222, called at :451): workspace not found returns `[]` (no focus at all, no koko activation); `lastFocused` if shown and not left alone; else the shown member with the lowest window key, which also *rewrites* `lastFocused` and `focusHistory` (state mutation); with no shown member `.activateKoko`.
- Silent today: the Engine line counts the effects. `focus` vs `activateKoko` vs nothing is not in it, nor is which candidate won, nor that `lastFocused` was overwritten by the lowest-key fallback. Also the pointer aim (`pointerMove(onto:after:)`, :85-88) follows `focus.last`, so a wrong focus moves the pointer to the wrong window too.
- Bug I could not diagnose: "after switching, the wrong window had the keyboard" or "koko stole the keyboard": was `lastFocused` unset, was that window left alone (minimized/hidden/fullscreen), or was nothing shown?
- Proposed: Engine, from the returned effects and the before/after `lastFocused`: `#<index> why focus <window <key> (lastFocused|lowest key|only shown)|koko (no shown member)|none (no workspace)> display <key>`. The `.focus`/`.activateKoko` effects are in `effects`; `lastFocused` of the workspace shown on the display is in `before`/`state`. If the Engine log of effects (platform-engine-core-02) lands, only the reason word is new.
- Day file: yes. Volume: per switch and per `focusDisplay`.
- Priority: P1.

#### core-handle-switch-11 assertDesk: which windows were skipped, kept, parked or restored
- Where: Switch.swift:317 (`guard let workspace = ... else { return [] }`: a connected display that shows no workspace gets no assert at all), :331 (`!window.isLeftAlone` skip), :334-337 (a shown member already on this display "stays where it is, wherever the user moved it": skipped, no effect), :346-352 (a shown non-member: parked only when on this display and its workspace is not shown anywhere; a window with **no owner workspace** is parked too, `?? false`), :353-359 (a parked non-member is re-parked only after a display change), :319-326 (`uniquingKeysWith first`, last owner wins).
- Silent today: the effect count says "3 effects" but not that two shown windows were left where they were, one was left alone (minimized/hidden/fullscreen), or one ownerless window was parked. `restoringShown`, `afterDisplayChange` change which branch runs, and neither value is logged.
- Bug I could not diagnose: "window X did not come back when I switched back" (kept as already shown on this display, or left alone, or a tracked window with `display` pointing elsewhere), and "window Y disappeared on a switch" (a window with no owner workspace parked at the corner, which looks like a bug in the owner bookkeeping).
- Proposed: decision notes (the only way to see inside the loop): `assertDesk` appends `Decision.assert(display:, restored: [WindowKey], parked: [WindowKey], keptShown: [WindowKey], leftAlone: [WindowKey], noOwnerParked: [WindowKey], afterDisplayChange: Bool)` once per display. Engine writes `#<index> why assert display <key> workspace <id> restore [<keys>] park [<keys>] kept [<keys>] leftAlone [<keys>]` at `.debug` when the event is an observation, else `.default`; a non-empty `noOwnerParked` is its own `.error` line (`window <key> has no owner workspace, parked`) and a display with no workspace to assert is `.error` (`display <key> shows no workspace`, invariant 1). Skip the line when all five lists are empty.
- Day file: yes, `.default` for user events, `.error` for the two anomalies. Volume: one per connected display per switch/send/template change (N displays x a few per minute); during an observation re-assert it is `.debug`.
- Priority: P1.

#### core-handle-switch-12 restore frames: fallbacks, remaps and clamps decided silently
- Where: Switch.swift:339-345 (`placement.flatMap { frame(of:...) } ?? self.frame(current, mappedOnto: display)`: no placement for the member in the current configuration, or a placement naming a zone that is not in the layout (`frame(of:window:in:on:)` returns nil at :402-404), falls back to the window's last frame), :421-433 (`frame(_:mappedOnto:)`: a frame centred on another display is mapped proportionally; if the result still misses `display` it is centred (`keptOn`, WorkspaceState+DisplayChange.swift:185); then `keptBelowBar` moves it below the bar and shortens it; a frame centred on **no** display is returned as is at :431, so the restore can put a window off every display), :437-442 (division by `from.width`/`from.height` unchecked).
- Silent today: each branch yields a `.restore(window:binding:frame:)`; the log has only the count.
- Bug I could not diagnose: "window came back in a different place or size" (fell back to the last frame because its zone was gone after a template change; remapped from another display; shortened below the bar), and "window came back off-screen" (the unmapped branch).
- Proposed: decision note per restore: `Decision.restoreFrame(window:, source: placementZone|placementFree|noPlacement|zoneMissing, mapped: Bool, centred: Bool, belowBar: Bool, onNoDisplay: Bool)`. Engine: `#<index> why restore window <key> display <key> from <source> mapped <yes|no> centred <yes|no> belowBar <yes|no>` at `.default` when `zoneMissing`, `noPlacement`, `centred` or `onNoDisplay` (the last as `.error`), `.debug` otherwise. Frames, zone geometry and sizes stay private (`from x y w h to x y w h`). Cheaper first step without Core changes: the Engine logs the restore effect's frame in the private part beside the existing count (private is allowed because it is a frame).
- Day file: yes for the non-debug cases. Volume: one per restored window per switch (up to N windows), `.debug` for the common case, rare for the anomalies.
- Priority: P1.

#### core-handle-switch-13 which display the hotkeys act on (`focusedDisplay`) changes with no record
- Where: Switch.swift:118, :123, :160 (`desktopClickDisplay = nil`, `focusedDisplay = display`); the field is WorkspaceState.swift:56 and `targetDisplay` is :203 (`focusedDisplay ?? mainDisplay?.id`); the other writers are in the observation and activation files (out of slice).
- Silent today: every hotkey, pill and menu action with no display named acts on `targetDisplay`. It follows the last activated window, the last mouse-down, the last switch, a window crossing displays, and a bare-desktop click. None of those transitions is logged, and `targetDisplay` can be nil (no main display) or stale, which turns most rules above into a silent `[]`.
- Bug I could not diagnose: "⌃⌥⌘N / digit acted on the wrong monitor". The line says `switchToNumber 3` with no display, and nothing says which display it resolved to.
- Proposed: Engine-diff, in `process`: when `before.focusedDisplay != state.focusedDisplay`, `#<index> why focused display <key|none> -> <key|none>`; and for every event with no named display that is a switch, send, new, delete, template or variant event, `#<index> why target display <key>` (resolved from `before.targetDisplay`). `.default` for user events, `.debug` when the event is `activated`, `observed` or `pointer`. Public: display keys only.
- Day file: yes. Volume: per user event for the target line; focused-display changes are tens per hour, bursty on activations.
- Priority: P1.

#### core-handle-switch-14 display profiles: saved arrangements deleted or renamed, active profile set to anything
- Where: Handle.swift:157-182 (`.displayProfilesChanged`). (a) :161-164: a profile name that disappears deletes `savedArrangements[removed]`; (b) :169-178: a rule whose slot changed in place, in a profile kept with the same rule count, renames the saved arrangements; a profile renamed by hand in settings.json is a remove plus an add and loses its arrangements; (c) :179-180: `activeProfile` is set to whatever name arrives, even one in no profile (`slots` then gives only the built-in panel a slot, WorkspaceState.swift:143, and `preferredDisplays` is empty); (d) :181-182: on the first event (state held no profiles) `chooseProfile(among:)` picks by the connected displays and announces.
- Silent today: the Engine line has `displayProfilesChanged profiles <n> active set|none`, not the destroyed data, the rename, whether the active name matches a profile, or the profile the first event chose.
- Bug I could not diagnose: "my saved arrangement for the two-monitor profile is gone", "the pills stopped going to the Alienware" (active profile named a profile that no longer exists).
- Proposed: Engine-diff of `before.savedArrangements` vs `state.savedArrangements` and `before.activeProfile` vs `state.activeProfile`: `#<index> why profile arrangements removed <n> renamed <n>` and `#<index> why profile active <matches|missing> changed <yes|no>` at `.default`. Names are private (`removed <name>`, `<old> -> <new>`, `active <name>`). The count of saved combinations dropped is a number and public.
- Day file: yes. Volume: rare (a settings or profile command).
- Priority: P1.

#### core-handle-switch-15 cancelNewWorkspace: silent refusal that leaves build mode stuck, silent loss of members and places
- Where: Switch.swift:251-255 (a five-way `guard ... else { return [] }`: no build display, no prompt, the prompt's workspace is no longer the one shown, the workspace is missing, **no hidden workspace to go to**), :253 (destination = `previous` if hidden, else the lowest hidden one), :258 (`guard let window = windows[member.window] else { continue }` drops a member whose window is untracked), :266 (`arrangements[currentConfiguration, default: empty]` invents an empty arrangement with no zone layout when the target has none), :273 (`dropPlaces(ownedBy:)` deletes the new workspace's waiting places), :274 (the workspace and its number are removed).
- Silent today: if every other workspace is shown on a display, the user pressing Esc/⌃⌥⌘N a second time gets `effects 0` and stays in build mode with the prompt open; nothing says why. The members, places and the invented arrangement are not traced.
- Bug I could not diagnose: "build mode would not cancel", "a window that joined the new workspace disappeared after cancel".
- Proposed: the `refusal(of:)` query of gap 07 gets `noHiddenWorkspace`, `promptNotShown`, `noPrompt`. Engine-diff for the rest: `#<index> why cancel new workspace <id> -> display <key> now shows <id> (<previous|lowest hidden>) members moved <n> dropped <n> places dropped <n>`; counts from `before.workspaces[created].members.count`, `before.waitingPlaces.count` minus after, and the target's member count.
- Day file: yes. Volume: rare.
- Priority: P1.

#### core-handle-switch-16 waiting places dropped on load without a reason
- Where: WorkspaceState.swift:221-229 (`LenientPlace`: `place = try? WaitingPlace(from: decoder)`) and :247-248 (`compactMap(\.place)`).
- Silent today: a waiting place that does not decode is discarded; the `DecodingError` is thrown away by `try?`. The rest of the state loads, so nothing downstream notices. Waiting places are how a closed app's windows return to their workspace (ADR-0015).
- Bug I could not diagnose: "after an update koko forgot where my closed apps' windows go": a changed `WaitingPlace` shape would drop every place with no line.
- Proposed: the codec is in KokoCore and cannot log. Keep the Decodable pure but make the loss countable: in `LenientPlace` keep `error: (any Error)?`, and have the decode report `droppedPlaces: [String]` (the `String(describing: type(of: error))` plus the coding path) through a `RuntimeStateCodec.decode(_:) -> (WorkspaceState, DecodeReport)` overload. Simpler first step: the Engine (Engine+RuntimeState.swift:20, after `Self.decode`) compares the raw JSON array length of `waitingPlaces` with `state.waitingPlaces.count` and logs `runtime state loaded: waitingPlaces <in> -> <out>` at `.error` when they differ. `readRuntimeState` logs with `EventLog` so it reaches the day file.
- Day file: yes. Volume: rare (once per damaged file).
- Priority: P1.

### P2

#### core-handle-switch-17 modes ended by a switch, a send or a display action
- Where: Handle.swift:38 (`showAllEnded` is announced when an event ends show all), Switch.swift:136-142 (`endModes(changing:)`: show all always; build mode and the name prompt when the display is the build display; `endBuildMode()` also clears `namePrompt`, leaving the created workspace with its default name), :117, :119-121 (the focus-only switch still re-asserts every display when a mode ended).
- Silent today: the HUD text "Show all ended" is private and not persisted; build mode or the prompt ending as a by-product of a switch is not named anywhere.
- Bug I could not diagnose: "build mode closed on its own" or "my new workspace kept the name 'Workspace 3'": a switch on the build display ended the prompt.
- Proposed: Engine-diff of `before.desk.view`, `before.desk.buildDisplay`, `before.namePrompt` vs after: `#<index> why mode <normal|building|showingAll> -> <...> buildDisplay <key|none> prompt <id|none>` at `.default` whenever any of the three changed (all user events), once per event. Add the cause (the event kind is already on the line before it).
- Day file: yes. Volume: per mode change (rare).
- Priority: P2.

#### core-handle-switch-18 `previous`, `held`, `returning`, `shown` per display
- Where: Switch.swift:125-127 (`previous`, `shown`, `held`), :192-193, :170 (`switchToPrevious` reads `previous`); Desk.swift:8-16 (`previous`, `returning`, `held`).
- Silent today: the processed line writes `shown` only. `previous` decides what ⌃⌥⌘` does and `held`/`returning` decide who gets a workspace back on a replug (ADR-0010); neither is visible after the fact.
- Bug I could not diagnose: "⌃⌥⌘` went to the wrong workspace", "after replug the monitor got the wrong workspace".
- Proposed: Engine-diff of `Desk` (it is Equatable): `#<index> why desk previous [<display>:<id> ...] held [...] returning [...]` for each of the three maps that changed, same formatter as `describe(_:)` in EventLogLine.swift. `.default` on user events, display changes; `.debug` otherwise.
- Day file: yes. Volume: per switch.
- Priority: P2.

#### core-handle-switch-19 which display a window is on changes during a restore
- Where: Switch.swift:343-344 (`windows[key]?.visibility = .shown(frame:)`, `windows[key]?.display = display.id`).
- Silent today: a window changing display (a restore on a different display than it was last shown on, which also changes where it later parks, Switch.swift:374-376) is a state change with no line.
- Bug I could not diagnose: "the window parks on the other monitor now".
- Proposed: Engine-diff of `windows[k].display` for keys in both `before` and `state`: `#<index> why window <key> display <key> -> <key>`. `.default` for non-observation events, `.debug` for observations.
- Day file: yes. Volume: per restore that crosses displays (rare to a few per switch).
- Priority: P2.

#### core-handle-switch-20 park corner and park display chosen by fallback
- Where: Switch.swift:374-376 (`parkingDisplay`: own display else main), :380-390 (`parkPosition`: `ParkingGeometry.corner(for:among:)`, which falls to `.bottomRight` when every corner is reachable by another display, ParkingGeometry.swift:43), `parkPoint` width and Zoom offset.
- Silent today: with three displays, or a changed layout, the corner can fall back and a "parked" window sits on a neighbour display's visible area.
- Bug I could not diagnose: "parked window is visible on the other screen".
- Proposed: add the corner to the assert decision note of gap 11 (`park display <key> corner <bottomRight|bottomLeft|topRight|topLeft> fallback <yes|no>`), `.default` when fallback is yes, `.debug` otherwise; the position stays private.
- Day file: yes for fallback. Volume: per park.
- Priority: P2.

#### core-handle-switch-21 pointer moves not made, and clamped
- Where: Switch.swift:97-99 (`guard pointerFollowsDisplay, drag == .idle, displays.count > 1, let screen ... else { return [] }`), :102-108 (aim at the window's centre or the display's centre; clamped inside the visible frame).
- Silent today: four reasons the pointer does not follow a switch (setting off, a drag in progress, one display, display not found) look identical. The dispatcher logs only `movePointer` and `movePointer skipped` (EventLogLine.swift).
- Bug I could not diagnose: "the pointer did not follow to the other display".
- Proposed: Engine, for switch events that ended on a display other than the pointer's: `#<index> why pointer <moved|not moved: setting off|drag|one display>`, from `state.pointerFollowsDisplay`, `state.drag`, `state.displays.count` and whether a `.movePointer` is in `effects`. The clamp is private (`aimed x y clamped yes|no`).
- Day file: yes. Volume: per switch, only on multi-display.
- Priority: P2.

#### core-handle-switch-22 minting a workspace: number exhausted, blank name ignored, default template missing
- Where: Switch.swift:225 (`(1...9).first { ... }` is nil when nine are taken: the workspace is created **unnumbered** and named "Workspace 10+"; it has no hotkey and no pill digit), :215 (`_ = rename(workspace, to: name)`: the result is discarded, and `rename` trims and ignores a blank name), :284-285 (`template.map { ... }`: nil leaves `zoneLayout: nil`), :186-199 (`newWorkspace` is the same mint).
- Silent today: `koko new --name "  "` gets "Workspace N" silently; the tenth workspace has no number silently.
- Bug I could not diagnose: "I created a workspace and cannot switch to it with a digit".
- Proposed: Engine-diff on `workspaces`: a new element after `newWorkspace` or `createWorkspace` gives `#<index> why workspace <id> minted number <n|none: nine taken>` and `named <yes|blank ignored>` (the name is private). `.default`.
- Day file: yes. Volume: per new workspace.
- Priority: P2.

#### core-handle-switch-23 profile chosen on an observation
- Where: Handle.swift:74 (`chooseProfile(for:)`) and :77, :79 (its line joined into the last announcement); :182 (first event).
- Silent today: a change of `activeProfile` after a display change shows only on the HUD (private, not persisted).
- Bug I could not diagnose: "slots changed after I plugged the monitor".
- Proposed: Engine-diff `activeProfile` (covered with gap 14): `#<index> why active profile <set|none> by displays`; name private.
- Day file: yes. Volume: rare (display changes).
- Priority: P2.

#### core-handle-switch-24 persisted-state defaults and migrations at decode
- Where: WorkspaceState.swift:244-246 (`savedArrangements` missing decodes to `[:]`), Desk.swift:38-46 (`previous`, `returning`, `held` missing decode to `[:]`; `buildDisplay` missing to nil), WorkspaceState.swift:236 (`schemaVersion` is decoded, never checked here; the check and the refusal of old versions are in RuntimeStateCodec.swift, which sets the file aside as `.bad` with no migration by owner decision), DeskView.swift:3 and Visibility.swift:3 (raw/derived `Codable`: an unknown case throws, which is the same set-aside path).
- Silent today: a field that was absent and defaulted is invisible; a decode throw becomes `.bad` + a fresh state (gap 03).
- Bug I could not diagnose: "the saved arrangements vanished after the update": absent key vs corrupt key (a present but wrongly typed `savedArrangements` throws, since `decodeIfPresent` throws on a type mismatch, so the whole file is set aside).
- Proposed: Engine, in `readRuntimeState`: log the file's `schemaVersion`, byte count and the outcome at `.default` (`runtime state loaded schema <n> workspaces <n> windows <n> savedArrangements <n> places <n>`); the set-aside error already carries the type and code, move it to `EventLog` (`.error`). A decode report type from the codec (as in gap 16) adds `defaulted: [String]` (key names only).
- Day file: yes. Volume: once per run.
- Priority: P2.

### P3

#### core-handle-switch-25 bar and restore bookkeeping flags
- Where: Handle.swift:44-49 (`barMovedFrom` cleared and `unansweredRestore` set after each restore), WorkspaceState.swift (`firstSightings`, `eligibility`, `focusHistory`, `placeClock`, `restoreBursts`: transient, not logged).
- Silent today: whether a later observation treats a frame as "app answering koko's restore" or as a user move depends on these; none is visible. The restore-effect log of platform-engine-core-02 covers the restore itself.
- Proposed: `.debug` Engine line for the windows whose `unansweredRestore` or `barMovedFrom` changed: `#<index> why bookkeeping window <key> unansweredRestore <set|cleared> barMoved <set|cleared>`; frames private.
- Day file: no (`.debug`). Volume: per restore.
- Priority: P3.

#### core-handle-switch-26 desktop-click and defaults cleared on a switch
- Where: Switch.swift:118, :161, :195, :277 (`desktopClickDisplay = nil`), WorkspaceState.swift:71-75.
- Proposed: covered by the Engine-diff of gap 13; add `desktopClickDisplay` to that diff at `.debug`.
- Day file: no. Volume: per switch.
- Priority: P3.

#### core-handle-switch-27 first/last-wins collisions inside loops (aggregated)
- Where: Switch.swift:148 (`first` on a dictionary), :319-321, :324-326, WorkspaceState.swift:124 (`first(where: \.isMain)`), :159, :190 (`uniquingKeysWith: first`).
- Silent today: any collision keeps one value with no trace; mostly reachable only through an invariant breach (gap 01 catches that) and `SlotRule.slots` already gives unique slots (`#<n>` suffix), so these are not independently reachable.
- Proposed: nothing beyond gap 01; listed so the lead knows they were reviewed.
- Priority: P3.

#### core-handle-switch-28 non-finite frame arithmetic
- Where: Switch.swift:437-442 (`frame(_:mappedFrom:into:)` divides by `from.width`, `from.height`).
- Silent today: a zero-sized source visible frame produces NaN or infinite restore frames with no trace.
- Proposed: gap 12's `onNoDisplay` flag also covers a non-finite result; log `.error` when the frame is not finite. Only worth doing if it can happen; I could not construct a display with a zero-sized visible frame from the code read.
- Priority: P3.

## 4. Cross-cutting notes for the lead

- The core has no log, but two seams already exist: `handle(_:acceptedFreePlacement:)` returns a second value through an `inout` (Handle.swift:25), and the Engine holds `before` and `state` around every event (Engine.swift:415, 427). Everything in P1 and P2 can use the Engine-diff or a pure query on `before` and needs no `os` import. Only gap 11 and 12 need new data from inside the loops, and a `[Decision]` inout is the least invasive way (no change to the effects list, deterministic, assertable in tests).
- One `#<index> why ...` line family, separate from the existing line, keeps `e2e/src/oracles/events.ts` untouched. A single `EventLogLine.why(...)` builder with a closed enum of reasons keeps text public by construction (ids, numbers, keys, reason codes only).
- Do not log unconditionally per window inside `assertDesk`: aggregate to one line per display per event (gap 11), `.debug` during observations.
- Make `invariantViolations()` a production check (gap 01): it is the one existing tool that would have named a lost workspace, a doubly shown workspace, or a window with no owner. Skip it on `pointer` events; dedupe repeated violations.
- Several refusals announce a HUD text (`finishBuildModeFirst`, `No workspace N`, `showAllEnded`) whose text is private and not in the day file. A reason code beside the `announce on <screen>` line makes the HUD refusals visible without leaking text.
- Raise to `EventLog` the three persistence lines that matter for the slice: `readRuntimeState` set-aside (`.error`), a launch summary, and decode defaults/drops.
- Existing level policy hides the launch and observation-caused parks (`.debug`). Gaps 05, 06, 11 propose `.default` only for anomalies, so the volume stays low.
- Not checked: the other mutating rules called from `apply` (send, zone, variants, accordion, observe, rescue, display change, templates) were not read, so their silent branches are not in this file; no test or app was run to confirm the volume estimates, which come from reading the call paths.
