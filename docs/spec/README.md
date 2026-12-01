# As-built spec

What koko.spaces does today, read from the source code and the tests on `main`. Each file describes one capability from the user's side: the behaviors that are covered, what is not covered, the fixed values, and where the code differs from the Issue that asked for it.

This snapshot reflects `main` after MVP 02 Issue 17 (code at commit `5666321`): everything MVP 01 built, and what MVP 02 Issues 01 to 17 added or changed. Evidence lines point at that code. Where an MVP 02 Issue left a manual check open, its behaviors stay `tested` or `untested`, and each file's "Not covered" lists the open checks.

Checks run on the real Mac on 2026-11-20, before MVP 02's code and with an external display, are recorded in [MVP 02 scope](../decisions/mvp-02-scope.md#checks-on-the-real-mac-2026-11-20); the tags below do not include them yet.

This spec describes the code. It is not a plan: what later MVPs plan appears only under "Not covered", even where the glossary already names it.

## How to read a behavior

Every behavior carries tags on its first line.

Kind:

- `core`: the everyday path a user takes.
- `corner case`: an unusual situation the code handles on purpose.
- `safety`: protection against losing a window or losing state.

Evidence:

- `tested`: a unit or engine test exercises it. The test is named under the behavior.
- `untested`: only the code shows it; no test was found.
- `hand-checked`: a hand check on the real Mac is recorded in an Issue or a ledger.

The checks only a person can run (unplugging, the lid, the fn key, the colour well, the Accessibility grant, tiling toggled by hand, a reboot, a real ⌘Tab) are listed with their steps in [Manual checks](../manual-checks.md).

Displays:

- `multi-display`: the behavior depends on more than one display being connected. See each file's "Multiple displays" section for what has and has not been checked.

Each behavior ends with an evidence line (`file:line` and test names), so any claim can be checked against the code.

## Sections in each file

- **Behaviors**: what happens when the user does something, or when macOS does something.
- **Not covered**: what a user could reasonably expect that the app does not do, and what happens instead.
- **Multiple displays**: what the code does with more than one display, which tests use more than one display, and whether a hand check on real multiple displays is recorded.
- **Fixed values**: hard-coded timings, limits and defaults.
- **Divergences**: where a resolved Issue, an ADR or the glossary says one thing and the code does another.
- **Open points**: questions the code alone could not settle.

## Capabilities

Counts are behaviors by kind (core / corner case / safety), then how many are `untested` and how many are `hand-checked`.

| Capability | What it covers | Behaviors | Untested | Hand-checked | Biggest gaps |
| --- | --- | --- | --- | --- | --- |
| [Workspaces](workspaces.md) | Create, number, name, rename, delete any workspace | 6 / 9 / 4 | 4 | 2 | Only the active workspace can be renamed; no reordering; no undo after delete |
| [Switching and show all](switching-and-show-all.md) | Switch, back to the previous workspace, focus after a switch, ⌘-Tab and Dock follow the window, show all | 15 / 4 / 1 | 1 | 7 | No HUD naming the workspace; ⌃⌥⌘B remembers one step; show all does not bring back minimized or hidden windows |
| [Parking and rescue](parking-and-rescue.md) | Hiding windows off-screen, the parking corner, park point, re-park, rescue at launch and while running | 7 / 4 / 7 | 2 | 4 | Parked windows can still show when displays sit beside both sides; failed moves are logged, never retried or shown; the corner is hand-checked with one external display only |
| [Eligibility and first launch](eligibility-and-first-launch.md) | Which windows koko manages; first launch | 6 / 5 / 3 | 4 | 4 | No ignore list or "always visible" apps; first-launch windows are not snapped into zones |
| [Windows come and go](windows-come-and-go.md) | New, closed, minimized, hidden, fullscreen windows; apps quitting and relaunching | 7 / 4 / 3 | 0 | 4 | A quit app's windows come back only when it reopens them itself within 10 min (koko launches no app), and the fill is not hand-checked yet; the closed-app policy is stored but never read |
| [Send and hotkeys](send-and-hotkeys.md) | The bindings table, hotkeys from `settings.json` and the Settings recorder, sending, koko's activation when no window is shown, cycling a zone | 12 / 7 / 1 | 2 | 4 | Labels follow US key positions; no send-and-follow |
| [Zones, drag and snap](zones-drag-and-snap.md) | Zone overlay, snapping, ⇧ free placement, accordion zones, a window that does not fit its zone | 18 / 4 / 2 | 2 | 6 | No spanning two zones; no Esc to cancel; ⌃⌥⌘C cycles by window key only |
| [Zone resize](zone-resize.md) | Resizing a zoned window moves the divider | 12 / 4 / 1 | 4 | 9 | Neighbours follow only on release; apps with a minimum size overlap (koko says so on the HUD) |
| [Build mode and templates](build-mode-and-templates.md) | Build mode, the panel, the built-in templates and your own, accordion marks | 13 / 4 / 0 | 2 | 5 | No hand-drawn zones; your templates cannot be deleted; picker targets the main display only |
| [Displays](displays.md) | Display identity, plugging and unplugging, the main display | 20 / 4 / 1 | 5 | 4 | Only the main display switches; unplugging, the lid and three displays not checked by hand |
| [Persistence and recovery](persistence-and-recovery.md) | The runtime state file, `settings.json`, quit, crash, logout, reboot | 10 / 6 / 6 | 2 | 6 | Windows go back to their workspaces after an app or Mac restart only within 10 min and only if the app reopens them; the reboot and logout fills are not hand-checked yet |
| [Menu bar and Settings window](menu-bar-and-login.md) | Menu bar label, menu items, the Settings window, launch at login, the two restores, single instance, Debug | 13 / 4 / 2 | 0 | 7 | ⌘W does not close Settings; launch-at-login failures are only logged |
| [Permissions and setup](permissions-and-setup.md) | Accessibility trust, setup window, native tiling detection | 10 / 2 / 2 | 2 | 6 | Quitting while the permission is revoked leaves windows parked |
| [Focus border](focus-border.md) | Outline around the focused zoned window, set in Settings | 14 / 2 / 2 | 6 | 2 | Zoned windows only |
| [Bar bridge](bar-bridge.md) | Snapshot file, change notification, `koko://switch` URL, top inset | 9 / 6 / 3 | 4 | 7 | One inset for every display; a URL that launches koko does not switch |
| [koko state](koko-state.md) | The `koko state` command: the live desk with a revision from the running app, `state.json` as the fallback, and its JSON | 3 / 1 / 0 | 1 | 0 | No positions or parked state; show all and variants are printed; the fallback lags the live desk by one delayed write |
| [koko CLI](cli.md) | The `koko` command drives the running app over a per-user socket and changes the desk: `ping`, `state`, `templates` and `rules` read it; `switch`, `send`, `zone`, `rename`, `delete`, `show-all`, `new`, `template`, `variant`, `save`, `variant-add`, `variant-rename`, `variant-delete`, `seat` and `unseat` change it; `move-workspace` puts a workspace on a display and hides the one shown there; `swap` swaps two displays' workspaces; `focus` brings a window forward; `rule-set`, `rule-remove` and `prefer` change the app rules and preferred displays; the koko skill teaches agents the loop | 32 / 1 / 0 | 2 | 1 | A reply does not wait for the windows to land; a rule moves no open window; `koko state` cannot confirm a `koko focus`; `scripts/smoke.sh cli` and the release gate have not run; the app's own socket is not tested end to end |

