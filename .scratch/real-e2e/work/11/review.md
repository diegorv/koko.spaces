VERDICT: CHANGES_REQUESTED

Review of `git diff main...HEAD` (7 commits, 28c41d86..08e78471) in the worktree, against Issue 11, its Comments (the owner decisions), `docs/spec/displays.md`, `docs/spec/send-and-hotkeys.md`, `work/design/D4-two-displays.md` and `e2e/probed.md`.

## Acceptance criteria

- [met] Test first: every case named under Test first fails before the change and passes after. — Every named case exists: the three `mapFrame` cases in `e2e/src/oracles/frames.test.ts`, the four `afterCall`/`twoScreens` cases in `e2e/src/scenarios-test/fixtures.test.ts`, and "--list shows day-03 … displays-01" and "every unchanged check … handledBy … asBuilt resolves" in `scenario-list.test.ts`. On main they cannot pass: `mapFrame`, `afterCall` and `twoScreens` are not exported there, and neither scenario file exists. I ran all four files at HEAD: 70 pass, 0 fail.
- [met] `cd e2e && bun test` and `bun run typecheck` pass, the lint included. — The targeted tests pass. `bun test src/oracles/frames.test.ts src/scenarios-test/fixtures.test.ts src/scenarios-test/scenario-list.test.ts src/run.test.ts` gives 70 pass, 0 fail, exit 0. `bun test src/oracles/desk.test.ts src/safety/seed.test.ts src/safety/harness-01.test.ts src/safety/session.test.ts src/probe/probe.test.ts` (the other files that import fixtures.ts, frames.ts or fakes.ts) gives 38 pass, exit 0. `bun run typecheck` exits 0. The scenario lint runs inside scenario-list.test.ts and returns `[]`. The whole `bun test` is the full suite, which deliver runs.
- [met] `bun run e2e --list` shows day-03 and displays-01 with the spec catalogue titles word for word. The output is pasted in Comments. — I ran it (exit 0). Both titles match spec.md rows 5 and 12 character for character, and the output is pasted in the Issue's Comments.
- [met] Every checkpoint named in Notes exists in that order, with the given `why` per step, and every `asBuilt` resolves. — scenario-list.test.ts asserts all 12 day-03 checkpoints and all 24 displays-01 checkpoints in order, each step's driver and why, the handledBy lines and both asBuilt anchors, and the lint resolves them. Steps 19 and 20 use a why that names koko swap, as owner decision 1 asks.
- [met] `afterCall` and `twoScreens` are exported from `fixtures.ts`, and displays-01's last check runs `twoScreens.holds()`. — fixtures.ts:543 and :602. displays-01.scenario.ts:1101 is in `displays01.c24`, the last check, and a scenario-list test judges it on a fake desk.
- [met] No step posts Return or Esc, activates or focuses Herdr, clicks inside an owner window, or uses `open -a`. — A grep of both scenario files finds no return/enter/esc key and no `open -a`. Herdr is only read (`roleWindow(s, "herdr")` for frames). The only click is `kh.clickDesktop` at the empty centre of `Z(AW, HALVES[0])`, re-checked against the window list first (displays-01:534-542). WhatsApp launches through the catalogue's `openBundle`.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exits 0 and `bun run typecheck` exits 0 (both run here, each under the runner). The full suite is deliver's to run.

## Findings

