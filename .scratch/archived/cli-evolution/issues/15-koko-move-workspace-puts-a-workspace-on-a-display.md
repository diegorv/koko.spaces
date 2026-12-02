# 15: koko move-workspace puts a workspace on a display

**What to build:** One command on Issue 04's command contract: the parser, the `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. One core event is added. `state.json` and `settings.json` do not change shape.

```
koko move-workspace <workspace> --display <display> [--json] [--dry-run] [--if-rev <revision>]
```

It puts a workspace on a display. Today, with display A showing X and display B showing Y, `koko switch X --display B` only moves focus to A (`focusOnly: true`). Putting X on B takes two switches and a third workspace to leave on A, and even then it is not a swap. ADR-0010 records the owner's answer that "a 'move this workspace to the other monitor' command is needed" (`docs/adr/0010-a-workspace-per-display.md:53`). ⌃⌥⌘→ and ⌃⌥⌘← (daily-workflow-gaps Issue 02) answer it from the keyboard for the focused display and its neighbour; the CLI has no way to do it.

Parser (KokoCore, no I/O):
- It takes exactly one positional, the workspace selector, then the flags in any order, as `switch` does (Issue 04).
- `--display <display>` is required (owner answer, second round). Without it, the command is a usage error (exit 2), `koko: move-workspace needs --display`, decided before any connection. This holds with `--dry-run` too: unlike `delete --yes`, the display is part of what the command means, not a confirmation.
- A missing workspace, a second positional, `--display` or `--if-rev` with no value, and any other flag (`--yes`, `--window`, `--name`, `--overwrite`) are usage errors (exit 2) and never connect.
- `koko move-workspace --help` prints the command's help and never connects.

Selectors, resolved in the app (Issue 04):
- The workspace: `1`...`9`, `id:<n>` or a name, exactly as for `switch`. An unknown one is `no_such_workspace` with Issue 04's choices. A shared name is `ambiguous` with the `id:` selectors as choices.
- The display: `focused`, `main`, a reading-order ordinal or a key, exactly as for `switch`. One that is not connected, or matches none, is `no_such_display` with the connected keys in reading order. `--display focused` is accepted: it is an explicit summon, because the caller typed it (spec, Out of Scope). It resolves to `state.targetDisplay` when the request runs, and to `no_such_display` when that is nil.
- No busy check (spec, Busy states). A drag, an open prompt or a pending desk re-assert does not refuse the command. Its event goes to the reducer exactly as ⌃⌥⌘→'s does.

The resolver checks the display, then the workspace, then picks one of three outcomes by where the workspace is shown:
1. **The display already shows it.** No events, so the reply is `ok: true, changed: false`. No focus moves, and show all, build mode and the name prompt stay as they are (see Notes, default taken).
2. **The workspace is hidden** (no display shows it). It resolves to `[.switchTo(id, display: display)]`, Issue 04's event. The result is exactly what `koko switch <workspace> --display <display>` does to a hidden workspace: the display shows it, the workspace it showed becomes that display's `previous`, show all, build mode and the name prompt end, the display becomes the focused display, and the workspace's front member is focused.
3. **Another display shows it.** It resolves to `[.swapShownWorkspaces(from: source, to: display)]`, where `source` is the display that shows it. The two displays swap their shown workspaces, as ⌃⌥⌘→ and ⌃⌥⌘← do. As with the hotkey, the swap ends show all, build mode and the name prompt (a new workspace keeps its default name), forgets a bare-desktop click, leaves `previous` and `returning` alone, makes `display` the focused display and focuses the moved workspace's front member there (koko is activated when it has no shown member). Any third display is untouched.

With one display connected, the workspace is either shown there or hidden, so cases 1 and 2 cover it. The core's "No other display" HUD is never reached from the CLI.

The new core event `swapShownWorkspaces(from: DisplayID, to: DisplayID)` swaps the workspaces `from` and `to` show, with the rule body of ⌃⌥⌘→. The hotkey's rule becomes "pick the neighbour in `displaysInReadingOrder`, then swap". The same display twice, or a display that shows no workspace (which includes a display that is not connected), changes nothing.

