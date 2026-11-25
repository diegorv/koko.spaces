# Issue 01 discovery: show all has an explicit off

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+ShowAll.swift:9`: new `endShowAll()` (view normal, `reassertEveryDisplay()` + `focusEffect(on: targetDisplay)`).
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:155`: `.showAll` toggles (`endShowAll()` during show all). `handle(_:)` (line 26) appends `.announce("Show all ended")` when an event other than `.showAll`, `.launched`, `.observed` took the view out of showingAll: one place covers ⌃⌥⌘<n>, ⌃⌥⌘N, ⌃⌥⌘B, ⌃⌥⌘M, ⌃⌥⌘⇧←/→, menu switch and delete rows, URL switches.
- `Sources/KokoCore/Command/CommandRequest.swift:42,205,356`: `.showAll(off: Bool, isDryRun:, ifRevision:)`, JSON `"off": true` only when set, decoded `?? false` (as `gather`).
- `Sources/KokoCore/Command/CommandParser.swift:322`: `--off`.
- `Sources/KokoCore/Command/CommandResolver.swift`: `resolveShowAll(off:in:)`: `[.showAll]` only when it changes the view, else no events (`changed: false`). One `showAllIsOn` refusal, "show all is on; run koko show-all --off first", checked first in `resolveSwitch`, `resolveMoveWorkspace`, `resolveSwap`, both `resolveSend`, `resolveDelete`, `resolveNew`; `zone`, `template`, `variant`, `variant-delete` keep their check, with the new message.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:81`: pass state and `off`.
- `Sources/KokoCore/ReadModel/KokoCommand.swift:28,136-138` help; docs `docs/spec/switching-and-show-all.md`, `docs/spec/cli.md` (show-all, refusals, lines 183/217/364/444/503), `docs/spec/send-and-hotkeys.md`, `docs/spec/menu-bar-and-login.md:19`, `docs/spec/build-mode-and-templates.md:174`, `skills/koko/SKILL.md`.
- `e2e/src/drivers/koko.ts:347` `showAll({ off })`, `e2e/src/drivers/koko.test.ts:89`.

## Tests to copy
- `ShowAllTests` (`twoWorkspaces()` fixture A), `CommandResolverTests` (`refused(...)`, the zone show-all rows), `CommandParserTests`/`CommandRequestTests` (the `--gather` round trip), `EngineRequestTests` (`koko show-all` twice, line 1495; the refused switch during show all, line 643).

## Risks
- Every core test that ends show all by a hotkey event now gets an extra `.announce`; those expectations change (ShowAllTests, BuildModeTests, SwitchTests, Delete/Move tests...). Found by running the files that mention show all.
- The second `.showAll` no longer changes nothing: tests and the random sequence that press it twice now end show all.
- HUD shows the last announce: "Show all ended" comes after a rule's own line (a move's "X now shows Y" is then replaced on screen; the reply still lists both, but the CLI cannot reach it during show all).

## Defaults taken
- Send hotkey: it does not end show all today (`sendFrontWindow` stays in show all), so "as today" keeps that, with no HUD; Issue 05 changes send during show all.
- The new CLI refusals come before any selector (as `zone` without `--window`), so a typo during show all is `refused`, not `no_such_*`.
- `template`/`variant`/`variant-delete` keep today's scope: refused only for a workspace a display shows (a hidden one moves no window).
- The toggle and `--off` show no HUD; a display change or relaunch ending show all shows none either.
- `renumber`, `variant-add`, `variant-rename`, `save` stay allowed (they move no window).
