VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | major | resolved | `Mouse.swift:100-135`: each step ends on a grid, `stepEndMs(pacedFrom, i, stepMs)` (`DragPlan.swift:91-94`). The reads start `readCostMs` (the last step's cost) before the step's end, and `sleepUntil(stepEnd)` absorbs whatever is left, so an overrun is made up by the next step. A drag now lasts about `steps × step-ms` plus at most one read overrun, which `kh.ts`'s timeout (`steps × step-ms + holds + 2 s`) covers. One on-screen list per step (`cgWindows(onScreenOnly: true)`) feeds both the tear-off check and `--watch-pid`, and the full `.optionAll` read is gone from the loop. The tear-off check stays sound because `ownIDs` (`:68`) is still taken from the full list, so the target pid's off-screen windows never count as torn off. `--watch-pid` now reports only the koko windows that are on screen. That fits the Issue's purpose (the overlay and border while shown). Five `paceRule` selftest rows pin the grid and the waits. The selftest gives 195 cases and 0 failed here. Nobody has measured the real per-step time on the desk, because no drag may be posted in the relay. |
| 2 | minor | resolved | `kh.ts:279-284`: after `arm`, a `{ window }` target gets `focus(target.window.id)` before the post. When the hotkeys are already armed, the caller's focus is left alone. The new test in `kh.test.ts` covers three cases: the first press after arming, a press when already armed, and re-arming for a new pid. The press-argv and timeout tests expect the extra `windows focus 5 --cap-ms 2000` call, with a 3000 ms timeout. |
| 3 | minor | resolved | `guard.ts:126,171-175`: `inE2eBuild(first)` requires the file to sit directly in an `e2e/.build` directory, else it refuses with `kh-path`. `swiftcBuild` shares the helper, and its old check is the same. The new guard test allows `e2e/.build/kh selftest` and refuses `kh`, `/tmp/kh`, `/tmp/.build/kh`, `…/e2e/bin/kh` and `…/e2e/.build/sub/kh`. `proc.test.ts` uses `/w/koko/e2e/.build/kh`. |
| 4 | minor | resolved | `kh.test.ts:390-404`: every `received` argv must start with `khBin`, and `kh.test.ts` must have exactly one `makeProc(`. The scan regex also covers `.build/kh` and `".build", "kh"`. The three files exempt from the scan name a kh path and never spawn it, and the reason is in a comment. Run alone with `-t "no test runs"`, it passes (1 pass). With `-t` alone the `received` loop is vacuous, but that is the price of not depending on order. The `makeProc` count and the source scan still hold when it runs alone. |
| 5 | nit | resolved | `main.swift:66-68,74-78`: `selftest` goes through `dispatch` with `exactly(0, …)`. Run here: `kh selftest extra` gives exit 64 and `"detail":"expected no arguments"`. `kh selftest` gives exit 0. The `ok == false → exit 1` rule is safe. Every other path that writes `ok: false` throws first and goes through its own `catch`, which has its own exit code (`main.swift:80-93`). |
| 6 | nit | rejection stands | The fix step made no code change and wrote the deviation into `review.md`'s Resolution for deliver: `MainDeps.ensureNative` in `run.ts`, plus the `run.test.ts` and `proc.test.ts` edits. This round touched `proc.test.ts` again only for the argv path finding 3 needs. |

## Acceptance criteria

- [met] Guard: no test in `bun test` runs a `kh` subcommand other than `selftest` (a static check in `kh.test.ts` over the argv every fake `Proc` received). — `kh.test.ts:390-404` checks every received argv against `khBin`, checks that each real spawn is `[khBin, "selftest"]`, checks for exactly one `makeProc(`, and scans other test files for `createKh(`, `khBin`, `.build/kh` and `".build", "kh"`. It passes in the targeted run and on its own with `-t`.
- [met] `e2e/.build/kh selftest` exits 0 and prints `"ok":true`. `e2e/.build/kh nosuch` exits 64 with a usage JSON. — Run here: selftest gave exit 0 and `{"cases":195,"failed":[],"ok":true}`. `nosuch` gave exit 64.
- [met] `bun run e2e:build` builds `e2e/.build/kh` and writes `e2e/.build/kh.sha`. A second run with no source change runs no `swiftc`. — Run here after the fix commits: exit 0, "kh up to date", so the stamp matches the current sources. The first-build path was checked in round 1 and is unchanged.
- [met] `cd e2e && bun test && bun run typecheck` passes, and so do the typecheck check and the full suite of `.agent-relay-lite/config.json`. — Run here: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, `bun run typecheck` exit 0. The targeted `bun test` run (guard, proc, drivers/kh, build-native, run and src/static: 9 files) gave 67 pass and 0 fail, and it includes the real `kh selftest`. Deliver runs the full suite.

## Findings

No open or new findings.

## Other checks

- Fix diff reviewed: `git diff ebe297e..HEAD`, 10 files. No test was weakened or deleted. The changed assertions in `kh.test.ts` (press argv, timeouts) add the re-focus call, and the static check is stricter than before. Apart from finding 3's `proc.test.ts` path, nothing outside the findings was touched.
- Probes: `kh selftest`, `kh selftest extra`, `kh nosuch`, `bun run e2e:build`. No other kh subcommand was run and no event was posted.
- Not verified: the drag's real per-step time on the desk (finding 1). No drag can be posted in the relay.
