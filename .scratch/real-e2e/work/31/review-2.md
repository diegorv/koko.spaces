VERDICT: APPROVED

Re-review, round 2, of the fixes in d2423d73 (`git diff 7b48339c..HEAD`) for the findings in `review.md`.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | `fixtures.ts:567-569`: the focus can move again after the re-assert | resolved | `postKey` (`e2e/scenarios/fixtures.ts:567-572`) now calls `stable(...focusedDisplay, { reads: 3, everyMs: 150, capMs: 2_000 })` after `ensureArmed` returns true, before `reassert` / `focusWindow`. `stable` (`e2e/src/core/poll.ts:27-44`) needs 3 equal reads in a row, so the value must hold for 300 ms. The fake (`e2e/src/scenarios-test/fakes.ts:153-176`) now leaves the activation pending 15 ms after `ensureArmed` and applies it on the next `state()` / `focused()` read past that time, or at the latest in `press`. Mutation check: in a scratch copy of `e2e/` with the `stable` line removed, `bun test src/scenarios-test/fixtures.test.ts` exited 1 on exactly "a global hotkey that arms the hotkeys first still goes to the display the step named" (7 pass, 1 fail). The copy was deleted afterwards. |
| 2 | nit | `kh.ts:306-307`: the comment in `press` held only for `postKey` | resolved | The comment (`e2e/src/drivers/kh.ts:306-308`) now says a caller that needs a display focused arms and sets its focus first, and names the direct callers. A grep for `global: true` outside tests finds exactly those: P04 (`p04-build-panel-ax-tree.ts:46`), P05 (`p05-hud-text-by-ax.ts:105`), P08 (`p08-open-b-vs-dock-click.ts:58`), P13 (`p13-pid-posted-text-reaches-prompt.ts:14`) and build-01 (`build-01-koko-starts-with-nothing.scenario.ts:352`), plus `postKey` itself. Comment-only change. |
| 3 | nit | the Issue had no acceptance-criteria checklist | resolved | The Issue file now has `## Acceptance criteria` with four items, matching the two fixes and their tests as the Issue body describes them. |

## Acceptance criteria

- [met] `postKey` arms the hotkeys before its focus check and focuses the step's display or window again after arming, so a global hotkey that arms first goes to the display the step named — `e2e/scenarios/fixtures.ts:567-572`: `ensureArmed` first, then the 300 ms settle wait, then `reassert` or `focusWindow`, then `pollFocus` and the window check right before the post. The fixtures test passes, and fails without the settle wait (mutation above).
- [met] Test (fake koko and fake kh, closing the sink moves the focus to the other display): "a global hotkey that arms the hotkeys first still goes to the display the step named" — `e2e/src/scenarios-test/fixtures.test.ts:116`. The fake moves the focus to the other display 15 ms after `ensureArmed` returns (`fakes.ts:163-170`). It covers the global and the window branch and checks that an already-armed post sends no second re-assert. Passes.
- [met] build01.c8 counts as a border only a layer-3 window wider and taller than 1 pt on a display — unchanged since round 1 (`shownBorders`, `e2e/scenarios/fixtures.ts`, used by build01.c8); round 1 verified it, and the fix commit does not touch it.
- [met] Test with the live run's 0 × 0 window at x 0, y 956 — `fixtures.test.ts:139-146` uses `{ x: 0, y: 956, w: 0, h: 0 }`. Passes.

## Checks run (this review)

- `cd e2e && bun run typecheck`: exit 0.
- `bun test src/drivers/kh.test.ts src/scenarios-test/fixtures.test.ts src/probe/probe.test.ts src/probe/probe-bodies.test.ts src/scenarios-test/scenario-list.test.ts`: exit 0, 54 pass, 1 skip, 0 fail. The skip is "kh selftest passes through the compiled binary" because `e2e/.build/kh` is not built. These are the test files of the code the fixes change and the tests that import kh or the fakes.
- Mutation check of finding 1: exit 1 on the named test (see the table).
- No Swift files changed, so `swift build --build-tests && scripts/lint.sh` was not run again. Round 1 ran it at exit 0.
- No command reached its bound (no exit 124). The full suite is deliver's to run.
- No test was weakened or deleted. The fix touches only `fixtures.ts` (the wait and its comment), a comment in `kh.ts`, the fake, and the workflow's records.

## Findings

No open or new findings.

Not verified: the 300 ms hold is tested only against the fake's 15 ms activation. If a real activation lands more than about 300 ms after the sink closes, `stable` can settle before it does. The `pollFocus` after the re-assert would not catch that either. Also, `postKey` ignores a `stable` that times out at 2 s and goes on. Issue 09's next live run has to confirm this, so it is not a finding here.
