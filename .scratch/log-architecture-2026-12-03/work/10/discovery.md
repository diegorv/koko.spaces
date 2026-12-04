# 10 discovery: the processed line's ` not connected` marker comes from the core's gone-display guard

**Partly superseded on 2026-12-03.** The owner chose to drop the marker and build no query. "What the code does today", "Reachability, checked" and "Consumers of the marker text" still hold; "Files that change" and everything after it describe the query, which is not built. The Issue is `issues/10-the-processed-line-drops-its-not-connected-marker.md`.

No `spec.md`. The decisions come from the ticket, the README's D1 and its ledger row for ` not connected`, and the owner's choice of 2026-12-03 to file the Issue. Lines at b1b32487 for `Sources/` and `Tests/` (the branch has no change under them since, checked with `git diff --stat b1b32487 HEAD -- Sources Tests`, which prints nothing). `docs/` and `e2e/` lines are as the files stand. Nothing was built or run; every claim below is from reading.

Who took each decision:
- The rule (a decision comes from the core, never a second test in a builder): the owner, 2026-12-03 (README D1).
- To file an Issue for this row, rather than keep it or only drop it: the owner, 2026-12-03.
- Query instead of dropping the marker, the four events covered, the four rules reading the query, a `Bool` with no default, the unlaunched answer left as it is: the filing session. The owner has not chosen between the query and dropping; both are costed in the Issue.
- `createWorkspace` newly marked: the filing session, flagged for the owner.

## What the code does today

- `EventLogLine.processed` (`EventLogLine.swift:45-58`) appends ` not connected` after the kind when `namedDisplay(event)` is not in `connected` (`:50`). `namedDisplay` (`:306-314`) names the display of `switchTo(_, display)`, `switchToNumber(_, display)` and `focusDisplay(display)`, and ends in `default: nil`, which SW-40 forbids for an enum with payloads.
- The Engine passes `connected: before.displays.map(\.id)` (`Engine.swift:475-478`). `before` is `state` taken at `:463`, after the landed parks are handled (`:457`) and before `state.handle` (`:465-467`). Only a scan's `activated` can skip `handle` (`isReadBeforeKokoParked`, `:719-727`), so a named-display event is always handled on `before`.
- The core's guard is `connected(_:)` (`WorkspaceState+Handle.swift:260-262`). Four rules use it, three through other functions:
  - `switchTo`: `switchRoute(of:)` calls `displayActedOn(naming:)` (`WorkspaceState+SwitchCheck.swift:87-88`), which refuses a named gone display as `displayGone` (`WorkspaceState+Handle.swift:271-274`);
  - `switchToNumber` with a display: `switchRoute` calls `connected(_:)` itself and refuses before it looks up the number (`SwitchCheck.swift:89-92`);
  - `focusDisplay`: the arm calls `connected(_:)` (`Handle.swift:118-119`);
  - `createWorkspace`: the arm calls `displayActedOn(naming:)` (`Handle.swift:122-124`).
  `delete` has a third copy of the test inline (`:225-227`), but it falls back to the target display, so it is not a refusal.
- `switchTarget(of:)` (`SwitchCheck.swift:49-69`) is the log's switch query. It runs `switchRoute(of:)` first, then `isLaunched`, so before the first launch it says `not launched` where the marker says `not connected`. `ActionLines.switchLine` writes `switch refused: <reason>` from it (`ActionLines.swift:19-26`), so a switch to a gone display writes both words.
- No Engine test checks the marker (a search of `Tests/KokoPlatformTests` for `connected:` finds only `EventLogLineTests`). The wiring in `process` is therefore unpinned today.

## Reachability, checked

- `createWorkspace`: the only construction of the event outside tests is `CommandResolver.swift:538`, after `display(_:in:)` (`:531-534`, `:1124-1144`) refused a display not in `displaysInReadingOrder`. A race between the resolver's check and the event is not excluded; I did not trace whether the loop can run an observation in between.
- `focusDisplay`: the resolver refuses a gone display the same way (`:355-362`); the menu sends a display it draws (`WorkspacesPageView.swift:368`). Same race caveat.
- `switchTo`/`switchToNumber` with a display from the CLI: refused by `display(_:in:)` first (`:84-115`). From a URL: `AppDelegate.swift:46` sends `SwitchURL.display(in: url)` with no check. This is the one reachable case (`docs/spec/bar-bridge.md:105`).

## Consumers of the marker text

