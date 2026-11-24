# 07: koko new creates a named workspace without the prompt

**What to build:** `koko new [--name <name>] [--display <display>]` creates a workspace in one step. It also takes `--json`, `--dry-run` and `--if-rev <revision>`, through Issue 04's contract. It goes through a new core event, `createWorkspace(name: String?, display: DisplayID?)`.

The event mints the workspace as `newWorkspace` does:
- it gets the lowest free number from 1 to 9, or no number when all nine are taken (OQ-7);
- its zone layout is a copy of the Halves layout (the default template);
- its name is the given name, trimmed. When the name is nil or blank, it is "Workspace n" ("Workspace 10" and up for an unnumbered workspace).

The display then shows it, with the effects of a switch to it:
- the workspace the display showed becomes its `previous`;
- that workspace's windows are parked;
- show all, build mode and the name prompt end;
- the display becomes the focused display;
- with no members to focus, koko is activated, as for a switch to an empty workspace.

It opens no name prompt and does not enter build mode. The other displays keep their workspaces. A nil display, or one that is not connected, means the target display, as for `switchToNumber` and `delete`. The resolver always sends a connected display.

The reply's `workspace` is `{"id", "number", "name"}` of the new workspace. `number` is null for an unnumbered one. A dry run creates nothing and replies with the id, number and name the workspace would get. `newWorkspace`, ⌃⌥⌘N and the menu's New workspace keep their prompt and build mode.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandResolver.swift, Sources/KokoCore/Command/CommandReply.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift, Tests/KokoCoreTests/NewWorkspaceTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, Tests/KokoPlatformTests/EngineRandomSequenceTests.swift, docs/spec/cli.md, docs/spec/workspaces.md

**File notes:** `CommandResolver.swift`: the `new` resolution, its `refine` and the pure "workspace added since" lookup. `CommandReply.swift`: the `workspace` key. `KokoCommand.swift`: the help text. `LiveCommandSocketServer.swift` or wherever Issue 04 routes requests: the `new` branch. Issue 02's `Sources/KokoPlatform/Engine/EngineRequest.swift` needs no change. Find each by type name if an earlier Issue put it elsewhere.

**Blocked by:** 04

