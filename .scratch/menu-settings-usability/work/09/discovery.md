# Issue 09 discovery

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:335` `workspaceDisplaysNote`: new text.
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift` (near `CurrentArrangementItem`, :233): a small `DisplaysArrangementItem` (title + slot lines) and a computed `workspaceDisplaysArrangement`, built from `currentArrangement` (profile, combination, isSaved, shown). `currentArrangement.shown` is the same `SavedArrangementItem.shown` map (:592-602) the Profiles page draws, so the slot lines reuse that code.
- `Sources/KokoSpaces/SettingsWindowView.swift:101-103, :387-421`: `workspaceDisplaysSection` takes the item and draws it as the section's first row, above the 1-to-9 pickers. The model is rebuilt from `engine.state` on every body pass (:32-43), so the line follows a lid change, a plug or a `koko arrangement` run as the Profiles page does.
- `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: new tests next to "Saved arrangements" (:617-); the note test (:308-318); the doc comment of the no-command test (:771-772), which says Issue 09 replaces the note.
- `docs/spec/menu-bar-and-login.md:110` (Displays page part) and the note's place; evidence line :112.
- `docs/manual-checks.md:503-532` check 15: one new step.

## Plan

1. Tests first: saved (`home`, `Alienware,built-in`, ws 2 on Alienware, ws 5 on built-in) gives the saved title and `Alienware: Workspace 2`, `built-in: Workspace 5`; `Alienware` not saved gives the no-saved title and no lines; no active profile gives nil; a renamed workspace and a deleted one read as the Profiles page row does (assert equal to `currentArrangement.shown` too).
2. Model: texts as static funcs `displaysSavedArrangementTitle(_:)`, `displaysNoSavedArrangementTitle(_:)`.
3. Note text, checked against `docs/spec/displays.md#a-hidden-workspace-may-prefer-a-display` (four readers: monitor arriving without a saved arrangement, switch rule, workspace move, replug fill).
4. View, docs, manual check 15.

## Prior art

- `homeModel`/`homeRows`/`workspace(id:number:name:)` helpers in `SettingsWindowModelTests.swift:671-737` (Issue 05's work folder `work/05`).

## Defaults taken

- The constant keeps its name `workspaceDisplaysNote`; only its text is replaced. It keeps `koko prefer <workspace> <slot>` (owner's proposed text; Issue 06 left it to this Issue).
- Note adds the replug fill the Issue's proposed text left implicit, since the criterion asks for the four readers.
- "No active profile" is read from `currentArrangement.profile` (the listing's `active`, as the Profiles page section uses).
- `.scratch/arrangement-details-ui/spec.md` now lives at `.scratch/archived/arrangement-details-ui/spec.md`, and its decision was already amended (lines 13 and 21-22) when the Issue was moved; only checked, changed if the wording no longer matches what is built.

## Risks

- The line is a hand check only (no SwiftUI test).
