# MVP 03: a workspace per display

The owner's decisions, the model and the owner's answers of 2026-11-21 are in [`docs/decisions/mvp-03-scope.md`](../../../docs/decisions/mvp-03-scope.md). That file is the spec: what comes in, what stays out, and why. [ADR-0010](../../../docs/adr/0010-a-workspace-per-display.md) records the decision and supersedes ADR-0007. This folder holds the Issues that build it.

## What MVP 03 delivers

On the MacBook with the AW2724HF (arrangements A and B), on the laptop alone, and with the lid closed and the AW alone:

- Each display shows its own workspace and switches on its own. Workspaces stay one pool numbered 1...9; none is shown on two displays.
- Hotkeys and menu actions act on the focused display: the display of the window you are typing in, the last click or the last switch.
- Switching to a workspace already shown on the other display moves focus there and moves no window.
- Windows on every display are members. Moving a window to another display moves it to that display's workspace; it never leaves koko.
- Hidden windows park at the corner of the display they were last shown on.
- Unplugging or closing the lid hides the lost display's workspace and gives it back on replug. A survivor showing an empty workspace takes it until the lost display comes back.
- Send, delete and cycle work across displays.
- The status menu, the bar snapshot, `koko://switch` and `koko state` describe every display.
- A zone layout follows its workspace to any display. Snap, the zone overlay, the focus border, divider resize and build mode work on every display.
- The bar's top inset applies to both displays (already true, now checked).

Membership with free placements comes first; zones come after, in their own Issues (owner decision 2).

## Out of scope

Everything the scope file lists under "Out of MVP 03": AeroSpace's monitor commands, new hotkeys for the other display, focus-follows-mouse, per-display settings, per-display show all or build mode, per-display templates, more HUDs or status items, a `state.json` backup, re-park cap tuning, three or more displays and twin monitors, the sketchybar change in the dotfiles repo, and placing the delete alert on a chosen display.

## Checking on the real Mac

`scripts/smoke.sh` drives the installed app; MVP 03 adds `unplug`, `displays` and `inset`. An Issue whose behaviour it covers names the check to run after install and the arrangements to run it in. The owner plugs, unplugs and moves the lid; an agent runs the rest when asked. Every Issue states the multi-display status of each behaviour it changes, and the last Issue is the owner's two-display hand check.
