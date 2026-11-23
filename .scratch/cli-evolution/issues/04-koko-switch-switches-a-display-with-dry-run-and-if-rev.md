# 04: koko switch switches a display, with --dry-run and --if-rev

**What to build:** This Issue adds the first mutation:

```
koko switch <workspace> [--display <display>] [--dry-run] [--if-rev <revision>] [--json]
```

It sets the command contract that every later command reuses. A switch does exactly what ⌃⌥⌘N does. After this Issue, the owner can call `koko switch` from Raycast.

The parser (KokoCore, no I/O) reads `--json`, `--dry-run`, `--display <value>` and `--if-rev <token>`, in any order after the workspace. An unknown flag, a missing workspace, a second workspace, or `--display` or `--if-rev` with no value is a usage error (exit 2), decided before any connection. `koko switch --help` prints the command's help and never connects.

A pure `CommandResolver` in KokoCore runs inside the Engine's request step (Issue 02's `resolve` closure), against the current state. It first checks busy, then resolves the display, then the workspace.

Busy: the resolver refuses with `busy` while any of these holds:
- a drag is in progress;
- the name prompt is open, or one of the Engine's prompt flags is set (passed in a small context value);
- a desk re-assert is pending.

Display selectors:
- `focused` is the default, `state.targetDisplay`, resolved when the request runs;
- `main` is the main display;
- `1`...`n` counts `displaysInReadingOrder`;
- `<uuid>#<index>` is a display key.

A display that is not connected, or a selector that matches none, is `no_such_display`, with the connected keys in reading order as choices. The resolver never relies on the core's silent fallback to the target display.

Workspace selectors:
- `1`...`9` is a workspace number;
- `id:<n>` is a workspace id;
- anything else is a name, matched exactly but without case. A name that two workspaces share is `ambiguous`, with their `id:` selectors as choices.

An unknown workspace is `no_such_workspace`. Its choices are the selectors that exist: each workspace's number, or `id:<n>` when it has none, numbered ones first, then by id.

What the resolver sends:
- a numbered workspace resolves to `switchToNumber(n, display: <resolved display>)`;
- any other workspace resolves to `switchTo(id, display: <resolved display>)`.

`Event.switchTo` gains `display: DisplayID?`. As for `switchToNumber`, nil or a display that is not connected means the target display. The menu passes nil, so the menu and its tests behave as before.

The reply carries `ok`, `changed`, `revision`, `dryRun`, `focusOnly`, `display` (the key of the display used), `messages` and `workspace` (null for `switch`). `messages` holds the resolution's command-layer lines first, which the HUD never shows, then the core's announce texts, which the HUD still shows (spec, Reply). `switch` adds no command-layer line; Issues 06 and 08 do.
- A workspace another display already shows moves focus there and moves no window, as the hotkey does. The reply has `focusOnly: true`, and `display` is that other display.
- A switch to the workspace already shown on that display is `ok: true, changed: false`.
- `--dry-run` and `--if-rev` go to Issue 02's `perform` unchanged, so every later mutation gets them for free. A dry run replies with what `changed` would be and moves nothing.

The CLI's output:
- on success it prints nothing, and with `--json` it prints the reply;
- on an error it prints `koko: <message>` on stderr, and with `--json` the error reply on stdout;
- an error the client decides with no server reply (`usage`, `not_running`, `not_responding`, a reply whose own `protocol` is not 1, `path_too_long`) still prints `koko: <message>` on stderr, and with `--json` it prints `{"error":{"choices":[],"code":…,"message":…},"ok":false}` on stdout, with no `app`, `protocol` or `revision` (spec, Reply);
- the exit codes follow the spec's table: 0 ok, 2 usage, 3 not found or ambiguous, 4 not trusted, not ready, busy, refused or shutting down, 5 revision conflict, 69 not running, not responding, protocol mismatch or socket path too long.

