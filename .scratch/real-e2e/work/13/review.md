VERDICT: CHANGES_REQUESTED

## Acceptance criteria

- [met] Test first: every case above fails before the change and passes after. — I checked it in a scratch worktree. At 3aa85a69 (desks, no scenarios), HEAD's `presets.test.ts` fails the 8 scenario cases (lint, checkpoints, `--list`, no Return/Esc, the three build() cases, holds()). With main's `scenarios/fixtures.ts`, `presets.test.ts` fails to load (`SyntaxError: Export named 'coding' not found`) and `seed.test.ts` fails 2 cases. At HEAD all of them pass.
- [met] The three scenario files and the `coding` and `ownerSplit` desks exist with the steps, checkpoints, Works-as-built lines (spec anchors as written above), `never`, `mayMove` and `leaves` of this Issue. — `e2e/scenarios/presets/presets-0{1,2,4}-*.scenario.ts` and `coding`/`ownerSplit` in `fixtures.ts:779-847` exist. They have every checkpoint name, in order, and the owner's whys (asserted in `presets.test.ts`). presets-01's mayMove is [herdr, GitHub Desktop], and each scenario has its never and leaves. The asBuilt lines sit on c8/c11 (`#Seats: which app goes in which zone`) and c9 (`#Variants`) in the heading form the lint requires. The rewrites follow the owner's seat decision and are listed old → new in the Issue's Comments. I checked them against `docs/spec/build-mode-and-templates.md` "Seats": a variant change gathers nothing, the panel has a Gather button (`BuildModePanelView.swift:55`), a gather and a send touch no seat, and a window that joins by a send goes to its seat. c5/c6 are always CHECK (finding 6).
- [met] No checkpoint computes an expected rect from koko's `visibleFrame` or koko's fractions; the desks and scenarios take the rects from `kh displays`, the seeded inset and the plan. — Every rect is `Z`/`V`/`A` of `desk.<side>.d` (kh displays) and `desk.inset`, times the plan's fractions (`splitAt`, `THIRDS`, `FULL`, `TWO_THIRDS`). koko's fractions are compared with the plan (±0.003, ±1e-4) and add their point offset only as slack on the tolerance (`checkFacts` `slack`, `stackProblems`, presets-02 c3), never to the expected rect.
- [not met] Every probe fact is read by key from `app-catalog.probed.ts` or `e2e/probed.md`, and a missing one gives CHECK with its key. — P13 (`typeInto`), P04.contextMenu (`menuSkip`) and P09 (`spec(app).minWidth`) are read by key. presets-01 c3 never reads P05: it takes the HUD or announce path from whether the `kh windows texts` watch threw (finding 1). In presets-04, a missing P09 minimum gives no CHECK (finding 2).
- [met] No `sleep` outside `core/poll.ts` (the existing no-sleep self-test passes). — `src/static/no-sleep.test.ts` passes. Every wait goes through `waitMs`/`waitFor`/`waitState` on `core/poll.ts`.
- [met] `cd e2e && bun test && bun run typecheck` passes, and `bun run e2e --list` prints the three ids. — The targeted bun tests pass (172 tests in 18 files, listed below). `bun run typecheck` exits 0. `swift build --build-tests && scripts/lint.sh` exits 0. `bun run e2e --list` exits 0 and prints presets-04, presets-01 and presets-02 with `presets,full` (and `corners` on presets-04 only). The full suite is deliver's to run.

## Findings

1. **major**: `e2e/scenarios/presets/presets-01-review-layout.scenario.ts:296,323-327`
   - **Problem:** c3 chooses between the HUD text and the announce line by whether `hudWatch` returned null (the watch threw), not by P05, as the Issue's HUD note says ("when the probe says AX reads the HUD …"). Three failures follow:
     - When P05 is missing there is no CHECK "probe fact missing: P05.doesNotFit".
     - When P05 says AX cannot read the HUD but the watch still answers, c3 FAILs with "no HUD line naming GitHub Desktop" and never falls back.
     - The fallback takes no screenshot, though the Issue asks for "the `announce on <screen>` line plus a screenshot".
   - **Fix:** read `probedFact("P05", "doesNotFit")` as build-01's `hudReadable()` does. When it is undefined, make c3 CHECK "probe fact missing: P05.doesNotFit". When `seenByAx` is false, judge by `announcedSince` and attach `shotOf(t, "presets01-c3", desk, "AW")` as the verdict's `shot`.
2. **minor**: `e2e/scenarios/presets/presets-04-planning-in-thirds.scenario.ts:72-76`
   - **Problem:** `placedProblems` reads an unprobed `minWidth` (null) as "no minimum". Should P09.chrome go missing, c1–c6 judge Chrome-P at the plain third and never give CHECK "probe fact missing: P09.chrome", which the Issue and the other scenarios require (day-03:382, zones-01:101).
   - **Fix:** when `appOf[role] === "chrome"` and `minW === null`, return a CHECK with "probe fact missing: P09.chrome".
