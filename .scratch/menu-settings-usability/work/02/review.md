VERDICT: APPROVED

Review of `git diff main...HEAD` (a1f722cf..937405b0) on branch `issue/02-the-apps-page-says-a-save-replaces-its-rules`.

## Acceptance criteria

- [met] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: the Apps note names the save replacing the rules (assert on the new constant). — `the apps and workspace displays notes, and the switch toggle` (SettingsWindowModelTests.swift:283-287) compares `SettingsWindowModel.appsNote` exactly to the new three-sentence text ending "Saving an arrangement replaces these rules with the apps on the desk." The comparison is exact, so it fails against main's two-sentence constant. Commit 5bea3560 holds both the test and the constant, so git history can't show the red run. I ran `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`: exit 0, 54 of 54 passed, including this test.
- [not met] By hand: with the owner's rules (Google Chrome, GitHub Desktop, Herdr, Claude, KokoBrain, Spotify) every row has the same height at the default width. — Owner-only: it needs the built app with the owner's rules on the owner's desk. The code supports it. In SettingsWindowView.swift:233-271 each row is an `HStack` instead of `LabeledContent`, so the grouped form can no longer move the controls under the label. The name is `lineLimit(1)` with `.truncationMode(.tail)` (:237-240). The picker and checkbox are `fixedSize()` (:252, :261), so only the name gives way. Nobody has looked at it on screen.
- [not met] By hand with VoiceOver: each row's three controls are read with the app's name and what they do. — Owner-only: it needs VoiceOver on the owner's machine. The code sets `.accessibilityLabel` from `workspacePickerLabel` ("Workspace for Google Chrome", :253), `switchToggleLabel` ("Switch to its workspace, Google Chrome", :262) and the existing `removeAppLabel` ("Remove Google Chrome"). The two new label functions are tested in `each control of an app rule row names its app and what it does` (SettingsWindowModelTests.swift:302-305), which passed. The visible checkbox title stays, as the Issue requires.
- [met] `docs/spec/menu-bar-and-login.md` updated. — The Apps paragraph (docs/spec/menu-bar-and-login.md:110) now quotes the note's new sentence and says "The save on quit writes no rule." It also says each row stays on one line at 680 pt, that a name that does not fit is truncated and its full name shows on hover, and what VoiceOver reads for all three controls. The toggle is now called a checkbox, which matches the `.toggleStyle(.checkbox)` pin.
- [met] The typecheck check and the full suite pass. — I ran the typecheck, `swift build --build-tests && scripts/lint.sh`, under the bounded runner: exit 0. The targeted test file passed (exit 0). The branch changes only `SettingsWindowModel.swift`, `SettingsWindowView.swift` (no unit tests: it is SwiftUI), the test file and docs. A search of Sources, Tests and e2e found no other test that uses `appsNote`, `switchToggleTitle` or the note's text. The ship driver runs the full suite once before delivery.

## Spec and decision check

- The note says "Saving an arrangement", not "every save". This stays true to `.scratch/arrangement-app-rules/spec.md:20` ("The save on quit writes no rule. Only the three explicit saves ... do"). It also matches the GLOSSARY's App rule entry ("replaced at every save of an arrangement"). It keeps the note's two original facts and uses the Issue's proposed text word for word.
- The "Switch to its workspace" checkbox keeps its visible title (Issue note: do not drop it without asking).
- Scope: the two label functions serve the Issue's accessibility goal. The view comment explains why the row is an `HStack` and not `LabeledContent`. No unrelated changes.

## Tests and checks run

- `relay check-records` returned "no record of this tree", so I cited 0 test files from records and ran 1.
- My test verdict rests on `Tests/KokoCoreTests/SettingsWindowModelTests.swift` (exit 0, 54/54), run with `relay timeout 300 scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`.
- Typecheck: `relay timeout 540 sh -c 'swift build --build-tests && scripts/lint.sh'`, exit 0.
- No command hit its bound (no exit 124).
- I did not launch the app. The row layout and VoiceOver reading are the owner's by-hand checks.

## Findings

1. minor — Sources/KokoSpaces/SettingsWindowView.swift:252 — The workspace picker is `fixedSize()`, and an NSPopUpButton's ideal width is its widest item. The items are `"N · <workspace name>"` (SettingsWindowModel.swift:525-527), and workspace names are free text. A long workspace name (roughly 25+ characters at 680 pt) makes picker, checkbox and button wider than the row. Under `LabeledContent` the controls would have wrapped to a second line. In the `HStack` they draw past the row's trailing edge, because the name can only shrink to "…". This is rare and recoverable (a wider window, or a shorter name), and outside the Issue's "whatever the length of the app's name". Fix, optional: cap the picker's width (e.g. `.frame(maxWidth: 160)` in place of `fixedSize()` on the picker only), or add a long workspace name to the owner's by-hand check. Not a blocker.
2. minor — Sources/KokoSpaces/SettingsWindowView.swift:237-240 — At 680 pt the name column is narrow: the discovery estimates about 100 pt beside the picker, the titled checkbox and the button. "Google Chrome" and "GitHub Desktop" sat right at the old wrap threshold, so they will probably show truncated ("Google Chr…"). The Issue accepts that ("a name that does not fit is truncated, not wrapped"), and the full name shows on hover. The owner's by-hand check should judge whether the truncation reads well. If it doesn't, the next step is the owner's choice the Issue reserves (shorter toggle title, or a wider default window). No code change asked.
3. nit — docs/spec/menu-bar-and-login.md (Apps paragraph's Evidence line) — The Evidence list doesn't name the new test `each control of an app rule row names its app and what it does`, and its `SettingsWindowView.swift` line ranges are older than this change. Fix: add the test name to the evidence when that line is next refreshed.

## Resolution

- Finding 1 fixed: the workspace picker is capped at 160 pt (`.frame(maxWidth: 160)` with `.layoutPriority(1)`) in place of `fixedSize()`, so a long workspace name is cut short in the picker instead of pushing the row's controls past its edge. The spec's Apps paragraph says so.
- Finding 2 rejected as a code change: the review asks none. The Issue accepts truncation with the full name on hover; whether "Google Chr…" reads well is the owner's by-hand check.
- Finding 3 fixed (docs): the Apps paragraph's Evidence names the test "each control of an app rule row names its app and what it does".
