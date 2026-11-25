# 03: koko switch refuses a workspace shown elsewhere; koko focus-display

**What to build:** See `../spec.md`, default 4 (taken by Claude while the owner slept, 2026-11-24). Today `koko switch 3 --display X`, when display Y shows workspace 3, does not switch X: it moves the keyboard to Y and replies `focusOnly: true` with `display: Y` (`CommandResolver.resolveSwitch`, `WorkspaceState+Switch.swift` `switchDesk`'s `display(otherThan:showing:)` branch). That is a different operation from the one asked. From now on the CLI refuses it and names the explicit commands; a new `koko focus-display <display>` is the explicit focus move. ⌃⌥⌘<digit>, ⌃⌥⌘B, the menu and `koko://switch` keep the focus-only move (a hotkey has no display argument).

**Blocked by:** 02

**Status:** ready-for-agent

- [ ] `koko switch <ws> --display X` where another display Y shows `<ws>`: `refused` (exit 4), message `"\(workspace.name) is shown on \(Y name); use koko move-workspace or koko swap to bring it to \(X name), or koko focus-display \(Y selector) to go there"`, with and without `--dry-run`; no event is sent (CommandResolverTests, EngineRequestTests).
- [ ] `koko switch <ws> --display X` where X already shows `<ws>`: unchanged (today's result, including ending modes); where `<ws>` is hidden: unchanged.
- [ ] New `koko focus-display <display> [--dry-run] [--if-rev <revision>] [--json]` (`--display`-style selector as operand: `focused`, `main`, ordinal, key): parser, `CommandRequest.focusDisplay` + `Command.focusDisplay = "focus-display"` with encoding, resolver, Engine case, help line and paragraph.
- [ ] `focus-display` sends a new `Event.focusDisplay(DisplayID)` whose rule sets `focusedDisplay` and returns `focusEffect(on:)` only: it ends no mode, parks and restores nothing, changes no `shown`/`previous`. Core test: during show all and in build mode, nothing but the focus changes. Reply: `changed: false`, `focusOnly: true`, `display` the named display. An unknown display: `no_such_display` with choices.
- [ ] The hotkey/menu/URL focus-only path is unchanged (existing tests keep passing).
- [ ] `EventLogLine` prints `focusDisplay <key>` (test); the random sequences (`RandomEvents`, `RandomSequenceTests` exhaustive switches, `RandomEngineRun`) include the new event/command with a guard counter, drawn without shifting the seeds.
- [ ] Docs: `docs/spec/cli.md` (`koko switch` refusal, new `koko focus-display` section, table, exit codes), `docs/spec/switching-and-show-all.md` (CLI vs hotkey for a workspace shown elsewhere), `skills/koko/SKILL.md` (the `focusOnly` rules and the worked example's step 2), `KokoCommand.help`, e2e driver (`contractCommands`, a `focusDisplay` method; `switch` callers that relied on `focusOnly`).
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- The hotkey path goes through the same reducer (`switchToNumber`), so the refusal belongs in `CommandResolver.resolveSwitch`, not in the reducer.
- `CommandResolution.isFocusOnly` doc: `switch` no longer sets it; `focus` and `focus-display` do.
- Tests that assert `koko switch` replies `focusOnly: true` (CommandResolverTests ~:145, EngineRequestTests) change because the decision changed; list them in Comments.

## Comments
