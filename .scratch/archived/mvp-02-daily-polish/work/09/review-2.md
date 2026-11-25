VERDICT: APPROVED

# Issue 09 re-review, round 2

I re-reviewed the fix commit 6020028 (`git diff f46cf79..HEAD`) against `work/09/review.md` and its Resolution section. I read the code myself and did not rely on the fix report.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `LiveSettingsFile.save` (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:58`) re-reads `settings.json`, decodes it, replaces only `templates` and writes the result. A file that is missing, unreadable or undecodable gets the in-memory settings whole. The doc comment states this rule and the dropping of unknown keys. New test `a hand edit made after launch survives saving a template` would fail against the old `write(settings)`, because it would write the launch-time defaults over orange/30. New test `saving over an unreadable file writes the settings koko has` covers the fallback. The changed round-trip test is not weakened: it still checks that the saved settings, templates included, are what the next launch reads. It now seeds the border and inset in the file first, which the new rule requires. |
| 2 | minor | resolved | `Engine.process` (`Sources/KokoPlatform/Engine/Engine.swift:249`) clears `isNamingTemplate` after every event that leaves `desk.view != .building`. `confirmSaveTemplate` guards on `isNamingTemplate`, so a confirm after that saves nothing. The new parameterized test covers `setBuildMode(false)` and `switchTo`. Without the line it would fail, because the confirm would save. |
| 3 | minor | resolved | `BuildModePanelView.swift:43`: past 4 rows of 7 templates the grid sits in a `ScrollView` 4 × 64 pt high. Below that the grid is drawn as before, now extracted into `templateGrid`. This is SwiftUI layout with no test, so it goes to the owner's manual check. |
| 4 | minor | rejection stands | The reason holds: reading `fittingSize` on each model change could run before SwiftUI lays out the new content, so that fix would be just as unverified. The Resolution says this was "added to the owner's manual check in the Issue comment", but the Issue file has no such comment on the branch (see new finding 1). |
| 5 | nit | resolved | The `BuildModePanelModel.current` doc comment says the first match wins and the built-in shows. |
| 6 | nit | resolved | GLOSSARY.md: the Template entry says apps per zone come "in a later MVP". The Name prompt entry lists Save as template…. |
| 7 | nit | rejection stands | The duplicate-name rule stays in the name prompt's caption, where the name is typed. The owner should confirm this. |

## Acceptance criteria re-checked

- [met] Test first (SW-20): saving proportional zones from a layout, applying a saved template gives the same layout on another display size, the codec round trip with templates. — UserTemplatesTests (5) and SettingsCodecTests (11) still pass. The fixes did not change them.
- [not met] Manual check after install: save a layout, switch workspace, apply it there. — Only the owner can do this, by hand after install. The fixes do not touch this path: `Engine+Templates.swift` is unchanged, and the prompt now closes on a switch, as it should. Not held against the verdict.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with no warnings, and `scripts/lint.sh` exit 0. The targeted test files listed below all pass. The full suite is deliver's to run.

## Findings

1. **nit**: `.scratch/mvp-02-daily-polish/issues/09-save-the-zones-as-your-own-template.md` (end of file). The Resolution for finding 4, and the fix report for finding 3, say the panel and prompt sizing checks were added to the owner's manual check "in the Issue comment". The Issue file has no `## Comments` section on the branch, so this note lives only in `work/09/review.md`. Fix: when delivering, add the manual steps to the Issue's comments. The steps are: open the panel with more than 28 templates and check that the grid scrolls; save a first template with the panel open and check the new row; open Rename… and then Save as template…, and check the caption.

No regressions or scope creep found. Every changed line traces to a review finding.

## Checks run by the reviewer

I read each exit status directly, in the worktree:

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` exited 0 for each of these files: EngineTemplatesTests (6), LiveSettingsFileTests (10), BuildModePanelModelTests (8), EngineTests (6), EngineHotkeyTests (9), EngineRuntimeStateTests (9), UserTemplatesTests (5), SettingsCodecTests (11), NamePromptModelTests (6).
- Not run: the full suite, which is deliver's step. Not checked: the ScrollView height and panel sizing on screen (findings 3 and 4), which need the owner after install.
