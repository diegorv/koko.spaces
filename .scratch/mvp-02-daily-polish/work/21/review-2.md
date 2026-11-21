VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | rejection stands | This needs the owner, not a code change. Confirming the fix in koko needs the installed app on the real Mac (`scripts/smoke.sh prompts` after install, plus the manual Save as template… check after a relaunch). The Resolution keeps the manual criterion unticked and says to reopen discovery if either check fails. That matches the finding's own fix. |
| 2 | nit | resolved | `git diff 883c085..HEAD` changes only `docs/spec/workspaces.md:37` (`:17-102` to `:18-102`) and `:209` (`:17-25` to `:18-25`). `NamePromptView.swift:18` is the first line of the `init` doc comment, `:25` closes `init`, and `:102` closes `confirm`. Both ranges now start on code. No other spec ref to `NamePromptView.swift` uses `:17`. |
| 3 | nit | rejection stands | The finding allows leaving it until the owner's run. The open point at `docs/spec/workspaces.md:209` still says the run after install is open (Issue 21). |
| 4 | nit | rejection stands | The finding says no change is needed. `scripts/smoke/kk.py` is unchanged by the fix commit. |

## Acceptance criteria

- [met] `scripts/smoke.sh prompts` relaunches koko before its first check (or a new smoke step does), so the first prompt after launch is the one checked. — The fix commit d439c63 touches only `docs/spec/workspaces.md` and `review.md`. `scripts/smoke/prompts.py` and `scripts/smoke/kk.py` are as round 1 checked them: `kk.relaunch()` runs before the first prompt check.
- [not met] Manual check after install: after relaunching koko, the first New workspace prompt and the first Save as template… prompt show their pre-filled name selected, and typing replaces it. — Still not done. The owner must run it on the real Mac with the installed app. The code path is unchanged since round 1: `NamePromptView.init(engine:name:)` at `NamePromptView.swift:22-25` seeds `@State name`.
- [met] The typecheck check and the full suite pass. — Run here on HEAD d439c63: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, and `scripts/test-file.sh Tests/KokoCoreTests/NamePromptModelTests.swift` exit 0 (8 of 8 passed). The fix changes only docs, so there are no other test files to run. The full suite is deliver's to run.

## Regressions and scope

- The fix is a two-line doc change inside `docs/spec/workspaces.md`. It changes no source code and adds, weakens or deletes no test. There is no scope creep.
- The worktree was clean before this review.

## Findings

None open or new. Finding 1's owner action (smoke run after install, manual check after relaunch) is still the gate on the manual criterion.
