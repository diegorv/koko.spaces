# 04 notes: the step's log lines leave the body of `Engine.process`

For the ticket writer. Lines are at 80cca3ff. Issue 29 is merged there and changed only `watchTrustAndTiling`, outside `process`. Issues 11 and 18 and the three sibling tickets are not merged yet. I checked everything below against the code and ran nothing.

## The log steps, in order

`process` is at `Sources/KokoPlatform/Engine/Engine.swift:451-589` and its helpers at `:591-656`. The brief's ":446-584" and ":586-651" are the evaluation's numbers at 41c9dbec.

Non-log anchors in the step:
- the landed parks: `:456`;
- the event's `handle`: `:463-466`;
- the renumber re-handle: `:529-536`;
- `didHandle`: `:539`;
- the quit branch: `:540-548`;
- `persist`: `:549` (`:546` on quit);
- the dispatch: `dispatchReparks` `:571`, `dispatch` `:544` and `:585`;
- `waitForEffects`: `:545`, on quit only;
- the revision bump: the `defer` at `:454`, which runs after everything, the stacking `await` included.

| # | Line(s) | Where | Needs | Must sit |
|---|---|---|---|---|
| 1 | `processed` line, level from `EventLogLine.level` | `:472-482` | event, index, `queuedEventCount`, `before.desk.shown`, `state.desk.shown`, `before.displays` ids, `displaysChanged` (before vs observation), effect count | after `handle`, `discardPendingMove`, `acceptForeground` and `foregroundOrder`; before the re-handle, because the state is read as `handle` left it. `displaysChanged` and `shownChanged` exist only for this line. |
| 2 | `effects of <n>: …` when there are effects | `:483` | index, effects | right after 1 |
| 3 | `activation <n> …`, with the bundle id private | `:484-493` | event, the `before` windows, index | right after 2 |
| 4 | `logChanges` (`:629-656`) | `:537` | event, index, `before`, state after the re-handle; `observationTransitions`, `reportedUnmanaged` | after the re-handle, so renumbered rules show (test `:986`); before 5. Internal order: for a pointer event, `.dragged` writes the armed line and returns, `.shiftChanged` returns, `.up` writes armed then drop (with its own level); then the `EventChangeLines` rows, then the transitions (observed and launched), then the unmanaged lines (observed), all at notice. |
| 5 | `logBrokenInvariants` (`:604-611`), at fault | `:538` | event, index, the state after the re-handle; `openViolations` | after 4 and before `didHandle`, the quit branch and `persist`; skipped for `pointer` |
| 6 | `logArrangementSavedAtQuit` (`Engine+Termination.swift:40-46`), category `termination` | `:541` | `before`, state, `activeProfile` | quit only, before `cancelTitleWrite` and 7. Ticket 01 removes it. |
| 7 | `logIfDropped` (`:594-597`) | `:543` quit, `:570` observed, `:584` other | effects, index, `effectDispatcher.isRunning` read at that moment | right before each `dispatch` or `dispatchReparks`, after `await persist` on the normal path, because a revocation during the write stops the dispatcher. On quit: after `cancelTitleWrite`, before `dispatch` and `waitForEffects`. |
| 8 | park-point reports through the injected `leftAtParkPoint` (by default a line in category `observing`) and the `windowsReportedAtParkPoint` update | `:573-579` | observation, `before` (`windowsLeftAtParkPoint`, `windowsSeen`), `state.windows` | observed only, after `dispatchReparks`, before 9 |
| 9 | stacking decision: `state.isLaunched && stacking.shouldRead(after:)`, then `eventHadEffects` when there are effects | `:580-581` | observation, `state.isLaunched`, whether there are effects | after 8. The short-circuit keeps the first read for after the launch. `eventHadEffects` comes after `shouldRead`, so an observation's own effects mark the next observation's read. |
| 10 | `logStacking` (`:616-620`), `await windowSystem.onScreenWindowList()` | `:582` | the asynchronous window list, state, koko's `pid`, index, `stacking` | last in the step, before the revision bump. The next event waits for it (C7). Only `process` mutates `state`, so the value is the same before and after the `await`. |
| 11 | `stacking.eventHadEffects()` for non-observed events | `:586` | whether there are effects | after `dispatch` |