## Multiple displays at a glance

Each display shows a workspace, and a window on any display is a member of the workspace shown there. Only the main display (the one with the menu bar) switches until MVP 03 Issues 09 and 10, and a window you drag to another display moves to the workspace shown there (MVP 03 Issue 06), while one another app moves there is put back (crossings-and-rules Issue 01). Zones show and snap, and the focus border appears, on every display (MVP 03 Issue 13); build mode and your templates work on the main display only. Until MVP 03 Issue 05, parked windows go to the first corner of the main display that no other display reaches (bottom-right with one display), so they show on a neighbour only when displays sit beside both side edges of the main display.

Hand checks with two displays are recorded from 2026-11-21 (Issue 23 Notes), on the MacBook Air with the AW2724HF, in two arrangements: the MacBook main with the AW2724HF above, and the AW2724HF main with the MacBook below. They cover the parking corner (both arrangements and the six of `scripts/smoke.sh parking`), a tracked window moved onto the other display and back, a drop with the cursor on the other display, the name prompt and the build-mode panel opening on the main display, the "No workspace n" HUD on the display under the pointer, koko's main menu on the main display's menu bar, the first Settings window opening on the AW2724HF, changing the main display back and forth with a zoned window, and a drag across a display boundary with Issue 22 installed. Not checked by hand: unplugging and replugging a display, the lid, three displays, the Dock on another display, ⌘Tab to a window on the other display, the delete alert's display, and the focus border's coordinates with the AW2724HF main. Their steps are in [Manual checks](../manual-checks.md). Release gate items 5 and 14 name a second display, but the ledger records only that the whole gate passed, with no per-item notes. The checks of 2026-11-20 used an external display, before MVP 02's code, and are not in the tags yet. The MVP 02 behaviors that depend on several displays are the parking corner, the rescue while koko runs and koko's activation when no window is shown: the corner and the rescue are core-tested with two and three displays, koko's activation with one; the corner and koko's activation were hand-checked with two displays, the rescue was not. Most multi-display behavior rests on core tests, and only the random-sequence tests mix one to three displays (checking invariants, not what you see). See [Displays](displays.md) for the full list.

An accordion zone (daily-workflow-gaps Issue 05) offsets the windows it holds by the accordion padding so their edges show; its stack is laid out in the visible frame of whichever display shows the workspace. Multiple displays: core-tested on fixture A (the AW2724HF and the MacBook both, a switch across, the AW2724HF unplugged) and Engine-tested on fixture A; to be hand-checked on arrangement A by the daily-workflow-gaps Issue 05 manual check, not recorded yet; arrangement B, the lid closed and three displays not checked by hand.

## Divergences found

Places where a resolved Issue, an ADR or the glossary says one thing and the code does another:

- **Displays**: on returning to a display configuration seen before, a free placement off its own display is centred on it, not mapped proportionally (Issue 21). A Dock change alone does not re-assert the desk (hardening Issue 07 Notes).
- **Parking and rescue**: the glossary says unparking puts a window back at its last shown frame; a switch uses its placement, and only show all and quit use the last shown frame.
- **Persistence and recovery**: ADR-0005 and the glossary say crash recovery runs only after an unclean exit; the code runs it on every launch (as resolved Issue 12 asks).
- **Permissions and setup**: the tiling menu row opens the whole setup window, not its tiling section.
- **Zones, drag and snap**: the 6 pt highlight rule and the moment ⇧ is read differ slightly from Issues 14 and 15, with no visible effect in most cases.
- **Zone resize**: left-alone windows in a changed zone are skipped, a deliberate refinement of Issue 02.
- **Focus border**: Issue 13's Notes say the width is clamped to a range; any finite positive width is taken.
- **Build mode and templates**: Issue 09 asks the panel to say whether duplicate template names are allowed; they are refused, and the name prompt says so.

Each file's "Open points" section lists what the code alone could not settle and needs a check on the real Mac.
