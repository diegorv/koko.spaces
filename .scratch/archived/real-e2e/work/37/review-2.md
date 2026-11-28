VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | rejection stands | Item D (the Chrome window that does not close at teardown) can only be classified from a live run. The branch adds the diagnostic the review asked for: `e2e/src/drivers/apps.ts:245-251` now says on screen, off screen or closed just after the cap. The Issue's Comments say D stays open until Issue 09's next run. No agent can do more here. |
| 2 | minor | resolved | `apps.ts:245` reads `listed()` once into `last`. When it is `undefined` the message says "it closed just after the cap", and the off-screen text names minimized, another Space and ordered out. The new fake `goneAtUnsaved` (`apps.test.ts:220-223`) removes the window during `kh unsaved`, after the cap. The case at `apps.test.ts:549-553` would fail on the old code, which printed "it is still on screen". The other three message cases (lines 541, 547, 557) still assert the exact text. |
| 3 | minor | resolved | `FakeRun.drag` records `plan.from` (`fakes.ts:263`). The fake `grab` returns `(x + 0.8w, y + 6)` from the current frame, so the moved frame `{200, 557, 900, 333}` gives `{920, 563}`. A grab read before `belowPanel` would give y 213 from the frame `{200, 207, 900, 600}`. The test at `fixtures.test.ts:324` asserts `{ x: 920, y: 563 }`, so it can fail. |
| 4 | nit | rejection stands | The Issue still has no `- [ ]` checklist, so `review-lint` cannot find any criteria. No change to code. |

## Acceptance criteria

## Checks run in this re-review

- `cd e2e && bun test src/drivers/apps.test.ts src/scenarios-test/fixtures.test.ts`: exit 0, 38 pass, 0 fail. `fakes.ts` is used only by `fixtures.test.ts`.
- `cd e2e && bun run typecheck`: exit 0.
- `swift build --build-tests && scripts/lint.sh`: exit 0. The fixes touch no Swift.
- No command hit the runner's bound (no exit 124). The full suite was not run here; deliver runs it.
- Scope: commit c66745ec touches only `apps.ts`, `apps.test.ts`, `fakes.ts` and `fixtures.test.ts`, all in the Issue's **Files** list, plus the workflow's own `review.md`. No test was weakened. The one changed assertion (`apps.test.ts:547`) follows the new off-screen text.

## Findings

1. minor — `.scratch/real-e2e/issues/37-day-01-seats-after-a-panel-layout-and-a-chrome-drag-and-gh-brought-into-the-wrong-workspace.md:33`. Item D is still not classified, and its cause is still unknown. This was carried over from round 1, and the branch cannot fix it without a live run. Fix: on Issue 09's next run, use the new on-screen, off-screen or closed-after-cap line to classify D, then fix the close path or file it as a koko bug.
2. nit — `.scratch/real-e2e/work/37/review-2.md:1`. The Issue has no `- [ ]` acceptance checklist, so the checklist section above is empty, and `relay review-lint` fails (exit 1) with: `relay: no acceptance criteria in .scratch/real-e2e/issues/37-day-01-seats-after-a-panel-layout-and-a-chrome-drag-and-gh-brought-into-the-wrong-workspace.md`. Fix: none in this file; a later Issue of this kind could carry a checklist.
