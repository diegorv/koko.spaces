# 17. A number switch shows a hidden workspace on its own display

Accepted 2026-12-01. Amends [ADR-0010](0010-a-workspace-per-display.md) ("a workspace has no home display", "the focused display is the target of hotkeys") and [ADR-0011](0011-a-workspace-may-prefer-a-display.md) ("switches never read" the preferred display). The owner chose the placement and pointer rules for pills and number hotkeys by survey and extended the placement rule to the CLI the same day. See [Issue 01 on pills and hotkeys](../../.scratch/archived/preferred-display-switch/issues/01-a-hidden-workspace-opens-on-its-preferred-display.md) and [Issue 02 on the CLI](../../.scratch/archived/preferred-display-switch/issues/02-koko-switch-without-a-display-follows-the-rule.md).

## Context

A sketchybar pill sends a workspace number with no display. For example, pill 3 sends `koko://switch?number=3`, the same switch as the default ⌃⌥⌘3 hotkey. Before this decision, such a switch showed a hidden workspace on the focused display. Every left mouse-down, including a click on a sketchybar bar, makes the display under it the focused display. Since pointer-follows-display Issue 01 (ddef7ff2), switching to a workspace already shown on another display moves the pointer there. The next pill click therefore lands on that display's bar.

On 2026-12-01, with the AW2724HF showing 2 and the built-in display showing 5, clicking pill 5 moved the pointer to the built-in display. Clicking pill 3 there showed workspace 3 on the built-in display even though it preferred the AW2724HF and was parked there (events log `#3400`).

## Decision

1. **Scope.** A bar pill, a number hotkey (⌃⌥⌘1–9 by default), and `koko switch <workspace>` without `--display` use the placement rules below. The CLI can also select an unnumbered workspace. A URL with `display=` or a command with `--display` targets the named display. If another display already shows the workspace, the URL gives that display the keyboard and the explicit CLI command refuses the switch.
2. **Own display.** For a hidden workspace, koko uses the first available display in this order.
   1. The connected display with the slot the active profile assigns to the workspace's number, its preferred display (ADR-0011). An unnumbered workspace has no preference.
   2. The display where the most recently focused member's window is parked (`Workspace.lastFocused`).
   3. The main display, including when the workspace has never had a focused member or koko no longer knows its window.
3. **Already shown.** A workspace stays on the display showing it. If another display has the keyboard, focus goes to the display showing the workspace (ADR-0010).
4. **Hidden.** The workspace opens on its own display. The workspace it replaces becomes that display's previous workspace.
5. **Pointer.** For a pill or number hotkey, the pointer follows the selected workspace even when the focused display already shows it. A pointer already on that display stays in place. Otherwise it goes to the centre of the window with the keyboard, or to the centre of the display's visible frame if no window has the keyboard there. Turning off `pointerFollowsDisplay` or dragging a window suppresses the move. The CLI leaves the pointer in place regardless of this setting.
6. **Build mode.** Showing a hidden workspace ends build mode and closes the name prompt on its own display if that display is in build mode. When the workspace is already shown, the switch acts on the focused display and can end build mode there before handing the keyboard to the display showing the workspace.

## Why

- A pill or a digit identifies a workspace. The owner keeps workspaces on particular displays (profile `home` puts 1–4 on the AW2724HF and 5 on the built-in display). Clicking a bar gives its display focus even when the workspace belongs elsewhere.
- The preferred display comes first because the parked display can be stale. Unplugging a display moves its windows to the main display (`WorkspaceState+DisplayChange.swift`), and a workspace shown on the wrong display parks there afterwards.
- The parked display comes before the main display so that a workspace with no preference reopens where it was last used.
- After a pill or hotkey switch, the next click on a window or bar should land on the display showing the workspace. A CLI switch can run in the background while the owner is using the mouse.

## Consequences

- The glossary calls the destination for a hidden workspace its **own display**. Pills, number hotkeys and `koko switch` without `--display` use it. A pill click on one display can switch the other display, where ⌃⌥⌘B brings back the previous workspace.
- The bar-bridge follow-up that would have made each pill send its own bar's `display=` was dropped. It would have brought a hidden workspace back to whichever display was clicked.
- Menu rows, ⌃⌥⌘B, the new-workspace hotkey and ⌃⌥⌘⇧←/→ retain their existing display selection. The decision also leaves activations alone. From an activation, koko cannot distinguish the owner's ⌘Tab or Dock click from a background app taking focus, a window coming back by itself, or koko's own switch-back.