The reply:
- `display` is the destination's key, the display named by `--display`, in all three cases.
- `focusOnly` is `false`, always. `workspace` is null. `messages` is `[]`: the command layer adds no line, and neither event announces anything.
- `changed` comes from the revision (spec, Revision). Cases 2 and 3 change `desk.shown`, which the read model shows as `displays[].activeWorkspace` (`Sources/KokoCore/ReadModel/ReadModel.swift:161`), so they answer `changed: true`. With `--dry-run` they answer `changed: true` and move nothing. Case 1 answers `changed: false`.
- `--dry-run` and `--if-rev` go to Issue 02's `perform` unchanged, as for every mutation: the if-revision is checked inside the loop before the resolver runs, and a dry run handles the events on a copy.
- The output and exit codes are Issue 04's: nothing on success, the reply with `--json`, `koko: <message>` on stderr for an error, exit 0, 2, 3, 4, 5 or 69 by the spec's table.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandResolver.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoPlatform/, Tests/KokoCoreTests/MoveWorkspaceTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, docs/spec/cli.md, docs/spec/displays.md, skills/koko/SKILL.md, .scratch/cli-evolution/spec.md

**File notes:** The command files are from Issues 01 and 04 (`CommandParser`, `CommandRequest`, `CommandResolver`, in `Sources/KokoCore/Command/` unless those Issues put them elsewhere; find them by type name). `KokoCommand.swift`: the help. `Sources/KokoPlatform/`: the code where Issue 04 turns a `switch` request into an Engine mutation (find it by `CommandResolver`). `CommandParserTests` is Issue 01's, `CommandResolverTests` Issue 04's, `EngineRequestTests` Issue 02's. Also the suite that holds Issue 04's exact-JSON test of the `switch` request (Issue 04 names none; if the merged code has no request test, use Issue 01's `CommandReplyTests`). `docs/spec/cli.md` is Issue 01's, `skills/koko/SKILL.md` Issue 10's. `.scratch/cli-evolution/spec.md`: Release gate item 8 only.

**Blocked by:** 04, 10

**Status:** resolved

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`. Read the Contract (Commands, Workspace selector, Display selector, Reply, Error codes and exit codes, Busy states, Revision), Implementation Decisions (Engine request path, Displays, Focus), Out of Scope (the `move-workspace` line) and Owner answers (second round). The contract this Issue carries is item N5 of `.scratch/cli-evolution/work/cli-additions-decision.md`, and the owner's yes is answer 8 of `work/owner-answers-2026-11-23-cli-additions.md`. The relay agent reads only this Issue and the docs in `.agent-relay-lite/config.json`, so what it needs is restated here.
- Line numbers are from main at a31ae1a, before Issues 01-14. Issues 01-10 add the command code this one builds on, none of which exists on main yet. Read the merged code and use the names it shipped:
  - `CommandRequest`, `CommandParser` and `CommandReply` (Issue 01, grown by 03 and 04);
  - `Engine.perform`, `EngineMutation`, `EngineResolution`, `EngineRefusal` and `EngineReply` (Issue 02);
  - `CommandResolver`, `CommandResolution { display, focusOnly, workspace }`, `CommandErrorCode` and `Event.switchTo(WorkspaceID, display: DisplayID?)` (Issue 04);
  - the `wroteSettings` flag on `CommandResolution` (Issue 08), which stays false here;
  - the `RandomEngineRun` input that sends CLI requests through `engine.perform` (Issue 04, for example `cliRequest`);
  - `docs/spec/cli.md` with its command index (Issues 01 and 10) and `skills/koko/SKILL.md` (Issue 10).
- Issues 11-14 may land before this one. They touch the same parser, resolver, `RandomEvents.swift`, `RandomSequenceTests.swift`, `docs/spec/cli.md` and `skills/koko/SKILL.md`, and the relay runs them one at a time. Add next to what they added.

What the core does today:
- `Event.moveShownWorkspace(DisplayDirection)` is at `Sources/KokoCore/Events/Event.swift:60-62`. `Event.switchTo(WorkspaceID)` is at `:21-23`; Issue 04 gives it `display: DisplayID?`. The reducer's exhaustive switch is `apply(_:)` in `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:37-131`; `.moveShownWorkspace` is at `:109-110` and `.switchTo` at `:75-76`. Every event after launch passes the `isLaunched` gate at `:18-23`.
- `moveShownWorkspace(_:)` is at `Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift:21-37`, with its doc comment at `:2-20`:
  - `:22`: no target display, or a target that shows nothing, changes nothing;
  - `:23-24`: with one display, it announces "No other display";
  - `:25-28`: it picks the neighbour in `displaysInReadingOrder`, wrapping around, and needs it to show a workspace;
  - `:29-36`, the swap body: `desk.view = .normal`, `desk.buildDisplay = nil`, `namePrompt = nil`, `desktopClickDisplay = nil`, the two `desk.shown` entries swapped, `focusedDisplay = destination`, then `reassertEveryDisplay() + focusEffect(on: destination)`.
- `reassertEveryDisplay()` is at `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:224-226`, and `focusEffect(on:)` at `:306-312`. The second focuses the workspace's `lastFocused` member when it is shown and not left alone, else its shown member with the lowest window key, else it activates koko.
- `switchDesk(to:on:)` is at `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:36-53`:
  - `:39-43`: it ends show all, build mode and the name prompt;
  - `:44-47`: a workspace another display shows only moves focus there. This is why `koko switch` cannot do this Issue's job;
  - `:48-52`: otherwise the display shows it and its old workspace becomes `previous`.
- `displaysInReadingOrder` is at `Sources/KokoCore/Workspace/WorkspaceState.swift:91-99`, `mainDisplay` at `:90`, `targetDisplay` at `:115`. `DisplayDirection` is `Sources/KokoCore/Displays/DisplayDirection.swift:1-5`.
- Invariants (`Sources/KokoCore/Workspace/Invariant.swift`): 1 (`:4-7`) says that after launch `desk.shown` has exactly one key per connected display when a main display is known, and none otherwise. So `desk.shown[d] == nil` covers both "not connected" and "shows nothing", and the swap's guard needs no separate connected check. 9 (`:26-27`, no workspace shown twice) and 10 (`:28-29`, `buildDisplay` exactly while building) hold after the swap, because a swap exchanges two distinct values and clears build mode together with its display.
- No input but the hotkey sends `moveShownWorkspace` (`Sources/KokoCore/Hotkeys/HotkeySettings.swift:98-99`).

The core change:
- Extract the swap body (`:29-36`) into `mutating func swapShownWorkspaces(from source: DisplayID, to destination: DisplayID) -> [Effect]` in the same file. Its guard is `source != destination`, `let moved = desk.shown[source]` and `let arriving = desk.shown[destination]`, else `[]`. Give it the doc comment paragraphs about the swap (`:5-8` and `:10-17`, reworded for two named displays: "`destination` becomes the focused display").
- `moveShownWorkspace` keeps `:22-27` in the same order, so a target that shows nothing still returns `[]` before the "No other display" check. It then returns `swapShownWorkspaces(from: source, to: destination)`. Its doc comment keeps the target, the neighbour, the order, the wrap-around and the one-display HUD, and points to the swap function for the rest. Its state and effects do not change: `MoveWorkspaceTests` and `OtherAppMovesTests` are the guard.
- Add `case swapShownWorkspaces(from: DisplayID, to: DisplayID)` to `Event.swift`, next to `moveShownWorkspace`, with a doc comment: "`koko move-workspace`: `from` and `to` swap their shown workspaces, and `to` becomes the focused display, with the moved workspace's front member focused there. The same display twice, or a display that shows no workspace, changes nothing." Add its branch to `apply(_:)`. The spec names the event `swapShownWorkspaces(DisplayID, DisplayID)` (Implementation Decisions, Displays). The labels say which display ends up focused (see Comments).
- The hidden case needs no new event: it is Issue 04's `switchTo(id, display:)`. The resolver sends `switchTo` for a numbered workspace too, not `switchToNumber`. Both reach `switchTo(_:on:)` (`WorkspaceState+Switch.swift:29-32`; `switchTo(number:on:)` at `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:5-11` only looks the number up first), so the result is the same. The resolver has already resolved the id.

The command layer:
- `CommandRequest` gains a `move-workspace` case. It carries the raw workspace selector, the raw display selector (never nil), `dryRun` and the optional `ifRevision`. It is encoded like Issue 04's `switch` request, with the same key names and `"command":"move-workspace"`.
- The server handles it as it handles `switch`: one Issue 02 mutation with `ifRevision`, `dryRun` and a `resolve` closure that calls `CommandResolver`. The resolver returns the events, no messages, and `CommandResolution(display: <destination>, focusOnly: false, workspace: nil)`, with `wroteSettings` false.
- Find the source display with the same check Issue 04 uses to decide `focusOnly`: the display other than the destination whose `desk.shown` value is the workspace (`switchDesk`'s test at `WorkspaceState+Switch.swift:44`). If Issue 04 put it in a helper on `WorkspaceState`, call it. Do not write a second copy.
- `KokoCommand.help` gains the command's line, for example `koko move-workspace <workspace> --display <display>   put a workspace on a display; one another display shows swaps with it`. It also gains the rule that `--display` is required.
- The `display` key in the reply is the destination in every case, also when nothing changed. That matches the spec's Reply rule ("the display the command acted on").

Default taken (case 1, the display already shows the workspace): no events, so show all, build mode and an open name prompt stay as they are, and focus does not move. The approved contract says `ok: true, changed: false`. Sending `switchTo` there, as `koko switch` does for the shown workspace, would re-assert the desk and end show all. That answers `changed: true` during show all, against the contract. The agent ends show all with `koko switch` (spec, Commands). This is listed in Comments.

Busy states and build mode: the command does what the reducer does with the event, as ⌃⌥⌘→ does. The swap ends build mode on any display and closes the name prompt, keeping the new workspace with its default name (`MoveWorkspaceTests.swift:392-406`). The Engine's template and variant prompts close with build mode, as `Engine.process` already does (`Sources/KokoPlatform/Engine/Engine.swift:270-275`).

Focus: like `switch`, this command moves the keyboard to the destination display (owner's contract: "the moved workspace's front member is focused"). An agent that moves a workspace onto its own terminal's display loses the keyboard to that workspace's front window. The skill and `docs/spec/cli.md` say so.

Random sequences:
- `Tests/KokoCoreTests/Support/RandomEvents.swift`: the header (`:4-22`) requires a branch for every new case. Add a draw next to `workspaceMove()` (`:237-242`, hooked at `:181` in `hotkeyPress`), from `escapes` like it, with a chance of about 0.01. The draw is `.swapShownWorkspaces(from:to:)`, mostly with two different connected displays, now and then with a gone one (`DisplayID(uuid: "GONE", index: 0)`, as `switchDisplay` does at `:374-378`), and now and then with the same display twice. Unlike `workspaceMove()`, it takes the state, to pick the displays. It draws in any view, including show all, building and with the name prompt open. Mention it in the header's list of what the user does. If a seed then counts no swap, raise the chance; do not drop the counter's check.
- `Tests/KokoCoreTests/RandomSequenceTests.swift`: add a `displaySwaps` counter next to `workspaceMoves` (`:118`). Count it in the event switch with `twoDisplaysSwapped(before:after:)` (`:512-520`), as `.moveShownWorkspace` does at `:245-246`. Add `#expect(displaySwaps > 0, "seed \(seed)")` next to `:320`. Add `.swapShownWorkspaces` to the exhaustive switch of the activation test at `:455-459`, and name the swap in the guard's doc comment (`:30-55`). Let the compiler find any other exhaustive switch over `Event`.
- `Tests/KokoPlatformTests/Support/RandomEngineRun.swift`: the run drives the Engine only through its entry points (header `:5-11`). Extend Issue 04's CLI input with a `move-workspace` request: a random workspace selector (a number, an `id:`, a name, one that does not exist) and a random display selector (`focused`, `main`, `1`, `2`, `3`, a connected key, a gone key). Add no input of its own. `EngineRandomSequenceTests` runs with two displays in one of its setups (`docs/spec/displays.md:279`), so the swap is reached.

Docs:
- `docs/spec/cli.md`: a `move-workspace` section, and a row in the command index (command, what it does, the events it resolves to: `swapShownWorkspaces`, `switchTo` or none, the codes `no_such_workspace`, `ambiguous` and `no_such_display`, Issue 15). The section covers:
  - the arguments and the required `--display`, with the usage message, and `--display focused` as an explicit summon;
  - the three cases, and that `switch` to a workspace another display shows only moves focus;
  - the reply: `display` is the destination, `focusOnly` is false, and `changed` is true for a swap or a switch and false when the display already shows the workspace;
  - the keyboard going to the destination;
  - with three displays, only the source and the destination change;
  - quoting a display key;
  - evidence lines naming the tests below.
- `docs/spec/displays.md`, "Moving the shown workspace to the next display" (`:57`): add one sentence to its paragraph at `:61`. "`koko move-workspace <workspace> --display <display>` swaps the same way between the display that shows the workspace and the display named, and switches the named display to a hidden workspace (`[CLI](cli.md#…)`)." In "Multiple displays", extend the "Moving the shown workspace" bullet (`:283`) with this Issue's status (next item).
- Multiple displays status, for `docs/spec/cli.md` and the bullet at `docs/spec/displays.md:283`. Core-tested on fixture A (both directions, from a display that is not focused, show all, the name prompt), with three displays (the third untouched) and with one display (`lidClosed`: the resolver, and a swap of the display with itself). Engine-tested on fixture A. To be hand-checked on arrangement A in the spec's Release gate item 8. Arrangement B is core-tested through the shared swap body only (`MoveWorkspaceTests."in fixture B, ⌃⌥⌘→ from the AW moves its workspace to the MacBook"`). The lid closed during a move and identical monitors are not tested.
- `skills/koko/SKILL.md` gains two rules in Issue 10's plain, imperative style:
  - "To put a workspace on a display, run `koko move-workspace <workspace> --display '<key>'`. When another display shows it, the two displays swap; when it is hidden, the display switches to it. The keyboard goes to that display. `koko switch` to a workspace another display shows only moves focus (`focusOnly: true`)."
  - Add `move-workspace` to the rule that lists the commands that take `--display` on two displays. Here it is always required.
  Every command and flag in the skill must be in `docs/spec/cli.md`'s command index (Issue 10's acceptance rule).
