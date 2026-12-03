# Review: 04, the step's log lines leave `Engine.process`

Checked against the main checkout at HEAD (`d89ec751`). `Sources/` has not changed since 80cca3ff (`git diff --stat 80cca3ff HEAD` touches only `.scratch/` and `e2e/src/build-native.test.ts`). Read-only: nothing was built or run.

## Verdict: CHANGES_REQUESTED

Every file:line claim in the ticket, discovery and notes is right at 80cca3ff: `process` :451-589, the blocks :472-493 / :537-538 / :541 / :543 / :570 / :573-581 / :582 / :584 / :586, the properties :178 / :187 / :189 / :192 / :195 / :216, the default :249-253, the helpers :591-656, the doc :433-444, `Engine+Termination.swift:40-46`, the test helper :73-89 and every test anchor (:758 … :1479, :120, :986). Issue 29 changed only `watchTrustAndTiling`. The shape builds under the project rules: the `@MainActor struct` stored as an `@ObservationIgnored private var` on the `@MainActor @Observable` Engine, the `@MainActor` park-point closure called from a mutating method, `EventLog: Sendable` with a shared `EventLogFile` class, no `async` in `StepLog`, and `Engine.init` unchanged. No test reaches a moved member except through `Engine.init` (`git grep` outside `Engine.swift` finds only `EngineDispatchTests.swift:33, :120` and the `leftAtParkPoint.windows` asserts). So "every existing test unchanged" is realistic. The format is right, and the work fits one context.

What blocks approval: the proof. The pinning tests, as planned, miss two of the four order traps the ticket names and one pair of points. A natural "cleanup" by the build agent, such as merging the three `dispatching` calls into one above the quit branch, would pass every test.

Counts: blocker 0, major 1, minor 5, nit 3.

---

## Major

### M1. The planned pinning tests miss two of the named traps and one pair of points

**Where:** ticket, acceptance criterion 1 ("Together they cover every point, and each pair of points that write in the same step"). Discovery, Plan steps 2-4.

**Evidence:**
- **`dispatcherRunning` read after `persist`.** Ticket "Implicit order", bullet 3, and discovery Risks, bullet 1. No scenario in steps 2-3 revokes trust during the write. Without a revocation, reading `effectDispatcher.isRunning` before or after `await persist(...)` (`Engine.swift:549`) writes the same lines. Merging the three `logIfDropped` calls (`:543`, `:570`, `:584`) into one call above `if case .quit` (`:540`) would pass both pinning tests and every existing test. No existing test holds a write and revokes trust: `EngineTrustTests` revokes only outside a step. The seams exist: `FakeRuntimeStateFile.holdsWrites` / `release()` (`Tests/KokoPlatformTests/Support/FakeRuntimeStateFile.swift:22, :44`) and `FakeTrustSource.report(_:)` (`Support/FakeTrustSource.swift:20`). `trustRead(false)` stops the services synchronously (`Engine+Trust.swift:23-26`). `launchedEngine(loggingTo:…)` builds its `FakeTrustSource` inline (`EngineDispatchTests.swift:80`), so the test needs its own handle on it.
- **`eventHadEffects` after `shouldRead` on the observed path.** Discovery Risks, bullet 2. In both planned scenarios, the observation with effects already reads because an earlier non-observed event had effects (`newWorkspace` before the :814 scan, `switchTo` before the :1398 scan). So swapping `:580` and `:581` changes no line. `StackingLines.Tracker.shouldRead` resets `hadEffects` when it reads (`StackingLines.swift:58-64`). With the wrong order, the read moves from observation k+1 to observation k. The stacking line carries the reading observation's number (`"\(index) stacking display …"`, `:77`), so a literal list catches the swap only if the on-screen order changes before observation k. The existing test :1212 covers only a non-observed event with effects.
- **Pair `dispatching` → `reparked`.** The dropped line needs a stopped dispatcher (test A). The park-point line, as planned, comes only from the :1398 scan with a running dispatcher (test B). No planned step writes both, so the criterion's "each pair of points that write in the same step" is not met. `changed` → `reparked` is also not planned in one step.

