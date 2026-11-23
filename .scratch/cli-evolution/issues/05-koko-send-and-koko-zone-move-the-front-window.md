# 05: koko send and koko zone move the front window

**What to build:** `koko send <workspace>` and `koko zone <n>` do what ⌃⌥⌘⇧N and ⌃⌥⌘F-n do, for the front window of the focused display. Both use Issue 04's command contract: the parser, the `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. No Event is added, and `state.json` and `settings.json` do not change shape.

`koko send <workspace> [--json] [--dry-run] [--if-rev <revision>]` resolves to `sendFrontWindow(toNumber:)`. The resolver checks, in this order:
1. The workspace selector (Issue 04's grammar: `1`...`9`, `id:<n>`, or a name). An unknown workspace is `no_such_workspace`, with the selectors that exist as choices. A shared name is `ambiguous`.
2. A workspace with no number (past nine, OQ-7) is `refused` with "send needs a numbered workspace". Issue 09 sends by id.
3. If the workspace on the focused display has no front window that is shown and not left alone, the command is `refused` with "no front window".
4. If the front window is already in that workspace, the resolver returns no events, so the reply is `ok: true, changed: false`.
5. Otherwise it returns `[.sendFrontWindow(toNumber: n)]`.

During show all, `send` is allowed, as the hotkey allows it: the membership changes, nothing is parked and nothing is focused. A send to the workspace another display shows still restores the window there.

`koko zone <n> [--json] [--dry-run] [--if-rev <revision>]` resolves to `putFrontWindowInZone(n)`. The resolver checks, in this order, which is the order the hotkey's rule uses:
1. If show all is on, the command is `refused` with "show all is on".
2. If the layout of the focused display's workspace has fewer than n zones, the command is `no_such_zone`, with choices `"1"`...`"k"`. With no layout, the choices are empty.
3. If there is no front window that is shown and not left alone, the command is `refused` with "no front window".
4. Otherwise it returns `[.putFrontWindowInZone(n)]`.

Both commands move the focus exactly as their hotkeys do, because they send the hotkeys' Events. `zone` records the app's seat, as ⌃⌥⌘F-n does (`snap` calls `seatApp`). `send` records none: `sendFrontWindow` moves the membership with `moveMember` and follows the target workspace's seat (`seatedZone`). During a drag, an open prompt or a pending desk re-assert they do what the hotkey does (spec, Busy states), and the Engine's trust and ready checks apply as for `switch`. Neither command takes `--display`. Passing one is a usage error (exit 2), decided before any connection: "koko: send acts on the focused display; it takes no --display" (or "zone ..."). For `zone`, an `<n>` that is not a whole number of 1 or more is also a usage error. There is no upper cap: `putFrontWindowInZone` checks only the layout's zone indices, so a number past the layout is `no_such_zone` from the resolver, with the zone numbers as choices. The reply's `display` is the focused display's key (`state.targetDisplay`) for both commands, also when a send moves the window to another display.

**Files:** Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandResolver.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift, Sources/KokoCore/Workspace/WorkspaceState+Send.swift, Sources/KokoCore/Workspace/WorkspaceState+Zone.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, docs/spec/cli.md, docs/spec/send-and-hotkeys.md

**File notes:** `CommandParser`, `CommandRequest` and `CommandResolver` are all from Issues 01 and 04; follow wherever those Issues put them. `KokoCommand.swift`: the help text. `LiveCommandSocketServer.swift` or wherever Issue 04 routes requests: `send` and `zone` each need a routing branch that builds the mutation, as `switch` does.

**Blocked by:** 04

**Status:** resolved

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`. Read the Contract section (Commands and the front-window note under them, Workspace selector, Reply, Error codes and exit codes, Busy states) and the Premises row "`sendFrontWindow` refuses during show all" (it does not).
- Line numbers are from main at e4cd69e. Issues 01-04 land before this one and add the command files, so find the code by the names given if it moved.
- Issue 04 is the base for this Issue. Reuse its `CommandParser` flag handling, its `CommandResolver`, its workspace selector and its reply. Do not add a second path. `--dry-run` and `--if-rev` need no work here: they come from `perform` (Issue 02).

What the core does today:
- `Event.putFrontWindowInZone(Int)` and `Event.sendFrontWindow(toNumber:)` are at `Sources/KokoCore/Events/Event.swift:34-37`. The reducer calls them at `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:85-88`.
- `sendFrontWindow(toNumber:)` is at `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:37-78`, with its doc comment at `:13-36`. The front window is `lastFocused` of the workspace shown on `targetDisplay`. It must have a window that is not left alone and is `.shown` (`:38-44`). Otherwise the rule returns `[]` silently, even for a number no workspace has. An unknown number announces "No workspace n" (`:45-47`, `:105-107`). The source workspace's own number returns `[]` (`:48`). During show all, a send to a hidden workspace moves only the membership (`:69`), and a send to another display's workspace restores the window with no focus (`:67`). The show-all part of the doc comment is at `:34-36`.
- `putFrontWindowInZone(_:)` is at `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift:12-23`, and `snap` (which records the seat) is at `:33-51`. Order: show all returns `[]` (`:13`); a missing zone n announces "No zone n" even with no front window (`:14-15`); then the same front-window guard as the send (`:16-20`); then snap and focus (`:21-22`).
- `zones(on:)` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:184-190`) gives the zones of the workspace shown on a display, in layout order. Its count is k for the `no_such_zone` choices. `targetDisplay` is at `Sources/KokoCore/Workspace/WorkspaceState.swift:115`.