- `.scratch/cli-evolution/spec.md`, Release gate item 8 (`:321`), gains this sentence, as the spec says each of Issues 11-15 does: "`move-workspace` (Issue 15): on arrangement A, `koko move-workspace <n> --display '<key>'` swaps the two displays' workspaces as ⌃⌥⌘→ does, puts a hidden workspace on the display named, and answers `changed: false` for a workspace that display already shows." Edit nothing else in spec.md.
- Test names are sentences written as raw identifiers, and table cases use `@Test(arguments:)` (SW-20). Core tests assert `(state, event) -> (state, effects)` and call `expectInvariantsHold` (SW-23). Fixture A is `Fixtures.arrangementA` (`Tests/KokoCoreTests/Support/Fixtures.swift:24-31`): the MacBook (`macBookID`) is main and first in reading order, and the AW2724HF (`externalID`) is above it and second. `TwoDisplayDesk` (`Tests/KokoCoreTests/Support/TwoDisplayDesk.swift:8`) puts Terminal's window 11 (key 1) in Workspace 1 on the MacBook and Notes' window 21 (key 2) in Workspace 2 on the AW. In `MoveWorkspaceTests`, `desk()` (`:52-59`) focuses the MacBook, `threeDisplays()` (`:282-293`) adds `rightDisplay` (`:24-27`), and `deskWithHidden()` (`:356-372`) adds a hidden Workspace 3, "Mail".

