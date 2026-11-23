# 15: koko move-workspace puts a workspace on a display

**What to build:** `koko move-workspace <workspace> --display <display> [--json] [--dry-run] [--if-rev <revision>]` puts a workspace on a display. Today, with display A showing X and display B showing Y, `koko switch X --display B` only moves focus (`focusOnly`), and putting X on B is not a swap. ADR-0010 records that "a 'move this workspace to the other monitor' command is needed" (`docs/adr/0010-a-workspace-per-display.md:53`). It uses Issue 04's command contract. `state.json` and `settings.json` keep their shape.

- `--display` is required (owner answer, second round). Without it, a usage error (exit 2). `--display focused` is accepted: it is an explicit summon, because the caller typed it.
- Issue 04's workspace selector (`no_such_workspace`, `ambiguous`) and display selector (`no_such_display`).
- The workspace is hidden: the display switches to it, exactly as `koko switch <workspace> --display <display>`.
- The display already shows it: `ok: true, changed: false`.
- Another display shows it: the two displays swap their shown workspaces, as ⌃⌥⌘→/← do. As with the hotkey, it ends show all, build mode and the name prompt, the destination becomes the focused display, and the moved workspace's front member is focused.
- One display connected: the workspace is either shown there or hidden, so the two rules above cover it.
- The reply: `display` is the destination, `focusOnly: false`.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift, the command parser, request and resolver from Issues 01 and 04 (KokoCore, find them by type name), Tests/KokoCoreTests/MoveWorkspaceTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, docs/spec/cli.md, docs/spec/displays.md, skills/koko/SKILL.md

**Blocked by:** 04, 10

**Status:** ready-for-agent

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`, sections Contract (Commands, the selectors, Reply), Out of Scope (the `move-workspace` line) and Owner answers (second round). The full contract is in `.scratch/cli-evolution/work/cli-additions-decision.md`, item N5, and the owner's yes in `work/owner-answers-2026-11-23-cli-additions.md` (answer 8).
- Line numbers are from main at 85141a6, before Issues 01-10. Find the code by the names given if it moved.

What the core does today:
- `moveShownWorkspace(_:)` (`Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift:21-37`, doc comment `:2-20`) picks the target display and its neighbour in `displaysInReadingOrder`, then swaps their shown workspaces, clears show all, build mode, the name prompt and `desktopClickDisplay`, sets `focusedDisplay` to the destination and returns `reassertEveryDisplay() + focusEffect(on: destination)`.

The core change:
- Extract the swap into a function that takes the two displays. `moveShownWorkspace` becomes "pick the neighbour, then swap", and its tests keep passing.
- One new core event, for example `swapShownWorkspaces(DisplayID, DisplayID)`, runs the swap. Two displays that are equal, not connected or not both showing a workspace change nothing.
- The hidden case resolves to Issue 04's `switchTo(id, display:)`, with no new event.
- It gets a `RandomEvents` branch and a `RandomSequenceTests` counter. Issues 12, 13 and 14 edit the same two files, and the relay runs them one at a time.

**Test first:**
- `MoveWorkspaceTests."swapping two displays gives the same state and effects as the hotkey for the neighbouring display"` (fixture A)
- `MoveWorkspaceTests."swapping a display with itself or with one that shows nothing changes nothing"`
- `CommandResolverTests."move-workspace swaps, switches or is a no-op by where the workspace is shown"` (fixture A: shown on the other display, hidden, already there)
- `CommandParserTests."move-workspace needs --display"` (and the transport closure is never called)
- `EngineRequestTests."koko move-workspace replies with the destination display and moves the revision"`

- [ ] Test first: every case above fails before the change and passes after.
- [ ] Guard (passes before and after): the existing `MoveWorkspaceTests` cases for ⌃⌥⌘→/← pass unchanged.
- [ ] The event has a `RandomEvents` branch and reaches `RandomEngineRun` as a CLI request; its counter is above 0 and the invariants hold at every step.
- [ ] `docs/spec/cli.md` gains the command and its index row. `docs/spec/displays.md` gains one sentence that links to it.
- [ ] `skills/koko/SKILL.md` gains: use `move-workspace` to put a workspace on a display; `switch` to a workspace another display shows only moves focus.
- [ ] The spec's Release gate item 8 gains the command.
- [ ] The typecheck check and the full suite pass.

## Comments
