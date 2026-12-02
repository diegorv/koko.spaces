# 14. A move hides, a swap is explicit

Status: accepted, 2026-11-24. Amends [ADR-0010](0010-a-workspace-per-display.md) and [ADR-0011](0011-a-workspace-may-prefer-a-display.md). Amended by [ADR-0015](0015-waiting-places-live-beside-members.md) (what an empty workspace is).

## Context

On 2026-11-24 the owner asked for workspace 3 (on the MacBook) to go to the AW2724HF. `koko move-workspace 3 --display <AW>` swapped the two displays, so workspace 1, which the AW showed, landed on the MacBook. Both the CLI command and ⌃⌥⌘→/⌃⌥⌘← called `swapShownWorkspaces(from:to:)`. The owner wanted to choose when to exchange the two workspaces. [Original CLI decision, case 3 and answer 8](../../.scratch/archived/cli-evolution/issues/15-koko-move-workspace-puts-a-workspace-on-a-display.md) · [Original hotkey decision](../../.scratch/archived/daily-workflow-gaps/issues/02-move-the-shown-workspace-to-the-other-display.md) · [Move and swap decision](../../.scratch/archived/workspace-move-swap/spec.md).

## Decision

- **Move** (`koko move-workspace <workspace> --display <display>`, ⌃⌥⌘⇧→/⌃⌥⌘⇧←, `moveWorkspaceToDisplay(from:to:)`): when another display shows the workspace, it moves to the destination and hides the workspace the destination showed. The displaced workspace becomes the destination's `previous`, so ⌃⌥⌘B there brings it back. The source keeps its own `previous` entry. If the requested workspace is hidden, the CLI switches to it on the destination. If the destination already shows it, the command does nothing. [Command resolver](../../Sources/KokoCore/Command/CommandResolver.swift).
- The display the workspace left shows, never the workspace just hidden: the lowest-numbered hidden workspace whose preferred display is that display; else the lowest-numbered hidden empty workspace that prefers no other connected display; else a new workspace, minted as ⌃⌥⌘N mints it, with no name prompt and no build mode. Both hidden-workspace choices exclude any workspace waiting for a disconnected display to return.
- After a move between displays, the HUD or CLI reply’s `messages` reports `<source display name> now shows <workspace name>`. The message includes ` (new)` when koko creates a workspace and also appears in a CLI dry run.
- **Swap** (`koko swap <workspace> --display <display>`, `swapShownWorkspaces(from:to:)`): the workspace and the display are both named, since there may be more than two displays. The workspace goes to the display and the one that display showed goes to the display it left. A workspace no display shows is refused (use `koko move-workspace`). No hotkey.
- ⌃⌥⌘⇧→/⌃⌥⌘⇧← move the focused display's workspace to the next/previous display in reading order, wrapping. The decision on November 24 freed the unshifted arrows for reassignment.

## Consequences

- ADR-0010: a move to another display never brings that display's workspace back to the display it left; "Not built: AeroSpace's move-workspace-to-monitor" no longer holds, it is this move.
- ADR-0011: the preferred display has a second reader, the move, which reads it to fill the display a workspace left. It still never moves a shown workspace.
- Moving a workspace back runs the same fill rule on the display it leaves. That display can end up showing a different workspace from the one it showed before the round trip. Its `previous` still points to the workspace hidden by the first move.
- When this decision was accepted, a change to the preferred displays could affect the fill without advancing `--if-rev`. The November 27 amendment added that check.
- Existing move bindings were kept in `settings.json`. Restore defaults in Hotkeys settings applies the new combinations. Missing entries take their built-in defaults. [Hotkey settings decoder](../../Sources/KokoCore/Hotkeys/HotkeySettings+Codable.swift).

## Amendment, 2026-11-25 — the unshifted arrows reorder workspace numbers

By default, ⌃⌥⌘→ gives the focused display’s workspace the next higher number and ⌃⌥⌘← gives it the next lower number, within 1–9. If another workspace holds that number, the two exchange numbers. Each display keeps showing the same workspace. The shifted arrows still move the workspace between displays, and exchanging the workspaces shown on two displays still takes an explicit `koko swap <workspace> --display <display>`. [Reorder decision](../../.scratch/archived/workspace-move-swap/issues/03-arrows-reorder-workspaces.md) · [Default bindings](../../Sources/KokoCore/Hotkeys/HotkeySettings.swift) · [Reorder behavior](../../Sources/KokoCore/Workspace/WorkspaceState+Reorder.swift).

## Amendment, 2026-11-27: `--if-rev` guards the preferred displays

The read model includes `workspaces[].preferredDisplay` in its revision key. Changing a workspace’s preferred slot with `prefer` advances the revision, so koko refuses a move sent with the old revision. App rules stay out of the revision. The move reply names the workspace now shown on the source display. [Revision decision](../../.scratch/archived/cli-agent-session-gaps/issues/05-koko-state-gives-workspace-and-zone-numbers-and-whether-a-window-is-parked.md) · [Read model](../../Sources/KokoCore/ReadModel/ReadModel.swift).
