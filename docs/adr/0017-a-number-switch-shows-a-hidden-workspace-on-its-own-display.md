# 17. A number switch shows a hidden workspace on its own display

Status: accepted, 2026-12-01. Amends [ADR-0010](0010-a-workspace-per-display.md) ("a workspace has no home display", "the focused display is the target of hotkeys") and [ADR-0011](0011-a-workspace-may-prefer-a-display.md) ("switches never read" the preferred display). From `.scratch/preferred-display-switch/issues/01-a-hidden-workspace-opens-on-its-preferred-display.md`, owner decisions by survey, 2026-12-01. Extended the same day by `.scratch/preferred-display-switch/issues/02-koko-switch-without-a-display-follows-the-rule.md`: `koko switch` without `--display` places a workspace by decisions 2 to 4 and never moves the pointer; `koko switch --display` keeps its behaviour.

## Context

A sketchybar pill sends `koko://switch?number=N` with no display, and a ⌃⌥⌘N digit hotkey sends the same event. Until now such a switch acted on the focused display, and a hidden workspace was shown there. Every left mouse-down, a click on a sketchybar bar included, makes the display under it the focused display, and since pointer-follows-display Issue 01 (ddef7ff2) a switch to the workspace another display shows moves the pointer onto that display. So the next pill click lands on that display's bar, and the hidden workspace it names opens on whichever display was clicked last, not where the owner keeps it.

On 2026-12-01, with the AW2724HF showing 2 and the built-in display showing 5, clicking pill 5 moved the pointer to the built-in display; clicking pill 3 there showed workspace 3, which prefers the AW2724HF and was parked there, on the built-in display (events log `#3400`).

## Decision

1. **Scope.** The rule covers the switches that pick a workspace by number and name no display: the bar's pills (`koko://switch?number=N`) and the ⌃⌥⌘1–9 hotkeys, which share one event. Menu rows, ⌃⌥⌘B, ⌘Tab, a Dock click, a window that comes back by itself, ⌃⌥⌘⇧←/→, `koko switch` and a URL with `display=` keep their behaviour. A named display is never steered.
2. **A workspace's own display**, in this order:
   1. its preferred display: the connected display with the slot the active profile gives its number (ADR-0011);
   2. else the display its most recently used window (`Workspace.lastFocused`'s window) is parked on;
   3. else, with no such window or one koko does not know (never focused, or after a reboot), the main display.
3. **Shown somewhere.** A workspace a display already shows stays where it is; nothing moves, and that display gets the keyboard (ADR-0010).
4. **Hidden.** A hidden workspace is shown on its own display, in place of what that display showed, which becomes that display's previous workspace. The display that was clicked or had the keyboard is not read.
5. **The pointer.** After such a switch the pointer is on the display that shows workspace N, in every case above, even when the focused display already showed it. It goes to the centre of the window that has the keyboard on that display, else the centre of the display's visible frame. A pointer already on that display stays. `pointerFollowsDisplay` set to `false` turns these moves off, and a drag in progress keeps the pointer.
6. **Build mode.** A switch that shows a workspace on display Y ends Y's build mode and closes its name prompt, as any switch of Y does.

## Why

- A pill or a digit names a workspace, not a display. The owner keeps workspaces on displays (profile `home`: 1–4 on the AW2724HF, 5 on the built-in display), and the focused display is an accident of the last click, which the bar itself causes.
- The preferred display comes first because the parked display can be stale: an unplug moves the gone display's windows to the main display (`WorkspaceState+DisplayChange.swift`), and a workspace shown on the wrong display parks there afterwards.
- The parked display comes before the main display so that a workspace with no preference reopens where it was last used.
- The pointer follows in every case so that the next click, on a window or a bar, goes to the display that now shows workspace N.

## Consequences

- "A workspace has no home display" (ADR-0010) now holds for every switch except a number switch with no display: such a switch reads the workspace's own display. The glossary names it **Own display**.
- The focused display still decides ⌃⌥⌘B, menu rows, ⌘Tab, comebacks, the new-workspace hotkey and every other hotkey; it no longer decides where a pill or a digit shows a hidden workspace.
- A pill click on one display can switch the other display. That is visible, the pointer goes there, and ⌃⌥⌘B on that display undoes it.
- The bar-bridge follow-up that would have made each pill send its own bar's `display=` is dropped: a named display is never steered, so it would bring back the bug.
- Not in this decision: `koko switch` without `--display` (`.scratch/preferred-display-switch/issues/02-koko-switch-without-a-display-follows-the-rule.md`), and ⌘Tab, because an activation cannot tell the owner's ⌘Tab from a background app's focus change or koko's own switch-back.
