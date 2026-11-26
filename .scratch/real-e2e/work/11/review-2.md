VERDICT: APPROVED

Re-review, round 2, of the fixes after a6e63919 (78dc6ae3, 8ef482cd, 84a07473), read against `.scratch/real-e2e/work/11/review.md`, its Resolution, and Issue 11 with its Comments.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `e2e/scenarios/day/day-03-a-call.scenario.ts:580-588`: after `sent(t, CALL, …)`, which returns once live `koko state` lists Chrome-A in Call (the revision wait, :162-167), the step makes one unwaited `axFrame` read, records it as a fact, focuses Chrome-A and posts ⌃⌥⌘⇧1. The `settledFrames` wait and the mapped-frame judgment are gone, and the `mapFrame` import is removed. The judge still checks the membership across both sends, Ai zone 2 at `Z(MB, Halves 2)` ±2, on screen, and focusedDisplay AW. Its `expected` and `tolerance` (±2) match. The Issue's Comments (line 132) record old → new. |
| 2 | major | resolved | `displays-01-two-screens-all-day.scenario.ts:929` sets `x: v.x + 342`. With `V(AW).x` = −242 (testdata/state-after-call.json, AW frame x −242, w 1920) that is absolute 100, D4's (100, −900, 1500, 800), inside the AW (right edge 1600 < 1678). After step 19's +50 nudge the right edge is 1650. That is past the MacBook's 0 + 1470, so c21's check at :1015 can pass when koko is right and fails when the window is cut at 1470 (bug #19). The Issue's Comments (line 133) record the corrected number. |
| 3 | minor | resolved | `displays-01…:680-691`: `herdrOver` now gates both the Herdr frame check and the MacBook announce check, and the announced screens become a fact in that case. When Herdr fits, the behaviour is unchanged. |
| 4 | minor | still open | No code change. Issue Comments line 134 asks the owner to confirm that step 14 / c15 use ⌃⌥⌘⇧→ then ⌃⌥⌘B rather than `koko swap`. No confirmation is recorded yet. The reasoning holds: after step 11's hotkey move Ai is hidden, and a swap would not bring it back. |
| 5 | minor | resolved | `e2e/scenarios/fixtures.ts:566`: `DEV_SPLITS` is module-private, and `DevSplit` is still exported. A grep of `e2e` finds no other use. |

## Acceptance criteria re-checked

- [met] Test first: every case named under Test first fails before the change and passes after. — The fixes delete no test and weaken none. The four test files the cases live in pass at HEAD (70 pass, 0 fail). The cases still use exports that main does not have.
- [met] `cd e2e && bun test` and `bun run typecheck` pass, the lint included. — `bun run typecheck` exits 0. `bun test src/oracles/frames.test.ts src/scenarios-test/fixtures.test.ts src/scenarios-test/scenario-list.test.ts src/run.test.ts` gives 70 pass, 0 fail, exit 0, and the scenario lint runs inside scenario-list.test.ts. The whole `bun test` is the full suite, which deliver runs.
- [met] Every checkpoint named in Notes exists in that order, with the given `why` per step, and every `asBuilt` resolves. — The fixes rename no checkpoint and change no `why`, and scenario-list.test.ts (which asserts order, why and asBuilt) passes.
- [met] `afterCall` and `twoScreens` are exported from `fixtures.ts`, and displays-01's last check runs `twoScreens.holds()`. — The fix changes only `DEV_SPLITS`'s export, and both fixtures stay exported. fixtures.test.ts passes.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exits 0 at HEAD, run here under the runner, and `bun run typecheck` exits 0. The full suite is deliver's to run.

## Findings

1. **minor**, `.scratch/real-e2e/issues/11-day-03-and-displays-01-a-call-and-two-screens-all-day.md:134` (with `e2e/scenarios/displays/displays-01-two-screens-all-day.scenario.ts:739-753`). Previous finding 4 is still open: the owner has not confirmed that step 14 and c15 depart from owner decision 1's "c15 … driven by `koko swap`". **Fix:** the owner confirms the reading in the Comments, or step 14 is rewritten as a `koko swap` if they meant that.

## Checks run for this review

Each check ran in the worktree under the relay runner, and each was read from its own exit status:

- `bun run typecheck` (e2e): exit 0.
- `bun test src/oracles/frames.test.ts src/scenarios-test/fixtures.test.ts src/scenarios-test/scenario-list.test.ts src/run.test.ts`: 70 pass, 0 fail, exit 0.
- `swift build --build-tests && scripts/lint.sh`: exit 0.

No command reached its bound (no exit 124). No fix adds scope beyond the three scenario/fixture files and the workflow's records. The fakes model no swap, hotkey move or HUD, so the c9, c13 and c21 changes were checked by reading the code and by the typecheck, not by running those bodies. Live runs are Issue 18's.

## Resolution

1. Finding 1 (previous finding 4, owner confirmation of step 14 / c15): not fixed by the agent, because only the owner can settle it. The finding is correct that no confirmation is recorded. Its second fix, rewriting step 14 as a `koko swap`, is rejected: after step 11's hotkey move Ai is hidden, and a swap trades the two shown workspaces, so it would not bring Ai back (the review agrees with this reasoning). Step 14 and c15 keep ⌃⌥⌘⇧→ then ⌃⌥⌘B. The request for confirmation stays in the Issue's Comments; the owner confirms there, or asks for a follow-up that rewrites step 14.