The five log-only properties are `observationTransitions` `:187`, `stacking` `:189`, `openViolations` `:192`, `reportedUnmanaged` `:195` and `windowsReportedAtParkPoint` `:216`. There is also the `leftAtParkPoint` closure (`:178`, its default at `:249-253`), which only `:574` uses. `git grep` finds none of them outside `Engine.swift`. The tests reach `leftAtParkPoint` only through `Engine.init` (`EngineDispatchTests.swift:120`). `persist` and `writeSettings` write from tasks, in categories the pinning tests leave out. The dispatcher writes some `events` lines synchronously inside the step: `dispatchReparks` writes `dropped park of window …` (`EffectDispatcher.swift:136, :140`), and `dispatch` writes `movePointer…` (`:238, :242`). They stay in `EffectDispatcher`, appear in the pinned lists, and fix `reparked` after `dispatchReparks` and `dispatching` before both dispatch calls. Its failure lines come from the lanes' tasks, in `effects`.

The code landing first will put more here. Issue 11 adds a switch line "after its processed line, same index" and a front-window line for a `sendFrontWindow`/`putFrontWindowInZone` with no effects. Each needs `before`, `after`, effects and the event, and each goes to whichever point 11 placed it at. Issue 18 changes only the text inside `DragLines.drop`. The drop-from-core sibling (02) adds an input to 4: its report comes out of `handle`. The `Transitions` sibling changes only the call inside 4. Issue 30 is in `needs-triage` and not required first; its `DecisionNotes` fallback would drain at 4.

## Options

| Option | Lines moved | Indirection | How the order stays visible | Tests | Conflicts with 11, 18, 29 |
|---|---|---|---|---|---|
| O0 Do nothing (baseline) | 0 | none | It doesn't: about 39 log lines sit in 7 places, and the constraints above are written nowhere. | none | none. Issue 11 adds two more lines to the body. |
| C Move only the state and helpers: an `Engine+StepLog.swift` extension, plus one struct for the five sets stored on the Engine, since an extension cannot hold stored properties | about 66 lines of helpers, plus about 30 if the inline blocks become methods | least: same type, same calls | The same `logX(...)` calls as today. The helpers still read `state`, `effectDispatcher.isRunning`, `queuedEventCount`, `windowSystem` and `pid` implicitly, so what each line needs and when stays hidden. | none change; no new type | none; re-check line numbers |
| B A value built after `handle` and drained at fixed points | like A, plus a buffer | most | Points still have to update the value, because the inputs appear at different moments (re-handle, `isRunning` after `persist`, the park point after `dispatchReparks`, the `await`). A line computed early from a state changed later is wrong. Buffering also moves the record times taken at `EventLog.log` (`EventLog.swift:37`). | as A | as A |
| **A `StepLog` struct with one method per point (pick)** | `Engine.swift` loses about 105 lines (5 properties, the closure, 4 helpers, the inline blocks at 1-3 and 8-10). The new file is about 150 lines with docs. `process` keeps about 10 log lines in 6 named calls. | one hop per call | Named calls in `process`, in step order. Each method's inputs are arguments (`dispatcherRunning:`, `after:`), and its doc states its constraint. | No existing test changes, because the init parameters are unchanged. Adds 2 pinning tests. `StepLog` needs no unit tests for a move. | 11's lines go into `handled` or `changed`. 18 and the `Transitions` sibling change only the calls inside `changed`. The drag-outcome sibling (02) adds a parameter to `changed`. 29 is merged and outside `process`. |
| A' Like A, but a `@MainActor final class` that also reads the window list (holds `windowSystem` and `pid`) | A plus 1 | one hop; the logger is async | The serial loop's wait on the window server (C7) disappears from `process`. | Unit tests would need `FakeWindowSystem`. | as A |

**Pick: A.** It is the only option that meets the goal as stated: the lines and their dedupe state live in one type, and `process` calls it at named points. Explicit arguments write down the constraints that are implicit today: `dispatcherRunning:` must be read after `persist`, and `changed` must get the state after the re-handle. The I/O stays in `process`, so `StepLog` stays synchronous and needs no fakes. It conflicts with nothing that lands first beyond re-checking line numbers. C is the cheaper fallback if the owner wants zero new types, but it fixes only the file layout. O0 remains defensible: the evaluation (section 7) advised doing O3 only when the next change in `process` hits the tangle, and Issue 11 is such a change.

## How a reviewer proves nothing changed

