# 14. A move hides, a swap is explicit

Status: accepted, 2026-11-24. Amends [ADR-0010](0010-a-workspace-per-display.md) and [ADR-0011](0011-a-workspace-may-prefer-a-display.md). Amended by [ADR-0015](0015-waiting-places-live-beside-members.md) (what an empty workspace is).

## Context

On 2026-11-24 the owner asked for workspace 3 (on the MacBook) to go to the AW2724HF. `koko move-workspace 3 --display <AW>` swapped the two displays, so workspace 1, which the AW showed, landed on the MacBook. One body, `swapShownWorkspaces(from:to:)`, served both `koko move-workspace` (cli-evolution Issue 15, case 3, owner answer 8, 2026-11-23) and ⌃⌥⌘→/⌃⌥⌘← (daily-workflow-gaps Issue 02, owner answers 2026-11-22). The owner: a swap must be an explicit command, never the side effect of moving a workspace between displays. This ADR replaces both decisions (`.scratch/workspace-move-swap/spec.md`).

## Decision

- **Move** (`koko move-workspace <workspace> --display <display>`, ⌃⌥⌘⇧→/⌃⌥⌘⇧←, `moveWorkspaceToDisplay(from:to:)`): the workspace goes to the display, and the workspace that display showed is hidden, always. It becomes that display's `previous`, so ⌃⌥⌘B there brings it back; the other display's `previous` is not touched.
- The display the workspace left shows, never the workspace just hidden: the lowest-numbered hidden workspace whose preferred display is that display; else the lowest-numbered hidden empty workspace that prefers no other connected display; else a new workspace, minted as ⌃⌥⌘N mints it, with no name prompt and no build mode.
- A move says what it did: "<display name> now shows <workspace name>", with " (new)" when it was minted, on the HUD for the hotkey and in the CLI reply's `messages`, dry run included.
- **Swap** (`koko swap <workspace> --display <display>`, `swapShownWorkspaces(from:to:)`): the workspace and the display are both named, since there may be more than two displays. The workspace goes to the display and the one that display showed goes to the display it left. A workspace no display shows is refused (use `koko move-workspace`). No hotkey.
- ⌃⌥⌘⇧→/⌃⌥⌘⇧← move the focused display's workspace to the next/previous display in reading order, wrapping. ⌃⌥⌘→/⌃⌥⌘← are bound to nothing.

## Consequences

- ADR-0010: a move to another display never brings that display's workspace back to the display it left; "Not built: AeroSpace's move-workspace-to-monitor" no longer holds, it is this move.
- ADR-0011: the preferred display has a second reader, the move, which reads it to fill the display a workspace left. It still never moves a shown workspace.
- A move there and back is no undo: the first move's hidden workspace stays hidden, and the second move fills the display it left by the same rule (often a new workspace). ⌃⌥⌘B on that display, ⌃⌥⌘<n> or `koko switch` brings it back.
- What a move puts on the display it left depends on the preferred displays, which `--if-rev` does not guard; the reply's message says what happened.
- No migration: `settings.json` stores every hotkey, so the owner runs Restore defaults (or deletes `hotkeys`) to get ⌃⌥⌘⇧→/⌃⌥⌘⇧←.

## Amendment, 2026-11-27: `--if-rev` guards the preferred displays

The consequence above no longer holds for the preferred displays: `workspaces[].preferredDisplay` is part of the read model's revision key (cli-agent-session-gaps Issue 05), so `prefer` moves the revision and a move sent with a revision from before it is refused. App rules stay out of the revision. The reply's message still says what the display a move left now shows.
