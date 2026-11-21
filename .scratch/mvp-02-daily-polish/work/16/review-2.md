VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | blocker | Compiled Python caches committed | resolved | 077a16d deletes both `.pyc` files and adds `__pycache__/` to `.gitignore`. `git ls-files` lists no `.pyc` and `git diff main...HEAD --stat` shows none. After running `py_compile` here the worktree stays clean. |
| 2 | nit | The flag can outlive its activation | rejection stands | `focusDesktop(leaving:)` (`WorkspaceState+Send.swift:85-88`) applies the Issue 02 rule unchanged, and `work/02/review-2.md` Resolution 3 records the same known limit. `EngineDispatchTests.swift:208` asserts the flag after a last send from Terminal with no Finder window tracked, so the suggested narrowing would change Issue 02's send path. The Issue's notes leave the flag's fate to the manual smoke run. The finding is a nit, and its harm needs a Finder activation that names a parked window later. |
| 3 | nit | Broken doc comment wrap | resolved | `EffectDispatcher.swift:252` now reads "(nil when unknown). No title, so nothing personal." This change touches only a comment. |
| 4 | nit | No test for cancelling back to an empty workspace | resolved | `NewWorkspaceTests.swift:198` switches to empty workspace 2, opens a new workspace and cancels. It expects the desk on 2 and `[.focusDesktop]`. `cancelNewWorkspace` ends in `assertDesk() + focusEffect()` (`WorkspaceState+Switch.swift:90`). Without the fallback at `:183-184`, `focusEffect` returns `[]` and the expectation fails. NewWorkspaceTests 14/14 pass (run here). |
| 5 | nit | Smoke check passes when the focused window cannot be read | resolved | `ax.swift` now prints `bundle`. In `kk.py:162-172`, a null window passes only when `bundle == "com.apple.finder"`. A failed probe prints `{}` or a non-Finder bundle, so it now fails. `swiftc -typecheck` and `py_compile` exit 0 (run here). It has not run end to end. |

## Acceptance criteria re-checked

- [met] `scripts/smoke.sh prompts` checks, after the last send and after a switch to an empty workspace, that the window holding the keyboard (the front app's focused window) is not a parked one, or that no window holds it. — `prompts.py:49` and `:60` call `kk.check_keyboard_not_parked`. Since 5940fb5, "no window holds it" passes only when Finder (the desktop) is in front, and a parked window id fails. `ax.swift` typechecks and `kk.py` compiles (run here). The check has not run on the installed app.
- [not met] Manual check after install: `scripts/smoke.sh prompts` passes with a Finder window parked in workspace 2. — Not run: it needs the installed app on the real Mac, so it falls to the owner or to deliver. The fixes do not change this.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0 (run here). The targeted test files pass: NewWorkspaceTests 14, EffectFailureSummaryTests 3, SwitchTests 16, SendTests 14, EngineEffectsTests 6, EngineDispatchTests 22, all exit 0. Deliver runs the full suite.

## Findings

None open or new. The fixes weaken or delete no test, and they add nothing outside the Issue's scope. The only test change is one added case, and the `.gitignore` line is part of the fix for finding 1.

## Checks run here

- `swift build --build-tests` exit 0. `scripts/lint.sh` exit 0.
- `scripts/test-file.sh` on NewWorkspaceTests, EffectFailureSummaryTests, SwitchTests, SendTests, EngineEffectsTests and EngineDispatchTests: each exit 0.
- `swiftc -typecheck scripts/smoke/ax.swift` exit 0. `python3 -I -m py_compile scripts/smoke/kk.py` exit 0.
- `git status --short` was empty before this file was written.

## Not checked

- The smoke check end to end, and whether macOS actually hands the keyboard to the desktop. Both depend on the manual run.
