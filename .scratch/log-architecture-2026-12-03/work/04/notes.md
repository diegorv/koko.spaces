# 04 notes: the step's log lines leave the body of `Engine.process`

For the ticket writer. Lines at b1b32487, re-taken by the 2026-12-03 audit; the first version was at 80cca3ff. `logging-audit-2026-12-02` Issues 11 (f069ca3b) and 18 (b1b32487) have landed. Everything below was checked against the code; nothing was run.

## The log steps, in order

`process` is at `Sources/KokoPlatform/Engine/Engine.swift:452-590` and its helpers at `:592-663`.

Non-log anchors in the step:
- the landed parks: `:457`;
- the event's `handle`: `:465-467` (skipped, with no effects, when `isReadBeforeKokoParked` holds);
- the renumber re-handle: `:530-537` (the two `handle` calls at `:533-534`);
- `didHandle`: `:540`;
- the quit branch: `:541-549`;
- `persist`: `:550` (`:547` on quit);
- the dispatch: `dispatchReparks` `:572-573`, `dispatch` `:545` and `:586`;
- `waitForEffects`: `:546`, on quit only;
- the re-park `isSettled`: `:567` (after 03, with README D6, it reads 03's gate);
- the revision bump: the `defer` at `:455`, which runs after everything, the stacking `await` included.

"Seen" says whether a pinning test can see the position: "code order" means the log shows nothing if it moves.

| # | Line(s) | Where | Needs | Must sit | Seen |
|---|---|---|---|---|---|
| 1 | `processed` line, level from `EventLogLine.level` | `:473-483` | event, index, `queuedEventCount`, `before.desk.shown`, `state.desk.shown`, `before.displays` ids, `displaysChanged` (before vs observation), effect count | after `handle`, `discardPendingMove`, `acceptForeground` and the `foregroundOrder` bump; before the first suspension (`persist`), since `send` can change `queuedEventCount` then. `displaysChanged` and `shownChanged` exist only for this line. Written also when `isReadBeforeKokoParked` skipped `handle`. | its text. Before the re-handle: code order (the re-handle changes no field it reads). `queued` is 0 when a test calls `process` directly. |
| 2 | `effects of <n>: …` when there are effects | `:484` | index, effects | right after 1 | yes |
| 3 | `activation <n> …`, the bundle id private | `:485-494` | event, the `before` windows, index | right after 2 | yes |
| 4 | `logChanges` (`:623-663`) | `:538` | event, index, `before`, the state after the re-handle, `hadEffects`; `observationTransitions`, `reportedUnmanaged`; after 02 the drop report, after 03 the gate | after the re-handle, so renumbered rules show (test `:989`); before 5. Internal order: `ActionLines.switchLine`, then `ActionLines.frontWindowLine`; for a pointer event, `.dragged` writes the armed line and returns, `.shiftChanged` returns, `.up` writes armed then drop (with its own level), `.down` falls through; then the `EventChangeLines` rows, the transitions (observed and launched) and the unmanaged lines (observed), all at notice. | after the re-handle: yes (`:989`). The internal order: yes, with a switch then a change row, and a snapped drop then its zone row. |
| 5 | `logBrokenInvariants` (`:600-612`), at fault | `:539` | event, index, the state after the re-handle; `openViolations` | after 4 and before `didHandle`, the quit branch and `persist`; skipped for `pointer` | after 4: yes. Before `didHandle` and `persist`: code order. |
| 6 | `logArrangementSavedAtQuit` (`Engine+Termination.swift:40-46`), category `termination` | `:542` | `before`, the state after the re-handle, `activeProfile` | quit only, after 4 and 5 and after `didHandle`, before `cancelTitleWrite` and 7. It stays (README D4; Issue 01 only adds a test for it); it is the seventh point, `quitSaved`. | after 4 and before 7: yes, in a saving quit's list (the `events` change line, this line, then the dropped line with a stopped dispatcher). After `didHandle`, before `cancelTitleWrite`, `waitForEffects` and `persist`: code order. |
| 7 | `logIfDropped` (`:592-598`) | `:544` quit, `:571` observed, `:585` other | effects, index, `effectDispatcher.isRunning` read at that moment | right before each `dispatch` or `dispatchReparks`, after `await persist` on the normal path, because a revocation during the write stops the dispatcher. On quit: after `cancelTitleWrite`, before `dispatch`, `waitForEffects` and `persist`. | after `persist`: only with a write held while trust is revoked. On quit: code order. Before rather than after the dispatch call: code order (see below). |
| 8 | park-point reports through the injected `leftAtParkPoint` (by default a line in category `observing`), and the `windowsReportedAtParkPoint` update | `:574-580` | observation, `before` (`windowsLeftAtParkPoint`, `windowsSeen`), `state.windows` | observed only, after `dispatchReparks`, before 9 | after `dispatchReparks`: only in a running step that also drops a re-park |
| 9 | stacking decision: `state.isLaunched && stacking.shouldRead(after:)`, then `eventHadEffects` when there are effects | `:581-582` | observation, `state.isLaunched`, whether there are effects | after 8. The short-circuit keeps the first read for after the launch. `eventHadEffects` comes after `shouldRead`, so an observation's own effects mark the next observation's read. | yes: the stacking line's number, after a quiet read and a changed order |
| 10 | `logStacking` (`:614-621`), `await windowSystem.onScreenWindowList()` | `:583` | the list, state, koko's `pid`, index, `stacking` | last in the step, before the revision bump. The next event waits for it (C7). Only `process` mutates `state`, so the value is the same before and after the `await`. | yes: park point, then stacking |
| 11 | `stacking.eventHadEffects()` for events other than observations | `:587` | whether there are effects | after `dispatch`; not on quit | its presence (test `:1303` expects two reads). After `dispatch`: code order, since such a step never reads the list. |

The five log-only properties are `observationTransitions` `:187`, `stacking` `:189`, `openViolations` `:192`, `reportedUnmanaged` `:195` and `windowsReportedAtParkPoint` `:216`. There is also the `leftAtParkPoint` closure (`:178`, its default at `:249-253`), which only `:575` uses. `git grep` finds none of them outside `Engine.swift`. The tests reach `leftAtParkPoint` only through `Engine.init` (`EngineDispatchTests.swift:120`). `persist` and `writeSettings` write from tasks, in categories the pinning tests leave out.

The dispatcher writes some `events` lines synchronously inside the step: `dispatchReparks` writes `dropped park of window …` (`EffectDispatcher.swift:136`, `:140`), and `dispatch` writes `movePointer…` through `enqueue` (`:215`, `:238`, `:242`). They stay in `EffectDispatcher` and appear in the pinned lists of running steps. They are written only while the dispatcher runs (`guard isRunning`, `:103`, `:121`), and row 7 only while it is stopped, so they never share a step with row 7. They pin row 8 after `dispatchReparks` only in a running step that drops a re-park and reports a park point. The dispatcher's failure lines come from the lanes' tasks, in `effects`. Its re-park-cap dedupe (`cappedWindows`, `:60`) stays there, as the Accessibility reports' dedupe stays in `LiveWindowSystem` (`:24`).

What landed, and what lands first. Issue 11 (f069ca3b) put `ActionLines.switchLine` and `ActionLines.frontWindowLine` first in `logChanges` (`:633-636`), gave it `hadEffects:` (`:538`, `:632`), and added its sentence to `process`'s doc (`:437-438`). Issue 18 (b1b32487) changed `DragLines.drop`'s text (`highlight … zones …` on every drop line, the layouts on `dividers moved`) and wrote its two recording lines in `Engine+Settings.swift`; it did not touch `Engine.swift`. 01 only adds a test for row 6, which stays (README D4). 02 adds its drop report to `handle`'s call and to row 4. 03 asks its gate once in `process`, of `before`, passes it to row 4 with whether the state after has a main display, and, with README D6, reads it for the re-park `isSettled`. 08 has `ActionLines.switchLine` (row 4, first call) take its outcome from the core's switch query: the call may take another argument and row 4 another input; no text change. 09 has `EventChangeLines`' display lines (row 4) take "displays changed" from 03's gate, and a frame-only change gets a line, so the pinned observation at another resolution gains a display line. 10 has `EventLogLine.processed` (row 1) take its ` not connected` marker from the core, so row 1 may take the core's answer as an argument; no text change. The run reads what 08, 09 and 10 landed; none of them exists as a file at this checkout. Issue 30 (needs-triage) is not required first: its preferred form, a shared query, adds an input to row 4. Its `DecisionNotes` fallback would drain at both handle sites, that is in `handled` and `changed`; D1 closes that fallback (README, Other folders).

## Options

| Option | Lines moved | Indirection | How the order stays visible | Tests | Conflicts with what lands first |
|---|---|---|---|---|---|
| O0 Do nothing (baseline) | 0 | none | It doesn't: about 39 log lines sit at nine sites in `process`, and the constraints above are written nowhere. | none | none |
| C Move only the state and helpers: an `Engine+StepLog.swift` extension, plus one struct for the five sets stored on the Engine, since an extension cannot hold stored properties | about 72 lines of helpers, plus about 30 if the inline blocks become methods | least: same type, same calls | The same `logX(...)` calls as today. The helpers still read `state`, `effectDispatcher.isRunning`, `queuedEventCount`, `windowSystem` and `pid` implicitly, so what each line needs and when stays hidden. | none change; no new type | none; re-check line numbers |
| B A value built after `handle` and drained at fixed points | like A, plus a buffer | most | Points still have to update the value, because the inputs appear at different moments (re-handle, `isRunning` after `persist`, the park point after `dispatchReparks`, the `await`). A line computed early from a state changed later is wrong. Draining later also reorders records against the dispatcher's own `events` lines, written between the points (`seq` is taken at write), and moves the record times taken at `EventLog.log` (`EventLog.swift:37`). | as A | as A |
| **A `StepLog` struct with one method per point (pick)** | `Engine.swift` loses about 100 lines (5 properties, the closure, 4 helpers, the inline blocks at 1-3 and 8-10). The new file is about 150 lines with docs. `process` makes 9 calls at 7 named points. | one hop per call | Named calls in `process`, in step order, each with a one-line comment saying why it sits there. Each method's inputs are arguments (`dispatcherRunning:`, `after:`), and its doc says what they must hold. | No existing test changes, because the init parameters are unchanged. Adds the pinning tests. | 11's lines go into `changed`. 02's report and 03's gate are arguments of `changed`. |
| A' Like A, but a `@MainActor final class` that also reads the window list (holds `windowSystem` and `pid`) | A plus 1 | one hop; the logger is async | The serial loop's wait on the window server (C7) disappears from `process`. | Unit tests would need `FakeWindowSystem`. | as A |
| D Like A, but `dispatch` and `dispatchReparks` return whether they dropped the batch, and the dropped line is written from that result right after the call (from the 2026-12-03 audit's design review) | as A | as A | The dropped line cannot disagree with the drop, so "read after `persist`" holds by design; `dispatching` merges into `dispatched`, and `process` makes 7 calls instead of 9. | The held-write step would stop being needed to protect the move. | Not adopted: two `EffectDispatcher` signatures change, so it is not a pure move. The README's ledger lists it. |

**Pick: A.** It is the only option that meets the goal as stated: the lines and their dedupe state live in one type, and `process` calls it at named points. Explicit arguments write down the constraints that are implicit today: `dispatcherRunning:` must be read after `persist`, and `changed` must get the state after the re-handle. The I/O that suspends stays in `process`, so `StepLog` stays synchronous and needs no fakes. It conflicts with nothing that landed; 02, 03, 08 and 09 add or change arguments of `changed`, 10 one of `handled`. C is the cheaper fallback if the owner wants zero new types, but it fixes only the file layout. O0 remains defensible: the evaluation (section 7) advised doing O3 only when the next change in `process` hits the tangle, and Issue 11, as built, fit inside `logChanges`. The owner chose to do it now.

## How a reviewer proves nothing changed

- **The pinning tests**, committed as `test:` before any change to Sources, green at that commit and after the move. They compare the full ordered `(category, level, text, privatePart)` lists for `events`, `observing` and `termination` (scenarios in `work/04/discovery.md`), a saving quit among them: its list holds the `events` change line, then the `termination` line. At least one runs with a stopped dispatcher and one with a running dispatcher, for example `every line of a step keeps its place with a stopped dispatcher` and `every line of a step keeps its place with a running dispatcher`. Each deliberate swap the Issue lists (seven, the quit's `termination` line before the change lines among them) was seen failing, and the `test:` commit message names it. Two reviewers proposed comparing only `(category, level, index, kind)`; the Issue keeps full texts for the move, since a builder handed the wrong state changes the text and not the kind, and leaves reducing them later to the owner.
- **Every existing test unchanged and green.** In `EngineDispatchTests` these cover `process`'s lines:
  - `:758` each event with effects is followed by its effects line…
  - `:814` a stopped dispatcher's drop is named after the effects line…
  - `:841` a running dispatcher drops nothing…
  - `:855` a relaunch into a repeated workspace number writes the broken invariant once…
  - `:891` a relaunch after a quit writes its launch line…
  - `:910` a relaunch in another boot after a crash…
  - `:989` a reorder's change lines come once, after the re-handle…
  - `:1020` a mouse-down that moves the focused display…
  - `:1039` … unmanaged settled once
  - `:1070` events that change none of the rows write no change line
  - `:1096`, `:1134` the drag lines
  - `:1199`, `:1226`, `:1245` the switch, send and zone lines
  - `:1264`, `:1303` stacking
  - `:1407`, `:1426`, `:1460`, `:1489`, `:1510`, `:1530`, `:1553`, `:1570` the park point
  - Also `EventLogLineTests`, `EventChangeLinesTests`, `DragLinesTests`, `StackingLinesTests`, `ActionLinesTests`, `EngineTrustTests`, `EngineObservingTests` and `EngineRandomSequenceTests`.
- **`git diff <base>..HEAD --stat`** shows no change to `EventLogLine.swift`, `EventChangeLines.swift`, `DragLines.swift`, `StackingLines.swift`, `ActionLines.swift`, `e2e/` or `docs/spec/`; `Engine+Termination.swift` loses only `logArrangementSavedAtQuit`; under `docs/`, only the SW-48 sentence. `git diff <base>..HEAD -- Tests/` is additions only.
- **`git diff --color-moved=dimmed-zebra --color-moved-ws=allow-indentation-change <base>..HEAD -- Sources/KokoPlatform/Engine/`** shows the helper bodies as moved. The only rewritten tokens are the renames to arguments: `state` becomes `after`, `effectDispatcher.isRunning` becomes `dispatcherRunning`, and `pid` becomes `kokoPID`.
- **`.debug` processed lines never reach the day file.** The tests pin whether a processed line is kept, and its text only when it is. The builder call is checked by reading; it takes the same arguments as the notice lines, which the tests pin.

## Size verdict

One ticket, one fresh context window. The run reads `Engine.swift` (733 lines at b1b32487), the builders' signatures, and the helpers and log tests of `EngineDispatchTests` (1,952 lines). It writes one file of about 150 lines, about 30 changed lines in `process` and `init`, one sentence in `docs/swift.md`, and about 200-300 lines of tests. That is two commits: `test:`, then `refactor:`. Do not split it: pinning tests written before 02, 03, 08, 09 and 10 would have to be edited by each of them, since they change lines of the step; written here, after them, they are written once. 01 changes no line (it adds a test), so the quit's two lines are pinned here the same way.

The proposed title, behavior and acceptance criteria that stood here are superseded by [issues/04](../../issues/04-the-step-log-lines-leave-engine-process.md).

Risks to carry into the ticket:
- the ordering traps in the discovery's Risks, and which of them the log cannot show;
- the pinning tests add one more place that holds each line's text (C3), and they stay after the merge;
- the `Engine.swift` line citations in `docs/spec/` and ADR-0005 are left stale.
