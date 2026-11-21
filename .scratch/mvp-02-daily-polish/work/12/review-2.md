VERDICT: APPROVED

## Previous findings

| # | Severity | Decision | Evidence |
|---|----------|----------|----------|
| 1 | minor | resolved | The Issue's notes (`.scratch/mvp-02-daily-polish/issues/12-a-settings-window-with-launch-at-login-and-the-version.md:15`) now tell the hand check to run unbundled with `swift run`, tick Launch at login, confirm the box stays unticked, and force a redraw after `setEnabled` if it does not. That is the fix the review asked for. No view test is possible here, so the hand check is the only cover, as round 1 said. |
| 2 | minor | rejection stands | The ledger belongs to the main session, so the branch cannot carry this. The stale lines are still there (`docs/spec/menu-bar-and-login.md:93-110`, `docs/spec/permissions-and-setup.md:79` "Rename, Launch at login and Quit stay enabled"). The fix report passes the note on to the main session, and round 1 already said it does not block. |
| 3 | nit | resolved | `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:108-109` now reads "A menu-bar agent has no main menu, so it is meant to work only while the status menu is open". It states the intent instead of a checked fact, and the Issue's manual-check notes add "Confirm ⌘, opens Settings while the status menu is open". Only the comment changed; the constant is the same. |
| 4 | nit | resolved | `GLOSSARY.md:254` now reads "The window with koko's settings, opened by "Settings…" (⌘,) in the menu. One window, brought to the front and reopened rather than duplicated." It defines the window by its role and does not list its contents, so it stays true when Issues 13 and 14 add sections. |
| 5 | nit | rejection stands | No change was asked for. ⌘W is outside this Issue. |

## Acceptance criteria

- [met] Status menu model tests: "Settings…" present, launch at login gone from the menu. — The fixes changed only a doc comment in `StatusMenuModel.swift`; `settingsTitle` and `settingsShortcut` are unchanged. `scripts/test-file.sh Tests/KokoCoreTests/StatusMenuModelTests.swift`: exit 0, 26 tests passed.
- [not met] Manual check after install: open Settings from the menu, toggle launch at login, read the version. — This is still the owner's hand check after install, and neither build nor review can do it. The fixes only add steps to it in the Issue's notes (unbundled refusal, ⌘, with the menu open).
- [met] The typecheck check and the full suite pass. — I ran the typecheck in this re-review: `swift build --build-tests` exit 0 (0 warnings) and `scripts/lint.sh` exit 0. The targeted test file for the changed source passed (above). The full suite is deliver's to run.

## Findings

None open and none new. The fix commit (411fdd9) touches only the Issue's notes, `review.md`'s Resolution section, the GLOSSARY entry and one doc comment. It changes no code and no tests, removes or weakens nothing, and adds nothing outside scope.

## Other checks

- Fix diff reviewed: `git diff e0e5ace..HEAD` (one commit, 411fdd9).
- Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0.
- Tests: `scripts/test-file.sh Tests/KokoCoreTests/StatusMenuModelTests.swift` exit 0 (26 tests).
- Not verified: the owner's on-screen hand check, which now includes the new manual-check steps.
