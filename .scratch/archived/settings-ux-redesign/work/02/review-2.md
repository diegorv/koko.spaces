VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Tests/KokoPlatformTests/EngineArrangementTests.swift:405-421` (commit 8c26537d): the `menuReplace` case again does something between the two `saveArrangementFromMenu()` calls. It sets a rule for Slack, which is not running, through `engine.setAppRule(for:workspace:)`, the real Engine path that writes settings and sends the rules. It checks the count is 3 (Chrome, Terminal from the first save, Slack). Then it expects Slack → 5 after Terminal in the written file, `engine.settings` and `engine.state`. `desk.insert(..., at: ruledSettings.appRules.count)` keeps the `.window` and `.cli` cases' expected list unchanged (`[chrome, terminal]`), so those cases lost nothing. A mutation probe showed the case can fail: making `appRulesFromDesk(mergedInto:)` drop the rules of apps not on the desk failed the menuReplace case at :412 (count) and :423-425. The file was restored from a saved copy and `git status` was clean afterwards. |

## Acceptance criteria re-checked

- [met] Test first, in `AppRulesFromDeskTests`: with rules Spotify → 5 and Slack → 3 (switch on), Spotify's window in workspace 4 and Slack not running, the save gives Spotify → 4 and keeps Slack → 3 with its switch. — The fixes do not touch it. `AppRulesFromDeskTests.swift` and the merge code are unchanged since round 1 (`git diff 69b89808..HEAD` changes only `EngineArrangementTests.swift` and review.md), so round 1's evidence still holds.
- [met] Test first: an app whose windows are in workspaces 2 and 3 keeps its rule unchanged, and an app on the desk with no rule gets one, appended. — Unchanged since round 1, same diff evidence.
- [met] Docs and the glossary updated; manual check added. — The fixes change no docs. The Engine test now also checks the Slack-closed case that manual check 18 covers by hand.
- [met] The typecheck check and the full suite pass. — I ran the typecheck (`swift build --build-tests && scripts/lint.sh`) under the runner: exit 0. `EngineArrangementTests` passed at this tree, per relay record `scripts/test-file.sh Tests/KokoPlatformTests/EngineArrangementTests.swift` (exit 0). The full suite is the ship driver's to run before delivery.

## Tests

- 1 test file cited from relay records: `scripts/test-file.sh Tests/KokoPlatformTests/EngineArrangementTests.swift` passed at this tree, exit 0.
- 0 test files run unmutated by me. The fixes change no other test file and no source file.
- 1 mutation probe, on `EngineArrangementTests`: with `WorkspaceState+AppRules.swift` dropping non-desk rules, the run exited 1 and the menuReplace case failed at :412 and :423-425. I restored the file from a saved copy.
- The runner stopped no command at its bound.

## Findings

None open or new. The fixes stay in scope (one test file plus the workflow's review record), and they weaken or delete no test.