- **Two pinning tests**, committed as `test:` before any change to Sources, green at that commit and after the move. They compare the full ordered `(category, level, text, privatePart)` lists for `events`, `observing` and `termination` (see `work/04/discovery.md`):
  - A: `every line of a step keeps its place with a stopped dispatcher`;
  - B: `every line of a step keeps its place with a running dispatcher`.
  - Each was seen failing on a deliberate swap.
- **Every existing test unchanged and green.** In `EngineDispatchTests` these cover `process`'s lines:
  - `:758` each event with effects is followed by its effects line…
  - `:814` a stopped dispatcher's drop is named after the effects line…
  - `:841` a running dispatcher drops nothing…
  - `:855` a relaunch into a repeated workspace number writes the broken invariant once…
  - `:891` a relaunch after a quit writes its launch line…
  - `:910` a relaunch in another boot after a crash…
  - `:986` a reorder's change lines come once, after the re-handle…
  - `:1017` a mouse-down that moves the focused display…
  - `:1036` … unmanaged settled once
  - `:1067` events that change none of the rows write no change line
  - `:1093`, `:1130` the drag lines
  - `:1173`, `:1212` stacking
  - `:1316`, `:1335`, `:1369`, `:1398`, `:1419`, `:1439`, `:1462`, `:1479` the park point
  - Also `EventLogLineTests`, `EventChangeLinesTests`, `DragLinesTests`, `StackingLinesTests`, `EngineTrustTests` and `EngineRandomSequenceTests`.
- **`git diff <base>..HEAD --stat`** shows no change to `EventLogLine.swift`, `EventChangeLines.swift`, `DragLines.swift`, `StackingLines.swift`, `e2e/` or `docs/spec/`, and `git diff <base>..HEAD -- Tests/` is additions only.
- **`git diff --color-moved=dimmed-zebra --color-moved-ws=allow-indentation-change <base>..HEAD -- Sources/KokoPlatform/Engine/`** shows the helper bodies as moved. The only rewritten tokens are the renames to arguments: `state` becomes `after`, and `effectDispatcher.isRunning` becomes `dispatcherRunning`.
- **`.debug` processed lines never reach the day file.** Their builder call is checked by reading; it takes the same arguments as the notice lines, which the tests pin.

## Proposed ticket title

The Engine's loop step writes its log lines through one `StepLog`, at named points of the step, and every line keeps its text, order, level and category.

## Behavior to build

The log lines of `Engine.process` and the state that dedupes them move into one `StepLog` type. `process` calls it after `handle`, after the renumber re-handle, right before each dispatch, after `dispatchReparks`, after the window-list read, and after a non-observed dispatch. Each method takes what its lines need as arguments. The day file, the unified log and every existing test read exactly as before.

## Acceptance criteria

- [ ] `Sources/KokoPlatform/Engine/StepLog.swift` holds every line `process` and its four helpers wrote, the five dedupe states and the park-point report. `Engine.swift` has none of `logIfDropped`, `logBrokenInvariants`, `logStacking`, `logChanges`, `observationTransitions`, `stacking`, `openViolations`, `reportedUnmanaged`, `windowsReportedAtParkPoint` or `leftAtParkPoint`.
- [ ] `process` holds no line text and no dedupe logic. It calls `StepLog` at the named points, in the order the table above gives, and the window-server read stays in `process`.
- [ ] The lines added by Issues 11 and 18 and by the sibling tickets move too, each at the point it had.
- [ ] No line changes text, private part, order, level or category. The line builders, `e2e/` and `docs/spec/` are untouched, and every existing test is unchanged and green.
- [ ] `Engine.init`'s parameters are unchanged.
- [ ] Tests, written first: two pinning tests of the full ordered record list, one with a stopped dispatcher and one with a running dispatcher. Each covers every point, and each pair of points that write in the same step. Each passes at the base, is seen failing on a deliberate swap, and stays green after the move.

## Size verdict

One ticket, one fresh context window. The run reads `Engine.swift` (about 730 lines after Issue 11), the builders' signatures, and the helpers and log tests of `EngineDispatchTests`. It writes one file of about 150 lines, about 25 changed lines in `process` and `init`, and about 120 lines of tests. That is two commits: `test:`, then `refactor:`. Do not split it: the pinning tests need Issue 11's lines, so they cannot land before this ticket anyway.

Blocked by: 11, 18 and the three sibling tickets.

Risks to carry into the ticket:
- the four ordering traps in the discovery file;
- the pinning tests add one more place that holds each line's text (C3);
- ADR-0005's link `Engine.swift#L478-L512` is already stale and is left alone.