If the build gets too big, split it in two, in this order:
1. The core: the extraction, the event, `MoveWorkspaceTests`, `RandomEvents` and `RandomSequenceTests`. Nothing sends the event yet but the random sequence.
2. The command: parser, request, resolver, Engine test, the `RandomEngineRun` request, `docs/spec/cli.md`, `docs/spec/displays.md`, the skill and the Release gate line.

**Test first:**
- `MoveWorkspaceTests."swapping a display with its neighbour gives the same state and effects as the hotkey"` (`@Test(arguments:)` over four setups, each run on two copies of one state, giving equal states and equal effects, with `expectInvariantsHold` on both):
  - `desk()`: `.moveShownWorkspace(.next)` and `.swapShownWorkspaces(from: macBook, to: external)`;
  - `deskWithHidden()` after `.showAll`: the same pair;
  - `desk()` after `.newWorkspace` (building, name prompt open): the same pair;
  - `threeDisplays()`: `.moveShownWorkspace(.previous)` and `.swapShownWorkspaces(from: macBook, to: rightDisplay.id)`.
- `MoveWorkspaceTests."swapping from the AW to the focused MacBook brings the AW's workspace there and focuses its front window"`: on `desk()`, `.swapShownWorkspaces(from: external, to: macBook)` gives `desk.shown == [macBook: workspace2, external: workspace1]` and `focusedDisplay == macBook`. The effects are exactly `[.restore(window: key(2), binding: notes21, frame: <notesFrame mapped onto the MacBook>), .restore(window: key(1), binding: terminal11, frame: <terminalFrame mapped onto the AW>), .focus(window: key(2), binding: notes21)]`. This is the case the hotkey cannot reach: the source is not the focused display.
- `MoveWorkspaceTests."swapping a display with itself or with one that is not connected changes nothing"` (`@Test(arguments:)`: on `desk()`, `(macBook, macBook)`, `(macBook, gone)` and `(gone, external)` with `gone = Fixtures.mainDisplay.id`, which fixture A lacks; on `Fixtures.lidClosed`, `(externalID, externalID)`. The state equals the state before, and the effects are `[]`)
- `CommandParserTests."move-workspace takes a workspace, a required display and the mutation flags"` (table: `move-workspace 2 --display main`, `move-workspace Mail --display focused --dry-run --json`, `move-workspace id:9 --if-rev 68444:13 --display 37D8832A-2D66-02CA-B9F7-8F30A301B230#0`, and the flags in another order)
- `CommandParserTests."move-workspace without --display, without a workspace or with a flag it does not take is a usage error"` (table: `move-workspace 2` and `move-workspace 2 --dry-run` both say `move-workspace needs --display`. `move-workspace --display main`, `move-workspace 2 3 --display main`, `move-workspace 2 --display`, `move-workspace 2 --display main --if-rev`, `move-workspace 2 --display main --yes` and `move-workspace 2 --display main --window 5` are usage errors too)
- The exact-JSON test of the request, in the suite where the merged code tests the `switch` request (else `CommandReplyTests`): `move-workspace 2 --display main --dry-run` encodes as one sorted line with `"command":"move-workspace"` and Issue 04's key names, and decodes back to an equal value.
- `CommandResolverTests."move-workspace swaps, switches or does nothing by where the workspace is shown"` (`@Test(arguments:)` on fixture A with Workspace 1 on the MacBook, Workspace 2 on the AW, a hidden numbered Workspace 3 and a hidden unnumbered workspace. Every row has `focusOnly: false`, `workspace: nil` and no messages):
  - focus on the MacBook, `move-workspace 2 --display main`: `[.swapShownWorkspaces(from: externalID, to: macBookID)]`, display `macBookID.key`;
  - focus on the MacBook, `move-workspace 1 --display 2`: `[.swapShownWorkspaces(from: macBookID, to: externalID)]`, display `externalID.key`;
  - focus on the MacBook, `move-workspace 3 --display '<externalID.key>'`: `[.switchTo(<id of 3>, display: externalID)]`, display `externalID.key`;
  - `move-workspace id:<n> --display main` for the unnumbered one: `[.switchTo(<its id>, display: macBookID)]`;
  - `move-workspace 2 --display 2`: `[]`, display `externalID.key`;
  - focus on the AW, `move-workspace 1 --display focused`: `[.swapShownWorkspaces(from: macBookID, to: externalID)]`, display `externalID.key`;
  - focus on the AW, `move-workspace 2 --display focused`: `[]`, display `externalID.key`.
