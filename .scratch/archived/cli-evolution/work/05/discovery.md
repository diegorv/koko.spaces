# Issue 05 discovery: koko send and koko zone move the front window

Repeats the `switch` pattern of work folder 04 (parser flags, resolver, `Engine.commandReply`, help, docs). Only the differences are listed.

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:37-44`: new `frontWindow(on:)` (workspace index, member, window, frame) beside `sendFrontWindow`; the rule's guard uses it (`main` stays its own guard).
- `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:16-20`: the same guard through `frontWindow(on:)`; order unchanged (show all, zone count, front window).
- `Sources/KokoCore/Command/CommandRequest.swift:12,49,55`: `send(workspace:isDryRun:ifRevision:)`, `zone(number:isDryRun:ifRevision:)`; wire key `zone` (an Int) is new.
- `Sources/KokoCore/Command/CommandParser.swift:24,39`: `parseSend`, `parseZone` reuse `MutationFlags` with `--if-rev` only; `--display` anywhere is "koko: <cmd> acts on the focused display; it takes no --display".
- `Sources/KokoCore/Command/CommandResolver.swift:38`: `resolveSend(workspace:in:)`, `resolveZone(_:in:)`; `display` is `state.targetDisplay`, `isFocusOnly` false.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:22-26`: two routing branches into `commandReply` (Issue 04 routes here, not in `LiveCommandSocketServer`, which forwards every request).
- `Sources/KokoCore/ReadModel/KokoCommand.swift:15-57`: usage lines and a paragraph for each; the exit list gains "zone".
- Tests: `CommandResolverTests`, `CommandParserTests`, `KokoCommandTests`, `CommandRequestTests` (wire lines), `EngineRequestTests`.
- Docs: `docs/spec/cli.md` (`koko send`, `koko zone` sections, intro), `docs/spec/send-and-hotkeys.md:98,214` one link sentence each.

## Plan
1. Share the front-window guard (refactor) -> verify SendTests, PutInZoneTests, ShowAllTests unchanged.
2. Request + parser (CommandParserTests, CommandRequestTests first).
3. Resolver (CommandResolverTests first).
4. Engine routing (EngineRequestTests first), help (KokoCommandTests first).
5. Docs, targeted checks.

## Prior art
- `EngineHotkeyTests."⌃⌥⌘F2 restores the front window..."` (:140-155): `terminalDesk()` + `.activated`; in `EngineRequestTests` the launched Terminal desk on `laptop` already gives Halves; held writes as in "a switch is answered after state.json is written".
- `TwoDisplayDesk.focusedOnTheExternal()` + `.activated(pid: 502, focusedWindow: 21)` for fixture A with the focus on the AW2724HF and a front window there.

## Risks
- `frontWindow(on:)` changes two rules' guards: SendTests/PutInZoneTests are the guard; no behaviour change intended.
- With no main display but a focused one, the resolver can accept a send that the rule then drops (`main` guard): reply `changed: false`. Not handled (no such desk in practice).

## Defaults taken
- `zone <n>`: ASCII digits, no sign, no leading zero, at least 1 (as Issue 04's selectors); else usage "zone needs a zone number of 1 or more: <n>". Overflow is the same usage error.
- Missing operand: "send needs a workspace" / "zone needs a zone number"; two operands: "send takes one workspace: …" / "zone takes one zone number: …".
- `send --help`/`zone --help` print the general help, as `switch --help` does.
- `no_such_zone` message is the HUD's "No zone n"; refusal messages are exactly "send needs a numbered workspace", "no front window", "show all is on".
- `--display` is checked before the other flags, so `send 3 --display` (no value) gets the no-display message too.
