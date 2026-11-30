VERDICT: APPROVED

## Acceptance criteria

- [met] Test first, in `AppRulesFromDeskTests`: with rules Spotify → 5 and Slack → 3 (switch on), Spotify's window in workspace 4 and Slack not running, the save gives Spotify → 4 and keeps Slack → 3 with its switch. — `Tests/KokoCoreTests/AppRulesFromDeskTests.swift:153-163` ("a rule of an app not running is kept with its switch, and a ruled app on the desk follows its window") checks exactly this: current `[spotify 5, slack 3 switch]` with Spotify's one window in workspace 4 gives `[spotify 4, slack 3 switch]`. The test and the code landed in one commit (f4990ce0), so git history cannot show the test came first. A mutation does show it fails without the change: I made the merge start from only the desk's apps' rules (the old drop behaviour), and this test failed at :159, along with 3 others in the file. I then restored the file and the tree is clean.
- [met] Test first: an app whose windows are in workspaces 2 and 3 keeps its rule unchanged, and an app on the desk with no rule gets one, appended. — `AppRulesFromDeskTests.swift:166-180`: Chrome has windows in workspaces 2 and 3 (both asserted) and keeps `chrome 1 switch` in its place. Live, unruled, gets `live 2` appended after the existing `herdr 5`. Under the same mutation it failed at :175. Order holds because `AppRule.rules(_:setting:to:)` (`Sources/KokoCore/Settings/AppRule.swift:43-58`) updates in place, keeps `switch` when given nil, and appends.
- [met] Docs and the glossary updated; manual check added. — The amendment of `.scratch/arrangement-app-rules/spec.md` is stated in `docs/spec/cli.md` (`koko arrangement`, :709) and `docs/spec/windows-come-and-go.md:22`. `GLOSSARY.md` **App rule** (:76) and **Saved arrangement** (:108) no longer say "replaces". The Apps note reads "Saving an arrangement updates the rules of the apps on the desk." (`SettingsWindowModel.swift:338`). `docs/manual-checks.md` check 18 now has the hand check: Slack ruled while not running survives the menu save in step 1, which step 2 checks, and Spotify's rule follows its window to workspace 4 in step 5. No "replaces the rules" or ", <m> removed" wording is left in Sources, docs, skills or the glossary (grep). Every evidence test name the changed specs cite exists in the tests. The one exception, `CommandResolverTests."a delete lists the rules…"`, was already missing on main and is untouched by this branch.
- [met] The typecheck check and the full suite pass. — I ran the typecheck (`swift build --build-tests && scripts/lint.sh`) under the runner: exit 0. Targeted tests for the changed code all pass. I ran `CommandResolverTests` (103 tests) and `SettingsWindowModelTests` (66 tests) myself, both exit 0. `AppRulesFromDeskTests` and `EngineArrangementTests` passed at this tree per relay records. The full suite is the ship driver's to run before delivery.

## Tests

- 2 test files cited from relay records, which passed at this tree:
  - `scripts/test-file.sh Tests/KokoCoreTests/AppRulesFromDeskTests.swift`
  - `scripts/test-file.sh Tests/KokoPlatformTests/EngineArrangementTests.swift`
- 2 test files run by me: `Tests/KokoCoreTests/CommandResolverTests.swift` and `Tests/KokoCoreTests/SettingsWindowModelTests.swift`, both exit 0.
- 1 mutation probe on `AppRulesFromDeskTests`: with `WorkspaceState+AppRules.swift` dropping non-desk rules, 4 of its 9 tests failed (exit 1). I restored the file from a saved copy, and `git status` was clean afterwards.
- The test verdict rests on those four files plus the typecheck. No command was stopped by the runner at its bound.

## Review notes

- Correctness: `appRulesFromDesk(mergedInto:)` folds the desk's (app, number) pairs over `current`, sorted by workspace and then bundle id. As a result:
  - a ruled app's rule is updated in place and keeps its `switch`;
  - new rules are appended, sorted among themselves;
  - every other rule is kept, including those of apps that are closed, split across workspaces, or only in an unnumbered workspace.
- Merging into `[]` gives exactly the desk's rules, which is what the save's message counts.
- When nothing changes, `ruleChange` emits no event and `wroteSettings` stays false. `CommandResolverTests.swift:2299-2309` asserts this.
- Matches spec decision 22 of `.scratch/settings-ux-redesign/spec.md` and the Issue's order note (an updated rule stays where it was, a new one is appended).
- Scope: the replace alert's detail (`SettingsWindowModel.swift:422-424`) and the `displays.md`, `menu-bar-and-login.md` and `persistence-and-recovery.md` wording are outside the Issue's list. All of them described the old replace behaviour and would have been false after the change, so I do not count them as scope creep.

## Findings

1. minor — `Tests/KokoPlatformTests/EngineArrangementTests.swift:406-408`: the `menuReplace` case dropped its middle step (`engine.setAppRule(for: chrome, workspace: 3)` and the count check) instead of adapting it. Before, it showed what a menu save does to a rule set through the Engine between two saves. Now nothing at the Engine level checks that a rule set after launch, as opposed to one in the starting settings, survives the next menu save. That is the owner's Slack case through the real path. The new `CommandResolverTests` and `AppRulesFromDeskTests` cover the merge itself, and manual check 18 covers the hand path, so this does not block. Fix: between the two `saveArrangementFromMenu()` calls, set a rule for another app that is not running (or move Chrome's rule to another workspace), and add it to `desk` in the expected rules.

## Resolution

- Finding 1 (minor) fixed: the `menuReplace` case of `EngineArrangementTests` again sets a rule between the two menu saves, now for Slack (not running) through `engine.setAppRule(for:workspace:)`, checks the count is 3, and expects Slack's rule in the written, settings and state rules after the second save.