No file format changes: `state.json`, `settings.json` and `snapshot.json` stay as they are.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/StatusMenu/StatusMenuModel.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandReply.swift, Sources/KokoCore/Command/CommandResolver.swift (new), Sources/KokoCore/Command/CommandErrorCode.swift (new), Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift (or wherever Issue 01 routes requests), Sources/KokoPlatform/Engine/Engine.swift (or the Issue 02 request file), Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift (new), Tests/KokoCoreTests/SwitchTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/LiveCommandSocketTests.swift, docs/spec/cli.md, docs/spec/switching-and-show-all.md, GLOSSARY.md. The paths of the Issue 01-03 files are the ones those Issues chose. Find them by type name.

**Blocked by:** 03

**Status:** ready-for-agent

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`, sections Contract (Commands, Workspace selector, Display selector, Reply, Error codes and exit codes, Busy, Revision) and Implementation Decisions (Pure parts in KokoCore, Engine request path, Displays). Read them first. The relay agent sees only this Issue and the docs in `.agent-relay-lite/config.json`.
- Line numbers are from main at e4cd69e, before Issues 01-03. Find the code by the names given if it moved.
- Owner questions with defaults (spec, Open questions). A different answer changes only this Issue:
  - with no `--display`, the switch acts on the focused display, resolved in the loop (the ADR-0010 hotkey rule), and the reply names it;
  - busy refuses and never queues;
  - a workspace shown on another display gets the hotkey's focus-only move, reported as `focusOnly`, and is not refused.

What exists today (KokoCore):
- `Event.switchTo(WorkspaceID)` is at `Sources/KokoCore/Events/Event.swift:23`, and `switchToNumber(Int, display: DisplayID?)` at `:28`. Its doc comment at `:24-27` is the wording to copy for the new `display:`.
- The handler is at `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:75-80`. `.switchTo` uses `targetDisplay` (`:76`). `.switchToNumber` maps a display that is not connected to nil and falls back to `targetDisplay` (`:77-80`). Make `.switchTo` do the same. This is the only pattern match on `.switchTo` in Sources and Tests.
- `.switchTo` has one producer outside tests, the status menu row (`Sources/KokoCore/StatusMenu/StatusMenuModel.swift:88`). Give the new label a default (`case switchTo(WorkspaceID, display: DisplayID? = nil)`) so the ~35 test files that build `.switchTo(id)` keep compiling. The menu then sends `.switchTo(row.id, display: nil)` explicitly.
- `switchTo(number:on:)` is at `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:5-11`. It announces "No workspace n" when the number is unknown. The resolver refuses that case first, so a CLI request never produces that HUD text.
- `switchDesk(to:on:)` is at `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:36-53`:
  - a switch ends show all, build mode and the name prompt (`:39-43`);
  - a workspace another display shows only moves the focused display (`:44-47`);
  - the workspace already shown re-asserts the desk (`:49`);
  - an unknown workspace, or a display that shows nothing, changes nothing (`:37-38`).
- `focusOnly` is decided by the resolver before the events run: the target workspace is in `desk.shown` for a display other than the resolved one. `display` in the reply is then that other display.
- Issue 08 adds a fourth busy case for `template` and `variant` only: build mode on a display other than the one named (spec, Busy). Write the busy check so that a command can add a case to it, and do not add that case here: `switch` ends build mode.
- Busy uses three state fields. `state.drag != .idle` (`Sources/KokoCore/Workspace/WorkspaceState.swift:18`). `state.namePrompt != nil` (`:59`). `state.isDeskReassertPending` (`:63`).
- Busy also uses six Engine flags: `renaming`, `isNamingTemplate`, `renamingTemplate`, `isNamingVariant`, `renamingVariant` and `isRecordingHotkey` (`Sources/KokoPlatform/Engine/Engine.swift:33-51`). They are not core state. Pass them to the resolver as a `CommandContext { isPromptOpen: Bool }` (or one field per flag), which the main-actor `resolve` closure builds from the Engine inside the loop. KokoCore must not see the Engine (SW-14).
- Busy refuses while a prompt is open, so the CLI never closes a prompt the owner is typing in.
- Displays:
  - reading order is `displaysInReadingOrder` (`WorkspaceState.swift:95-99`);
  - the main display is `mainDisplay` (`:90`) and the default is `targetDisplay` (`:115`);
  - a key parses with `DisplayID(key:)` (`Sources/KokoCore/Displays/DisplayID.swift:18`) and prints with `.key` (`:14`);
  - after a successful parse, check that the display is in `state.displays`.
  - When `targetDisplay` is nil (no main display known), answer `no_such_display` with the connected keys.
- zsh keeps a `#` inside a word, but a `#` at the start of a word begins a comment. The docs tell users to quote keys: `koko switch 2 --display '37D8…#0'`.

