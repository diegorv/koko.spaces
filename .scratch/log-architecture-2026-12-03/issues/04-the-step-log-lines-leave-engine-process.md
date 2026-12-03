# 04: The Engine's step writes its log lines through one `StepLog`, at named points, and every line keeps its text, order, level and category

**Status:** ready-for-agent
**Blocked by:** 01, 02, 03

**What to build:** The log lines that `Engine.process` writes, and the state that keeps them from repeating, move into one `StepLog` type. `process` calls it at named points of the step: after `handle`, after the renumber re-handle, right before each dispatch, after the re-parks, after the window-list read and after a dispatch that is not an observation's. Each method takes what its lines need as arguments, so the order constraints that are implicit today are written in its signature and docs. The day file, the unified log and every existing test read exactly as before.

**Order:** lands after `logging-audit-2026-12-02` Issues 11 and 18, which add lines to this path, and after 01, 02 and 03 of this folder. Re-check every line number and every log statement in `process` before starting, and move what they added along with the rest.

Source: the log architecture review ([work/evaluation.md](../work/evaluation.md), cost C1, option O3). Discovery: [work/04/discovery.md](../work/04/discovery.md); the ordered list of log steps and the options: [work/04/notes.md](../work/04/notes.md).
Decisions:
- A synchronous struct with one method per point, not a value built after `handle` and drained later: the inputs appear at different moments (the re-handle, the dispatcher's state after `persist`, the park point after the re-parks), and buffering would move the record times.
- The window-server read stays in `process`, so the loop's wait on it stays visible there and `StepLog` needs no fakes.
- `Engine.init`'s parameters stay the same, so no test setup changes.
- A pure move: the line builders (`EventLogLine`, `EventChangeLines`, `DragLines`, `StackingLines`), `e2e/` and `docs/spec/` do not change.

## Problem and evidence

At 80cca3ff (Issue 29 merged; it touched only `watchTrustAndTiling`, outside `process`):

- **Log steps in seven places.** `process` (`Engine.swift:451-589`) writes the processed, effects and activation lines (`:472-493`), the change lines and broken invariants (`:537-538`), the quit's arrangement line (`:541`, removed by 01), the dropped line before each dispatch (`:543`, `:570`, `:584`), the park-point reports and the stacking decision (`:573-581`), the stacking read (`:582`) and the effects mark for the next stacking read (`:586`). About 39 of its 139 lines.
- **Log-only state on the Engine.** `observationTransitions` (`:187`), `stacking` (`:189`), `openViolations` (`:192`), `reportedUnmanaged` (`:195`), `windowsReportedAtParkPoint` (`:216`) and the `leftAtParkPoint` closure (`:178`, default at `:249-253`) are used only by these steps, with the helpers `logIfDropped`, `logBrokenInvariants`, `logStacking` and `logChanges` (`:591-656`).
- **Implicit order.** The processed line reads the state as `handle` left it, before the re-handle; the change lines read it after the re-handle (test at `EngineDispatchTests.swift:986`); the dropped check reads the dispatcher after `await persist`, since a revocation during the write stops it; `eventHadEffects` must come after `shouldRead`. None of this is written down.

Multiple displays: no change in behavior; the stacking lines are per display and keep their order.

## Acceptance criteria

- [ ] **Pinning tests first:** two tests in `EngineDispatchTests`, one with a stopped dispatcher and one with a running dispatcher, compare the full ordered list of `(category, level, text, private part)` records for `events`, `observing` and `termination` with a literal list. Together they cover every point, and each pair of points that write in the same step. They pass at the base, are seen failing on a deliberate swap, and are committed as `test:` before any change to `Sources/`.
- [ ] **One type:** a new `StepLog` holds every line `process` and its helpers wrote, the five dedupe states and the park-point report. `Engine.swift` has none of `logIfDropped`, `logBrokenInvariants`, `logStacking`, `logChanges`, `observationTransitions`, `stacking`, `openViolations`, `reportedUnmanaged`, `windowsReportedAtParkPoint` or `leftAtParkPoint`.
- [ ] **Named points:** `process` holds no line text and no dedupe logic. It calls `StepLog` at the named points in step order, and the window-server read stays in `process`.
- [ ] **What landed first moves too:** the lines added by `logging-audit-2026-12-02` Issues 11 and 18 and by 02 and 03 of this folder move, each at the point it had.
- [ ] **Nothing changes:** no line changes text, private part, order, level or category. The line builders, `e2e/` and `docs/spec/` are untouched, `Engine.init`'s parameters are the same, and every existing test is unchanged and green.

## Comments

- 2026-12-03: Filed from the log architecture review at 80cca3ff. Line numbers are at that commit and will move with Issues 11 and 18 and with 01-03. The review advised this move only when the next change in `process` hits the mixed log steps; the owner chose to file it now, after Issue 11, which adds two more lines there. The pinning tests add one more place that holds each line's text (review cost C3). Unit tests of `StepLog` on its own, and an in-memory `EventLog` for tests (review cost C5), are another ticket. No `E2E:` line: nothing changes on the desk.
