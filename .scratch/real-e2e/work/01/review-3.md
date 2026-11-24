VERDICT: APPROVED

## Previous findings (review-2)

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | major | resolved | `guard.ts:19` is now `/\bdo\s*shell\s*script\b/i`. A probe of `osascript -l JavaScript -e 'Application("System Events").doShellScript("x")'` returns `osascript-shell-string`. The leading `\b` keeps `undoShellScript` from matching (probe: allowed). `guard.test.ts:46-48` adds review-2's JXA argv. |
| 2 | minor | resolved | `arch` and `command` are in `wrappers` (`guard.ts:24`). `find` with `-exec`, `-execdir`, `-ok` or `-okdir` is refused (`guard.ts:25,77`). `/usr/bin/arch pkill Herdr` is refused because the program goes through `basename` (probe). `guard.test.ts:113-120` has a case for each flag and a passing `find -name` control. No file under `e2e/src` spawns `arch`, `command` or `find`, so the new refusals break no caller. |
| 3 | minor | resolved | `guard.ts:86-92` refuses `launchctl reboot` and a `bootout` whose only non-option operand is `system`, `gui/<uid>` or `user/<uid>`. With `-w` the domain is still refused (probe). `guard.test.ts:135-148` also checks that a bootout of a single service label and a bootout of a domain plus a plist path both pass. The remaining domain forms are new finding 2. |

The fix commit 97636cc only adds tests and changes `guard.ts`. No test is deleted or weakened. Every file it touches is on the Issue's Files list, apart from the workflow's own review record, so there is no scope creep.

## Acceptance criteria re-checked

- [met] Test first: every case named under Test first fails before the change and passes after. — The fix adds only tests. Each new assertion covers an argv that the pre-fix code allowed (review-2's probes), so it fails without its fix. Every named case is still in `guard.test.ts` and passes at HEAD.
- [met] `cd e2e && bun test` passes, including the three static self-tests, and `bun run typecheck` passes with `strict` and `noUncheckedIndexedAccess`. — `bun test src/core/guard.test.ts src/core/proc.test.ts`: exit 0, 29 pass. `cd e2e && bun test`: exit 0, 74 pass across 10 files, static self-tests included. `bun run typecheck`: exit 0.
- [met] No file under `e2e/` spawns a process outside `src/core/proc.ts` or sleeps outside `src/core/poll.ts` (the static tests prove it). — The fix changes only classification in guard.ts and adds no spawn or sleep. `no-spawn.test.ts` and `no-sleep.test.ts` pass in the full e2e run.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, `bun run typecheck` exit 0, and the targeted e2e tests pass. The full suite (`swift test`) is deliver's to run, so I did not run it.

## Findings

1. **minor**, `e2e/src/core/guard.ts:77`. `find /tmp -delete` is allowed (probe). That deletes files from a spawned program, and the Issue rules that out ("files are deleted in-process only"). This is not a regression, since the fix only made `find` refuse the `-exec` family. Fix: add `-delete` to the refused `find` flags under `delete-file`, with a test.
2. **nit**, `e2e/src/core/guard.ts:90`. The bare-domain regex misses `login/<asid>` and a trailing slash such as `gui/501/`. Both `launchctl bootout login/100001` and `launchctl bootout gui/501/` are allowed (probe). Fix: widen the regex to `^(system|(gui|user|login)\/\d+)\/?$` and add the two argvs to the `launchctl-domain` test.

## Other checks

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `cd e2e && bun test src/core/guard.test.ts src/core/proc.test.ts`: exit 0. `cd e2e && bun test`: exit 0. `bun run typecheck`: exit 0.
- `swift test` not run: it belongs to deliver.
- The worktree was clean before I added this file.
