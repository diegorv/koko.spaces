VERDICT: APPROVED

Re-review, round 2, of fix commit f04cb3c (diff `9c17327..HEAD`).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | Sources/KokoSpaces/SettingsWindowView.swift:60, :69-76. Turning the toggle off saves `engine.settings.focusBorderColor` into `@State colorBeforeOff` and then clears it. Turning it on uses `colorBeforeOff ?? focusBorderOnColor`. The state persists across close and reopen because SettingsWindowController.swift:24-26, :40 keeps one NSWindow (`isReleasedWhenClosed = false`) and its NSHostingController. The logic is correct. It has no test, which SW-24 allows for the app target. The owner's hand check covers it. |
| 2 | minor | still open (minor) | The Resolution says the step was "added to the owner's manual check (Issue 13 Comments)". The Issue file has no Comments section in the worktree or in the main checkout, and the fix commit did not touch it. The step (type 0 in the width field and -5 in the inset field, press Return, see whether the field resets) is written only in review.md's Resolution. No code changed, as the finding allowed. See finding 1 below. |
| 3 | minor | rejection stands | This was noted and deferred, as the finding asked. docs/spec/focus-border.md:27, :162 and docs/spec/bar-bridge.md:131 are unchanged. Deliver should note them. |
| 4 | minor | rejection stands | The finding was optional. SW-24 lets the AppKit panel go untested. The pure rule is tested in `UserSettingsTests` ("clearing the colour removes the border"). |
| 5 | nit | resolved | .scratch/mvp-02-daily-polish/work/13/discovery.md plan step 2 drops the promise and says why. The reasoning holds: `setBarTopInset` only changes `settings` and writes the file, and the Engine tests use a fake display provider. |
| 6 | nit | resolved | Sources/KokoCore/Settings/UserSettings.swift:3-6 is re-wrapped. Only the comment changed. |

## Acceptance criteria

- [met] Test first (SW-20): updating border settings yields the new border model; clearing the colour removes it. — The fixes changed only a doc comment in UserSettings.swift. `scripts/test-file.sh Tests/KokoCoreTests/UserSettingsTests.swift` exits 0 with 6/6 passing, including "updating the colour or the width gives the new border style" and "clearing the colour removes the border".
- [not met] Manual check after install: change colour and width and see the border change at once; change the inset, relaunch, see the bar gap change. — The owner has to do this by hand after install (SW-24), and it has not been done. Add the off/on toggle restore (round-1 finding 1) and the refused-value field reset (round-1 finding 2) to the same session. This does not hold back APPROVED.
- [met] The typecheck check and the full suite pass. — I ran these myself and read each exit status: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, `scripts/test-file.sh Tests/KokoCoreTests/UserSettingsTests.swift` exit 0 (6 tests), `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift` exit 0 (5 tests). SettingsWindowView.swift has no test file (app target, SW-24). Deliver runs the full suite.

## Findings

1. minor — .scratch/mvp-02-daily-polish/issues/13-focus-border-and-bar-inset-in-settings.md:16 — The Resolution for round-1 finding 2 says the refused-value check is in the Issue's Comments, but there are no Comments. Fix: in deliver, add the hand-check steps to the Issue's notes or comments: the refused width/inset field reset, and the border toggle off/on restoring the last colour (until quit). The owner should not have to find them in review.md.

## Other checks

- Regressions: none found. The fix changed two source files. One change is comment-only (UserSettings.swift). The other adds one `@State` and expands the toggle's setter (SettingsWindowView.swift). No test was deleted or weakened, and the fix diff touches no test file.
- Scope: the fix stays within the round-1 findings. discovery.md and review.md are workflow records.
- Not verified: the toggle restore has never run. It compiles, and nothing else confirms it until the owner checks it by hand.
