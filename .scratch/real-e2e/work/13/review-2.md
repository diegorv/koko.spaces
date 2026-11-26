VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `presets-01-review-layout.scenario.ts:324-337`: reads `probedFact("P05", "doesNotFit")` the way build-01's `hudReadable()` does. It takes the HUD path only when `seenByAx === true` and the watch returned texts. Otherwise it judges by `announcedSince` and attaches `shotOf(t, "presets01-c3", desk, "AW")` as `shot`, which `verdictOf` accepts (`fixtures.ts:883`). A PASS with the fact missing becomes `unsure` with "probe fact missing: P05.doesNotFit". `e2e/probed.md:64` holds `doesNotFit.seenByAx: true`, so the HUD path is the live one. |
| 2 | minor | resolved | `presets-04-planning-in-thirds.scenario.ts:73-78,99-103`: Chrome with `minWidth === null` gives `missing: "probe fact missing: P09.chrome"`, which is collected once and turns a PASS into CHECK ahead of the minimums. |
| 3 | minor | resolved | `presets-01-review-layout.scenario.ts:494-501,531-536`: `before` is read right before ⌃⌥⌘M, `afterGather` after the gather's state wait, and `after` after Done. It FAILs only when Chrome-B's window is the focused one, and records any other focus change as a fact. See finding 1 below about the Issue text. |
| 4 | minor | resolved | `fixtures.ts:789-792`: `coding.holds` adds `parkedProblems` for Web's Chrome windows through `withMore`. The fake's hidden-workspace park (`fakes.ts:387-394`) is used only by `src/scenarios-test/*`, and those tests pass. The fix report says the presets-01 build() test failed until the fake parked those windows. That shows the new check can fail. |
| 5 | minor | resolved | `presets-02-my-own-templates.scenario.ts:213-214`: polls `kh.texts` through `waitFor` (1 s cap, `core/poll.ts`'s `until`) for "Another template has this name." and reads `.ok`. |
| 6 | minor | resolved | Issue 41 (`.scratch/real-e2e/issues/41-…`) holds the context-menu driver and the owner's steps for c5 and c6. Issue 13's Comments record that c5 and c6 stay CHECK. The spec has no `## Release gate`, so the manual steps live in Issue 41's text. |

## Acceptance criteria

- [met] The three scenario files and the `coding` and `ownerSplit` desks exist with the steps, checkpoints, Works-as-built lines (spec anchors as written above), `never`, `mayMove` and `leaves` of this Issue. — Unchanged apart from the fixes. `coding.holds` now also judges "A hidden 'Web' holds Chrome-B, parked" (Issue line 34). The c8 focus check is narrowed as the review asked, but the Issue's Comments do not record that narrowing (finding 1).
- [met] Every probe fact is read by key from `app-catalog.probed.ts` or `e2e/probed.md`, and a missing one gives CHECK with its key. — P05.doesNotFit is read by key in c3 and gives CHECK "probe fact missing: P05.doesNotFit". A missing P09 minimum for Chrome in presets-04 gives CHECK "probe fact missing: P09.chrome". P13, P04.contextMenu and P09 were already read by key.
- [met] `cd e2e && bun test && bun run typecheck` passes, and `bun run e2e --list` prints the three ids. — `bun run typecheck` exited 0. The targeted bun tests pass (172 in 18 files, below). The fixes change no ids or tags, so the previous review's `--list` result stands. The full suite is deliver's to run.

## Findings

1. **minor**: `e2e/scenarios/presets/presets-01-review-layout.scenario.ts:512,531-536`
   - **Problem:** c8 now judges "the keyboard never goes to the gathered window". The Issue's checkpoint (line 50) still reads "`kh` focus is the same as before the press (a gather focuses nothing)". The Issue's Comments list every other checkpoint rewrite old → new (lines 118-126), but not this one. A reader of the Issue would expect a stricter check than the code runs.
   - **Fix:** add a Comments line, "presets01.c8: kh focus the same as before → Chrome-B is never the focused window after the Gather or Done; a focus change from the panel is a fact (review 13, finding 3)".

## Checks run

- `cd e2e && bun run typecheck` (bound 300 s): exit 0.
- `scripts/lint.sh` (bound 300 s): exit 0.
- Batch 1 (bound 300 s), 101 pass, 0 fail, 11 files: `src/scenarios-test` (presets, fixtures and scenario-list, with `fakes.ts`), `src/safety/seed.test.ts`, `src/fixtures`, `src/static`, `src/probe/probe.test.ts`, `src/oracles/frames.test.ts`.
- Batch 2 (bound 300 s), 71 pass, 0 fail, 7 files: `src/safety/harness-01.test.ts`, `src/safety/session.test.ts`, `src/run.test.ts`, `src/catalogue.test.ts`, `src/dsl`, `src/selection.test.ts`.
- No command reached its bound (no exit 124).
- No test was weakened or deleted (`git diff e912e17a..HEAD` touches no test file other than the fake).
- Not run: the full suite (deliver's), `swift build` (no Swift file changed), and any live run. The changed judge bodies (c3, c8, presets-02 c2 and presets-04 `placedProblems`) are checked only by the typecheck, the lint and the fake-driven tests.

## Resolution

1. minor, presets01.c8 focus rewrite: fixed. Issue 13's Comments now carry the old → new line for presets01.c8 ("`kh` focus is the same as before the press" → Chrome-B is never the focused window after the Gather or Done; a focus change from the panel is a fact).