- `CommandResolverTests."with one display, move-workspace switches a hidden workspace there or does nothing"` (`Fixtures.lidClosed` with a hidden workspace: `move-workspace 1 --display main` gives `[]`, the hidden one gives `[.switchTo(id, display: externalID)]`)
- `CommandResolverTests."move-workspace refuses an unknown workspace or display with Issue 04's codes and choices"` (table on fixture A, no events in any row: `move-workspace 7 --display main` is `no_such_workspace` with the selectors that exist. `move-workspace 2 --display 3`, `--display 0` and `--display '<Fixtures.mainDisplay.id.key>'` are `no_such_display` with `[macBookID.key, externalID.key]`. A name two workspaces share is `ambiguous` with their `id:` selectors)
- `EngineRequestTests."koko move-workspace swaps the two displays' workspaces after the write and replies with the destination"`. Build the Engine as `EngineHotkeyTests."on arrangement A, ⌃⌥⌘→ writes the swapped desk before the restores, moves each window to the other display and keeps the keyboard with the moved one"` does (`Tests/KokoPlatformTests/EngineHotkeyTests.swift:228-283`, the setup at `:233-263`: `OwnerDisplays.arrangementA`, Terminal 11 on the MacBook and TextEdit 21 on the AW, the launch showing Workspace 1 and 2). Activate Terminal 11 so the MacBook is focused, then hold the `FakeRuntimeStateFile` write and `perform` `move-workspace 2 --display main`. Assert:
  - no reply arrives until `release()`, and `CallLog` shows `.stateWritten` before the reply;
  - the reply is `ok: true, changed: true, focusOnly: false`, with `display` the MacBook's key and the revision one above the one before;
  - `engine.state.desk.shown == [macBook: 2, external: 1]`;
  - after the run, TextEdit 21's frame is on the MacBook, Terminal 11's is on the AW, and `windowSystem.calls.last == .focus(textEdit21)`.