- Swift: `EventLogLineTests.swift:144-164` (three literals).
- e2e: `e2e/src/fixtures/events.ts:39-49` copies the three literals; `e2e/src/oracles/events.test.ts:80-81` expects `args` to end in `"not", "connected"`. The oracle's regex (`events.ts:38`) takes everything between the kind and ` queued` as `args`, so the marker is only two extra words there. A search of `e2e/` (`scenarios`, `src/drivers`, `src/probe`, `test-support`, `probed.md`) for `not connected` and `connected` finds nothing else. No scenario, driver or probe reads it, and `e2e/src/fixtures/fixtures.test.ts` only checks that each fixture's test name and literal are still in the Swift file.
- Docs: `docs/spec/bar-bridge.md:105` ("the event log records `not connected`") and its Evidence (`:107`, `EventLogLineTests."a switch or a focus naming a display that is not connected says so after its key"`). `docs/spec/persistence-and-recovery.md:246` (the processed-line bullet) never mentions the marker; `:257` describes `switch refused: display gone`.

## Files that change (the query)

- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift`, beside `connected(_:)` (`:258-262`): `package func namesGoneDisplay(_ event: Event) -> Bool`. It takes the display of `switchTo`, `switchToNumber`, `createWorkspace` (an optional) and `focusDisplay` (not optional), and answers `connected(display) == nil` when there is one; `false` otherwise. With change-cost 04 landed it reads `event.traits.namedDisplay` instead. Without it, it ends in `default: false`, as `switchRoute(of:)` does at `SwitchCheck.swift:94`; that is against SW-40, and the Issue says so. A switch over all 53 cases would be a longer copy of the same list.
- The same file: the `focusDisplay` arm becomes `namesGoneDisplay(event) ? [] : focusDisplay(display)`; the `createWorkspace` arm gains `!namesGoneDisplay(event)` in its guard. `displayActedOn(naming:)` (`:271-274`) returns the named display as `.success` without testing it, and its doc (`:264-270`) says the gone display is refused by `namesGoneDisplay(_:)` before. `connected(_:)` keeps one caller.
- `Sources/KokoCore/Workspace/WorkspaceState+SwitchCheck.swift:87-92`: `switchRoute(of:)` asks `namesGoneDisplay(event)` first in its `switchTo` and `switchToNumber` (with a display) arms, returns `.failure(.displayGone)`, and so keeps "gone before number". The doc at `:73-84` keeps its sentence about it.
- `Sources/KokoPlatform/Engine/EventLogLine.swift`: `processed` takes `displayGone: Bool` for `connected:` (`:47`); `:50` becomes `if displayGone { line += " not connected" }`; `namedDisplay` and its doc (`:306-314`) go; the doc at `:39-44` says the core decided.
- `Sources/KokoPlatform/Engine/Engine.swift:475-478`: `displayGone: before.namesGoneDisplay(event)` in place of `connected:`.
- Tests: new `Tests/KokoCoreTests/GoneDisplayTests.swift`; `EventLogLineTests.swift` (23 call sites lose `connected: both,` and gain `displayGone: false,`; the test at `:144` passes `displayGone: true`; one new `createWorkspace` test); one new test in `EngineDispatchTests.swift` beside `:1198`.
- Docs: `docs/spec/persistence-and-recovery.md:246`, `:269`, `:292`; `docs/spec/bar-bridge.md:105`, `:107`.
- Unchanged: `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts`, every line text that a user can reach today.

## Plan (tests first)

1. `GoneDisplayTests`, without the query. Samples: the four events with a gone display and with a connected one, on `TwoDisplayDesk.launched()` (`SwitchCheckTests.swift:89`; `TwoDisplayDesk.swift:25`), with a gone key as in `FocusDisplayTests.swift:108` (`DisplayID(uuid: "GONE", index: 0)`). Through `handle`: gone gives `[]` and an equal state; connected acts; a switch to a number no workspace has announces nothing with a gone display and `No workspace N` with a connected one (`FocusedDisplaySwitchTests.swift:438`); `delete` naming a gone display still acts on the target display. `expectInvariantsHold` after each. Run on the unchanged core, see them pass, commit as `test:` before any change under `Sources/KokoCore`. Most gone rows repeat what `FocusDisplayTests`, `NewWorkspaceTests`, `FocusedDisplaySwitchTests` and `SwitchCheckTests` pin; the new part is the connected rows and `delete`, and the shared table that step 2 reuses.
2. Rows for `namesGoneDisplay` and the tie test on the same table (the answer equals "handle refused"). They fail to compile: there is no query.
3. Add the query and switch the four rules to it. Run `GoneDisplayTests` and all of `KokoCoreTests` with no existing test edited. Then one throwaway edit, reverted: make the query ignore `focusDisplay`. The rule then acts on a gone display, so the tie test and `FocusDisplayTests.swift:108` fail.
4. Engine test in `EngineDispatchTests` (`launchedEngine(loggingTo:)`, `records(in:)`): four events naming a made-up gone display and a `focusDisplay` of the laptop. Written first: `createWorkspace` fails (no marker), the three others pass. Then the builder: `displayGone:` in `EventLogLineTests` (the 23 sites and the new `createWorkspace` test; the new one fails to compile first), `processed`, the doc, and the Engine call.
5. Spec edits. `swift format lint --strict`, `swift test` for the two test targets, and `bun test` in `e2e`.

Suggested commits: (1) `test:` the characterization tests; (2) `test:` the query's rows and the Engine test, failing; (3) the core query and the four rules; (4) the builder, the Engine call and `EventLogLineTests`; (5) the spec. Commits 2 and 3 can be one if the project keeps its tree green per commit.

## Landing order with `change-cost-refactor` 03 and 04

Both are ready-for-agent and were read as filed (03: `issues/03-a-table-test-pins-what-each-event-answers.md` and `work/03/discovery.md`; 04: `issues/04-an-event-declares-its-traits-once-beside-the-enum.md`, `work/04/discovery.md`). 03 pins `namedDisplay` through `processed(..., connected: [])` (its item (c)) and expects `createWorkspace`, `gather`, `chooseVariant` and the rest to name none. 04 puts `namedDisplay` into `EventTraits` as a payload-dependent field, in its list "the display of `switchTo`, `switchToNumber` and `focusDisplay`".
- Neither landed: `namedDisplay` goes here. 03's named-display rows and 04's trait lose their reason; this Issue's rows hold the answers in the core.
- 03 landed: 03's rows must ask `namesGoneDisplay` (on `WorkspaceState()`, so every named display is gone) instead of passing `connected: []`. Only `createWorkspace`'s expected value changes.
- 04 landed: the query reads the trait, the trait gains `createWorkspace`, the builder stops reading it. The trait then has a single reader, in the core, and the exhaustive switch (SW-40) is the one list.

Whichever lands later re-reads the other's files. The Issue says this in its Order paragraph and Comments. The README says only "a decision there must be written in both folders", so those two folders' Issue texts need a line each; I cannot edit them.

## What Issue 04 of this folder needs

Its `handled` point takes `(_:index:queued:before:after:effects:)` (`work/04/discovery.md:19`). It already has `before`, so it asks `before.namesGoneDisplay(event)` itself. After this Issue, `connected:` does not exist, so the move has no display list to copy. Ask it of the state before `handle`; the state after is equal for these events, but D1 says to ask the state the rule asked. Its pinning test for "a `focusDisplay` naming a display that is not connected" needs no change. Issue 04 says of 10 "No text changes": true for every reachable path; the new `createWorkspace` text is unreachable today, which the owner is asked to confirm.

## Defaults taken

- The four rules read the query (not a query that only copies their guard). A forgotten event then breaks a rule's test, not only a log word.
- Covered: `switchTo`, `switchToNumber`, `focusDisplay`, `createWorkspace`. Left out: `delete` (falls back) and nine events with their own guards and no marker today (`logging-audit-2026-12-02` P2-22 proposed tagging them; its `work/core-events-readmodel.md:169-170` lists them).
- `createWorkspace` is marked: the core refuses it for the same reason. Owner to confirm.
- Before the first launch the marker still reads ` not connected` for a named display, because no display is connected, as today.
- `displayGone: Bool` has no default.
- `processed`'s other parameters, its level function and the kinds are untouched.

## Risks

- About ten reducer lines change, in the switch and focus rules. Each gives the same value as before, and the proof is the characterization tests, committed green before the change, and the existing core tests passing unedited. The strict variant is a larger edit than a query that copies the guard; the Issue names the weaker form so the owner can pick it.
- `switchRoute(of:)` order matters: a gone display must be refused before the number is looked up, or a missing number would announce `No workspace N` for a gone display. The rows pin it.
- The `default:` in the query's switch breaks SW-40 and the compiler will not flag a new event that names a display. That is the same weakness the builder's list had, now in the core and pinned by the tie test for the four events only. With 04 of change-cost landed it is gone.
- The `createWorkspace` text is new. It cannot be produced by the CLI today. If an observation could fall between the resolver's check and the event, a user would see it; a harmless extra word on a line that already says `effects 0`.
- Small text conflicts with Issues 02, 03 and 08 of this folder (08 was not filed when I read the folder; its files are unknown to me) and `change-cost-refactor` 12 in `WorkspaceState+Handle.swift` and `WorkspaceState+SwitchCheck.swift`.
- Test churn: 23 call sites in `EventLogLineTests` change by one argument. A default `displayGone: Bool = false` would avoid it; I did not take it, because a default would let a caller forget the Engine's wiring.

## Not checked

- Nothing was compiled or run. The existing tests I name were read, not run.
- Whether the Engine's loop can interleave an observation between a command's resolution and its event (the only way `createWorkspace` or `focusDisplay` could reach the marker from the CLI).
- Whether any other folder (`bug-audit-2026-12-01`, `logging-audit-2026-12-02` Issue 30, `change-cost-refactor` 05 and 12) has a pending edit on `WorkspaceState+Handle.swift:118-124` or `:258-274`; I read only the change-cost 03 and 04 Issues and their discoveries, and the log-architecture 02, 03 and 04 Issues.
- Any hand check of a gone display on a real second display. None is recorded in the bar-bridge Issue 05 I searched.