1. **major**, `e2e/scenarios/day/day-03-a-call.scenario.ts:586`. day03.c9 no longer tests bug #8's immediate send back. The Issue says: as soon as live `koko state` lists Chrome-A in Call (a revision wait), focus it and post ⌃⌥⌘⇧1. D4 S-D4-05 step 2 calls this "the exact bug #8 path … send right after the crossing". After `sent(…)`, the step now waits for `settledFrames(…)` to settle and judges a mapped frame before it focuses and sends, so the send goes after the restore has finished. That intermediate mapped-frame check is the builder's own addition; owner decision 2 asks only for the membership check after the send. **Fix:** post ⌃⌥⌘⇧1 right after the revision wait and the focus. Either drop the AW-side frame judgment, or record one non-waiting `axFrame` read as a fact. Update the c9 line in the Issue's Comments to match.
2. **major**, `e2e/scenarios/displays/displays-01-two-screens-all-day.scenario.ts:927` and `:1013`. displays01.c21 fails even when koko is right, and it cannot catch bug #19. Step 18 sets Chrome-C to `x = V(AW).x + 142`, which is −100 on the owner's displays (`V(AW).x` is −242 in testdata/state-after-call.json). Step 19 nudges it to −50, so its right edge is −50 + 1500 = 1450, left of the MacBook's right edge at 1470. The check at :1013 (`f.x + f.width <= right` → problem) then always fails. A cut at the MacBook's edge would also leave the window unchanged, so bug #19 stays invisible. D4 uses the absolute frame (100, −900, 1500, 800), right edge 1600 (D4 lines 44, 152, 162). The Issue's `V.x+142` appears to be that frame worked out with the wrong `V.x`; its `V.y+96` = −900 does match. **Fix:** set Chrome-C at `V(AW).x + 342` (absolute 100, D4's frame), so its right edge after the +50 nudge is 1650. Record the corrected number in the Issue's Comments as a rewritten check.
3. **minor**, `e2e/scenarios/displays/displays-01-two-screens-all-day.scenario.ts:680-689`. In c13, when `minW(herdr)` is more than 4 pt wider than the ⅓ zone, the Herdr frame check is skipped as the Issue says. But the "no announce within 3 s" check still fails on Herdr's own announce, which the Issue makes INFO. P09 gives herdr 300 against a 490 pt zone, so this does not fire today. **Fix:** in that case, leave out the MacBook announce check (or require only GitHub Desktop's HUD line to be absent) and add the announce as a fact.
4. **minor**, `e2e/scenarios/displays/displays-01-two-screens-all-day.scenario.ts:739-753`. Step 14 and c15 depart from part of the owner's text. Owner decision 1 lists c15 among "the round trips (steps 19 and 20; c15, c20, c21's 'back to the earlier frames') … driven by `koko swap`". The build posts ⌃⌥⌘⇧→ from the MacBook and then ⌃⌥⌘B. The reasoning is sound: a swap from step 11's desk leaves Ai hidden, and the same decision says "⌃⌥⌘B bringing a hidden one back where the spec says so". It is recorded in the Comments and the build report. Still, it reverses one explicit clause of an owner decision. **Fix:** have the owner confirm this reading in the Issue's Comments, or rewrite step 14 if they meant otherwise.
5. **minor**, `e2e/scenarios/fixtures.ts:566`. `DEV_SPLITS` is exported, but nothing outside fixtures.ts uses it, and File notes say fixtures.ts gains `afterCall` and `twoScreens` only (the roles, relaxed facts, `splitAt`/`devSplit` and the `edgeDrag` `electron` option are what the two scenarios need). **Fix:** make `DEV_SPLITS` module-private. Keep `DevSplit` exported, since displays-01 uses that type.

## Checks run for this review

All ran from the worktree, each read from its own exit status under the relay runner:

- `bun run typecheck`: exit 0.
- `swift build --build-tests && scripts/lint.sh`: exit 0.
- `bun test` on frames, fixtures, scenario-list and run tests: 70 pass, exit 0.
- `bun test` on desk, seed, harness-01, session and probe tests: 38 pass, exit 0.
- `bun run e2e --list`: exit 0.

The test verdict rests on these nine test files. No command reached its bound (no exit 124). The worktree was clean. The fakes model no swap, move hotkey, drag or HUD, so neither scenario body ran end to end; findings 1 and 2 come from reading the code against the spec, D4 and the testdata display frames. Live runs are Issue 18's.

## Resolution

1. Fixed (major, c9). Commit 78dc6ae3. The wait for settled frames and the mapped-frame judgment are gone; the AW frame is one unwaited `axFrame` read, kept as a fact. The `mapFrame` import is removed. The Issue's Comments record the rewritten check.
2. Fixed (major, c21). Commit 8ef482cd. `V(AW).x + 142` became `+ 342`; the corrected number is in the Issue's Comments.
3. Fixed (minor, c13). Commit 8ef482cd: the MacBook announce check is left out when Herdr's minimum is over the zone, and the announced screens are a fact.
4. Not changed in code (minor, step 14 and c15). The reading is recorded in the Issue's Comments as "needs the owner's confirmation"; the build stays as is because only ⌃⌥⌘B brings the hidden Ai back after step 11's move.
5. Fixed (minor). Commit 8ef482cd: `DEV_SPLITS` is module-private; `DevSplit` stays exported.