The request path (from Issues 01-03):
- `CommandRequest` gains a `switch` case. It carries the raw workspace selector, the optional raw display selector, `dryRun` and the optional `ifRevision`. The selectors are resolved in the app, never in the client, because only the loop knows the current desk.
- The server handles `switch` by building one Issue 02 mutation. The mutation carries `ifRevision` and `dryRun`, plus a `resolve` closure that calls `CommandResolver` with the state and the context.
- Issue 02's `resolve` returns an `EngineResolution<Payload>` or a refusal. Add `CommandResolution { display: DisplayID?, focusOnly: Bool, workspace: CommandReply.Workspace? }` in `CommandResolver.swift` (KokoCore) and use it as the payload: the resolver returns the events, its messages and a `CommandResolution`, and the `resolve` closure wraps them in an `EngineResolution`. `workspace` stays nil here; Issue 07 fills it through `refine`. Do not change Issue 02's types, and do not move the resolution into the socket layer.
- The trust, ready and if-rev checks stay in the Engine (Issue 02). The resolver checks only busy and the selectors.
- `changed` comes from the revision (spec, Revision). The focused display is not in the revision key, so a focus-only switch normally replies `changed: false, focusOnly: true`. If it ended show all, it replies `changed: true`, because Issue 03 puts `showingAll` in the read model and so in the key. Ending build mode alone keeps `changed: false`, because build mode is not in the read model. Test the plain case and the show-all case, and say so in `docs/spec/cli.md`.
- Add `CommandErrorCode: String, Codable, CaseIterable` in `Sources/KokoCore/Command/CommandErrorCode.swift`, with a case for every reply error code in the spec's table (`no_such_workspace` … `revision_conflict`, `protocol_mismatch`). `not_running` and `not_responding` stay `CommandTransportResult` cases (Issue 01), because no reply carries them. `CommandReply`'s error `code` decodes into the enum, and `EngineRefusal.refused(code:)` (Issue 02) takes it in place of a `String`. Issue 01's exit-code function maps it with one switch with no default (SW-40), so a new case does not compile until it has an exit code. Since the app and the client ship in one bundle, a code the client cannot decode is handled as `protocol_mismatch`.

Random sequences:
- In `Tests/KokoCoreTests/Support/RandomEvents.swift:152-154`, the `switchTo` branch passes a random connected display or nil. The invariants must hold at every step.
- `RandomEngineRun`'s `menuSwitch` goes through the menu (`Tests/KokoPlatformTests/Support/RandomEngineRun.swift:413`), so it keeps sending nil. Change it only if the compiler asks.
- This Issue edits `RandomEvents.swift`, as daily-workflow-gaps Issues 18 and 19 do. Run it after they merge, or rebase on them.

Docs and tests:
- Add the glossary entry Dry run (domain-modeling conventions, `GLOSSARY.md`, next to Read model at `:263`). A dry run checks a mutation and handles its events on a copy of the state. It replies whether the desk would change, and writes, moves and focuses nothing. _Avoid_: simulation, preview.
- Test names are sentences written as raw identifiers, and table cases use `@Test(arguments:)` (SW-20). Core tests assert `(state, event) -> (state, effects)` and call `expectInvariantsHold` (SW-23). Fixture A is `Fixtures.arrangementA` (`Tests/KokoCoreTests/Support/Fixtures.swift:24-31`): the MacBook (`macBookID`) is main, with the AW2724HF (`externalID`) above it.

