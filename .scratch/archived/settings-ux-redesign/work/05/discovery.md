# Issue 05 discovery: the Workspaces page takes over the Apps page

Pre-written against 7d2af8c6, re-checked in the worktree at 12c58255 (after Issues 01-04). Builds on `work/01`: box text and "Shown on" are `WorkspaceState.displayTitle(_:)` (`WorkspaceState.swift:156`); picker labels go through `DisplayNames.slot(_:)` with the raw slot as tag. `work/02`'s closing sentence "Saving an arrangement updates the rules of the apps on the desk." carries over into the rules note.

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`
  - `Page` (:23-68): drop `.apps`, insert `.workspaces` second ("Workspaces", `rectangle.stack`, nil note); `.displays.note` becomes nil.
  - New `WorkspaceItem` (one per workspace, number order, unnumbered last by id): name, number, `shownOn` (display title or `Hidden`), the display showing it, number title and hint (`⌃⌥⌘2 switches to it`, else "None, reached from the menu"), `canMoveLeft`/`canMoveRight`, the preferred picker (`WorkspaceDisplayItem` :202-227, its slot logic :611-619; nil when unnumbered), windows by app (`WindowsItem`: count, missing count), `rules` (`AppRuleItem` :102-117), variants (default and active marked), `canArrange`, `canDelete` (`DeleteConfirmationModel(state, deleting:) != nil`).
  - `workspaceItems`, `selectedWorkspace` (`state.targetWorkspace?.id`, else the first), `orphanRules`.
  - Request builders the view sends through `engine.reply(to:app:)`: rename, renumber, rule-set, rule-remove, delete (selector `id:<n>`), so an Engine test can compare them with the CLI's.
  - Remove what only the old rows used: `appRules` (:517), `workspaceTitles` (:521), `workspaceDisplays` (:525), `workspaceDisplaysHint` (:528), `workspaceDisplaysArrangement` (:548-555), `DisplaysArrangementItem` (:274-283), `workspaceDisplaysNote`, `displaysSaved/NoSavedArrangementTitle`, `singleDisplayHint` (:368-376), `workspacePickerLabel` (:349), `appsNote`, `appsEmptyNote`, the `workspaceNames` init parameter and `WorkspaceDisplayItem.title`.
  - `init` (:569): add `state: WorkspaceState = WorkspaceState()` (keeps `LaunchAtLoginTests:37` compiling). Rules and profiles still come from the existing `appRules`/`profiles`/`activeProfile` parameters (the settings); 06 reshapes the rest.
- `Sources/KokoSpaces/WorkspacesPageView.swift` (new): the page, its own refusal state, the NSOpenPanel and remove alert moved from `appsSection`/`chooseApp` (`SettingsWindowView.swift:238-336`).
- `Sources/KokoSpaces/SettingsWindowView.swift`: `body` (:32-45) passes `state:` and app names for member apps too; `pageContent` (:89-108) routes `.workspaces`; delete `appsSection`, `chooseApp`, `workspaceDisplaysSection`, `prefer` (:396-448) and `ProfileControl.prefer`; rewrite the header comment (:6-21).
- `Sources/KokoPlatform/Apps/AppDisplayName.swift`: add `icon(_:)` (`urlForApplication`, then `icon(forFile:)`).
- `Sources/KokoSpaces/DeleteConfirmation.swift:10`: `ask` takes an optional `onDelete`; its default sends today's `.delete` event (menu and build-mode panel unchanged).
- `Sources/KokoPlatform/Engine/Engine+Settings.swift:48-54`: `setAppRule` doc names the Apps page; it keeps test callers only (EngineSettingsTests and others use it as setup). Keep it, fix its doc.
- Docs: `docs/spec/menu-bar-and-login.md:110`, `docs/spec/windows-come-and-go.md:22,39`, `docs/spec/cli.md:630,647,655,960`, `docs/spec/displays.md:103`, `docs/adr/0011-...md:21`, `GLOSSARY.md` (App rule, Preferred display, Settings window), `docs/manual-checks.md` checks 15 (:507), 16 (:563), 18 (:609-635), and a new check 22 after 21.

## Plan

1. Model tests first in `SettingsWindowModelTests` (state from `Fixtures.launchedState(displays: Self.named(arrangementA))` plus workspaces 3-5, `home` with `SlotRule(slot: "Alienware", nameContains: "AW2724HF")` set on both state and settings), then the model; move the old preferred-picker tests to the detail's picker; drop the old Apps/Displays rows tests. Commit.
2. Engine test in `EngineProfilesTests`: the page's requests write `settings.json` and change the state as `koko rename/renumber/rule-set/rule-remove` do; re-point `windowModel(of:)` and :522/:532 to the detail picker. Commit.
3. View, then docs, glossary, manual checks. Commit each.

## Defaults taken

- `+` box: `engine.choose(.newWorkspace)` (the menu's event: name prompt, then build mode), not the resolver's `new`.
- Delete: `DeleteConfirmation.ask` with an `onDelete` that sends the resolver's `delete` with `into` = the alert's destination and `display` = the alert's display key.
- Arrange: `.focusDisplay(display)` when it is not `targetDisplay`, then `.setBuildMode(true)`; disabled while no display shows the workspace.
- Unnumbered workspace: no move buttons, no picker, no rules and no Add App… (`resolveRuleSet`/`resolvePrefer` refuse it).
- Add App… for an app ruled to another number moves its rule here keeping its switch; an app already ruled here changes nothing.
- Orphan rules: name, "Workspace 7", and the remove button only.
- Rename commits on submit and when the field loses focus; a blank name shows the resolver's refusal under the field.
- The Displays page shows only "Connected displays" until 06 adds its pointer to this page.
- Risk: every resolver path refuses without Accessibility (`commandReply`'s trust check); the two events do not.
