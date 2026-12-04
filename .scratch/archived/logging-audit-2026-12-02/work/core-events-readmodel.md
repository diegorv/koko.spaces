# core-events-readmodel: logging audit

Slice: `Sources/KokoCore/Events`, `ReadModel`, `EventLog/EventLogRecord.swift`, `Debug/DebugWindowList.swift`, `BarSnapshot/BarSnapshot.swift`. All 17 files were read in full.

Most of the slice is data types and pure projections, so its silent decisions are few and mostly sit at its edges:
- **Edge 1:** how the types are consumed (the Engine's per-event line, `Handle.swift`).
- **Edge 2:** how the types are produced (`AccessibilityElement`, `LiveWindowSystem`, `AppDelegate`).
- **Edge 3:** the `koko` CLI, which `KokoCommand` makes decisions for and which has no log at all.

Where the decision lives in another auditor's file, I name the gap from this slice's side and cross-reference the other note instead of repeating it.

Context I read beside the slice, to judge it (not edited):
- `Engine.swift` 395-470 and 535-570
- `EventLogLine.swift`
- `EventLog.swift`
- `EventLogFile.swift` (`read`)
- `WorkspaceState+Handle.swift`
- `+Activated.swift`
- `Drag/WorkspaceState+Pointer.swift` 1-70
- `Eligibility.swift`
- `AccessibilityElement.swift` 15-40
- `LiveWindowSystem.swift` 30-75
- `Engine+RuntimeState.swift`
- `Engine+Revision.swift`
- `AppDelegate.swift` 20-50
- `KokoCLI.swift`
- `e2e/src/oracles/events.ts`
- the spec's "Event log"
- the other `work/*.md` notes (to avoid duplicates)

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoCore/Events/ActivationPolicy.swift | 7 |
| Sources/KokoCore/Events/AppAnswer.swift | 8 |
| Sources/KokoCore/Events/Effect.swift | 29 |
| Sources/KokoCore/Events/Event.swift | 201 |
| Sources/KokoCore/Events/Observation.swift | 46 |
| Sources/KokoCore/Events/ObservedApp.swift | 27 |
| Sources/KokoCore/Events/PointerEvent.swift | 19 |
| Sources/KokoCore/Events/SwitchURL.swift | 33 |
| Sources/KokoCore/Events/WindowCandidate.swift | 41 |
| Sources/KokoCore/Events/WindowListEntry.swift | 15 |
| Sources/KokoCore/ReadModel/KokoCommand.swift | 228 |
| Sources/KokoCore/ReadModel/KokoCommandHelp.swift | 749 |
| Sources/KokoCore/ReadModel/ReadModel.swift | 519 |
| Sources/KokoCore/ReadModel/ReadModelLiveInputs.swift | 19 |
| Sources/KokoCore/EventLog/EventLogRecord.swift | 52 |
| Sources/KokoCore/Debug/DebugWindowList.swift | 47 |
| Sources/KokoCore/BarSnapshot/BarSnapshot.swift | 163 |
| **Total** | **2203** |

## 2. Existing logs

The slice has **no log call**. `grep Logger|import os|print|NSLog` over the 17 files gives nothing. That is correct for pure KokoCore (ADR-0002). `KokoCommand` runs in the `koko` CLI, whose `KokoCLI.swift` has no logger either.

The log calls that consume these types sit outside the slice. I list them because their quality decides what the slice's data types reach:

| file:line | category | level | public | private | day file? | problem |
|---|---|---|---|---|---|---|
| AppDelegate.swift:34 | url | notice | `dropped a URL that is not a switch URL:` | the URL (default privacy) | no (bare Logger) | One text for six different rejections (see gap 01). Never persisted. |
| AppDelegate.swift:38 | url | notice | `dropped a switch URL while untrusted:` | the URL | no | Right level. Not persisted, so after 16 hours the "my pill did nothing" evidence is gone. |
| AppDelegate.swift:42 (`EventLogLine.url`) | events | notice | `url <kind>` | none | yes | Good. It does not say that a malformed `display=` was dropped to nil (gap 01). |
| Engine.swift:427-433 (`EventLogLine.processed`) | events | notice, or debug for launched/parkLanded/activated/pointer/quiet observed | `#n kind queued q [displays ...] [shown a -> b] effects N` | none | yes at notice, no at debug | `kind` carries no payload for `launched`, `observed`, `parkLanded`, `activated`, `pointer`. Effects are a count. "not connected" is tagged for 3 events only (`namedDisplay`). Gaps 02, 04, 06, 10, 11, 12, 15. |

## 3. Gaps, ordered by priority

Conventions:
- "Engine" means `Engine.process` and its helpers in KokoPlatform, which can read `before` and `state` after `handle`.
- All proposed public text uses ids, numbers and display keys only (SW-28).
- Bundle ids, titles, frames, slot names and profile names go in the private part, or are left out.
- The e2e oracle regex for `processed` lines is end-anchored: `... effects (\d+)$` (`e2e/src/oracles/events.ts`).
  - Words appended to the kind before `queued` parse fine.
  - Anything after `effects N` breaks it.
  - So extra detail goes on a separate line, which the oracle reads as `other`, or the regex is widened in the same change.

### P1

#### core-events-readmodel-01 | SwitchURL.swift:11-20, 28-32 | one dropped URL text for six rejections, and a malformed display silently downgraded
- **Silent today:**
  - `number(in:)` returns nil for: wrong scheme, wrong host, a path (even `/`), no `number` item, a non-integer, a number outside 1...9.
    - `AppDelegate.swift:34` logs the same text for all six, with the URL private.
    - The URL is `<private>` in `log show`, so the reason is not recoverable.
  - `display(in:)` returns nil for a missing item and for a malformed key (an unencoded `#` is cut off as a fragment, or no `#<index>`).
    - `AppDelegate.swift:41` then sends `switchToNumber(n, display: nil)`.
    - The switch goes to the workspace's own display instead of the one the pill named.
    - The only trace is `url switchToNumber 3`, with no display.
  - The `url` category is a bare Logger, so none of this reaches the day file.
- **Bug I could not diagnose today:**
  - The bar's pill for display B switches display A's workspace, or does nothing.
  - Cause 1: the bar sent `display=<uuid>#1` unencoded, so the key was malformed and dropped.
  - Cause 2: `number=0` or `number=10` was dropped.
  - Cause 3: `koko://switch/?number=3` was rejected for its path.
  - From the log all three look like "the URL did nothing", or a switch on the wrong display.
- **Proposed line:**
  - Core, pure: replace the two `Int?`/`DisplayID?` returns with one `package static func parse(_ url: URL) -> Result<(number: Int, display: DisplayID?, displayMalformed: Bool), Rejection>`.
    - `Rejection` is an enum with Int payloads only: `scheme`, `host`, `path`, `noNumber`, `numberNotInteger`, `numberOutOfRange(Int)`.
    - Keep the two old functions as wrappers so tests stay.
  - Platform, `AppDelegate.application(_:open:)`, through `engine.eventLog` (category `events`) instead of the bare `url` logger. Public text:
    - `url dropped <reason>` where `<reason>` is `scheme|host|path|no number|number not an integer|number <n> out of range`.
    - `url dropped untrusted`.
    - `url display ignored: malformed key` on the sent event, as a second line or a suffix of the existing `url switchToNumber n` line.
  - Private part: the URL as received.
  - Level: `.notice`. The malformed-display case could be `.error`.
- **Day file:** yes (through `EventLog` with category `events`).
- **Volume:** rare. One line per opened URL, a few per hour at most when the bar is used.
- **Priority:** P1.
- **Cross-reference:** `app-lifecycle-menu-setup-06` flags the malformed display from the AppDelegate side. This entry adds the typed rejection reason in the core.

#### core-events-readmodel-02 | Effect.swift:11-29 | the Engine logs how many effects, never which
- **Silent today:**
  - `effects N` is the only trace of the core's output.
  - `restore`, `park`, `focus`, `activateKoko`, `movePointer` and `announce` are indistinguishable.
  - So are the windows they name.
  - The comment at Effect.swift:3-10 gives a fixed order (restores, parks, focus or activateKoko, pointer, announcements), so a list is easy to render.
- **Bug I could not diagnose today:**
  - "Switch to workspace 3 left a window of workspace 2 on screen."
  - The line says `shown [A:2] -> [A:3] effects 7`, but not whether the old window got a `park` effect or the dispatcher lost it.
  - Equally for "the window did not restore" and "focus went to the wrong window".
- **Proposed line:**
  - Core, pure: `extension Effect { package var logText: String }`.
    - Public cases: `restore <key>`, `park <key>`, `focus <key>`, `activateKoko`, `movePointer`, `announce`.
    - The frame, the park point, the pointer point and the announce text are NOT in it (private under SW-28).
    - `binding.windowID` and `binding.pid` are plain numbers and may be added for `focus`.
  - Engine, right after the existing `processed` line, only when `!effects.isEmpty`: `#<index> effects [restore 7, restore 9, park 3, focus 7]`.
    - Keep it a separate line so the oracle regex does not change.
    - When a batch has more than ~12 effects, cap it with `... +<n> more`.
  - Level: same as the `processed` line (`.notice` when the event is a user event or `shown` changed, otherwise `.debug`).
    - A scan whose effects include a `park` or `restore` should also be `.notice`, since those are the interesting ones (see gap 12).
- **Day file:** yes at `.notice`.
- **Volume:** per event, only when effects exist. About 1 in 5 observations.
- **Priority:** P1.
- **Cross-reference:** `platform-engine-core-01` and `core-handle-switch` list the same need from the Engine side.

#### core-events-readmodel-03 | Effect.swift:28 (`announce(String)`) | the HUD text carries the refusal reason, and only the screen reaches the day file
- **Silent today:**
  - Many core refusals are only announced.
    - Examples: "No workspace 5", the zone misfit report, "arrangement skipped N workspaces", "show all ended", the profile choice line, "app brought into ...".
  - The Engine logs `announce on <screen>` and writes the text private, which the day file drops.
  - `koko log` then shows `announce on AW2724HF` with no way to tell which message it was.
- **Bug I could not diagnose today:**
  - "I pressed ⌃⌥⌘5 and a toast flashed, then nothing."
  - Was it "No workspace 5", or "zones do not fit"?
  - The persisted file cannot distinguish them.
- **Proposed line:**
  - Core: give `announce` a public, closed reason alongside the text.
    - Either `case announce(String, reason: AnnounceReason)` or a computed classification.
    - `AnnounceReason` carries Int payloads only: `noWorkspace(Int)`, `showAllEnded`, `zonesDoNotFit(count)`, `arrangementSkipped(count)`, `profileChosen`, `broughtInto`, and so on.
    - It is a closed enum, so SW-40 forces every new announcement to name its reason.
  - Engine/HUD, the existing line in `LiveHUD.announce`: `announce on <screen> reason <code>`.
    - The e2e `announce` regex `^announce on (.+?)(?:: .*)?$` takes a lazy screen name up to `: `. A trailing ` reason code` would end up inside the screen name, so change the regex in the same change, or put the reason in a separate `announce reason <code>` line.
  - Private part: the text, as now.
- **Day file:** yes (events).
- **Volume:** rare to occasional (every announcement).
- **Priority:** P1.
- **Cost:** an `Effect` shape change touches every `.announce(` site in the core. The cheaper alternative is the Engine classifying nothing and the core returning the code in a parallel `notes` list (cross-cutting note A).

#### core-events-readmodel-04 | Event.swift:26, 32, 38, 41, 62, 67, 75, 139, 144, 195 (and every "changes nothing" in the doc comments) | refusals and no-ops read as `effects 0`
- **Silent today:**
  - The doc comments of `Event` list documented refusals.
  - Each returns `[]` and a state that is unchanged. The `processed` line then reads `... effects 0`, exactly as a successful no-op does.
  - The line tags "not connected" only for `switchTo`, `switchToNumber` and `focusDisplay` (`EventLogLine.namedDisplay`).

  | Event | Silent refusal | Proposed reason code |
  |---|---|---|
  | any but 4 settings events + `launched`, before the first launch (Handle.swift:27-31) | dropped | `not launched` |
  | `switchTo(_, display)`, `switchToNumber(_, display)`, `focusDisplay` | display not connected | tagged today (`not connected`) |
  | `createWorkspace(_, display)`, `moveWorkspaceToDisplay(from, to)`, `swapShownWorkspaces`, `chooseTemplate(_, on)`, `setAccordion(_, _, on)`, `gather(on)`, `addVariant`, `renameVariant`, `deleteVariant`, `chooseVariant` naming a display | display not connected | `display not connected` (extend `namedDisplay`) |
  | `delete(_, display, _)` (Handle.swift:227-229) | display not connected, so the target display is used instead (a deliberate fallback) | `display not connected, used target <key>` |
  | `switchToOwnDisplay(id)` (Handle.swift:104-106) | `id` is not a workspace | `unknown workspace` |
  | `switchToPrevious` | no `previous`, or no target display | `no previous` |
  | `switchTo*` | the display shows nothing, no main display | `no display` |
  | `focusWindow(key)` (`Activated.swift:77-80`) | not tracked, left alone, or not shown | `window not tracked`, `window left alone`, `window not shown` |
  | `moveWorkspaceToDisplay`, `swapShownWorkspaces` | same display twice, or a display that shows no workspace | `same display`, `display shows nothing` |
  | `sendWindow`, `putWindowInZone`, `sendFrontWindow`, `putFrontWindowInZone`, `cycleZone` | unknown window, no front window, zone n absent, number has no workspace | `window unknown`, `no front window`, `zone <n> absent` |
  | `seatApp`, `unseatApp`, `nameVariant`, `removeVariant`, `applyVariant` | workspace, variant or zone index out of range | `index <n> out of range` |
  | `setAccordionPadding(p)` (`Accordion.swift:165`) | `!AccordionPadding.isValid(p)`, silent twice (Engine+Settings.swift:33 as well) | `padding <p> invalid, kept <old>` |

- **Bug I could not diagnose today:**
  - `koko focus 41` returns success with `changed false` (the reply cannot say focus was refused).
  - `koko window` sent to a window that was just closed.
  - ⌃⌥⌘B with no previous workspace.
  - "Hotkeys do nothing for the first second after launch" (not launched yet).
  - All read `effects 0` today.
- **Proposed line:**
  - Core, pure: one query, `package func refusal(of event: Event) -> Refusal?`, evaluated by the Engine on `before` when `effects.isEmpty && before.desk == state.desk`.
    - `Refusal` is a closed enum with Int/DisplayID payloads, as in `core-handle-switch` gap about `refusal(of:)`.
    - Write the rule and the query from one helper so they cannot drift.
  - Engine, a suffix on the kind (parses with the oracle) or a separate line: `#<index> <kind> refused: <code>`.
    - Example: `#14 focusWindow 41 refused: window not shown`.
  - Level: `.notice`. A refusal is rare, and a user event at `.notice` is already the rule.
- **Day file:** yes.
- **Volume:** rare. Only when an event is refused.
- **Priority:** P1.
- **Cross-reference:** `core-handle-switch` gaps 01 and 04 propose the same `refusal(of:)` for the switch family. This entry adds the other Event cases from `Event.swift`.

#### core-events-readmodel-05 | AppAnswer.swift:7, ObservedApp.swift:13 | an app that stops answering Accessibility leaves no trace
- **Silent today:**
  - `.notAnswering` means "its windows keep their state".
  - The core skips the app everywhere it reads candidates (`guard case .answered ... else { continue }` at Observed.swift:161/191/784, Fill.swift:47/129, Relaunch.swift:214, Handle.swift:312).
  - No window of that app is refreshed, added or removed.
  - Nothing says that an app stopped answering, for how long, or that it recovered.
- **Bug I could not diagnose today:**
  - "A Chrome window stayed on screen after I switched workspace." Or "a new Slack window was never put in its rule's workspace."
  - It looks like a park or rule bug.
  - The real cause was a hung app for 40 seconds.
  - Nothing in the log shows the app was not read.
- **Proposed line:**
  - Engine, in `process`, for an `observed` or `launched` event: compare this observation's set of `notAnswering` pids with the previous one (one `Set<Int32>` field on the Engine).
  - Log the transitions only:
    - `ax notAnswering pid <pid> started` (`.error`)
    - `ax notAnswering pid <pid> recovered after <n> scans` (`.notice`)
  - Add a count to the `processed` line only when it is non-zero: `... displays same notAnswering 1 ...` (after the displays word, which keeps the oracle regex satisfied only if the regex is widened. Safer: the transition lines above plus the observation summary of gap 12).
  - Bundle id and app name in the private part.
- **Day file:** yes. The pid is public.
- **Volume:** rare. Only on transitions.
- **Priority:** P1.
- **Cross-reference:** `core-observed-14` and `core-handle-switch` mention the skip. This entry gives a place to log it that needs no core change (the data is in `Observation.apps[].answer`).

#### core-events-readmodel-06 | Event.swift:10-12 (`launched`) | the launch decision (resume or fresh, state accepted or not) is not in its line
- **Silent today:**
  - `kind(.launched)` is just `launched`, at `.debug` unless `shown` changed.
  - The core decides inside `apply(.launched)` (Handle.swift:55-60) among resume, a damaged state treated as first launch (no main display, or no shown workspace on it), and a first launch.
  - `persisted`, `variants` and the observation's size are not in the line.
- **Bug I could not diagnose today:**
  - "All my workspaces and windows are gone after a restart."
  - Was `state.json` missing, `.bad`, decodable but without a shown main workspace, or from another boot session?
  - The day file shows `#0 launched queued 1 effects 14`, or nothing.
- **Proposed line:**
  - Engine, `kind(.launched)`:
    `launched persisted <yes|no> variants <n> apps <n> notAnswering <n> windows <n>`
    - `persisted` comes from `persisted != nil`.
    - `variants` is the entry count.
    - The others are counts from the observation.
    - Then `#<n> launch result <resumed|fresh|fresh because damaged> workspaces <n> windows <n> places <n> shown [...]` from `before`/`state`.
  - Promote `launched` to `.notice` in `EventLogLine.level` (once per run).
  - A one-line pure helper `package static func launchKind(of persisted: WorkspaceState?) -> LaunchKind` lets the Engine log what `apply` decided (cross-reference `core-handle-switch-03`).
- **Day file:** yes.
- **Volume:** once per launch.
- **Priority:** P1.

#### core-events-readmodel-07 | Event.swift:107 (`displayProfilesChanged`), Handle.swift:150-181 | a profile removal deletes saved arrangements, and a slot rename rewrites them, silently
- **Silent today:**
  - Handle.swift:160-164 drops `savedArrangements[removed]` for every profile no longer in the list.
  - Handle.swift:166-178 rewrites slot names inside saved arrangements.
  - The line is `displayProfilesChanged profiles 2 active set`, a count with no before.
  - The user's `koko profile remove work` loses every saved arrangement of that profile.
  - Nothing says how many, and a settings re-sync that dropped a profile does the same.
- **Bug I could not diagnose today:**
  - "My saved arrangement for the office monitors is gone."
  - Was it `koko arrangement remove`, a profile removal, a profile that failed to decode out of `settings.json`, or the first-launch event with no profiles?
- **Proposed line:**
  - Engine, no core change: diff `before.savedArrangements` against `state.savedArrangements` after the event.
  - Public text: `displayProfilesChanged profiles <n> active <set|none> savedArrangements <before> -> <after>` (the counts of saved combinations, summed over profiles).
  - When a profile was dropped, also `profiles removed <n>`.
  - Profile and slot names stay out (private if written).
  - Level: `.notice` when `before != after`, else as today.
  - The same diff idea gives a cheap check on `removeArrangement` and `saveArrangement`, whose kinds omit the count.
- **Day file:** yes.
- **Volume:** rare.
- **Priority:** P1 (a lost setting).

#### core-events-readmodel-08 | KokoCommand.swift:181 | `try?` on the settings read in `koko state`: a failed read looks like "no preferences"
- **Silent today:**
  - `let settings = try? readSettingsFile().flatMap { try SettingsCodec.decode($0) }`
  - A missing, unreadable or undecodable `settings.json` gives `profiles = []` and `activeProfile = nil` with no message.
  - `koko state --offline` then prints `preferredDisplay: null` for every workspace and no active profile, which looks like a lost setting.
  - The doc comment (lines 26-28) says so, but nobody is told at run time.
- **Bug I could not diagnose today:**
  - "koko state says my workspace 3 has no preferred display."
  - Is the preference gone, or did the CLI fail to read or decode the file (a newer schema, a `.bad`, permissions)?
- **Proposed line:**
  - Core `KokoCommand.state`: separate the three outcomes.
    - Missing file: no note.
    - Read error: `koko: warning: cannot read settings.json: <error>; preferred displays and the active profile are not shown`.
    - Decode error: the same with `cannot decode`.
  - Write it to `Outcome.error` (stderr), so scripts reading stdout are unaffected.
  - Platform, `KokoCLI.main`: also write a `Logger(category: "cli")` line at `.error` with the Cocoa error code (public) when `Outcome` carries a `code` (gap 14).
- **Day file:** CLI process, so only through a platform `EventLogFile` synchronous append or the unified log. See cross-cutting note D.
- **Volume:** rare.
- **Priority:** P1.

#### core-events-readmodel-09 | EventLogRecord.swift:47-51, KokoCommand.swift:212-216 | `koko log` hides lines it cannot read, and cannot say so
- **Silent today:**
  - `records(in:)` uses `compactMap { try? decoder.decode(...) }`.
    - A torn line is skipped. That is the documented intent.
    - A line with a `category` or `level` the closed enums do not know is skipped too, for example one written by a newer koko with a new category.
    - A line whose time has a different shape (a future millisecond format) is skipped too.
  - `(try? record.line()) ?? ""` at KokoCommand.swift:216 drops a record from `--json` output with no trace.
  - `koko log` prints fewer lines than the file holds, with no hint.
- **Bug I could not diagnose today:**
  - After installing another build, `koko log` shows nothing since the upgrade.
  - Or the lines written by the new build's new category are missing.
  - The file has them. The older `koko` binary hides them.
  - This looks exactly like "koko stopped logging".
- **Proposed line:**
  - Core: `EventLogRecord.scan(_ data: Data) -> (records: [EventLogRecord], skipped: Int)`, with `records(in:)` kept as a wrapper.
  - `KokoCommand.log`: when `skipped > 0`, write to `Outcome.error` (stderr, so stdout and `--json` are unchanged): `koko: skipped <n> unreadable lines in the event log`.
  - Make `Category` and `Level` decode unknown raw values into an `unknown(String)` case so the line stays visible (`persistence.md` L11 proposes the open enum).
  - Report the `try? record.line()` failure the same way.
- **Day file:** not applicable (this is the reader).
- **Volume:** only when lines are skipped.
- **Priority:** P1. This is the tool used to debug everything else.

#### core-events-readmodel-10 | Event.swift:18 (`parkLanded`), Engine.swift:409 | where the park landed, and no line at all for the landed parks the Engine feeds itself
- **Silent today:**
  - `parkLanded(window, topLeft)` is handled with `windows[window]` nil, no main display, or a landing that is not a park point ignored.
  - Only an accepted landing records `parkedTopLeft`.
  - The Engine feeds landed parks through `state.handle(landed)` at Engine.swift:409 directly, so they get no `processed` line and no index.
  - The `kind` has no window id.
- **Bug I could not diagnose today:**
  - "A parked window shows up at the corner of the screen" or "it restored from the wrong spot".
  - Did the app honour the park, ignore it, or move it elsewhere?
  - That is exactly what the `parkLanded` carries, and it is invisible.
- **Proposed line:**
  - Engine, at Engine.swift:409, per landed event, comparing `before.windows[key]?.parkedTopLeft` with the value after:
    `#<index> parkLanded window <key> <accepted|not a park point|untracked|no main display>`
  - `accepted` at `.debug`, every other outcome at `.notice`.
  - Private: `landed x <x> y <y>` (a frame, per SW-28).
- **Day file:** yes for the non-accepted outcomes.
- **Volume:** one per park. A switch parks several windows, so accepted ones stay `.debug`.
- **Priority:** P1.
- **Cross-reference:** `core-handle-switch` gap 06 has the same proposal. Duplicate on purpose, so the lead sees the Event side too.

#### core-events-readmodel-11 | Event.swift:21 (`activated`), WorkspaceState+Activated.swift:38-71 | which app and window caused a switch, and which branch took it
- **Silent today:**
  - `kind(.activated)` is `activated`, with no pid and no window.
  - An activation can switch the workspace (branch 4: a parked window of a hidden workspace activates, so the target display switches to its workspace).
  - It can also bring a window into the build workspace (branch 3), focus a sibling instead (branch 2), or clear the focus (the untracked-window branch).
  - The `processed` line shows `shown ... -> ...` but not that an app activation caused it.
  - The Engine also drops an `activated` event unprocessed when `isReadBeforeKokoParked` (Engine.swift:413-415), which is another `effects 0`.
- **Bug I could not diagnose today:**
  - "My workspace switched by itself when a Slack notification stole focus."
  - The day file shows `#40 activated queued 1 shown [A:2] -> [A:5] effects 8`, with no clue that Slack activated.
- **Proposed line:**
  - Engine, `kind(.activated)`: `activated pid <pid> window <windowID|none>`. Both are numbers (public).
  - Then, after the event, a branch word the core cannot give today. Without a core change the Engine can diff:
    - `focusedWindow`, `focusedDisplay` before and after.
    - Whether `shown` changed.
    - Whether the effect list has a `focus`, `restore` or `park`.
    - So: `activated pid <p> window <w> -> focused <key|none> display <key>`.
  - When the core is changed (cross-cutting note A), a `DecisionNote` `activated(branch: 1|1a|2|3|4|untracked)` gives the branch exactly.
  - Level: `.notice` when `shown` changed (already so) or the event returned effects. Otherwise `.debug`.
  - Log `activated dropped: read before koko parked it` for the Engine's `isReadBeforeKokoParked` drop.
- **Day file:** yes at `.notice`.
- **Volume:** per activation. Several per second during a ⌘Tab storm, so `.debug` unless something moved.
- **Priority:** P1.

### P2

#### core-events-readmodel-12 | Observation.swift:5-26 | the inputs that make the core defer or ignore a whole observation are not in the line
- **Silent today:**
  - The core gives up work on `isSessionLocked` and `displays.isEmpty` (Observed.swift:58), and defers on `isLeftMouseDown` (Observed.swift:375, Handle.swift:76-79).
  - It ignores windows in `windowsBeingMoved`, `destroyedWindows` and a `.notAnswering` app.
  - The `observed` line says only `displays same|changed` and `effects N`.
  - An `observed ... effects 0` can mean "nothing to do" or "locked", "mouse down", "everything deferred", "no displays".
- **Bug I could not diagnose today:**
  - A new window was not placed, or a re-park did not happen, for minutes.
  - Was the mouse button held (a stuck drag), the session locked, the window in `windowsBeingMoved`, or the app silent?
- **Proposed line:**
  - Engine, in `process`, for an `observed` event: a `.debug` summary line, promoted to `.notice` when any flag is set and the resulting effects are empty or the window list is non-empty.
    `#<index> observation apps <n> answered <n> notAnswering <n> windows listed <n> locked <0|1> mouseDown <0|1> moving <n> destroyed <n> displays <n>`
  - All values are public numbers from `Observation`.
  - Keep it a separate line so the oracle regex is untouched.
- **Day file:** yes at `.notice`.
- **Volume:** per observation (a few per second during activity), so `.debug` unless a flag is set.
- **Priority:** P2.

#### core-events-readmodel-13 | ReadModel.swift:395, 406, 414, DebugWindowList.swift:37 | projections silently drop or guess when an invariant is broken
- **Silent today:**
  - `members.compactMap { guard let window = state.windows[member.window] else { return nil } ... }` (ReadModel.swift:394-395) and the same guard at DebugWindowList.swift:36-37.
    - A member with no tracked window vanishes from `koko state` and from the Debug menu.
    - `BarSnapshot.swift:136` still counts that member's app in `apps`.
    - So `koko state` and the bar can disagree with no hint.
  - `zoneIndex = ...firstIndex { $0.id == zone }` (ReadModel.swift:406): a zone placement whose zone is not in the layout gives `zone: <id>` and `zoneNumber: null`.
  - `shownOn = state.desk.shown.first { $0.value == workspace.id }` (ReadModel.swift:414) takes an arbitrary display (dictionary order) if two displays show one workspace, so `zones[].display` can flip between calls.
- **Bug I could not diagnose today:**
  - "koko state shows 3 windows in workspace 2, the bar shows 4 apps."
  - Or `zones[].display` changes between two reads.
  - Both come from a broken invariant that nothing reports.
- **Proposed line:**
  - `WorkspaceState.invariantViolations()` exists (Invariants.swift:5) and has no caller in `Sources/`.
  - Engine: call it after events that change workspaces or windows, and on `launched`. Log each violation (rare, so `.fault`):
    `invariant <n> broken: <ids only>`, for example `invariant 2 broken: member <id> of workspace <id> has no window <key>`.
  - If the lead prefers not to run the check per event, add a cheap `ReadModel`-side count (`package let droppedMembers: Int` on a non-Encodable side struct, or a static `membersWithoutWindow(in:)`), and let `Engine.readModel()` (Engine+ReadModel.swift:10) log `.fault read model dropped <n> members without a window` when non-zero.
  - Do not add the count to `ReadModel`'s encoded keys or to `==` (the revision key would move).
- **Day file:** yes.
- **Volume:** rare (only on a bug).
- **Priority:** P2.
- **Cross-reference:** `core-observed-16`, `core-fill-activated-relaunch` cross-cutting note 5.

#### core-events-readmodel-14 | KokoCommand.swift:67-72, 86-91, 96-98, 103, 122-124 | failures decided in the CLI are recorded nowhere
- **Silent today:**
  - Client-decided results:
    - `not_running`
    - `not_responding`
    - `path_too_long`
    - the stale-file fallback of `koko state` (`liveState`, line 67-72)
    - a CLI/app version mismatch warning (line 96-98)
    - a reply that cannot be encoded (line 103)
    - a protocol mismatch (line 122)
    - usage errors (status 2)
  - They exist only on the caller's stderr.
  - The app never saw the request, so the `socket` category has no line either.
  - `Outcome` has no `code`.
- **Bug I could not diagnose today:**
  - "An agent says koko did not answer at 14:02 and nothing in `koko log` or the app log for that time."
  - Was the app hung (a request arrived and timed out, so it would have a `socket` line) or never reached (`not_running`, a wrong socket path)?
- **Proposed line:**
  - Core: `Outcome` gains `package let code: String?` (`not_running`, `not_responding`, `path_too_long`, `stale_state`, `version_mismatch`, `protocol_mismatch`, `usage`, `cannot_encode`) and the command name (the first argument when it is a known command, else `?`).
  - Platform, `KokoCLI.main` after `run`: write `Logger(subsystem:category: "cli")`:
    `cli <command> -> <code> status <n>`
    at `.notice` (`.error` for `cannot_encode`). Arguments go in the private part.
  - To reach the day file the CLI needs a synchronous O_APPEND write, because `EventLogFile.write` is an async stream that would be lost at `exit`. `platform-command-socket-cli` already proposes it.
- **Day file:** only with the CLI-side append. Otherwise unified log only.
- **Volume:** one per `koko` invocation that fails.
- **Priority:** P2.

#### core-events-readmodel-15 | PointerEvent.swift:9-18, WorkspaceState+Pointer.swift:14-19, 38-41 | the drop of a drag decides snap, cross, divider, free or nothing, and the line says `pointer`
- **Silent today:**
  - `kind(.pointer)` is `pointer` for down, drag, up and shift alike, at `.debug`.
  - The only decision with consequences is the `up` (drop): snap to a zone, cross to another display's workspace, move a divider, record a free placement, put the window back, or do nothing.
  - A `down` outside every display does not move the focused display (Pointer.swift:14).
  - Nothing in the day file says what a drag did.
- **Bug I could not diagnose today:**
  - "I dragged a window to the other monitor and it came back."
  - Or "it snapped to the wrong zone".
  - The log has nothing about the drop.
- **Proposed line:**
  - Engine, `kind(.pointer)`: add the sub-kind, which costs nothing: `pointer down|dragged|up|shift`.
  - Log only `up` at `.notice`, once per drag: `pointer up <outcome> window <key|none> effects <n>`.
  - Core: the outcome (`snapped zone <id>`, `crossed to workspace <id>`, `divider`, `free`, `putBack`, `click`, `ignored`) needs a returned note.
    - The Engine already receives one such value through `acceptedFreePlacement`, so extend that out-parameter into a small `DropNote` (cross-cutting note A).
  - `dragged` stays out of any level above `.debug`: it is per mouse move.
- **Day file:** yes for `up`.
- **Volume:** one per drag.
- **Priority:** P2.

#### core-events-readmodel-16 | WindowCandidate.swift:8, AccessibilityElement.swift:27-28 | a window dropped before the core sees it
- **Silent today:**
  - The platform builds candidates with `compactMap` and returns nil when:
    - CoreGraphics lists no layer for the id (a window being closed, or an unreadable id, 0), or
    - the frame cannot be read.
  - A throwing attribute fails the whole app, which becomes `.notAnswering`.
  - The core never learns of the dropped windows, and `Eligibility` can never see `windowID == 0` from the live path.
  - `Eligibility.passesRule` then refuses a candidate for one of 8 reasons (not regular, koko, role, subrole, id 0, layer, size, position not settable) and only its `Bool` leaves.
  - The doc comment of `WindowCandidate.windowID` says "0 when it could not be read", which the platform never produces.
- **Bug I could not diagnose today:**
  - "This app's window is never managed."
  - Was it a nonstandard subrole (Electron), too small, a non-settable position, no CoreGraphics layer, or unreadable?
- **Proposed line:**
  - Platform, `AccessibilityElement.windowCandidates` or its caller: a `.debug` per-app scan summary:
    `ax pid <pid> windows <n> candidates <m> dropped noLayer <a> noFrame <b>`
  - `.notice` only when `dropped > 0` for an app whose count changed since the last scan.
  - Core, `Eligibility`: `isManaged` returns, besides `Bool`, a `Reason` enum.
    - Cases: `managed`, `notRegular`, `isKoko`, `role`, `subrole`, `noWindowID`, `layer(n)`, `tooSmall`, `notSettable`, `minimized`, `settling`.
    - Carry it as `ObservedApp`-free data to the Engine, or as a `DecisionNote`.
  - Log (Engine): `window <pid>:<windowID> unmanaged <reason>` once per sighting, not per observation.
  - Role, subrole and title in the private part.
- **Day file:** yes at `.notice` for the first unmanaged decision of a window.
- **Volume:** one per new window, per reason change.
- **Priority:** P2.
- **Cross-reference:** `core-observed-12` (managed or not) and `platform-accessibility`.

#### core-events-readmodel-17 | ReadModel.swift:449-457, 469-489, Engine+Revision.swift:15-22 | why the revision moved is never written down
- **Silent today:**
  - `ReadModel.changedParts(since:)` exists and its doc comment says the list is "safe to log", but it is only used for a `revision_conflict` reply.
  - `bumpRevisionIfChanged()` increments silently.
  - The revision key drops titles and window bindings, so a bump or no bump is itself a decision (a native-tab swap does not bump).
  - A conflict that returns `changed: nil` (a token of another run, a malformed one, or one older than the last 32) leaves no trace of which of the three it was.
- **Bug I could not diagnose today:**
  - "My `--if-rev` mutation was refused as a conflict though I did nothing."
  - What moved the revision between my read and my write?
  - The day file shows `socket` lines with revision before and after, and no event that moved it.
- **Proposed line:**
  - Engine, in `bumpRevisionIfChanged` (it has both keys): `.debug`
    `rev <pid>:<n-1> -> <pid>:<n> changed [<changedParts>]`.
  - `changedParts` already uses only ids and fixed words, so it needs no private part.
  - Put it at `.notice` when the event was not a scan (so the user-visible actions are always paired with a revision).
  - Also log a `revision_conflict` cause: `rev conflict token <unknown run|malformed|too old|changed>`.
- **Day file:** yes at `.notice`.
- **Volume:** per event that changes the desk. Per-second at most.
- **Priority:** P2.

#### core-events-readmodel-18 | BarSnapshot.swift:123-143, Engine+RuntimeState.swift:109-121 | the bar snapshot is skipped or written with no record of what it said
- **Silent today:**
  - `startSnapshotWrite` returns silently when the state write failed (`guard await stateWrite.value`) or when `snapshot == lastSnapshot`.
  - Only a failed write is logged (`bar-snapshot` category, not persisted).
  - The snapshot's `ready`, `active` and `focused` fields (nil when no main display or none shown) are never logged.
  - The bar treats `ready: false` or a dead `pid` as offline.
  - `appName($0) ?? $0.rawValue` quietly puts a bundle id in place of a missing app name.
- **Bug I could not diagnose today:**
  - "The bar shows no active workspace" or "the bar shows the old workspace".
  - Was the snapshot not written (state write failed), unchanged, not ready, or written with `active: null`?
- **Proposed line:**
  - Engine/platform, `startSnapshotWrite`: `.debug`
    `bar snapshot written ready <0|1> active <id|none> focused <id|none> workspaces <n> displays <n>`.
  - `.notice` `bar snapshot skipped: state write failed` for the first guard.
  - All values are public ids and counts.
  - Route the `bar-snapshot` category through `EventLog` or add it to `EventLogRecord.Category` for the day file (see cross-cutting note D).
- **Day file:** only if routed.
- **Volume:** per desk change.
- **Priority:** P2.

#### core-events-readmodel-19 | Event.swift:93, 96, 98 | setting events carry values the Engine log hides or the core drops
- **Silent today:**
  - `setAccordionPadding(p)` is logged with its value, but an invalid `p` is refused twice with no trace (Engine+Settings.swift:33 and Accordion.swift:165).
  - `setWaitingPlaceSettings` is logged via `settings.logText`, but the core applies it without validation (Handle.swift:142).
  - `appRulesChanged` logs `rules <count>` only. The diff (a rule dropped or added) is not logged.
- **Bug I could not diagnose today:**
  - "I set the accordion padding to 3 and nothing changed" (an invalid range).
  - Or "my app rule vanished".
- **Proposed line:**
  - Engine, as a suffix of the kind, only when the core kept the old value: `setAccordionPadding 3.0 ignored invalid`.
  - `appRulesChanged rules <n> added <a> removed <r>` from a diff of the two lists (counts only, since bundle ids are private).
  - Level: `.notice` (events from settings changes are rare).
- **Day file:** yes.
- **Volume:** rare.
- **Priority:** P2.

### P3

#### core-events-readmodel-20 | PointerEvent.swift:15-18, Event.swift:197 | verbose pointer and shift trace
- **Silent today:** a `shiftChanged` and a `down` have no payload in the line.
- **Proposed line:**
  - `.debug`, `pointer down display <key|none> window <id|none>` and `pointer shift <on|off>`.
  - Locations and frames are private and are not logged.
  - `dragged` is never logged above `.debug` (per mouse move).
- **Day file:** no.
- **Volume:** per mouse press (down) and per ⇧ change.
- **Priority:** P3.

#### core-events-readmodel-21 | KokoCommand.swift:160 | `clientError` encodes with `try?` and gives an empty string
- **Silent today:** if `CommandProtocol.encode(printed)` ever fails, `--json` stdout is empty with no message.
- **Why it is P3:**
  - The encoder is over a fixed struct, so this is nearly impossible.
  - It is still an `output: ""` with a non-zero status and only the stderr message to go on.
- **Proposed line:** a note on `Outcome.error`, `koko: cannot encode the error object`.
- **Day file:** not applicable.
- **Volume:** rare, effectively never.
- **Priority:** P3.

#### core-events-readmodel-22 | EventLogRecord.swift:38-43 | the time is to the second
- **Silent today:**
  - Records within one second tie.
  - The day file cannot be lined up with `log show` (microseconds), with crash reports, or with e2e timestamps.
  - Only the file order says which came first.
- **Proposed line:**
  - Custom date strategy with milliseconds, `2026-11-27T10:15:31.482Z`.
  - Change the decoder in the same release (an older koko skips newer records, see gap 09).
  - Update `EventLogRecordTests` and the CLI output in `KokoCommandTests` (the output prints `record.time.formatted(.iso8601)` at KokoCommand.swift:218, also to the second).
- **Day file:** that is the day file.
- **Volume:** n/a.
- **Priority:** P3.
- **Cross-reference:** `persistence.md` L10 and its "Sub-second time" row.

#### core-events-readmodel-23 | KokoCommandHelp.swift:49, 67-82 | help lookups fail quietly
- **Silent today:**
  - `overview` skips a command listed in `groups` that has no page (`guard let page = pages[command] else { continue }`).
  - `forArguments` returns the overview for an unknown command.
  - `topic` returns nil, and the caller falls back to the overview.
  - A help page that was forgotten when a command was added is silently missing from the overview.
- **Proposed fix:** not a log. This runs in the CLI. A unit test that every `groups` entry has a page (and the reverse) catches it before release.
- **Priority:** P3.

#### core-events-readmodel-24 | ReadModel.swift:382, ReadModelLiveInputs.swift:11 | read-model fallbacks that print `null`
- **Silent today:**
  - `slot: slots[$0.id] ?? SlotRule.unclassified`.
  - `name: live?.displayNames[$0.id]` is nil when macOS gives no name.
  - `app: appName(member.app)` is nil when the lookup fails.
- **Why it is P3:** these are data fallbacks, not decisions.
- **Proposed line:** at most one `.debug` line when the read model is built, `read model displays <n> unnamed <n> unclassified <n>`, if a slot or name problem comes up.
- **Day file:** no.
- **Volume:** per `koko state` call.
- **Priority:** P3.

## 4. Cross-cutting notes for the lead

- **A. A decision-notes out-parameter, without breaking purity.**
  - `handle(_:acceptedFreePlacement:)` already returns a value beside the effects through an `inout`.
  - Generalise it: `handle(_ event:, notes: inout [DecisionNote])`, where `DecisionNote` is a closed enum of Int and id payloads, with no strings, titles or frames.
  - Core code appends a note at each branch.
    - Examples: `refused(.noPrevious)`, `activated(branch: 4)`, `dropOutcome(.snapped(zone: 3))`, `unmanaged(.layer(3))`.
  - The Engine writes them on the event's line or a following one. They are testable, deterministic and public by construction.
  - Gaps 03, 04, 11, 15, 16 reach their best form with it. Gaps 02, 05, 07, 10, 12 and 19 do not need it, since the Engine can diff or read the data it already has.
  - SW-40 (exhaustive switches) keeps the enum honest.
- **B. A tiny `EffectLog` text.**
  - `Effect.logText` (gap 02) plus an `Event` payload summary (gap 06, 11, 15) are the two cheapest, highest-value additions. Neither needs a core behavior change.
- **C. The e2e oracle regex.**
  - `processed` is end-anchored at `effects (\d+)$`.
  - Words added to the kind before `queued` parse fine. Text after `effects N` breaks.
  - Put new detail on separate lines (the oracle reads them as `other`), or widen the regex in the same change.
  - The `announce` regex `^announce on (.+?)(?:: .*)?$` takes everything before `: ` as the screen, so a reason code needs a separate line or a regex change.
- **D. Day-file reach.**
  - `url`, `bar-snapshot`, `runtime-state`, `effects`, `cli` and any new category are bare Loggers and never reach the day file.
  - Either add them to `EventLogRecord.Category` (and make the enum open so an older koko does not skip them, gap 09), or route those lines through `EventLog(.events)`.
  - The CLI process also needs a synchronous O_APPEND write to leave a trace (gap 14).
- **E. `invariantViolations()` has no caller.**
  - Gap 13 and several other notes depend on it.
  - One call after events that touch workspaces or windows, logging at `.fault`, turns many silent repairs into evidence.
- **F. Per-frame paths.**
  - Nothing in this slice runs per frame. The only per-move event is `pointer dragged`, which stays at `.debug` or unlogged.
  - `observed` is per scan, a few per second during activity. Keep its detail at `.debug` unless something is deferred or moved.
