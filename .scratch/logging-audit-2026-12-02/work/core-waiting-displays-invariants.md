# Logging audit: core-waiting-displays-invariants

Slice: waiting places, display change, display assignment, invariants, move/swap workspace, delete. All in `Sources/KokoCore/Workspace/`. The core is a pure reducer (ADR-0002): none of these files imports `os`, so every gap below needs a path that carries the information out of the core.

Re-checked facts the audit relies on:
- `Engine.process` (Engine.swift ~395-433) writes one `events` line per event through `EventLogLine.processed`. That line has the event kind, queue depth, `desk.shown` before/after (only on a switch or when it changed), `displays changed/same` for `observed`, and `effects <count>`. It never says which effects, nor what the core refused or chose.
- `WorkspaceState.invariantViolations()` is called only from tests (`Tests/KokoPlatformTests/Engine*Tests.swift`). Nothing in `Sources/` calls it.
- `"not connected"` in the per-event line is added only for `switchTo`, `switchToNumber` and `focusDisplay` (`EventLogLine.namedDisplay`). `moveWorkspaceToDisplay`, `swapShownWorkspaces` and `delete` naming a gone display get nothing.
- `waitingPlaces` and `placeClock` are not read anywhere in `Sources/KokoPlatform`, so a place created, settled, dropped or given back has no trace in any sink.

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoCore/Workspace/WorkspaceState+WaitingPlaces.swift | 220 |
| Sources/KokoCore/Workspace/WaitingPlace.swift | 85 |
| Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift | 214 |
| Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift | 114 |
| Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift | 199 |
| Sources/KokoCore/Workspace/Invariant.swift | 46 |
| Sources/KokoCore/Workspace/InvariantViolation.swift | 12 |
| Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift | 98 |
| Sources/KokoCore/Workspace/WorkspaceState+Delete.swift | 113 |
| Total | 1101 |

Also read for context (not slice): `Engine.swift` process(), `EventLogLine.swift`, `WorkspaceState+Observed.swift` (decide/apply), `WorkspaceState+Handle.swift` (delete case), `CommandResolver.swift` (resolveDelete), `WorkspaceState+Switch.swift` (mintWorkspace, endModes), `WorkspaceState+Membership.swift` (forgetWindow).

## 2. Existing logs

No log call exists in the nine files (no `os` import, no `Logger`, no `print`). That is correct for a pure core.

| file:line | category | level | public / private | reaches day file? | problem |
|---|---|---|---|---|---|
| (none in slice) | - | - | - | - | - |

Indirect coverage by the Engine's per-event line, and where it falls short:
- `observed ... displays changed shown [..] -> [..] effects N`: says a display change happened and the final `shown`, nothing else. Not the displays before or after, not which were lost or added, not `returning`, `held` or `previous`, not what happened to windows or arrangements.
- `delete <ws> display <key|none> into <ws|auto> effects N`: a refused delete reads `effects 0` and no `shown` change, the same as an accepted delete of a hidden workspace with no members. Two different outcomes look the same.
- `moveShownWorkspace`, `moveWorkspaceToDisplay`, `swapShownWorkspaces`: a no-op looks like `effects 0`. The "No other display" case gives `effects 1`, with no way to tell it from a real move except via `shown`.
- Waiting places (create, settle, expire, fill, give back, drop): nothing.
- Invariant violations: nothing (never evaluated at runtime).

## 3. Gaps

Expected-volume key: "rare" = display or lifecycle events, a few per day. "per event" = once per handled event, but only while the state changed.

### P1

**core-waiting-displays-invariants-01** | `WorkspaceState+Invariants.swift:5` | `invariantViolations()`
- Silent today: all 13 invariants are checked only by unit tests. In the field a broken invariant (workspace shown twice, member with no placement, window on a gone display, waiting place naming a deleted workspace, a window parked while its workspace is shown) is never detected. It only shows up later as a wrong effect.
- Undiagnosable bug: "after unplugging the monitor one window stayed parked forever". Invariant 4 or 8 was broken for several events, but nothing says which window or from which event.
- Proposal. Who logs: Engine, in `process` right after `state.handle`. Data: `state.invariantViolations()`. Keep the last set of violations. Log only when the set changes (a new violation, or all cleared), so a stuck violation does not repeat on every observation. Sort the set before comparing: dictionary iteration order differs between runs (the checks loop over `desk.shown`, `windows.keys` and so on), so the raw array is not stable.
  - category `events`, level `.fault` (`.error` for 5, 6 and 10 if the owner wants fewer faults; I would keep all at `.fault` since each is a core bug), public: `invariant violated #<n> <caseName> after #<event index> <kind>: <detail>` and `invariants ok again after #<index>` at `.notice`.
  - Public detail must be filtered. Details contain: variant names the user typed (Invariants.swift:145, 149, 159, 191 interpolate `variant.name`) and bundle ids (:166 `app.rawValue`). Those are private under SW-28. Window keys, member ids, workspace ids, display keys, zone raw values and numbers are public. Suggest `InvariantViolation` carry `publicDetail` and `privateDetail` (variant name and bundle id go to private), or report variants by index and apps by seat count.
  - Number for the log: `Invariant.allCases` order equals the spec number (1 to 13), so the Engine can print `index + 1` with the case name.