**Fix:** replace acceptance criterion 1 with:

> - [ ] **Pinning tests first:** tests in `EngineDispatchTests` compare the full ordered list of `(category, level, text, private part)` records for `events`, `observing` and `termination` with a literal list: one test with a stopped dispatcher, one with a running dispatcher. Between them they include:
>   - every point;
>   - each pair of points that can write in one step: `handled`/`changed`, `handled`/`dispatching`, `changed`/`dispatching`, `dispatching`/`reparked`, `dispatching`/`stacked`, `reparked`/`stacked`, `changed`/`reparked`;
>   - an observation with effects that follows a quiet read, with the on-screen order changed before it, so the stacking line's number shows that the next observation read (pins `eventHadEffects` after `shouldRead`);
>   - an event whose state write is held (`FakeRuntimeStateFile.holdsWrites`) while trust is revoked, then released, whose dropped line is written (pins the dispatcher read after `persist`).
>
> They pass at the base. They are seen failing on each deliberate swap: invariants before changes, park point after stacking, `eventHadEffects` before `shouldRead`, and the dispatcher read before `persist`. They are committed as `test:` before any change to `Sources/`.

Add to discovery Plan step 2: "…and a scan in which a shown window of the shown workspace is seen at its park point (moved there with `windowSystem.move`) while the scan's effects are dropped (`dispatching` then `reparked` in one step)". Add to step 3: "…then a quiet scan, a changed `onScreenWindowListOverride`, and a scan with effects; then an event whose write is held while trust is revoked, then released". In step 4, list the two new deliberate swaps.

---

## Minor

### m1. Criterion 2 contradicts "`Engine.init`'s parameters stay the same"

**Where:** ticket, acceptance criterion 2 ("`Engine.swift` has none of … `windowsReportedAtParkPoint` or `leftAtParkPoint`"). Discovery notes, acceptance criteria bullet 1.

**Evidence:** `leftAtParkPoint` is also a parameter of `Engine.init` (`Engine.swift:230`), and the init doc names it (`:218`). Criterion 5 and Decision 3 keep the init's parameters, and `EngineDispatchTests.swift:120` passes `leftAtParkPoint:`. Read literally, criterion 2 makes the agent rename the parameter and break criterion 5, or makes a reviewer's `grep` fail. `stacking` also appears in `process`'s doc (`:440-443`).

**Fix:**

> - [ ] **One type:** a new `StepLog` holds every line `process` and its helpers wrote, the five dedupe states and the park-point report. `Engine.swift` declares none of `logIfDropped`, `logBrokenInvariants`, `logStacking`, `logChanges`, `observationTransitions`, `stacking`, `openViolations`, `reportedUnmanaged`, `windowsReportedAtParkPoint` or the stored `leftAtParkPoint`. `Engine.init` keeps its `leftAtParkPoint:` parameter and hands it to `StepLog`.

### m2. "The lines added by … 18 and by 02 and 03" names lines that do not exist in `process`

**Where:** ticket, `**Order:**` paragraph ("Issues 11 and 18, which add lines to this path"), and acceptance criterion 4.

**Evidence:**
- Issue 18 adds no line to `process`. Its mouse-tap line is in `LiveMouseTap.swift`, its `hotkeys off: recording` / `hotkeys on: recording ended` lines in `Engine+Settings.swift:261-268`, the refusal in `CarbonHotkeyRegistry.swift:59`, and the drop fields inside `DragLines.drop`, a builder this ticket must not touch.
- 02 adds an input, not a line in `process`: the drop report through `handle`'s inout overload into `logChanges` (`work/02/discovery.md:10`).
- 03 adds an input inside `logChanges` (`before.observationGate(for:)` at `Engine.swift:648`, `work/03/discovery.md:12`).
- Only Issue 11 adds lines to `process`.