How to keep the guards from drifting:
- The resolver repeats these guards so that the reply can say why. Put them in small functions on `WorkspaceState`, next to the rules they mirror. For example, a `frontWindow(on display:)` in `WorkspaceState+Send.swift` returns the workspace index, member and window key when there is a shown front window that is not left alone, and nil otherwise. Make `sendFrontWindow` and `putFrontWindowInZone` use that function for their own guard (`Send.swift:38-44`, `Zone.swift:16-20`), so that the rule and the check are the same code. This is a refactor with no change in behaviour: `SendTests` and `PutInZoneTests` are the guard. `frontWindow(on:)` gets no suite of its own; the guard suites and the `CommandResolverTests` cases below cover it.
- Keep the core's order for `zone` (show all, then zone count, then front window), so the CLI and the hotkey refuse the same case first. For `send`, the resolver names the workspace first, then the front window. The hotkey stays silent on an unknown number with no front window (`docs/spec/send-and-hotkeys.md`, "No front window, or a front window that is left alone"), but the CLI should name the typo. Never reorder the core rule.
- The "No zone n" and "No workspace n" announcements never reach the reducer from the CLI, because the resolver refuses those cases first. `messages` is therefore empty for both commands on success.

The front window from the CLI:
- "Front window" means koko's own focus tracking (`docs/spec/send-and-hotkeys.md`, "Which window counts as the front window"), not whatever macOS has in front. From a Raycast script command, koko does not track Raycast's panel, so the front window is the window the owner was using before Raycast opened. From a terminal, it is the terminal's window if koko tracks it, so `koko send 3` typed in a tracked terminal sends the terminal itself. Say this in `docs/spec/cli.md`, and say that Issue 09's `--window` is the form for agents.

Docs:
- `docs/spec/cli.md` (created in Issue 01, grown in 03 and 04) gains `send` and `zone`. Cover the arguments, the refusals with their codes and reasons, the show-all difference between them, the front-window note above, the seat and the focus, and "no --display". Add evidence lines for the tests below.
- `docs/spec/send-and-hotkeys.md`: "Sending the front window" (`:98`) and "Putting the front window in a zone" (`:214`) each gain one sentence linking to `cli.md`'s `send` and `zone` sections.

**Test first:**
- `CommandResolverTests."send 3 resolves to sendFrontWindow and zone 2 to putFrontWindowInZone"` (each with the focused display as `display`; fixture A, focus on the AW2724HF)
- `CommandResolverTests."send or zone with no front window is refused"` (no most recently focused member, and a left-alone front window; `@Test(arguments:)`)
- `CommandResolverTests."zone past the layout gives no such zone with the zone numbers"` (Halves: `zone 3` gives choices `["1","2"]`, also with no front window)
- `CommandResolverTests."zone during show all is refused, send during show all is not"`
- `CommandResolverTests."send to an unnumbered workspace is refused"` (a tenth workspace reached as `id:<n>` and by name)
- `CommandResolverTests."send to the window's own workspace answers changed false"` (the resolver returns no events. With the state copied, `handle(.sendFrontWindow(toNumber:))` for that number leaves the state equal)
- `CommandParserTests."send and zone refuse --display"` (also `zone 0`, `zone x` and a missing argument are usage errors, and the transport closure is never called)
- `KokoCommandTests."send --help and zone --help print the command's help and never ask koko"` (stdout names the arguments and the mutation flags, exit 0, `didAsk` false)
- `EngineRequestTests."koko zone 1 snaps the front window and answers after the write"` (Engine from fakes as in `EngineHotkeyTests."⌃⌥⌘F2 restores the front window to zone 2's frame through the window system"`, `Tests/KokoPlatformTests/EngineHotkeyTests.swift:140-155`; the reply comes after the held `FakeRuntimeStateFile` write, has `changed: true` and the focused display, and `FakeWindowSystem.calls` ends with the restore at the zone's frame and then the focus)

- [x] Test first: every case named in Notes fails before the change and passes after.
- [x] Guard (passes before and after): `SendTests`, `PutInZoneTests`, `ShowAllTests` and `EngineHotkeyTests` pass unchanged, including after the front-window guard is shared.
- [x] `koko send --help` and `koko zone --help` print their help from `KokoCommand.help` and never connect.
- [x] `docs/spec/cli.md` gains `send` and `zone`, as listed in Notes. `docs/spec/send-and-hotkeys.md` links to it from both sections.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-23, branch issue/05-koko-send-and-koko-zone-move-the-front-window: `koko send` and `koko zone` move the front window through the Engine request path (with `--dry-run`, `--if-rev`), share the front-window guard, print help from `KokoCommand.help`, and are documented in `docs/spec/cli.md`. Review round 1 APPROVED with findings 1-4; fixes for 1-3 landed, 4 rejected. Review round 2 APPROVED (one optional nit: no send `--dry-run` Engine test). Full suite `swift test` passed at cfc29a5 (exit=0, 366 tests in 44 suites and 990 tests in 79 suites); typecheck, lint, CommandResolverTests 18/18 and EngineRequestTests 30/30 pass.