- Day file: yes. Volume: rare when healthy; a transition, not per event. Cost: one pass over workspaces x variants x arrangements + windows each event. It is a few hundred iterations, but measure it. If it is too heavy, run it only when `shownChanged`, `displaysChanged` or the event is not `.debug` per `EventLogLine.level`.
- Priority: P1.

**core-waiting-displays-invariants-02** | `WorkspaceState+WaitingPlaces.swift:106-132` | `leavePlace(for:in:)`
- Silent today: for each gone window the core picks one of: untracked, so ignore (`:107`, returns nil); given back to a place (`:118`); forgotten because the app has no bundle id (`:123`); waiting place because the process is gone (`:125`); provisional place because the process still runs (`:129`). The give-back is the conjunction of three tests (`:112-115`: process still alive, restore burst still open at this time, still the place's member in the place's workspace). When any one is false the window silently falls through to a new place, so the filled copy is lost. `restoreBursts.depart` (`:117`) also fires silently.
- Undiagnosable bug: "I closed a window that had been restored, reopened it a second later and it did not go back to its place". Was it forgotten, parked as provisional, or was the give-back refused because the burst had closed? The line says `observed ... effects 2` and nothing else.
- Proposal. Who logs: Engine. Data: either (a) a transient `placeDecisions: [PlaceDecision]` on `WorkspaceState` that the Engine drains after `handle` (see section 4), or (b) the Engine diffs `waitingPlaces` (member, isProvisional, workspace) and `placeClock.filled` keys before/after. The diff alone cannot tell "forgotten" from "untracked window gone", and cannot give the failed conjunct, so (a) is better for this one.
  - `place window <key> gone: <outcome>` where outcome is one of `given back to member <m> in ws <w>`, `waiting member <m> ws <w> until +<seconds>s (process gone)`, `provisional member <m> ws <w> (process still running)`, `forgotten (no bundle id)`, `not given back: process gone|burst closed|member moved (filled place <m>)`.
  - Public: window key, member id, workspace id, pid, seconds. Private: `bundle=<id>`, title.
- Level `.notice` (a state transition the user sees as "my window did not come back"). Day file: yes (events). Volume: rare (once per closed window; a quitting app with N windows gives N lines in one observation, bounded).
- Priority: P1.

**core-waiting-displays-invariants-03** | `WorkspaceState+WaitingPlaces.swift:155-171` | `settlePlaces(at:)`
- Silent today: three outcomes with no trace. A provisional place whose process is gone becomes waiting (`:160`). A provisional place whose process is seen running after `provisionalWindow` is dropped (`:164`), and so are its placements in every workspace (`dropPlace`). A waiting place whose `validUntil <= time` is dropped (`:169`).
- Undiagnosable bug: "I quit Safari, relaunched it 20 minutes later and its windows came back in the wrong workspace, or not at all". Whether the place had expired, was dropped as provisional, or never existed cannot be told. Expiry in particular happens in the middle of an observation with no event of its own.
- Proposal. Who logs: Engine (drained decision list, or a diff of `waitingPlaces` member ids before/after: removed members mean "dropped", flipped `isProvisional` means "settled"; the reason is then inferable from the clock but only the decision list gives `closedAt`/`validUntil` values).
  - `place member <m> ws <w> expired (valid until <t>, now <t>)`; `place member <m> ws <w> dropped: process <pid> running <s>s after close (window <s>s)`; `place member <m> ws <w> now waiting until +<s>s (process <pid> gone)`.
  - Public: ids, pid, seconds. Private: bundle id, title.
- Level: drops `.notice`, settled-to-waiting `.notice`. Day file: yes. Volume: rare.
- Priority: P1.

