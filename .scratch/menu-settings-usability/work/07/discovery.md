# Issue 07 discovery

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:594-601`: `workspaceDisplays` maps only the numbers in `workspaceNames` (the numbers a workspace has; the view builds it from `engine.state.workspaces`, `SettingsWindowView.swift:35-37`) plus the active profile's `preferredDisplays` keys, sorted. Doc comment at :506 changes. `workspaceTitles` (:502-505, the Apps picker) stays 1 to 9.
- `Sources/KokoSpaces/SettingsWindowView.swift:386-389` doc comment ("one row per workspace number"). The view already redraws from `engine.state` on every body pass (:32-43), so a New Workspace or a delete changes the rows while the window is open.
- `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: three new tests under "Preferred slots" (:537-); existing tests that assume nine rows built with no `workspaceNames` (:202-203, :206-217, :540-612, :822) get workspaces for the numbers they read.
- `docs/spec/menu-bar-and-login.md:110` ("Then comes one row per number from 1 to 9 …") and the evidence list :112; `docs/manual-checks.md:503-532` check 15 (Setup, step 1, step 4, a new step for New Workspace / delete).

## Plan

1. Tests first (red): ws 1-5 with `home` active gives rows 1-5; ws 1, 2, 4 and a preference `7: "built-in"` gives 1, 2, 4, 7 with row 7's slot `built-in`; no active profile with ws 1-3 gives 1-3, each disabled with `noActivePreferenceReason`.
2. Model: `numbers = Set(workspaceNames.keys).union(profile?.preferredDisplays.keys ?? [])`, sorted, filtered to `AppRule.numbers`; title from the same rule as `workspaceTitles`.
3. Fix the existing tests that now see fewer rows, keeping what each asserts.
4. Docs.

## Prior art

- Same section and helpers as Issue 09 (`work/09`): `homeModel`, `workspace(id:number:name:)`, `pessoal`, `Self.named(Fixtures.arrangementA)`.

## Checked before building: "None" on a number with no workspace

- `CommandResolver.resolvePrefer` (`CommandResolver.swift:886-897`) resolves the number through `workspace(_:in:)` before looking at `slot`, so `koko prefer 7 --clear` with no workspace 7 is refused "No workspace 7". `CommandResolverTests` "rule-set and prefer refuse an unnumbered workspace, an unknown one and a shared name" (`.unknown`, :1384-1430) already asserts it with `slot: nil`.
- So a listed row for a deleted workspace's preference cannot clear it: "None" shows "No workspace 7" under it. Per the Issue, the CLI rule is not changed here; the delivery reports it and asks the owner.

## Defaults taken

- Rows for a number outside 1-9 in `preferredDisplays` (hand-edited settings) are not listed: the page lists workspace numbers, and `koko prefer` takes 1-9 only.
- `workspaceNames` is the source of "a workspace has the number" (the view already passes it from the state); no new init parameter.

## Risks

- With no active profile and no numbered workspace the rows are empty, so the footer (it reads `rows.first?.disabledReason`) shows nothing. The desk always has workspace 1, so left as is.
- On-screen rows and following New Workspace / delete are a hand check only (manual check 15).