**Status:** resolved

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`, these sections:
  - Contract: Commands, Reply (the `workspace` key), Display selector, Busy states, Error codes and exit codes;
  - Implementation Decisions: Displays (the new events reuse the existing rule bodies, keep the twelve invariants and get a branch in `RandomEvents` and reach `RandomEngineRun` through Issue 04's CLI input);
  - Owner answers: CLI commands skip the name prompt and build mode, so `koko new` creates the workspace directly.
- Owner question with a default: no prompt and no build mode. A different answer changes only this Issue.
- Line numbers are from main at e4cd69e. Issues 01-04 add code that does not exist there yet (`CommandParser`, `CommandResolver`, `CommandReply`, `Engine.perform`). Find all of it by name.

What exists (KokoCore):
- `newWorkspace()` is at `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:74-85`, with its doc at `:64-73`. Its guard is at `:75`: a target display that shows a workspace, and no open prompt. Build mode and the prompt are set at `:81-83`.
- The minting is already one function, `mintWorkspace()` (`:87-103`). It handles the number, the Halves copy (`mintDefaultArrangement`, `:145-150`), the name (`newWorkspaceName`, `:152-159`) and the sort order. `createWorkspace` calls it as it is. Do not copy its body.
- The switch is `switchTo(_:on:)`, which calls `switchDesk(to:on:)` (`:29-53`):
  - `:39-43` end show all, build mode and the name prompt;
  - `:48-51` set the focused display, `previous` and `shown`;
  - `:52` re-asserts every display and focuses (`focusEffect(on:)`, `:306-311`, which gives `.activateKoko` for a workspace with no shown member).
  - A minted workspace is shown nowhere, so the "shown on another display" branch (`:44-47`) and the "already shown" branch (`:49`) never apply.
- `rename(_:to:)` (`WorkspaceState+BuildMode.swift:100-106`) trims and ignores a blank name. Use it to apply the given name to the minted workspace, so the trim rule stays in one place.
- `Event.newWorkspace` is at `Sources/KokoCore/Events/Event.swift:38-39`. Copy the doc wording for a nil or disconnected display from `switchToNumber` (`:24-28`) and `delete` (`:78-82`).
- The exhaustive switch is `apply(_:)` in `WorkspaceState+Handle.swift:37-131`. `.newWorkspace` is handled at `:89-90`. Resolve the display as `.delete` does (`:123-125`): a connected display, else `targetDisplay`. The isLaunched gate in `handle` already makes the event do nothing before the first launch.

The rule to add, next to `newWorkspace` in `WorkspaceState+Switch.swift`:
- `createWorkspace(named:on:)` returns `[]` and mints nothing when the display shows no workspace (`desk.shown[display] == nil`). An orphan workspace must not be minted.
- Otherwise it calls `mintWorkspace()`, then `rename(id, to: name)` when a name is given, then `switchTo(id, on: display)`, and returns that call's effects.
- It does not check `namePrompt`: the switch closes the prompt and keeps the prompted workspace, as any switch does (`docs/spec/workspaces.md`, "Leaving the prompt another way keeps the new workspace"). A CLI `new` with the name prompt open does the same (spec, Busy states).
- Build mode on any display ends, as for a switch.
- Invariant 10 (`Invariant.swift:28-29`, `buildDisplay` set exactly when building) holds, because build mode is never entered. Invariant 7 (`:22-23`) holds, because `mintWorkspace` picks a free number or none.

CLI side:
- Parser: `new` takes `--name <value>`, `--display <value>`, `--json`, `--dry-run` and `--if-rev <token>`. A positional argument, an unknown flag, or `--name` or `--display` without a value is a usage error (exit 2). So is a `--name` that is blank after trimming, as for `rename` (Issue 06, spec exit 2 "blank name"). The core still treats a nil or blank name as "Workspace n". The help text gains `new`.
- Resolver: `new` resolves to `[.createWorkspace(name:display:)]`, with the display from Issue 04's display selector. The default is `focused` (`state.targetDisplay`), resolved in the loop. A display that is not connected gives `no_such_display`, through Issue 04's display selector. The reply's `display` is the display used.
- The core does not refuse duplicate names. A later name selector reports `ambiguous` (spec, Workspace selector).
- Reply `workspace`:
  - It is the workspace in the state after the events whose id was not in the state before.
  - It goes in Issue 04's `CommandResolution.workspace`, through Issue 02's `refine` closure on the `EngineResolution`. The resolver returns the `new` resolution with `workspace: nil` and a `refine` that sets `workspace` from the state before and after. Issue 02's loop runs `refine` after the events on the real state for a real run, and on the dry-run copy (`var copy = state`) for a dry run. The copy mints the same id from `nextIDs` that a real run would. Add no second closure or request field.
  - Put the pure "workspace added since" lookup in KokoCore, in `CommandResolver.swift` (for example `CommandReply.Workspace.added(before:after:)`), with a `CommandResolverTests` case.
  - If Issue 04 did not put `workspace` in `CommandReply` as an always-present key (null for every other command), add it here. The spec's examples show `"workspace":null`.

Random sequences:
- The file headers require a branch for every new event (`Tests/KokoCoreTests/Support/RandomEvents.swift:1-21`, `Tests/KokoPlatformTests/Support/RandomEngineRun.swift:5-11`).
- In `RandomEvents.hotkeyPress` (`:175-209`), return `.createWorkspace` from a thin slice of the tail that now returns nil (`:192`, rolls from 0.1 up). Use a random name, nil, or a blank one, and `switchDisplay(state)` (`:372-376`), which already gives a connected display, a gone one or nil.
- In `RandomSequenceTests`:
  - add `case .createWorkspace` to the exhaustive event switch next to `.newWorkspace` (`:201-202`);
  - count `createWorkspaces` when the step added a workspace and left the view not building and `namePrompt` nil;
  - expect it to be > 0 next to `newWorkspaces` (`:278`);
  - add `.createWorkspace` to `switchLeftTheOtherDisplaysAlone` (`:481-484`), so a create is also checked to leave the other displays' windows alone.
- Extend Issue 04's `RandomEngineRun` CLI input (the one that sends requests through `engine.perform`) with a `new` request. Add no input of its own. Keep `EngineRandomSequenceTests`' expected list (`:75-90`) in step if the input's kinds are listed there.
- Changing a roll threshold shifts every seed's sequence. Check that every existing counter stays > 0 for the three seeds, and move the slice rather than weaken a counter.
- Conflicts: these edits touch `RandomEvents.swift` and `RandomSequenceTests.swift`, as cli-evolution Issues 04, 08 and 09 do. The relay runs the cli-evolution event Issues one at a time.

Fixtures:
- `NewWorkspaceTests.launched(alsoNumbered:)` (`Tests/KokoCoreTests/NewWorkspaceTests.swift:13-25`) builds workspace 1 with Terminal's windows plus empty numbered workspaces.
- `TwoDisplayDesk` (`Tests/KokoCoreTests/Support/TwoDisplayDesk.swift:8-40`) is fixture A: Terminal's window 11 (key 1) in Workspace 1 on the MacBook, and Notes' window 21 (key 2) in Workspace 2 on the AW2724HF. `focusedOnTheExternal()` puts the focus on the AW2724HF.
- The fixture A test of ⌃⌥⌘N (`NewWorkspaceTests.swift:309-338`) shows the expected-desk style to follow.

Test first (each fails before the change):
- `NewWorkspaceTests."createWorkspace shows a named workspace on the display with no prompt and no build mode"`
  - Setup: `launched(alsoNumbered: [])`, then `.createWorkspace(name: "  Mail ", display: main)`.
  - Workspace 2 exists, named "Mail", number 2, with a Halves layout and no members.
  - `desk.shown[main]` is it and `desk.previous[main]` is workspace 1. The view is normal and `buildDisplay` is nil.
  - `namePrompt` is nil and `NamePromptModel(state)` is nil.
  - The effects are the parks of Terminal's windows 11 and 12, then `.activateKoko`.
- `NewWorkspaceTests."createWorkspace with no name is called Workspace n with the lowest free number"` (`@Test(arguments:)`)
  - With 2 and 4 taken (`alsoNumbered: [2, 4]`), a nil name and a blank name ("   ") each give number 3, "Workspace 3".
- `NewWorkspaceTests."createWorkspace past nine gives an unnumbered workspace"`
  - With 2...9 taken, a nil name gives number nil, "Workspace 10".
  - A second create named "Scratch" gives number nil, "Scratch".
  - The invariants hold after each step.
- `NewWorkspaceTests."createWorkspace on fixture A shows it on the display named and the other display keeps its workspace"`
  - Setup: `TwoDisplayDesk.focusedOnTheExternal()`, then `.createWorkspace(name: "Mail", display: macBook)`.
  - The display argument wins over the focus. `desk` equals `Desk(shown: [macBook: 3, external: 2], previous: [macBook: 1], view: .normal, buildDisplay: nil)`.
  - The effects are the park of Terminal's key 1 at the MacBook's park point, then `.activateKoko`.
  - Notes' window keeps `.shown(frame: TwoDisplayDesk.notesFrame)` on the AW2724HF, and `focusedDisplay` is the MacBook.
- `NewWorkspaceTests."createWorkspace with no display, or one that is not connected, uses the target display"` (`@Test(arguments:)`, nil and `DisplayID(uuid: "GONE", index: 0)`)
  - On fixture A focused on the AW2724HF, the AW2724HF shows the new workspace and the MacBook keeps Workspace 1.
- `NewWorkspaceTests."createWorkspace ends show all and an open name prompt"` (`@Test(arguments:)`)
  - After `.showAll`: the view is normal, and the windows of the workspaces no display shows are parked again.
  - After `.newWorkspace` (prompt open, building): the prompt closes, the view is normal, `buildDisplay` is nil, and the prompted workspace still exists as "Workspace 2". The created one is number 3 and is shown, and the prompted one is the display's `previous`.
- `CommandParserTests."new takes a name, a display and the mutation flags, and a blank name is a usage error"` (table)
  - `new`, `new --name Mail`, `new --name Mail --display main --dry-run --json --if-rev 1:2` each parse.
  - `new --name "  "`, `new Mail`, `new --name` and `new --bogus` are usage errors that never call `ask`.
- `CommandResolverTests."the workspace added since a state is found by id, and none gives nil"`
  - After `.createWorkspace(name: "Mail", display: main)` on a copy, the lookup gives `{id, number, name}` of the new workspace; with no workspace added it gives nil.
- `CommandResolverTests."new resolves to createWorkspace on the chosen display"`
  - On fixture A focused on the AW2724HF, `new --name Mail --display main` gives `[.createWorkspace(name: "Mail", display: macBook)]`, with the MacBook as the display used.
  - `new` with no flags gives `[.createWorkspace(name: nil, display: external)]`.
- `EngineRequestTests."koko new answers with the new workspace's id, number and name"`
  - On a launched Engine over the fakes, the reply comes after `state.json` is written. It has `changed: true`, the display used and `workspace` `{id: 2, number: 2, name: "Mail"}`.
  - `engine.state` shows it on that display and is not building.
- `EngineRequestTests."a dry-run koko new answers with the id and number it would get and creates nothing"`
  - The reply's `workspace` equals what a real run then returns. `changed` is true and the revision is kept.
  - `engine.state.workspaces` is unchanged, nothing is written, and `FakeWindowSystem.calls` is empty.

- [x] Test first: every case named in Notes fails before the change and passes after.
- [x] Guard (passes before and after): the existing `NewWorkspaceTests`, `OtherDisplayWorkspaceTests`, `NamePromptModelTests` and `SwitchTests` cases pass unchanged. ⌃⌥⌘N and the menu's New workspace still open the prompt and enter build mode.
- [x] A `createWorkspaces` counter in `RandomSequenceTests` is > 0 for the three seeds. Every other guard counter stays > 0, and the invariants hold at every step. `EngineRandomSequenceTests` sees the new input for every seed.
- [x] `docs/spec/cli.md` gains `new`: its flags, the numbering and name rules, the reply's `workspace`, the dry run, and that it opens no prompt and enters no build mode.
- [x] `docs/spec/workspaces.md`: the intro (`:3`) and the numbering section (`:27`) say that `koko new` creates a workspace without the prompt, shown at once on the display it names. Add a link to `docs/spec/cli.md`, with the evidence (files and test names).
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-23, branch `issue/07-koko-new-creates-a-named-workspace-without-the-prompt`: `koko new [--name] [--display] [--dry-run]` creates a workspace via `createWorkspace(named:on:)`, shows it at once with no prompt or build mode, and replies with its `{id, number, name}`; the random runs send it; `docs/spec/cli.md` and `docs/spec/workspaces.md` document it. Review round 1 APPROVED (three fixes applied: source citation in workspaces.md, RandomEngineRun note in cli.md, new test for a display that shows nothing); round 2 APPROVED with no findings. Full suite `swift test` at 75a5c6d: exit 0, 1016 tests in 79 suites passed.