**core-waiting-displays-invariants-04** | `WorkspaceState+WaitingPlaces.swift:188-219` | `leavePlaceAtLaunch`, `settlePlacesAtLaunch`
- Silent today: at relaunch every record that did not re-match is forgotten (empty bundle id `:192`; same boot and the process still runs without listing the window `:198`) or turned into a waiting place (`:196`). Provisional places from the last run are made waiting (`:212`) or dropped (`:214`). Then `:217-218` overwrites the whole `placeClock`: every place gets `launch time + validity`, whatever it had, and `filled` and `closedAt` are reset. `Dictionary(... ) { first, _ in first }` also merges duplicate member ids silently.
- Undiagnosable bug: "after a reboot or a koko restart some windows came back and some did not; the reboot hand tests (tmp/reboot-test-2026-12-01) had to be diagnosed by hand". Whether a window was forgotten, parked as waiting or dropped as provisional is invisible, and so is the `isSameBoot` value that drove it.
- Proposal. Who logs: Engine on the `launched` event (it already writes one `.debug` line for `launched`). Raise one summary at `.notice` plus one line per forgotten or dropped item.
  - Summary: `launch places: sameBoot=<bool> kept <n> as waiting, forgot <n>, dropped <n> provisional, validity reset to +<s>s for <n>`.
  - Per item: `launch window <key> forgotten (no bundle id | process <pid> running without window)`; `launch place member <m> ws <w> dropped (provisional, process running)`.
  - Public: ids, counts, bool, seconds. Private: bundle ids.
- Day file: yes. Volume: once per launch plus one line per lost item.
- Priority: P1.

**core-waiting-displays-invariants-05** | `WorkspaceState+DisplayChange.swift:50-52`, `WorkspaceState+DisplayAssignment.swift:26` | `adoptDisplays`, `assignWorkspacesToDisplays`
- Silent today: an observation whose displays have no main display is not adopted (`:52` guard), `assignWorkspacesToDisplays` does nothing without a main display (`:26`), and `decide` then returns nil (`Observed.swift:142`), so the whole observation (new windows, gone windows, focus, parks) is dropped. This is the headless or lid-closed-with-nothing moment during a reconnect. The per-event line says `observed displays changed ... effects 0`.
- Undiagnosable bug: "after waking the Mac with the external display still negotiating, nothing moved for a while". The line cannot tell "dropped because no main" from a quiet observation.
- Proposal. Who logs: Engine before calling `handle`, from the observation (`observation.displays.contains(\.isMain)`, no state needed), once per transition: `observed: no main display among <n> displays [<keys>], observation not applied` then `observed: main display <key> is back after <n> ignored observations`.
- Level `.error` for the first, `.notice` for the recovery. Day file: yes. Volume: rare, but several observations may repeat while it lasts; log on change only and keep a counter for the recovery line.
- Priority: P1.

**core-waiting-displays-invariants-06** | `WorkspaceState+DisplayChange.swift:51-61`, `:56-59` | `adoptDisplays` (what the new display set is)
- Silent today: nothing says which displays were before and after. `displays changed` is a Bool computed by `hasSameDisplays`. Not recorded: lost display keys (`gone`), new keys, new main, a frame or resolution change alone, the new `currentConfiguration` (`:55`, `:57`) and whether it was seen before. Also silent: `focusedDisplay` (`:60`) and `desktopClickDisplay` (`:61`) cleared because their display is gone.
- Undiagnosable bug: every display bug report ("my second monitor's workspace went to the laptop"). Display keys are the only way to read the other logs, and the line `shown [A:2 B:3] -> [A:2]` does not say that B is gone rather than merely switched.
- Proposal. Who logs: Engine, on an `observed` event whose `displaysChanged` is true, from `before.displays` and `state.displays` (plus `before.currentConfiguration`, `state.currentConfiguration`).
  - `displays <keys before> -> <keys after> main <key> lost [<keys>] gained [<keys>] config <before> -> <after> focusedDisplay <key|none> -> <key|none>`.
  - Public: display keys, main key, config id (a key list, like the existing `shown` text). Private: display names and frames (`displays frames: ...`, private).
- Level `.notice`. Day file: yes. Volume: rare.
- Priority: P1.

**core-waiting-displays-invariants-07** | `WorkspaceState+DisplayChange.swift:139-180`, esp. `:163-167` | `adoptDisplays` arrangement pick
- Silent today: for every variant of every workspace one of four branches decides what the new configuration's arrangement is: current arrangement followed (`:145`), a stored one restored (`:154`), seeded from the outgoing one (`:163`), or `continue` (`:166`) when there is neither a stored nor an outgoing arrangement. The `continue` leaves that variant with no arrangement for the new configuration, which breaks invariant 3 for every member of that variant the next time it is activated. Free placements whose display is gone are re-homed to main or re-centred (`:158-159`, `:185`).
- Undiagnosable bug: "after I plugged the monitor in, the windows of workspace 3 all jumped to the middle of the main display" (re-centred or seeded), or "after the unplug workspace 3 variant 2 has no layout" (`continue`). Nothing says which branch each workspace took.
- Proposal. Who logs: Engine, from the core. Data: a small count/summary value filled during `adoptDisplays` (see section 4), or a before/after diff of `arrangements.keys` per workspace variant (shows added configs but not which branch, and not re-homing).
  - `arrangements for config <id>: followed <a>, restored <b>, seeded <c> from <outgoing id>, none <d>` and, when `d > 0` or `c > 0`, `arrangement ws <w> variant <i> <seeded|none>`.
  - `placements re-homed to main: <n> free frames, <m> re-centred`.
  - Public: ids, counts, config ids. Private: none (frames not logged).