3. **minor**: `e2e/scenarios/presets/presets-01-review-layout.scenario.ts:482,497,522`
   - **Problem:** c8's "kh focus is the same as before" compares the focus read before the step's first ⌃⌥⌘L with the focus after the panel's Done. In between, `postKey`'s arming and re-assert for ⌃⌥⌘M and the build panel itself can move the keyboard. c8 can then FAIL live even though the gather focused nothing.
   - **Fix:** read `before` right before ⌃⌥⌘M. Judge that Chrome-B is not the focused window after Gather. When only the panel moved focus, record the difference as a fact rather than a FAIL.
4. **minor**: `e2e/scenarios/fixtures.ts:779-788` (`coding.holds`)
   - **Problem:** the Issue's holds() says "A hidden 'Web' holds Chrome-B, parked". `checkFacts` skips frames for hidden workspaces, so a Chrome-B left visible on a display passes holds().
   - **Fix:** in `coding.holds`, add `parkedProblems(t, desk, [chromeB.windowID], "Chrome-B")` through `withMore`.
5. **minor**: `e2e/scenarios/presets/presets-02-my-own-templates.scenario.ts:210-213`
   - **Problem:** c2 reads "Another template has this name." from one `kh texts` snapshot taken right after the name is typed. SwiftUI redraws the prompt after the value changes, so the snapshot can miss the text and c2 FAILs wrongly.
   - **Fix:** poll with `waitFor(t, …, 1_000, …)` until the text appears, or use `hudWatch` started before typing.
6. **minor**: `e2e/scenarios/presets/presets-02-my-own-templates.scenario.ts:121-126,368-417`
   - **Problem:** c5 (rename) and c6 (overwrite) can never pass. Steps 6–7 only open the panel and press Done, so no lane exercises renaming or overwriting a template. "Two pane" is never made, and the Issue's leaves cannot hold. The reason is recorded and comes from P04.contextMenu read by key, so this is a gap, not a hidden failure.
   - **Fix:** open a follow-up Issue for a context-menu driver (a kh control-click, or an AXShowMenu press in the desktop driver). Add c5/c6 to the spec's `## Release gate` or the Issue's manual checks so deliver reports them as not exercised.

## Checks run

- The typecheck, `swift build --build-tests && scripts/lint.sh` (bound 540 s): exit 0.
- `cd e2e && bun run typecheck` (bound 300 s): exit 0.
- `bun run e2e --list` (bound 300 s): exit 0, with the three presets rows above.
- The test verdict rests on these files, all passing:
  - Batch 1 (bound 300 s), 124 pass, 0 fail: `src/scenarios-test/presets.test.ts`, `src/scenarios-test/fixtures.test.ts`, `src/scenarios-test/scenario-list.test.ts`, `src/safety/seed.test.ts`, `src/safety/harness-01.test.ts`, `src/safety/session.test.ts`, `src/fixtures/fixtures.test.ts`, `src/probe/probe.test.ts`, `src/run.test.ts`, `src/static/no-sleep.test.ts`, `src/static/scenario-lint.test.ts`, `src/static/no-spawn.test.ts`, `src/static/no-delete.test.ts`.
  - Batch 2 (bound 300 s), 48 pass, 0 fail: `src/catalogue.test.ts`, `src/dsl/select.test.ts`, `src/dsl/scenario.test.ts`, `src/oracles/frames.test.ts`, `src/selection.test.ts`.
- Red checks in a scratch worktree, since removed: the result is under the first criterion.
- No command reached its bound (no exit 124).
- Not run: the full suite (deliver's), and any live run (`E2E_LIVE` is never set in relay; that is Issue 18). The scenario bodies (drags, HUD, Gather, variant cycles, the build panel) are checked only by the lint, the typecheck and the list tests.
- Not touched: `ledger.md`, and Swift sources and tests.

## Resolution

Fix round 1. No finding rejected.

1. **fixed** in 180b13a1: `presets01.c3` reads `probedFact("P05", "doesNotFit")`. The HUD path runs only when `seenByAx` is true and the watch returned texts; otherwise it judges by the announce line and attaches `shotOf(t, "presets01-c3", desk, "AW")`. A missing fact turns a PASS into CHECK "probe fact missing: P05.doesNotFit".
2. **fixed** in 2ecabec5: `placedProblems` in presets-04 reports "probe fact missing: P09.chrome" when Chrome's minimum is null; `layoutVerdict` turns a PASS into CHECK with it.
3. **fixed** in 0812fae7: c8 reads `before` right before ⌃⌥⌘M and again after the Gather and after Done. It FAILs only when Chrome-B's window is the focused one; a focus change from the panel alone is recorded as a fact.
4. **fixed** in f7f1057e: `coding.holds` adds `parkedProblems` for the windows of Web's Chrome through `withMore`. 83590a94 teaches the fake koko to park the windows of a workspace no display shows, which `coding.build`'s own `holds` call needed.
5. **fixed** in f7f1057e: c2 polls with `waitFor` (1 s) for "Another template has this name.".
6. **fixed as the review asks** in 66a28f08: Issue 41 (`.scratch/real-e2e/issues/41-…`) holds the context-menu driver and the manual steps for c5 and c6; Issue 13's Comments say they stay CHECK and deliver reports them as not exercised. The spec has no `## Release gate` section, so the Issue text carries the manual checks.
