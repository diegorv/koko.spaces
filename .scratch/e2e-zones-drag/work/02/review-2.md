VERDICT: CHANGES_REQUESTED

Re-review round 2 of the fixes after ca71e5cc: 758f5fc5, 7d0a4c12, 76531093, 2b8cab71 (`e2e/native/kh/DragPlan.swift`, `Mouse.swift`, `SelfTest.swift`, `e2e/scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts`, `e2e/src/drivers/kh-types.ts`, `e2e/src/scenarios-test/scenario-list.test.ts`, and the work records).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | blocker | resolved | The hold and its re-posted drags are gone. After a `no_resize` read, `Mouse.swift:223-236` waits up to `lateResizeWaitMs` (300 ms) with no event posted. koko reads the grabbed frame only on `.dragged` and `.up` (`Sources/KokoPlatform/Pointer/PointerService.swift:184-190`), so it cannot latch `.resizing` from a late frame during the wait. A late resize read in the wait goes on with the remaining steps as a normal drop, so koko takes it as the resize it is. A window that never resizes gives up as on main. `lateResize` (`DragPlan.swift:138-142`) has 10 rows in `kh selftest` (`SelfTest.swift:345-355`). My mutation, which never returns `.followed`, failed 4 of them (102301 goes on, 104752 goes on at 112 ms, a resize read at 304 ms, 3 pt is a resize). Left open, and acknowledged by the fix step: a window that resizes after the 300 ms wait, between the last read and `giveUp`'s single drag back, can still latch koko as before. That is the live criterion 1. |
| 2 | blocker | resolved | c10, c11 and c12 now go through `splitNotRestored` (`zones-01…scenario.ts:155-158`, `:472`, `:496`, `:512`). It returns `?` when `ctx.d5` is set with no `drag`. `scenario-list.test.ts:268-276` judges all three with a refused `d5` and expects CHECK with the reason. Without the gate, `halfAgain` and `midday.holds` judge the midday fake state, so the test can fail. The existing empty-context tests still judge as before. A related gap the fix did not cover, c9, is new finding 1 below. |
| 3 | minor | resolved | `giveUp` (`Mouse.swift:170-178`) is back to main's immediate drag back and mouse-up. The wait is only in the `.edge` `no_resize` branch, so `window_not_following` and `tear_off` are unchanged from main. |

## Acceptance criteria

- [not met] A drag kh refuses leaves the window's frame and koko's layout as they were before the press, also when the window resizes after kh's check (live, after the merge). — Owner-only: zones-01 on the owner's Mac, after the merge. In the code, a late resize within 300 ms of the check no longer becomes a refusal. kh finishes the drag, and koko gets no read of the late frame before kh decides. A resize later than 300 ms still meets `giveUp`'s drag back, as on main.
- [not met] After a refused drag, the scenario's later checks do not FAIL because of that drag (live, after the merge). — Owner-only live check. In the code, c10-c12 are now `?` after a refused step-5 drag. c9 (step 6) still judges the split against exactly half and FAILs whenever step 5's drag back to half was refused and step 6's drag was not (finding 1).

## Findings

1. **major**: `e2e/scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts:455` (c9 `outer-edge-floats`), via `floats` at `:176`. `floats` checks `zoneWidthProblem(ai, 1, 0.5)`, so c9, like c11, needs step 5's drag back to half. Suppose `ctx.d5` is refused (a window that resizes after the 300 ms wait, or one that never resizes) and step 6's outer-edge drag is not refused. Then Ai's split is still the tenth from `dropAt(t, 0.03)`, and c9 FAILs with "zone 1 width 0.1…, not exactly 0.5". That FAIL comes from the refused drag, not from koko, which is what criterion 2 rules out. Run 102301 only escaped it because step 6 was refused too. Fix: gate c9 the same way, `return splitNotRestored(ctx, "<c9 expected>") ?? floats(t, ctx, ctx.d6, "an outer-edge resize")`. Add c9 to the `scenario-list.test.ts` test that judges c10-c12 with a refused `d5`; that test needs a `d6` with a drag, or c9 is `?` for the d6 reason and the test proves nothing.
2. **minor**: `.scratch/e2e-zones-drag/issues/02-a-drag-kh-gives-up-on-still-lands-when-the-window-resizes-late.md:17`. The Issue still says "A refused drag still ends as `no_resize` and its checks stay `?`; making the drag go through is Issue 01's." This branch now makes a drag whose window resizes within 300 ms go through (`lateResizeMs` in the result), and Issue 01's table lists run 104752 ("late resize") as one of its refusals. The scope change is only recorded in `work/02/review.md` and `discovery.md`. Fix: add a dated line under the Issue's `## Comments` saying that late resizes within 300 ms now land, from Issue 02. That way Issue 01 and the owner do not treat 104752-type refusals as still open.

## Checks run

- Typecheck `swift build --build-tests && scripts/lint.sh` (relay timeout 540): exit 0.
- `bun run e2e:build` in `e2e/` (relay timeout 540): exit 0. kh was rebuilt from the restored source after the mutation, and `kh selftest` exited 0.
- Test files: 2 cited from records, 3 run by me.
  - Passed at this tree, relay record: `bun run typecheck` (cwd `e2e`), and `bun test src/scenarios-test/scenario-list.test.ts` (cwd `e2e`).
  - Run by me: `bun test src/drivers/kh.test.ts` (20 pass, 0 fail; runs `kh selftest` through the binary), `bun test src/scenarios-test/catalogue-layout.test.ts` (13 tests, 0 fail), `bun test src/static/scenario-lint.test.ts` (5 tests, 0 fail). All exit 0.
- Mutation: in `lateResize`, made the `.followed` branch unreachable, rebuilt kh, and ran `.build/kh selftest`. It exited 1 with 4 `lateResize` rows failing. I restored the source from a saved copy (`git status` clean) and rebuilt.
- No command reached its runner bound (exit 124).
- Not run: the full suite (the ship driver runs it) and any live zones-01 run (owner's Mac).