- Level `.notice` for the summary, `.error` if `none > 0`. Day file: yes. Volume: rare (per display change).
- Priority: P1.

**core-waiting-displays-invariants-08** | `WorkspaceState+DisplayAssignment.swift:32-43`, `:45-48` | `assignWorkspacesToDisplays`, returning workspace
- Silent today, per display without a `shown` entry:
  - `desk.returning[display]` names a workspace that no longer exists (`:32` guard fails, `continue`): the display silently loses its workspace and falls to the generic pick.
  - the returning workspace is shown by another display that does not hold it, so it stays there (`:35-37`, `keptElsewhere`) and the returning display gets a filler or a new workspace (`:47`).
  - the other display holds it, so it is taken back (`:39-41`, `takenFrom`) and that display is left without one.
- Undiagnosable bug: "I replugged my monitor and it did not get its workspace back" or "my laptop display lost the workspace it had borrowed". Both are `shown [..] -> [..]` changes only. Whether the workspace was deleted, borrowed or owner-moved is not recorded.
- Proposal. Who logs: Engine, from the core's summary (section 4), else by diffing `desk.returning`, `desk.held`, `desk.previous` before/after in the same `observed` line.
  - `display <key> back: returning ws <w> <taken back from <other>|kept by <other> (not held)|gone (deleted)>`; `display <key> shows ws <w> (<previous|preferred slot <s>|lowest empty|new>)`.
  - Public: ids, display keys, slot (`built-in`, `externo 01` are slot rules from the settings, user-chosen names; treat the slot name as private to be safe, log the tier instead).
- Level `.notice`. Day file: yes. Volume: rare.
- Priority: P1.

**core-waiting-displays-invariants-09** | `WorkspaceState+Delete.swift:14-26`, `:57-62` | `deleteDestination`, `delete`
- Silent today: the core refuses a delete with `[]` and no reason in 7 ways: `display` shows nothing (`:15`); not more workspaces than displays (`:15`); workspace does not exist (`:16`); the workspace is the build display's `previous` while the name prompt is open (`:20`); no valid destination after the `previous`/lowest-hidden pick (`:26`, nil); `destination == workspace` (`:59`); `into` does not exist (`:61`). The CLI resolver turns some of these into a `refused` reply message, but the status menu and the delete confirmation (`DeleteConfirmation.swift:27` `engine.send(.delete)`) go straight to the Engine, and the per-event line reads `delete 5 display X into auto effects 0` for both a refusal and a harmless empty delete.
- Undiagnosable bug: "I confirmed the delete dialog and the workspace is still there". It was refused (a stale `into`, or the name prompt appeared in between), and the line does not say so.
- Proposal. Who logs: Engine, a refusal reason returned by the core (for example `DeleteRefusal` carried alongside the effects, or a transient decision value, section 4). A cheaper fallback: the Engine logs `delete ws <w> refused` when `state.workspaces.count` did not drop and no effects came back.
  - `delete ws <w> on display <key> refused: <tooFewWorkspaces|unknownWorkspace|displayShowsNothing|holdsCancelDestination|noDestination|intoIsSelf|unknownInto>`.
- Level `.notice` (it is a user action that did nothing). Day file: yes. Volume: rare.
- Priority: P1.