- `EngineRequestTests."a dry-run move-workspace replies changed true and moves nothing"` (same setup: `writeCount`, `FakeWindowSystem.calls`, `engine.state` and the revision are unchanged)

Changes to existing tests:
- Issue 01's `KokoCommandTests."help, a command's help, --version and usage errors never ask koko"` table gains `["move-workspace", "2"]` (usage, exit 2) and `["move-workspace", "--help"]` (help, exit 0). Neither calls `ask`.
- `RandomSequenceTests` gains the `displaySwaps` counter and the new case in its exhaustive switches, as in Notes.

- [x] Test first: every case named in Test first fails before the change and passes after.
- [x] Guard (passes before and after): every existing `MoveWorkspaceTests` case, `OtherAppMovesTests`, `ZoneSizeReportTests` (its ⌃⌥⌘→ cases at `:379-391`), `HotkeyBindingTests`, `HotkeySettingsTests` and `EngineHotkeyTests` pass unchanged. ⌃⌥⌘→ and ⌃⌥⌘← behave as before, "No other display" included.
- [x] `swapShownWorkspaces` has a `RandomEvents` branch and reaches `RandomEngineRun` as a `move-workspace` request. `displaySwaps` in `RandomSequenceTests` is above 0 for the three seeds, every other guard counter stays above 0, the invariants hold at every step, and `EngineRandomSequenceTests` passes for its seeds.
- [x] `docs/spec/cli.md` has the `move-workspace` section and its command index row. `docs/spec/displays.md` has the sentence at `:61` and the status in the bullet at `:283`, as listed in Notes.
- [x] `skills/koko/SKILL.md` has the two rules from Notes, and every command and flag in it is in `docs/spec/cli.md`'s command index.
- [x] The spec's Release gate item 8 has the `move-workspace` sentence from Notes.
- [x] The typecheck check and the full suite pass.

