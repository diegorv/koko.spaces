# Issue 02 discovery: the desk is kept per display, with one display today

Base: main at 039c28d. `Sources/` and `Tests/` are identical to f63ce5a (`git diff --stat f63ce5a HEAD -- Sources Tests` is empty), so effects captured on this base are the f63ce5a ones.

## Files that change

- `Sources/KokoCore/Workspace/Desk.swift:2-13`: `shown`, `previous`, `returning` (`[DisplayID: WorkspaceID]`) plus `view`; `init(from:)` decodes a missing `previous`/`returning` as `[:]`.
- `Sources/KokoCore/Workspace/WorkspaceState.swift:45`, `:57-59`: empty maps; `activeWorkspace` reads `shown[main]`; new `shownOnMainDisplay`, `previousOnMainDisplay`, `isLaunched` (`!workspaces.isEmpty`).
- `WorkspaceState+Handle.swift:8`, `:95`: `isLaunched`; `firstLaunch` writes `shown[main]` only with a main display.
- `WorkspaceState+DisplayChange.swift:20-115`: re-key `shown`/`previous` from the old main id to the new one; an empty `shown` gets the first workspace.
- `WorkspaceState+Switch.swift:23-90`, `:120-171`: switch/new/cancel write `[main]`; `assertDesk(on:)`; `frame(of:in:on:)` parameter renamed to `display`.
- Mechanical reads: `+Observed.swift:26`, `:227-239`, `+Relaunch.swift:53`, `:142`, `+Delete.swift:9-51`, `+Send.swift:26`, `+Cycle.swift:11`, `+Membership.swift:9`, `+Activated.swift:41`, `:87`, `+BuildMode.swift:21`, `:29`, `:41`, `+ShowAll.swift:10`, `Drag/WorkspaceState+Pointer.swift:55`, `DeleteConfirmationModel.swift:22-36`, `NamePromptModel.swift:47-49`, `StatusMenuModel.swift:175`, `ReadModel.swift:91`, `BarSnapshot.swift:67-68`, `KokoPlatform/Engine/Engine+Rename.swift:8`.
- `Invariant.swift:4`, `WorkspaceState+Invariants.swift:11-19`: per-display invariant 1, new invariant 9 (`noWorkspaceShownTwice`).
- `RuntimeState/RuntimeStateCodec.swift:11-16`, `:26-27`: one v1 → v2 step that throws `unsupportedSchemaVersion(1)`; comment reworded.
- Tests: `Support/Fixtures.swift` (arrangements A, B, lid closed), new `KokoPlatformTests/Support/OwnerDisplays.swift`, every `Desk(` / `desk.active` / `desk.previous` in core and Engine tests, `RuntimeStateCodecTests`, `EngineRuntimeStateTests`, `InvariantTests`, `DisplayChangeTests`, `FirstLaunchTests`.
- `docs/spec/persistence-and-recovery.md:11`, `:123`, `:213`.

## Plan

1. Fixtures + this file, commit.
2. Failing tests (compile-fail on main): codec v1/v2, Engine v1 set-aside, display changes on A/B/lid closed with literal effects captured on this base, no-main first launch, invariants. Commit with the refactor (tests cannot compile apart from it).
3. Refactor `Desk` and every read; codec step; invariants. Commit.
4. Docs spec, commit. Targeted checks; event log diff of seeds 1, 42, 20_261_117 against the base log.

## Prior art

- `DisplayChangeTests.twoWorkspaces()` for the owner-desk setup; `RelaunchTests` for relaunch; `EngineRuntimeStateTests` set-aside test for the Engine v1 test.

## Defaults taken

- With no main display (between a display-less first launch and the first observation with one), actions that need the shown workspace (switch, new workspace, delete, send, cycle, build mode content) do nothing; on main they wrote `desk.active` with no display to act on. None of the three seeds runs such an action in that window (checked in the base event log: only `activated`, pointer and a same-workspace `switchTo`, all no-ops on main too).
- `adoptDisplays` puts the first workspace under the new main only when `shown` is empty; `previous` is only re-keyed.
- Deleting a workspace removes it from every `previous` value, as today's single `previous`.

## Risks

- Behaviour drift in a mechanical change: guarded by the unchanged golden JSON, the literal effect arrays and the per-step event log diff.
- The manual install check needs the real Mac (owner or agent with the app); not run by this build step.