**core-waiting-displays-invariants-10** | `WorkspaceState+Delete.swift:65-66`, `:77` | `delete`, members and places lost
- Silent today: a member whose window is not tracked (`guard let window = windows[member.window] else { continue }`) is not moved to `into`, and the workspace is removed with it: the member disappears silently (invariant 2 was already broken). The waiting and provisional places owned by the workspace are dropped (`dropPlaces(ownedBy:)`, `:77`) together with every placement of theirs in every workspace: windows of quit apps will never return.
- Undiagnosable bug: "I deleted workspace 4 and the Mail window I had closed 10 minutes ago did not come back to anything". And "N windows should have moved but N-1 arrived".
- Proposal. Who logs: Engine (decision list), or the Engine diff of `waitingPlaces` and `workspaces` (the workspace's members count and place count can be read before the event).
  - `delete ws <w> into <t>: moved <n> members, <k> members had no tracked window and were dropped, dropped <p> waiting places [<member ids>]`.
- Level `.notice` for the line, `.error` when `k > 0`. Day file: yes. Volume: rare.
- Priority: P1.

**core-waiting-displays-invariants-11** | `WorkspaceState+MoveWorkspace.swift:10`, `:13`, `:49`, `:87` | `moveShownWorkspace`, `moveWorkspaceToDisplay`, `swapShownWorkspaces`
- Silent today: four no-op returns. `targetDisplay` is nil or shows nothing (`:10`); the source display is not in `displaysInReadingOrder` (`:13`, an inconsistency); `source == destination`, or either display shows no workspace, which includes a display that is not connected (`:49`, `:87`). One display only gives `.announce("No other display")` (`:12`), visible only as `effects 1`.
- Undiagnosable bug: "the move-workspace hotkey did nothing", "koko move-workspace to display X silently did nothing". The line is `moveShownWorkspace next effects 0`, with no hint about which display was the target or why. The `not connected` marker is missing for these events (see the facts above).
- Proposal. Who logs: Engine. Data: return a reason with the effects (or the decision list), or log from the event: `moveShownWorkspace refused: <noTargetDisplay|targetShowsNothing|singleDisplay|sourceNotInOrder>`, `moveWorkspaceToDisplay <A> -> <B> refused: <sameDisplay|<A|B> shows nothing or is not connected>`.
- Level `.notice`. Day file: yes. Volume: rare (user action).
- Priority: P1.

**core-waiting-displays-invariants-12** | `WorkspaceState+WaitingPlaces.swift:11`, `:39-45` | `capturePlace`, `release`
- Silent today: when the window is not tracked, has no owner workspace or has no member, `release` calls `forgetWindow(key)` and returns nil, and `capturePlace` returns with no place at all. This is an invariant 2 break repaired by deleting. The place would have kept the window's frame and workspace.
- Undiagnosable bug: "a window that had been in workspace 2 never got a place and never came back": it had lost its membership (cause unknown).
- Proposal. Who logs: Engine (decision list). `place window <key> not captured: <untracked|no owner workspace|no member>, forgotten`.
- Level `.error` (a repair of a broken invariant). Day file: yes. Volume: rare.
- Priority: P1.

### P2

**core-waiting-displays-invariants-13** | `WorkspaceState+DisplayChange.swift:63-81` | `adoptDisplays` desk handling
- Silent today: a lost display keeps its workspace as `returning` (`:69`) and drops its `held` (`:67`); a survivor showing an empty workspace takes the first lost workspace and holds it (`:72-78`), with the survivor's own workspace saved as `previous`; the other lost workspaces simply hide. A first launch with no `shown` shows workspace 1 on main (`:64`). Build mode ends when the build display is gone or now shows another workspace (`:79-81`), closing the name prompt.
- Undiagnosable bug: "after the unplug my laptop display now shows an empty workspace instead of what I had" (survivor took a lost workspace, and held it) and "my new-workspace prompt vanished when I unplugged" (`endBuildMode`). The `shown` line gives the result only.
- Proposal. Who logs: Engine, diff of `desk.returning`, `desk.held`, `desk.previous` and `desk.view`/`desk.buildDisplay`/`namePrompt` before/after, in the same `observed` line when `displaysChanged`.
  - `desk after display change: returning [<display>:<ws>] held [<display>:<ws>] previous [<display>:<ws>] hidden [<ws>]`; `build mode ended by display change (build display <key> gone|now shows ws <w>)`.
- Level `.notice`. Day file: yes. Volume: rare.

**core-waiting-displays-invariants-14** | `WorkspaceState+DisplayChange.swift:83-105`, `:130-136`, `:185-191` | `fromOldDisplays`, `frame(_:keptOn:)`
- Silent today: every tracked window's shown frame and last shown frame is moved by one of: no source display found so kept on main (`:91-92`), display gone so mapped proportionally onto main's visible frame (`:94-96`), same size so translated (`:98-102`), resized so mapped proportionally (`:103`), and then clamped by re-centring when the centre is off the display (`:186-190`). `window.display` of a window on a gone display becomes main (`:130`, invariant 8). `parkedTopLeft` is cleared for all windows (`:131`).
- Undiagnosable bug: "after I plugged in the monitor the window is at the wrong place/size". Which of the five transforms ran is not known. Frames are private, so the numbers are not to be logged, but the counts are.
- Proposal. Who logs: Engine from a summary the core fills in (section 4): `frames remapped: translated <a>, scaled <b>, to-main <c>, recentred <d>, display reassigned to main for [<window keys>]`. Window keys public. No frames.
- Level `.notice` summary; per-window detail at `.debug` (`window <key> frame follows display <key> via <translate|scale|toMain|recentre>`). Day file: summary only. Volume: rare; per-window lines are bounded by the window count, so `.debug` is fine.

**core-waiting-displays-invariants-15** | `WorkspaceState+DisplayChange.swift:168-178` | `adoptDisplays` placement repair
- Silent today: in the active variant a member without a placement in the new arrangement gets a free placement at its window's frame, on its window's display. It is a repair of invariant 3, and also the way a joiner during the change gets placed.
- Undiagnosable bug: "after the replug workspace 1's zone layout windows became free-floating". Members that lost their zone placement are shown as free.
- Proposal. Engine summary: `members given free placement after display change: <n> in ws <w>`; `.notice` when `n > 0`. Public: counts, workspace id. Day file: yes. Volume: rare.

**core-waiting-displays-invariants-16** | `WorkspaceState+DisplayChange.swift:204-212` | `reassertDeskOnNewDisplays`
- Silent today: ends show all quietly (`:206`); when a park would hit the focused window it appends a focus effect on main (`:209-212`); returns `[]` with no main (`:205`).
- Undiagnosable bug: "show all turned itself off when I plugged in a screen", "focus jumped to another window after an unplug".
- Proposal. Engine: `display change ended show all`; `display change parked the focused window <key>, focus moved to main`. `.notice`, public only (key, ids). Day file: yes. Volume: rare.

**core-waiting-displays-invariants-17** | `WorkspaceState+DisplayAssignment.swift:45-64`, `:78-89`, `:108-112` | tiers of the pick for a display without a workspace
- Silent today: a display with no workspace gets, in this order: its `previous` after taking back (`:50-57`), the lowest-numbered hidden workspace that prefers its slot (`:59-62`), the lowest hidden empty one (`:63`), or a freshly minted one (`:63`, `mintWorkspace`). The filler has the same shape (`fillerWorkspace`, `:78-89`, used by move-workspace and here). `mintWorkspace` (Switch.swift:223) silently creates the workspace unnumbered when all nine numbers are taken. `lowestHiddenWorkspace` breaks ties by number then id (`:112`).
- Undiagnosable bug: "plugging in the monitor created a new workspace 7 although empty ones existed" (the empty one was a returning workspace or had a waiting place, and `isEmpty` is false for it). "A workspace without a number appeared".
- Proposal. Engine: `display <key> shows ws <w> (<previous|preferred|lowestEmpty|minted new number <n|none>>)`. The minted case should have its own line at `.notice` (`workspace <w> minted number <n|none>`). Public only. Day file: yes. Volume: rare.

**core-waiting-displays-invariants-18** | `WorkspaceState+DisplayAssignment.swift:65`, `:29-30`, `:68` | returning cleanup, preferred slots, build mode
- Silent today: after the pass, every display that shows something loses its `returning` entry (`:65`), so a workspace that was meant to return can no longer return. Preferred slots are read only when the active profile has no saved arrangement for the combination (`:29`), so a profile's preferred display is ignored without saying so. Build mode ends silently when the returning display takes the workspace the survivor held (`:68`).
- Undiagnosable bug: "my profile says workspace 3 prefers the external display but it was not used" (a saved arrangement made `preferred` empty).
- Proposal. Engine: `preferred slots ignored: saved arrangement exists for <combination>`; `returning cleared for [<display keys>]`; `build mode ended: display <key> took its workspace back`. `.notice`/`.debug`. The combination string is the slot-key list: private. Day file: the build line only.

**core-waiting-displays-invariants-19** | `WorkspaceState+MoveWorkspace.swift:51-64`, `:89-96` | success path of move and swap
- Silent today: which workspace was hidden and became `destination`'s `previous` (`:54`), whether `source`'s filler was an existing workspace or a minted one (`:55-56`, the " (new)" is in the HUD text, which is private), the modes ended by `endModes` (`:51`, `:89`), `held` cleared on both displays (`:58-59`, `:93-94`), `focusedDisplay` set (`:60`, `:95`), `desktopClickDisplay` forgotten (`:52`, `:90`). The `shown` before/after in the line covers the final desk, not `previous`, not the filler tier.
- Undiagnosable bug: "after I moved the workspace the hotkey for 'back' brought up a different workspace than I expected".
- Proposal. Engine: `moveWorkspaceToDisplay <A> -> <B>: moved ws <w>, hid ws <h> (previous of <B>), <A> shows ws <f> (existing|minted)`; `swapShownWorkspaces <A> <-> <B>`; `ended show all`/`ended build mode`. `.notice`. Public only; the workspace name in the HUD stays private. Day file: yes. Volume: rare.

**core-waiting-displays-invariants-20** | `WorkspaceState+Delete.swift:80-98` | `delete` branch of the re-assert
- Silent today: four branches: deleted workspace shown on the delete's display (`switchTo`, focus), shown on another display (`switchDesk`, `focusedDisplay` restored, `:85-87`), hidden during show all (`bringOnto`, `:89-92`), hidden otherwise (`reassertEveryDisplay`, `:94`). In show all, `onto` can be nil, which gives `[]` silently (`:91-92`). Last, `desk.previous` and `desk.returning` lose entries naming the workspace (`:96-97`): a display that had it as `returning` can no longer get it back.
- Undiagnosable bug: "I deleted a workspace on the external display and the focus stayed on the laptop" (branch 2 keeps the focused display by design) and "after deleting, the replug gave me a new workspace".
- Proposal. Engine: `delete ws <w>: branch <switchedHere|switchedOther display <key>|bringOnto display <key>|reassert>, cleared previous [<display>] returning [<display>]`. `.notice`. Public only. Day file: yes. Volume: rare.

**core-waiting-displays-invariants-21** | `WorkspaceState+Delete.swift:63-75` | `delete` members into the target
- Silent today: members are given free placements at their last shown frames on their own display (`:74-75`), after `recall` of what the workspace remembered; the free placement overwrites a recalled one. If the target has no arrangement for `currentConfiguration` an empty one with no zone layout is created (`:63`, `:74` `default: empty`), which breaks the target's layout for that configuration.
- Undiagnosable bug: "after a delete the windows landed free-floating in the target even though it has zones".
- Proposal. Part of the 10 line: `placement <free|...>`, plus `.error` when the empty arrangement default was used: `delete created arrangement without layout in ws <t> for config <id>`. Public only. Day file: yes. Volume: rare.

**core-waiting-displays-invariants-22** | `WorkspaceState+WaitingPlaces.swift:66-70`, `:161-163` | `isProcessGone` and the provisional window test
- Silent today: "gone" means no app with this pid or a different start time (tolerance), or `processStart == 0`. A pid reused by another process, or a `processStart` of 0 from a failed `sysctl`/kernel read, makes a live app look gone and creates a waiting place instead of a provisional one. The provisional window test (`time - closedAt > provisionalWindow`) has no value in any log.
- Undiagnosable bug: "a place became waiting although the app was still running" (start 0 read), or "a place was dropped as soon as the app relaunched".
- Proposal. Engine (decision list): the reason `gone: pid not running | start differs by <s>s (tolerance <t>s) | start unknown (0)` in the line of gaps 02, 03 and 04. Public only (pid, seconds). Day file: yes (the same lines). Volume: rare.

**core-waiting-displays-invariants-23** | `WorkspaceState+WaitingPlaces.swift:167-169` | waiting place with no `validUntil`
- Silent today: a waiting place with no entry in `placeClock.validUntil` is kept forever (`guard let end ... else { continue }`; the doc comment says so on purpose). That state only arises if a place was created without a clock entry, which the launch code (`:217-218`) and `capturePlace` always set. If it arises, the place never expires and keeps its workspace non-empty (`isEmpty`), blocking display assignment from using that workspace.
- Undiagnosable bug: "workspace 6 is never taken by a new display although it is empty"; a ghost place keeps it from being empty.
- Proposal. Engine (decision list): `place member <m> ws <w> has no validity end, kept` once per member at `.error`. Public. Day file: yes. Volume: rare (should never happen).

**core-waiting-displays-invariants-24** | `WorkspaceState+WaitingPlaces.swift:74-91` | `dropPlace`, `dropPlaces(ownedBy:)`, `removePlace`
- Silent today: all place removals and the "forget the placements in every workspace" side effect. Callers: settle, launch settle, delete, and `Switch.swift:273` (cancel of a new workspace). `removePlace` (fill) keeps the placements.
- Undiagnosable bug: "the arrangement lost the position of a closed window" (placements dropped with the place).
- Proposal. Covered by gaps 03, 04 and 10 (the line says why it was dropped). One generic helper-level record is enough: `place member <m> removed (<reason>)` where the caller passes the reason (section 4). `.notice`. Public ids only.

### P3

**core-waiting-displays-invariants-25** | `WorkspaceState+WaitingPlaces.swift:26-30`, `:175`, `:140` | `capturePlace`, `makeWaiting`, `giveBack`
- Silent today: what a captured place keeps (frame source shown/parked, display, whether a title existed, `isProvisional`); `makeWaiting` returns silently when there is no such place (`:175`); `giveBack` ends silently when `release` fails (`:140`), but `leavePlace` has already decided `GivenBack` (`:120`), so the Engine would believe the place was given back. The first two cannot happen from the callers as written.
- Proposal. `.debug` lines in the decision list: `place captured member <m> ws <w> display <key> provisional <bool> source <shown|parked>`; `.error` if `giveBack`'s guard fails. Day file: no for the debug, yes for the error.

**core-waiting-displays-invariants-26** | `WorkspaceState+Invariants.swift:73`, `:52-55` | exemptions
- Silent today: invariant 4 is skipped for left-alone windows, after a clean shutdown, and while a desk re-assert is pending (`isDeskReassertPending`); invariant 3 skips a workspace whose active variant is out of range. A window that is wrongly "left alone" or a re-assert that stays pending would hide invariant 4 forever.
- Proposal. With gap 01, include at `.debug` the exemption counts: `invariants: <n> windows left alone, reassertPending <bool>`. A pending re-assert longer than N observations belongs in the Observed slice. Day file: no.

**core-waiting-displays-invariants-27** | `WorkspaceState+Invariants.swift:14-33`, `:46`, `:65` | order of violations
- Silent today: the violations come in dictionary order (`desk.shown`, `windows.keys`), so the array differs between two runs on the same state; only invariant 13's `remembered` loop is sorted (`:187`). Logging or diffing the raw array would repeat the same violation as "new".
- Proposal. Sort by `description` before comparing or logging (part of gap 01). Not a log in itself.

**core-waiting-displays-invariants-28** | `WorkspaceState+DisplayChange.swift:60-61`, `:131`; `WorkspaceState+MoveWorkspace.swift:52-60`, `:90-95`; `WorkspaceState+Delete.swift:105` | small state resets
- Silent today: `focusedDisplay` and `desktopClickDisplay` cleared, `parkedTopLeft` reset, `held` cleared, `focusedDisplay` set, `bringOnto` skipping (left alone, same display, parked).
- Proposal. One `.debug` line per event from a before/after diff: `focusedDisplay <a> -> <b>`, `desktopClickDisplay cleared`, `held <..> -> <..>`. Day file: no. Volume: per event but only when changed.

**core-waiting-displays-invariants-29** | `WorkspaceState+DisplayAssignment.swift:110-112`, `:94-96` | helpers
- `lowestHiddenWorkspace`, `isEmpty`, `isReturning`, `isHidden` are queries with no decisions of their own; the only trace worth having is in the callers' tier lines (gap 17). No separate log.

## 4. Cross-cutting notes for the lead

1. The core can return information without breaking purity in two ways. Pick one and use it for the whole core (this slice has at least 10 gaps that need it).
   - A transient `decisions: [CoreDecision]` (an enum with ids, counts and reasons) on `WorkspaceState`, cleared by the Engine before `handle` and drained after it. Exclude it from `Equatable`/`Codable`/revision comparison (`bumpRevisionIfChanged`, `before.desk.shown != state.desk.shown`) or every observation bumps the revision. It carries the reason (expired vs dropped, which give-back conjunct failed, refusal reasons, mint vs reuse), which no diff can.
   - An Engine-side `StateDigest` diff (before/after): `desk.returning`, `desk.held`, `desk.previous`, `desk.view`, `desk.buildDisplay`, `focusedDisplay`, `waitingPlaces` (member, workspace, isProvisional), `placeClock.filled.keys`, `workspaces.map(\.id)`, display keys. Cheap, needs no core change, and covers about half of the P2 gaps (06, 13, 16, 18, 20, 28). It cannot give reasons, so P1 02, 03, 09, 11, 12 need the first way.
2. Refusals are the biggest hole: `delete`, `moveWorkspaceToDisplay`, `swapShownWorkspaces`, `moveShownWorkspace` and `leavePlace` give `[]` or nothing for several different reasons and the per-event line cannot tell a refusal from a no-op. Cheap first step: the Engine logs `<kind> refused` at `.notice` when a user-action event gives no effect and no state change, and a reason enum fills in later.
3. `invariantViolations()` is a ready-made debug tool that is never used at runtime. Run it from the Engine and log only transitions (sorted set, last set kept). Its details contain variant names and bundle ids (private under SW-28), so split public and private detail before logging.
4. Place decisions (create, settle, expire, drop, fill, give back) are all rare and all lose the user a window. They should be `.notice` and in the day file. One `place` line shape with a `reason` field is enough: `place member <m> ws <w> <event>: <reason>`.
5. Display-change logging needs a baseline line (displays before/after, lost/gained, config) before any other display line makes sense; add it first (gap 06). Display names and frames stay private; keys and counts are public.
6. `WorkspaceID.rawValue` is an internal id, not the workspace number the user sees. Include `number` as well in these lines (`ws <id> #<number>`), or log lines about deletes and mints cannot be matched to what the user remembers.
7. `EventLogLine.namedDisplay` covers only `switchTo`, `switchToNumber` and `focusDisplay`; add `moveWorkspaceToDisplay`, `swapShownWorkspaces` and `delete` so `not connected` appears for them too. This is an existing format, parsed by `e2e/src/oracles/events.ts`: adding a suffix is safe only if the oracle matches a prefix, so check it first.
8. Never log in `fromOldDisplays` or any per-window loop at above `.debug`: they run for every window on every display change. Aggregate counts only.