**Test first:**
- `CommandParserTests."switch takes a workspace, a display and the mutation flags"` (table: `switch 2`, `switch 2 --display main`, `switch Mail --dry-run --json`, `switch id:9 --if-rev 68444:13 --display 2`, flags before and after one another)
- `CommandParserTests."switch without a workspace, with an unknown flag or with --if-rev and no value is a usage error"` (table, and none of them asks koko)
- `CommandResolverTests."switch 2 resolves to switchToNumber on the focused display"` (fixture A, focus on the AW2724HF: `switchToNumber(2, display: externalID)`, reply display `externalID.key`)
- `CommandResolverTests."main, a reading-order ordinal and a key each name their display"` (table on fixture A: `main` and `1` give the MacBook, `2` and the AW's key give the AW)
- `CommandResolverTests."an unknown number gives no such workspace with the selectors that exist"` (choices include an unnumbered workspace as `id:<n>`)
- `CommandResolverTests."a display that is not connected gives no such display with the connected keys"` (table: a key from `lidClosed` that fixture A lacks, ordinal `3`, `0`, a malformed key)
- `CommandResolverTests."a name is matched without case and a shared name is ambiguous"`
- `CommandResolverTests."an unnumbered workspace resolves to switchTo with its id and display"`
- `CommandResolverTests."a workspace the other display shows resolves with focusOnly and that display"`
- `CommandResolverTests."a drag, an open prompt or a pending desk re-assert gives busy"` (`@Test(arguments:)`: drag, name prompt, context prompt flag, `isDeskReassertPending`)
- `SwitchTests."switchTo with a display switches that display, and nil switches the target display"` (fixture A; also a display that is not connected acts as nil)
- `EngineRequestTests."a switch is answered after state.json is written, with the new revision and the display used"` (`FakeRuntimeStateFile` write held, `CallLog` order)
- `EngineRequestTests."a switch to a workspace the other display shows answers focusOnly and moves no window"` (no restore or park in `FakeWindowSystem.calls`; `changed: false`, and `changed: true` when the switch ends show all)
- `EngineRequestTests."a dry-run switch moves no window and keeps the revision"` (and replies `changed: true`)
- `EngineRequestTests."a switch while the name prompt is open is busy and leaves the prompt open"`
- `KokoCommandTests."each error code maps to its exit code"` (`@Test(arguments: CommandErrorCode.allCases)`, plus `.notRunning` and `.notResponding`; each case's expected exit comes from the spec's table)
- `KokoCommandTests."success prints nothing, --json prints the reply, an error prints its message on stderr"` (`@Test(arguments:)`; rows include a `.notRunning` transport result and a usage error such as `switch --json`, each with and without `--json`: stderr has the message, and with `--json` stdout is exactly `{"error":{"choices":[],"code":"not_running","message":"koko is not running"},"ok":false}` plus a newline, or the `usage` equivalent)
- `LiveCommandSocketTests."koko switch over the socket switches the desk and the windows get their restores"` (real client and server on a short temp path, Engine from fakes; asserts the reply and `FakeWindowSystem.calls`)

- [ ] Test first (SW-20): every case named in Test first fails before the change and passes after.
- [ ] Guard (passes before and must pass after): `SwitchTests`, `FocusedDisplaySwitchTests`, `StatusMenuModelTests`, `SwitchURLTests` and `EngineMenuTests` pass unchanged. The menu and `koko://switch` behave as before.
- [ ] `RandomEvents` passes a display or nil for `switchTo`, `RandomSequenceTests` and `EngineRandomSequenceTests` pass for their seeds, and the invariants hold at every step.
- [ ] `docs/spec/cli.md` gains `switch`, along with the shared contract it introduces: the workspace and display selectors (with the advice to quote keys), the reply keys (with `focusOnly` and why a focus-only switch is usually `changed: false`), the error codes, the exit-code table, `--dry-run`, `--if-rev`, busy, and a Raycast script command example that calls `~/.local/bin/koko` by its full path. `docs/spec/switching-and-show-all.md` ("Which display a switch acts on", `:30`) adds `koko switch` to the list of inputs and links to it. `GLOSSARY.md` has Dry run.
- [ ] The typecheck check and the full suite pass.
- [ ] Manual check after install (arrangement A: the MacBook main with the AW2724HF above; recorded in Comments). `koko switch 2 --display main` switches the MacBook. With the focus on the AW, `koko switch 2` switches the AW. `koko switch 7` exits 3 and lists the choices. `koko switch 3 --dry-run --json` shows `"changed": true`, and the desk does not move. With koko quit, `koko switch 2` exits 69.

## Comments