## Comments

### Open points for the owner

Found while detailing this Issue on 2026-11-23. None changes the scope of N5. Each has a default this Issue follows until the owner says otherwise.

1. **spec.md does not say where `move-workspace` puts the keyboard.** N5 says the moved workspace's front member is focused, but the spec's Focus decision (`spec.md:258`) lists only `switch`, `send`, `zone`, `focus` and the settings commands. Proposed spec.md edit, old -> new:
   - old: "**Focus.** `switch`, and `send` and `zone` without `--window`, focus as their hotkeys do."
   - new: "**Focus.** `switch`, `move-workspace`, and `send` and `zone` without `--window`, focus as their hotkeys do."
2. **The event's labels.** `spec.md:252` names the event `swapShownWorkspaces(DisplayID, DisplayID)`. The swap is not symmetric: the destination becomes the focused display and gets the focus effect. This Issue uses `swapShownWorkspaces(from: DisplayID, to: DisplayID)`. Proposed spec.md edit, old -> new:
   - old: "`focusWindow(WindowKey)` and `swapShownWorkspaces(DisplayID, DisplayID)`."
   - new: "`focusWindow(WindowKey)` and `swapShownWorkspaces(from: DisplayID, to: DisplayID)`."
3. **A workspace already on the named display does nothing, even during show all.** Default: no events, which gives the approved `ok: true, changed: false`. Show all, build mode and the name prompt stay, and focus does not move. `koko switch` to the shown workspace does end them (`WorkspaceState+Switch.swift:39-49`). Doing the same here would answer `changed: true` during show all, which the contract does not allow. A different answer changes only this Issue's resolver row and one sentence in `docs/spec/cli.md`.
4. **ADR-0010's "Not built" line is already out of date.** `docs/adr/0010-a-workspace-per-display.md:39` lists "AeroSpace's move-workspace-to-monitor" as not built, but ⌃⌥⌘→ and ⌃⌥⌘← (daily-workflow-gaps Issue 02, `docs/spec/displays.md:57-63`) already do it for the focused display, and this Issue adds the CLI form. Default: this Issue does not edit the ADR. `docs/spec/displays.md` and `docs/spec/cli.md` record the behaviour. If the owner wants the ADR to say so, a dated line under its Owner answers can name both.

- Applied: the spec.md edits proposed above are already in spec.md (2026-11-23). Do not apply them again.

### Delivery (2026-11-24)

- Branch `issue/15-koko-move-workspace-puts-a-workspace-on-a-display`. Adds `koko move-workspace` (swaps the shown workspaces of two displays via `swapShownWorkspaces(from:to:)`), its random-sequence branch, and the cli.md, displays.md and SKILL.md text.
- Fix round after review 1: the `kind(_:)` doc comment names both display keys; the log line reads `swapShownWorkspaces from <key> to <key>` with an `EventLogLineTests` case; `displaySelectors(_:)` is shared by `randomDisplaySelector` and the `move-workspace` request.
- Tests: full suite passed at f573b82 (395 tests in 44 suites, 1129 tests in 80 suites, exit=0); typecheck and lint pass.
- Reviews: round 1 APPROVED, round 2 APPROVED (no findings).
- 2026-11-24: replaced by `docs/adr/0014-move-hides-swap-is-explicit.md` and `.scratch/workspace-move-swap/` Issue 01: a move to another display now hides the workspace shown there instead of swapping, ⌃⌥⌘⇧→/⌃⌥⌘⇧← are the move's hotkeys, and the swap is the explicit `koko swap`.
