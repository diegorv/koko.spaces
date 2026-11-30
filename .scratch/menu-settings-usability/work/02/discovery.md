# Issue 02 discovery: the Apps page says a save replaces its rules, and its rows keep one layout

Same pattern as `work/01` (texts in `SettingsWindowModel`, tested first in `SettingsWindowModelTests`, wired in `SettingsWindowView`, Apps paragraph of the spec updated). What differs is listed below.

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:290` `appsNote`: add the third sentence. Beside `removeAppLabel` (`:298`) add `workspacePickerLabel(_:)` ("Workspace for Google Chrome") and `switchToggleLabel(_:)` ("Switch to its workspace, Google Chrome").
- `Sources/KokoSpaces/SettingsWindowView.swift:231-259` (`appsSection` rows): replace `LabeledContent(item.name) { HStack {…} }` with one `HStack`: the name as `Text` with `lineLimit(1)` and tail truncation, a `Spacer`, then the picker, toggle and button, each `fixedSize()` with a higher layout priority so only the name gives way. The grouped form's `LabeledContent` moves its content under the label when the two do not fit, which is what gave "Google Chrome" and "GitHub Desktop" two lines. Picker and toggle get `.accessibilityLabel` from the new functions; the toggle keeps its visible title.
- `Tests/KokoCoreTests/SettingsWindowModelTests.swift:283-300`: expect the new note and the two labels.
- `docs/spec/menu-bar-and-login.md:110` Apps paragraph: the note's new sentence, one line per row with truncation, and what VoiceOver reads for the picker and toggle.

## Plan

1. Test first: change the note expectation and add the two label expectations; run `SettingsWindowModelTests`, see it fail.
2. Change `appsNote`, add the two label functions; run green. Commit.
3. Rework the row in the view; typecheck. Commit.
4. Update the spec paragraph. Commit. Run the targeted checks.

## Note text

"A new window of each app joins its workspace without switching to it. Turn on Switch to its workspace to show that workspace and focus the window. Saving an arrangement replaces these rules with the apps on the desk." Checked against `.scratch/arrangement-app-rules/spec.md`: the three explicit saves rewrite the rules; the save on quit writes none and is not an "arrangement save" the person makes, so "Saving an arrangement" (not "every save") stays true. "with the apps on the desk" covers the removal of a closed app's rule (the rules become exactly the desk).

## Why the controls read "Google Chrome"

The picker's own label is `item.name` (hidden), and `LabeledContent` in a grouped form gives its content the row's label for Accessibility. Setting explicit labels on each control and dropping `LabeledContent` removes both sources. The remove button already has its label; after the change it should read as set.

## Risks / defaults

- At 680 pt with the sidebar, the name column is narrow (about 100 pt); a long name truncates with "…". The name stays available through `.help(item.name)` on the text, so the full name shows on hover.
- The by-hand criteria (equal row heights with the owner's six rules, VoiceOver reading) are not run in this step: they need the built app on the owner's desk. Left for the owner.
