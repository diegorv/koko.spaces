# Issue 02 discovery: build mode ends only when asked

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:36-53` `switchDesk`: show all still ends (hotkeys, Issue 01); build mode and the name prompt end (`endBuildMode()`) only when `display == desk.buildDisplay`. The re-assert of every display still runs when a mode ended. Doc comments of `switchTo` (lines 14-25) and `createWorkspace` (113-114) follow.
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:95` `newWorkspace` (⌃⌥⌘N): while building, on a target display other than the build display, refused with `.announce("Finish build mode first (⌃⌥⌘M)")`. On the build display it stays as today (prompt open: nothing; building without prompt: a new workspace there).
- `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:11` `showAll`: while building, refused with that HUD line; changes nothing.
- `Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift:47-49,91-93`: move and swap end build mode only when source or destination is the build display (they change what it shows, as its own switch does); show all ends as today.
- `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:64-71`: no code change; it reaches the new rule through `switchDesk` (deleting the workspace being built is a switch on the build display). Doc comment only if it names the old ending.
- `Sources/KokoCore/Command/CommandResolver.swift:453` `resolveShowAll`: turning show all on while building is `refused`, "build mode is on; finish it first (⌃⌥⌘M)". `--off` stays no events. `:467` `resolveNew`: with the name prompt open and `--display` not the build display, refused the same way (after show all's refusal, after the display).
- `Sources/KokoPlatform/Engine/Engine.swift:387-395`: code already closes the template/variant prompts only when the view leaves building; its comment names "a switch" and changes to "a switch on the build display".
- `Sources/KokoCore/ReadModel/KokoCommand.swift` help for `show-all`/`new` if it names the old ending; docs `docs/spec/build-mode-and-templates.md`, `docs/spec/switching-and-show-all.md:80-86,118,191`, `docs/spec/cli.md:113,147,388` and the show-all section, `skills/koko/SKILL.md`.

## Plan (test-first)
1. Core tests (fixture A, new `BuildModeOnAnotherDisplayTests` or rows in BuildModeTests): building on the MacBook (with and without the name prompt), a switch (hotkey number, `.switchTo(_, display: AW)`, ⌃⌥⌘B), `koko new` on the AW, and a delete of the AW's workspace leave `desk.view`, `buildDisplay`, `namePrompt` as they were; a switch on the MacBook still ends them. Move and swap off the build display need three displays (on two, both displays are always involved): MoveWorkspaceTests' `threeDisplays()` with build mode on the third. Show all and ⌃⌥⌘N on the AW while building: HUD, state unchanged.
2. Change the core; run the files that mention build mode, the name prompt or `buildDisplay` and update the tests that pinned the old ending (list in the Issue's Comments at review time).
3. CommandResolverTests rows for `show-all` and `new`; resolver change.
4. Engine test (EngineTemplatesTests, `displays: OwnerDisplays.arrangementA`): Save as template prompt and New variant prompt stay open after a switch on the AW, close after a switch on the build display.
5. RandomSequenceTests, EngineRandomSequenceTests: run, check the guard counters.
6. Docs and help.

## Prior-art tests
- `OtherDisplayWorkspaceTests.desk()` (fixture A, Workspace 3 hidden), its mode-row test (line 60); `MoveWorkspaceTests.threeDisplays()`; `DeleteTests` "deleting the workspace being built..."; `CommandResolverTests` `refused(...)` rows; `EngineTemplatesTests` "leaving build mode closes the template prompt" (line 125).

## Risks
- Tests on two displays that switch the other display while building now keep build mode (OtherDisplayWorkspaceTests line 190, MoveWorkspaceTests 357, Delete/NewWorkspace/ShowAll tests, `ShowAllTests` "show all while building leaves build mode").
- Random runs: show all while building and ⌃⌥⌘N elsewhere now do nothing; exits/entries counters may drop.
- With the prompt open and the build display's `previous` switched onto the other display, Cancel falls back to the lowest hidden workspace (existing fallback); with none hidden Cancel does nothing.

## Defaults taken
- "A switch on the build display" includes a move or swap that changes what the build display shows.
- ⌃⌥⌘N while building is refused on any display but the build display, prompt open or not (on another display it would move build mode off the build display).
- `koko new` is refused only with the name prompt open and only on another display (the Issue's reading); without the prompt it runs and leaves build mode alone.
- The HUD names ⌃⌥⌘M even when the owner rebound it (the Issue's text).
