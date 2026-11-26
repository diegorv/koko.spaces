VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `e2e/src/drivers/apps.ts:243-249`: `isClosed` catches only `KhFailed` from `kh.appUnsaved`. It returns true when a fresh `listed()` is `undefined` or `registry.lstartOf(w.pid)` no longer equals `w.lstart` (`lstartOf` gives `null` for an exited pid), and rethrows anything else. `KhFailed` comes from `kh.ts`, which does not import `apps.ts`, so there is no import cycle. The new test "a window whose process exits between the CG read and the AX read of the close wait counts as closed" (`apps.test.ts:749-758`) orders the sink out and makes the fake's `appUnsaved` remove the pid and throw `KhFailed(... not found)`. `closeWindow` then returns "closed" after one `kh unsaved` call. On the old code, `until` passes on the probe's throw, so this test fails there. |
| 2 | minor | resolved | `apps.ts:264` now prints `it is off screen but still among ${row.name}'s AX windows (minimized or ordered out)`. Both tests that asserted the old text (`apps.test.ts:557`, `:591`) now assert the new text, and they still check the same cases. `grep "off screen (minimized" e2e/src` finds nothing. |
| 3 | nit | rejection stands | The Issue has no `- [ ]` checklist (checked with grep), so `review-lint` cannot find any criteria. Nothing in the code can fix that. |

## Acceptance criteria re-checked

## Checks run in this review

- `cd e2e && bun test src/drivers/apps.test.ts src/drivers/wire.test.ts src/safety/session.test.ts src/probe/probe-bodies.test.ts` exited 0: 59 pass, 0 fail.
- `cd e2e && bun run typecheck` exited 0.
- `swift build --build-tests && scripts/lint.sh` exited 0.
- No command hit the runner's bound (no exit 124). The full suite was not run here; deliver runs it. Nothing was run live.

## Regressions and scope

- No test was weakened or deleted. The two changed assertions check the same paths with the reworded line.
- The fix diff (`42177b22..HEAD`) touches only `e2e/src/drivers/apps.ts` and `apps.test.ts`, which are in the Issue's Files list, plus the workflow record. There is no scope creep.
- The post-cap `kh.appUnsaved` call for the sheet check (`apps.ts:254`) still has no guard. It runs only after the close cap has already failed, and that path throws either way, so the failure is the same and only the message differs. This is a note, not a finding.

## Findings

1. nit: `.scratch/real-e2e/work/38/review-2.md`. `relay review-lint` fails with `relay: no acceptance criteria in .scratch/real-e2e/issues/38-a-closed-chrome-window-stays-in-the-cg-list-off-screen.md` (exit 1) because the Issue has no `- [ ]` checklist, so the checklist above is empty. Fix: none in the code. Deliver notes it.
