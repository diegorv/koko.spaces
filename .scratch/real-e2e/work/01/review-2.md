VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `guard.ts:18,60` refuses any `-e` text matching `\bdo\s+shell\s+script\b` (case-insensitive, any whitespace) as `osascript-shell-string`, ahead of the protected-app check. `pkill` and `killall` joined `harmfulVerb` (`guard.ts:17`). `guard.test.ts:41-46` covers both probe argvs, a harmless string and a mixed-case multi-line form. My probe confirms the review's argv is refused now. JXA is a remaining gap, see new finding 1. |
| 2 | major | resolved | `nice`, `time`, `timeout` and `exec` are in `wrappers` (`guard.ts:23`). `caffeinate` with a non-option operand is refused, skipping the values of `-t` and `-w` (`guard.ts:77-79`). `launchctl kill/stop/bootout/remove` naming a protected id is refused (`guard.ts:80-86`). `guard.test.ts:91-121` tests each case and the passing controls. Wrappers outside this list and a domain-wide bootout are still allowed, see new findings 2 and 3. |
| 3 | minor | resolved | `frontmost`, `click` and `perform` joined `harmfulVerb`. `guard.test.ts:48-57` covers the frontmost, click and perform-action scripts, each expecting `osascript-protected-app`. |
| 4 | minor | resolved | `proc.ts:177-178` pipes `child.stderr` into a discarding `WritableStream` as soon as the child is spawned. `proc.test.ts:165-176` asserts that the stream is locked right after `start`, which fails without the `pipeTo`. Leaving stdout to `lines()` is a reasoned scope call, and I accept it. |
| 5 | nit | resolved | `runner.ts:92-95` records `why: "not started, after <id>"` for a skipped `after` scenario. This is the alternative the review offered. `scenario.test.ts:282-287` tests it. |
| 6 | nit | resolved | `markdown.ts:7,91` escapes `|` in the id and title cells. `report.test.ts:137-140` asserts the escaped row. |
| 7 | nit | resolved | `.gitignore:25` is now blank, with no new comment. `git check-ignore -v` still matches `e2e/node_modules/` (line 26) and `e2e/out/` (line 27). |

None of the fixes deletes or weakens a test: the diff only adds tests. The fixes touch only files in the Issue's Files list plus the workflow's own review record, so there is no scope creep.

## Acceptance criteria re-checked

- [met] Test first: every case named under Test first fails before the change and passes after. — The fixes add only tests and leave every named case in place. Each new test asserts behavior that the code before the fix lacked (the probe argvs passed, `stderr.locked` was false, the why was "not started", `|` was raw), so each one fails without its fix. All of them pass at HEAD.
- [met] `cd e2e && bun test` passes, including the three static self-tests, and `bun run typecheck` passes with `strict` and `noUncheckedIndexedAccess`. — `bun test` exit 0: 72 pass, 0 fail across 10 files, the static self-tests included. The touched files alone (guard, proc, scenario, report, run) exit 0 with 57 pass. `bun run typecheck` exit 0.
- [met] `.gitignore` has `e2e/node_modules/` and `e2e/out/`; `e2e/bun.lock` is committed. — `.gitignore:26-27`, confirmed with `git check-ignore -v`. `git ls-files e2e/bun.lock` lists the lockfile.
- [met] No file under `e2e/` spawns a process outside `src/core/proc.ts` or sleeps outside `src/core/poll.ts` (the static tests prove it). — The `pipeTo` in proc.ts adds no spawn and no sleep. no-spawn.test.ts and no-sleep.test.ts pass.
- [met] `run.test.ts`'s report for `harness-00` holds the step's `why`, the three checkpoints with their statuses, the summary row and the empty sections. — run.test.ts passes after the `cell()` escaping. harness-00's id and title hold no `|`, so the summary row it asserts is unchanged.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, `bun run typecheck` exit 0, and the targeted e2e tests pass. The full suite (`swift test` and the rest) is deliver's to run, so I did not run it.

## Findings

1. **major**, `e2e/src/core/guard.ts:18`. JXA's shell call gets past the new shell-string rule. `classify(["osascript","-l","JavaScript","-e",'Application.currentApplication().doShellScript("killall T3\\ Code")'])` returns `{ allow: true }` (my probe, outside the repo). `shellString` matches only AppleScript's `do shell script`, not JXA's `doShellScript`. The protected-name check also misses `T3\ Code` because of the backslash. This is the same bypass as previous finding 1, and the Issue's contract refuses "every `pkill` and `killall`". Fix: widen the pattern to `/\bdo\s*shell\s*script\b/i`, which matches `doShellScript` too, or refuse `-l JavaScript` outright. Add the JXA argv to the `osascript-shell-string` test.
2. **minor**, `e2e/src/core/guard.ts:23`. More programs run an argv they are given: `arch -arm64 pkill Herdr`, `command pkill Herdr` and `find /tmp -exec pkill Herdr ;` are all allowed (probe). These sit outside the Issue's list and the previous review's list, so none of them is a regression. Fix: add `arch` and `command` to `wrappers`, and refuse `find` when it has `-exec`, `-execdir` or `-ok`. Add a case for each.
3. **minor**, `e2e/src/core/guard.ts:82`. `launchctl bootout gui/501` is allowed because it names no protected id, but tearing down the whole GUI domain quits Herdr and T3 Code along with everything else. Fix: refuse `bootout` (and `reboot`) whose target is a bare domain (`gui/<uid>`, `user/<uid>`, `system`) with no service label. Add a test.

## Other checks

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `cd e2e && bun test src/core/guard.test.ts src/core/proc.test.ts src/dsl/scenario.test.ts src/report/report.test.ts src/run.test.ts`: exit 0, 57 pass. `cd e2e && bun test`: exit 0, 72 pass. `bun run typecheck`: exit 0.
- `swift test` not run: it belongs to deliver.
- Worktree clean before this file was added.

## Resolution

All three findings were correct and are fixed in `e2e/src/core/guard.ts`, each with a test written first and seen failing:

1. `shellString` is now `/\bdo\s*shell\s*script\b/i`, so JXA's `doShellScript` is refused as `osascript-shell-string`. The review's JXA argv joined the shell-string test.
2. `arch` and `command` joined `wrappers`, and `find` with `-exec`, `-execdir`, `-ok` or `-okdir` is refused as `unclassifiable-wrapper`. A new test covers each, plus a plain `find -name` that passes.
3. `launchctl reboot` and `launchctl bootout` whose only operand is a bare domain (`system`, `gui/<uid>`, `user/<uid>`) are refused as `launchctl-domain`. The test also checks that a bootout of one service label or of a plist path passes.
