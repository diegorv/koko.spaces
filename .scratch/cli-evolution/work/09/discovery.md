# Issue 09 discovery: koko send and koko zone move a window by its key

Repeats the parser/request/resolver/Engine-routing pattern of work folder 05. Only the differences are listed.

## Files that change
- `Sources/KokoCore/Events/Event.swift:36-39`: `sendWindow(WindowKey, to: WorkspaceID)`, `putWindowInZone(WindowKey, zone: Int)`.
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:83-86`: two cases.
- `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:37-75`: factor `:47-58` and `:60-71` into `move(_:member:from:to:)`; `sendFrontWindow` keeps guard, `lastFocused`, show-all exit, focus; new `sendWindow(_:to:)`, `displayAfterSend(of:toWorkspaceAt:)` for the resolver.
- `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:12-20`: shared `zoneNumbered(_:on:)` + `noZone(_:)`; new `putWindowInZone(_:zone:)` and `zoneTarget(of:)` (workspace index, member, display).
- `Sources/KokoCore/Command/CommandRequest.swift:15,17`: `window: Int? = nil` on `send` and `zone`; wire key `window`, left out when nil.
- `Sources/KokoCore/Command/CommandParser.swift:74-113`: `--window` value flag on both; plain digits >= 1.
- `Sources/KokoCore/Command/CommandResolver.swift:83-120`: `resolveSendWindow`, `resolveZoneWindow` (separate, so Issue 05's functions stay as they are).
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:28-35`: route on `window`. `Sources/KokoPlatform/Engine/EventLogLine.swift:89-119`: log lines for the new events.
- `Sources/KokoCore/ReadModel/KokoCommand.swift:19-20,60-66`: usage lines and help paragraph gain `--window` (KokoCommandTests asserts the usage lines).
- Tests: SendTests, PutInZoneTests, SeatsTests, CommandParserTests (the Issue 05 row asserting `--window` is unknown goes: the Issue makes it valid), CommandResolverTests, CommandRequestTests, KokoCommandTests, EngineRequestTests, RandomEvents, RandomSequenceTests, RandomEngineRun, EngineRandomSequenceTests.
- Docs: `docs/spec/cli.md`, `docs/spec/send-and-hotkeys.md`, `docs/spec/zones-drag-and-snap.md`, `docs/decisions/open-questions.md` OQ-12.

## Plan
1. Refactor `sendFrontWindow` onto `move` -> SendTests, ShowAllTests unchanged.
2. Events + rules test-first (SendTests, PutInZoneTests, SeatsTests).
3. Request + parser test-first (CommandRequestTests, CommandParserTests); resolver (CommandResolverTests); Engine (EngineRequestTests).
4. Random coverage, help text, docs, targeted checks.

## Prior art
- SendTests `twoDisplays()` (fixture A, :308) for the cross-display and show-all cases; `desk()` (:28) for park.
- PutInZoneTests `desk(front:)` (:24) and the fixture-A test (:300).
- EngineRequestTests "koko zone 1 snaps the front window..." (:698) for the held write.

## Risks
- `move` changes the hotkey's code path: SendTests is the guard; effects and order unchanged.
- A parked window sent to a shown workspace: restored like a switch would (no `parkedTopLeft` reset, as `assertDesk` does none).

## Defaults taken
- `no_such_window` message "No window <key>"; refusals exactly as the Issue words them ("window <key> is left alone", "window <key> is not shown; switch to its workspace first", "show all is on"). The test name's "names the workspace" is read as "its workspace" in that fixed text.
- `--window` value: ASCII digits, no sign, no leading zero, >= 1; else usage "<cmd> needs a window key of 1 or more: <v>". A value starting with `-` is "--window needs a value" (MutationFlags).
- `--display` with `--window` keeps Issue 05's message.
- `send --window` to its own workspace: `display` follows the same rule (the display showing it, own display during show all, else null).