The current wording invites the agent to move Issue 18's recording lines out of `Engine+Settings.swift`, or to hunt for lines that do not exist.

**Fix:** in the Order paragraph, replace "which add lines to this path" with "(11 adds the switch and front-window lines to this path; 18 changes only text that `DragLines` builds)". Replace criterion 4 with:

> - [ ] **What landed first moves too:** `logging-audit-2026-12-02` Issue 11's switch and front-window lines move, each at the point where 11 wrote it. 02's drop report (the value `handle` hands out on a mouse-up) and 03's observation gate become inputs of `changed`. Issue 18 adds nothing to `process`: its drop fields stay in `DragLines`, and its recording lines stay in `Engine+Settings.swift`.

In criterion 5, add "and any line builder Issue 11 added" after "`StackingLines`)".

### m3. The `changed` signature in the discovery predates 02's decided design

**Where:** discovery, "Files that change", bullet `changed(by:index:from:to:)`. Notes, Options row A ("The drag-outcome sibling may add a parameter to `changed`") and the paragraph under the table ("may add an input to 4 if the outcome comes out of `handle`").

**Evidence:** 02's decision is settled: "The report travels through `handle`'s inout overload, beside `acceptedFreePlacement`" (issues/02, Decisions bullet 3; `work/02/discovery.md:10`: "the report goes from `handle` to `logChanges` and `DragLines.mouseUp`"). Issue 11's front-window line is written only "with no effects", so wherever 11 writes it, it needs the effects.

**Fix:** replace the bullet with:

> - `changed(by:index:from:to:drop:)`: the drag, change, transition and unmanaged lines, then the invariants (`:537-538`). `drop:` is 02's report from `handle`'s inout overload (nil when `isReadBeforeKokoParked` skips `handle`). If Issue 11 wrote its lines here, it also takes `effects:`.

In the notes, change "may add a parameter" and "may add an input" to "adds".

### m4. The dispatcher's own `events` lines sit between the points and are not mentioned

**Where:** notes, the paragraph under the log-steps table ("Lines that `persist`, `writeSettings` and the dispatcher write come from tasks and from the dispatcher's own code, not from these steps"). Discovery, Risks.

**Evidence:** inside the step, between `dispatching` and `reparked` / `dispatched`:
- `dispatchReparks` writes `dropped park of window <k>: move pending|landed after the observation` in category `events` (`EffectDispatcher.swift:136, :140`), and the re-park cap line in `effects` (`:82`).
- `dispatch` writes `movePointer` / `movePointer skipped: already on the display` in `events` (`:238, :242`, via `enqueue`, not a lane).

All of these run synchronously in the step. The pinned literal lists will contain them. They are also the only lines that make "`reparked` after `dispatchReparks`" visible in the day file. Only the drain tasks' failure lines are asynchronous, and they are in `effects`, which the tests leave out.

**Fix:** replace that sentence in the notes with:

> `persist` and `writeSettings` write from tasks, in categories the pinning tests leave out. The dispatcher writes some `events` lines synchronously inside the step: `dispatchReparks` writes `dropped park of window …` (`EffectDispatcher.swift:136, :140`), and `dispatch` writes `movePointer…` (`:238, :242`). They stay in `EffectDispatcher`, appear in the pinned lists, and fix `reparked` after `dispatchReparks` and `dispatching` before both dispatch calls. Its failure lines come from the lanes' tasks, in `effects`.

Add the same sentence as a bullet under discovery Risks.

### m5. No criterion checks the ticket's purpose: constraints written down

**Where:** ticket, "What to build" ("so the order constraints that are implicit today are written in its signature and docs") and acceptance criteria.

**Evidence:** criteria 2-5 check that code moved and that nothing changed. None checks that a constraint is written anywhere. A `StepLog` with bare method docs meets every criterion and leaves the Problem bullet "None of this is written down" true.

**Fix:** add after criterion 3:

> - [ ] **Constraints written:** each `StepLog` method's doc says where it must be called and why:
>   - `handled`: after `handle`, before the renumber re-handle;
>   - `changed`: after the re-handle, before `didHandle`, the quit branch and `persist`;
>   - `dispatching`: right before each dispatch, after `persist` on the normal path, with the dispatcher read at that moment;
>   - `reparked`: after `dispatchReparks`, with `eventHadEffects` after `shouldRead`;
>   - `stacked`: after the window-list read, last in the step.
>
> `process`'s doc names the points.

---

## Nits

### n1. "Seven places" lists eight

**Where:** ticket, Problem bullet 1, "**Log steps in seven places.**"

**Evidence:** the bullet lists eight places: :472-493, :537-538, :541, :543, :570, :573-582, :584, :586. The evaluation's seven (`work/evaluation.md:70`) left out the non-observed dropped line (`:584` now). After 01 removes `:541`, seven remain.

**Fix:** "**Log steps in eight places** (seven once 01 removes the quit's line)."

### n2. A conditional about `logArrangementSavedAtQuit` that 01 already settles

**Where:** discovery, "Defaults taken", bullet 3 ("If the sibling ticket keeps `logArrangementSavedAtQuit`…"). Notes, table row 6 ("The sibling ticket may remove it").

**Evidence:** 01 blocks 04, and its criterion 2 says "`logArrangementSavedAtQuit` and its call in the `quit` branch are gone". After 01 nothing in `process` writes `termination`. Keeping that category in the pinned list is still useful: it checks that none comes back.

**Fix:** replace the bullet with "01 removes `logArrangementSavedAtQuit`; keeping `termination` in the pinned categories checks that `process` writes none." In row 6, replace "may remove it" with "removes it".

### n3. Two more doc places describe the moved park-point step

**Where:** discovery, "Files that change" ("The log paragraph of the doc on `process` (`:433-444`)…"), and Risks (the ADR-0005 link).

**Evidence:**
- `process`'s doc also describes the park-point report at `Engine.swift:416-417` ("After it, each window it saw left at its park point is reported; the state from before it is asked, so a window it restores is not one.").
- `docs/spec/parking-and-rescue.md:131` cites `Engine.swift:216` (`windowsReportedAtParkPoint`, correct at HEAD) as evidence for the once-only report. After the move it points at the wrong file, and `docs/spec/` is untouched by decision.

**Fix:** change the discovery bullet to "The log sentences of the doc on `process` (`:416-417`, `:433-444`) name the points; their detail moves to `StepLog`'s docs." Add to Risks: "`docs/spec/parking-and-rescue.md:131` cites `Engine.swift:216`, which moves to `StepLog.swift`; like the ADR-0005 link, it is not fixed here."

---

## Checked and fine

- Order constraints in the notes table, against the code: re-handle `:529-536`, `didHandle` `:539`, quit branch `:540-548` (dispatching after `cancelTitleWrite`, before `dispatch` and `waitForEffects`), `persist` `:549` / `:546`, revision bump in the `defer` at `:454` after the stacking `await`.
- No log in `discardPendingMove`, `acceptForeground` (no `send`, so `queuedEventCount` is not moved before the processed line), `updateVariantDefinitions`, `renumberRuleSettings`, `cancelTitleWrite` or `bumpRevisionIfChanged`. `parkedByEvent` and `handledEventCount` are correctly left on the Engine: they are not log-only.
- Blocking: 01, 02 and 03 in `Blocked by`; 11 and 18 in the Order paragraph and README D3, since relay reads only this folder's numbers.
- Format: `# 04: …` title; `**Status:**` and `**Blocked by:**` in column 0; `## Comments` last; the multi-display line present; no `E2E:` line, with the reason in Comments.
- Size: one `StepLog.swift` of about 150 lines, about 25 changed lines in `Engine.swift`, and two or three pinning tests. It fits one fresh context even with the M1 additions.
