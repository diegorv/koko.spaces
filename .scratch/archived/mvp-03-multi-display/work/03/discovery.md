# Issue 03 discovery: every connected display shows a workspace

Base: main at b891500 (Issue 02 merged). Same pattern as `work/02`; only what differs is listed.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:24-33` switchDesk guard for a workspace shown on another display (`(assertDesk(on: main), [.activateKoko])`); `:49-66` newWorkspace mints through a shared `mintWorkspace()`; `:75-98` cancel goes to `previous[main]` only when hidden, else the lowest-numbered hidden workspace.
- New `WorkspaceState+Assign.swift`: `assignWorkspacesToDisplays()` (the pure rule: returning, else lowest-numbered empty hidden, else minted) plus `isHidden` / `lowestHiddenWorkspace` helpers.
- `WorkspaceState+Handle.swift:98-110` first launch runs the rule after Workspace 1; `+Observed.swift:71-76` after the displays are taken; `+Relaunch.swift:50` after `observe`.
- `WorkspaceState+DisplayChange.swift:31-35` interim rule: drop the new main's own `shown`/`previous`, re-key the old main's, gone non-main `shown` → `returning`, drop other entries naming main's workspace.
- `WorkspaceState+Send.swift:32-35` announce "Workspace n is on another display".
- `WorkspaceState+Delete.swift:9-55` refuse at `count <= displays.count` and for a workspace shown on a non-main display; main's destination is a hidden one; clear every `previous` and `returning` value naming it.
- `Invariant.swift`, `WorkspaceState+Invariants.swift:17-20` invariant 1 widened; new temporary invariant 10 (no member in a workspace shown on a non-main display).
- `StatusMenuModel.swift:188`, `BuildModePanelModel.swift:37`: `workspaces.count > displays.count`.
- Tests: new `AssignTests.swift`; `RelaunchTests`, `FirstLaunchTests`, `OwnerDisplayChangeTests`, `SwitchTests`, `SendTests`, `DeleteTests`, `NewWorkspaceTests`, `InvariantTests`, `StatusMenuModelTests`, `BuildModePanelModelTests`, `RandomSequenceTests` + `RandomEvents`; the side-display tests named in the Issue's Notes.
- Scripts: `scripts/smoke.sh`, `smoke/probe.swift`, `smoke/kk.py`, `setup.py`, `race.py`, `prompts.py`, new `unplug.py`. Docs: the seven `docs/spec/*.md` files.

## Plan

1. Failing tests per criterion (core first), then the rule and its three call sites, the interim display rule, switch/send/delete/new/cancel guards, invariants, menu/panel.
2. Update the existing tests whose expected workspaces shift (side display now minted first), one commit.
3. Random guard counter; seeds checked.
4. Smoke scripts, then docs/spec.

## Prior art

- `OwnerDisplayChangeTests.ownerDesk` and `changes` for A, B and lid closed; `RelaunchTests.relaunch`; `InvariantTests` "checker reports" pattern; `DeleteTests` and `NewWorkspaceTests` for refusal and cancel.

## Defaults taken

- A send with no front window stays a no-op even when the target is on another display (the announcement sits after the front-window guard, as "No workspace n" does).
- On a main-display change the new main's own `previous` entry is dropped with its `shown` entry, so `previous[main]` is the re-keyed old one or nothing.
- Cancel with no `previous[main]` also falls back to the lowest-numbered hidden workspace.
- The Issue 02 schema-2 relaunch test builds the stored state in code (a fixture-A state with `shown[AW]` and its minted workspace removed), not from JSON.

## Risks

- Many existing tests shift ids/numbers because the side display's workspace is minted first; each change is named in the Comments.
- Random seeds may draw different events; guard counters must stay > 0.
- Smoke scripts and `unplug.py` need the real Mac; only syntax-checked here.
