# Issue 05 discovery: the Workspaces page takes over the Apps page

Pre-written on 2026-11-30 against main at 7d2af8c6. Line numbers are from that commit; re-check them in the worktree, since earlier Issues may have moved them.

Builds on `work/01` (the blocker): the box text and "Shown on" are `state.displayTitle(_:)` (01's planned `WorkspaceState.displayTitle`, which calls `DisplayNames.display(_:slot:)`: `built-in` becomes `Built-in`, an unclassified display keeps `display.name ?? id.key`). Don't write a second helper or repeat that fallback here. The preferred-display picker shows slots, so its labels go through `DisplayNames.slot(_:)` with the raw slot as `.tag`, as 01 did in the `workspaceDisplaysSection` picker (`SettingsWindowView.swift:412`) this Issue deletes. Issues 02-04 are built and merged before this one: `work/02` reworded `appsNote` to end "Saving an arrangement updates the rules of the apps on the desk." Carry that sentence over.

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`
  - `Page` (:21-67): drop `.apps` and insert `.workspaces` second, titled "Workspaces", with symbol `rectangle.stack` (the prototype's, `PrototypeStore.swift:116`) and a nil note. `.displays.note` (:62) becomes nil.
  - New `WorkspaceBoxItem` (id, title, display text or `Hidden`). New `WorkspaceDetailItem`, built by `detail(of: WorkspaceID)`. It holds: the number text and `hotkeys.switchModifiers.symbols + "2"`; `canMoveLeft` (n > 1) and `canMoveRight` (n < 9); `shownOn`; the preferred picker, which reuses `WorkspaceDisplayItem` (:201-226) and its slot logic (:595-604); windows by app, from `members` (count, missing when `window == nil`); `rules` (`AppRuleItem`, :101-115, where `workspace == number`); variants with index 0 and `activeVariant` marked; `canArrange` (`desk.shown.values` contains the id); `canDelete` (`DeleteConfirmationModel(state, deleting:) != nil`).
  - `orphanRules` (rules whose number no workspace has) and `selectedWorkspace` (`state.targetWorkspace?.id`, `WorkspaceState.swift:166`).
  - Remove what only the old rows used: `appRules` (:501), `workspaceTitles` (:505), `workspaceDisplays` (:509), `workspaceDisplaysHint` (:512), `workspaceDisplaysArrangement` (:532-539), `DisplaysArrangementItem` (:268-278), `workspaceDisplaysNote`, `displaysSaved/NoSavedArrangementTitle`, `singleDisplayHint` (:353-361) and `workspacePickerLabel` (:334). Keep `noPreferenceTitle` and `noActivePreferenceReason` (:363-366).
  - Strings: `switchToggleTitle` (:331) becomes "Switch to it". `appsNote` (:328) becomes `workspaceRulesNote`: "A new window of each app opens in this workspace without switching to it. Turn on Switch to it to show this workspace and focus the window." followed by work/02's sentence. Add `Hidden`, "None, reached from the menu", "Used when no saved arrangement decides what a display shows.", "Rules for workspaces that don't exist", `arrangeOnScreenTitle = "Arrange on Screen…"` and `deleteWorkspaceTitle = "Delete Workspace…"` (`StatusMenuModel.deleteWorkspaceTitle` is the build-mode panel's `Delete workspace…`, leave it). 07 points the menu's `arrangeWorkspaceTitle` at `arrangeOnScreenTitle`, so the two read the same.
  - `init` (:553): add `state: WorkspaceState = WorkspaceState()`. Its workspaces, `desk.shown`, `slots`, `targetWorkspace` and the delete check come from there. The default keeps `LaunchAtLoginTests:37` compiling. Leave the other parameters alone; 06 reshapes them.
- `Sources/KokoSpaces/SettingsWindowView.swift`
  - `body` (:30-43): pass `state: engine.state`. `appNames` (:39-41) must also cover member apps.
  - `pageContent` (:96-115): `.apps` becomes the Workspaces page. Delete the `workspaceDisplaysSection` call (:103-106) and function (:387-433).
  - Replace `appsSection`/`chooseApp` (:233-331). Keep the HStack row and its comment (:248-252), the `NSOpenPanel` and the remove alert.
  - Add `@State selectedWorkspace: WorkspaceID?`, which falls back to `model.selectedWorkspace`. Track it by id, because a renumber reorders the boxes.
  - Add `ProfileControl` cases (:446-461) for rename, renumber, each rule, Add App… and Delete. `prefer(_:for:)` (:436) stays for the picker. Rewrite the header comment (:6-19).
- `Sources/KokoPlatform/Apps/AppDisplayName.swift`: add an icon lookup (`urlForApplication`, then `icon(forFile:)`, as `PrototypeStore.swift:84-87` does).
- `Sources/KokoSpaces/DeleteConfirmation.swift:10`: let `ask` take what to send on Delete, so the page can send the resolver's `delete` (see Conflict). Give the new parameter a default that sends today's `.delete` event, so the build-mode panel's call and the menu's stay `ask(engine:workspace:)`; 07 calls it that way from the menu's Delete….
- `Engine+Settings.swift:48-54`: the `setAppRule` doc comment names the Apps page.
- Docs:
  - `docs/spec/menu-bar-and-login.md:110`: the page list, the Apps paragraph and the Displays preferred section. Its evidence is at :112.
  - `docs/spec/windows-come-and-go.md:22`, and `:39` ("which the Settings window's Apps page can set"; it already says a delete leaves no such rule).
  - `docs/spec/cli.md:630` (`appRules`: "`rule-set` or the Apps page"), `:647`, `:655`, `:958`, and `docs/spec/displays.md:101`. Line numbers are from main after Issue 03; re-check them.
  - `docs/adr/0011-a-workspace-may-prefer-a-display.md:21` ("the Apps page's \"Switch to its workspace\"").
  - The Name field accepts a digits-only name (the CLI's refusal is in `CommandParser`, not in `CommandResolver.resolveRename`); say so where the page's rename is documented, with no new rule.
  - `GLOSSARY.md:76` (**App rule**), `:157-158` (**Preferred display**), `:336` (**Settings window**).
  - `docs/manual-checks.md`: check 15 (:503-534) moves to the Workspaces page. Also check 16 :559 ("the Apps page's picker") and check 18 :605, :614, :617, :623, :629. Add a check for rename, renumber, switch and remove against `settings.json` and `koko state`, numbered after the last one in the file (04 adds one after check 20 first).

## Plan

1. Model tests first in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`, then the model. Commit. `TwoDisplayDesk.launched()` won't do: its displays have no names and no built-in panel. Build the state with `Fixtures.launchedState(displays: Self.named(Fixtures.arrangementA))` (`named` :365, which makes workspaces 1 and 2). Append 3-5 and set `desk.shown` as `StatusMenuModelTests.stateWithFiveWorkspaces` (:9-20) does. Show 5 on the MacBook, set `displayProfiles = [home with SlotRule(slot: "Alienware", nameContains: "AW2724HF")]`, `activeProfile = "home"`, and `focusedDisplay`. The tests:
   - (a) The boxes for 1-5 read `Alienware` on 2, `Built-in` on 5 and `Hidden` on the rest; `selectedWorkspace` is the focused display's.
   - (b) `detail(of:)` for 2 has the GitHub Desktop and Herdr rules, the preferred slot, the variants with the default marked, and `canArrange`; 3 has `!canArrange`.
   - (c) Move is disabled at 1 and at 9 (use `workspace(id:number:name:)`, :765), and a rule for 7, which no workspace has, appears only in `orphanRules`.
   - (d) `Page.allCases == [.general, .workspaces, .hotkeys, .displays, .profiles, .appearance]`, and `Page.displays.note == nil`. That note was the preferred section's header, and the rows' property is gone.
2. View, then commit. Each action runs `engine.reply(to:app: "")` and shows a refusal's `failure.message` under its control through `profileRefusal`:
   - rename on submit: `.rename(workspace: "id:<id>", name:, ...)`
   - move: `.renumber(workspace: "id:<id>", number: n±1, ...)`
   - switch: `.ruleSet(app:, workspace: String(n), switches:, ...)`
   - remove: `.ruleRemove(app:, ...)`
   - Add App…: `.ruleSet` to the selected number
   - Delete: `DeleteConfirmation.ask` with `.delete(workspace: "id:<id>", into: "id:<model.destination>", display: model.display.key, ...)`

   Two controls send events: `+` sends `engine.send(.newWorkspace)`, and Arrange sends `.focusDisplay(display)` when that display is not `targetDisplay`, then `.setBuildMode(true)`. Re-point `EngineProfilesTests` `windowModel(of:)` (:396-403, now passing `state: engine.state`), and :522/:532 (`workspaceDisplays[2]`), to `detail(of:)`'s picker.
3. Docs, glossary, manual checks. Commit.
4. Checks: `swift build --build-tests && scripts/lint.sh`, `scripts/test-file.sh` on `SettingsWindowModelTests` and `EngineProfilesTests`, the full suite, then the page by hand or with `agent-desktop snapshot --app koko.spaces`.

## Existing tests that change / prior art (`SettingsWindowModelTests`)

- Change :38 (sidebar), :50 (notes) and :178 (apps rows, which become the detail's rules). Drop :191 (`workspaceTitles`) and :347 (`singleDisplayHint`).
- Move to the detail picker: :206, :540-621 and :629-659. Update :310 (notes and the toggle) and :329 (`workspacePickerLabel` goes).
- Drop :795, :807 and :819 (the displays line). In :860, drop the `workspaceDisplays` reasons at :867.
- Prior art: `homeModel` (:717), `workspace(id:number:name:)` (:765), and the preference for a number with no workspace (:639). Also `EngineProfilesTests` `prefer(_:for:on:)` (:490), for "the window writes what the CLI writes".

## Settled in the Issue text (no conflict left)

Pre-writing found three contradictions in the Issue; the owner's Issue file was corrected on 2026-11-30 before the run, so the build follows it as written:
- The `+` box sends the menu's `.newWorkspace` (name prompt, then build mode). `resolveNew` emits `.createWorkspace`, with neither, so it is not used.
- Delete asks as the menu does, then sends the resolver's `delete` with `into` set to the alert's destination.
- A delete already drops its number's rules (`Engine.swift:469-473` → `renumberRuleSettings`), so an orphan rule comes only from a hand edit or the old 1–9 picker. The section stays.

## Risks and defaults

- Arrange: `setBuildMode` (`WorkspaceState+BuildMode.swift:45-57`) builds on `targetDisplay`, and `focusDisplay` (`WorkspaceState+Switch.swift:85`) sets it first. Check by hand that the right display builds while Settings is key.
- Unnumbered workspaces: `resolveRuleSet`/`resolvePrefer` refuse them (`number(of:in:)`, `CommandResolver.swift:1037`). Default: say "None, reached from the menu" and hide the move buttons, picker, rules and Add App….
- The resolver paths refuse without Accessibility (`commandReply`'s trust check). The menu events do not.
- `Engine.setAppRule` loses its last `Sources/` caller. Test calls use it as setup (`EngineSettingsTests`, `EngineRequestTests:2202-2203, 2559, 2577, 2893`, `EngineArrangementTests:496`, `EngineObservingTests:307`; 02 drops the one at `EngineArrangementTests:405`). Default: keep it as a test seam, fix its doc, and say so in the PR.
- Sidebar order: the spec ends at General, Workspaces, Displays, Hotkeys, Appearance. This Issue only inserts Workspaces; `work/06` plans the Displays move. Until then, Displays shows only "Connected displays".
- Rename commits on submit or blur. A blank name shows the resolver's "rename needs a name" under the field.
