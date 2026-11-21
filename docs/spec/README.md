# As-built spec

What koko.spaces does today, read from the source code and the tests on `main`. Each file describes one capability from the user's side: the behaviors that are covered, what is not covered, the fixed values, and where the code differs from the Issue that asked for it.

Checks run on the real Mac after this snapshot, multiple displays included, are recorded in [MVP 02 scope](../decisions/mvp-02-scope.md#checks-on-the-real-mac-2026-11-20); the tags below do not include them yet.

This spec describes the code. It is not a plan: nothing from MVP 02 onward is described here, even where the glossary already names it.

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
| [Workspaces](workspaces.md) | Create, number, name, rename, delete | 6 / 10 / 4 | 5 | 2 | Only the active workspace can be renamed or deleted; no reordering; no undo after delete |
| [Switching and show all](switching-and-show-all.md) | Switch, focus after a switch, ⌘-Tab and Dock follow the window, show all | 14 / 4 / 1 | 1 | 6 | No HUD naming the workspace; no "back to previous"; show all does not bring back minimized or hidden windows |
| [Parking and rescue](parking-and-rescue.md) | Hiding windows off-screen, park point, re-park, rescue | 6 / 4 / 6 | 2 | 3 | Rescue only at launch; failed moves are logged, never retried or shown |
| [Eligibility and first launch](eligibility-and-first-launch.md) | Which windows koko manages; first launch | 6 / 5 / 3 | 4 | 4 | No ignore list or "always visible" apps; first-launch windows are not snapped into zones |
| [Windows come and go](windows-come-and-go.md) | New, closed, minimized, hidden, fullscreen windows; apps quitting and relaunching | 7 / 4 / 3 | 1 | 4 | An app that quits is forgotten; its new windows join the active workspace; the closed-app policy is stored but never read |
| [Send and hotkeys](send-and-hotkeys.md) | The bindings table; sending the front window | 8 / 7 / 0 | 2 | 3 | Fixed hotkeys; no send-and-follow; send only to workspaces 1 to 9 |
| [Zones, drag and snap](zones-drag-and-snap.md) | Zone overlay, snapping, ⇧ free placement | 16 / 4 / 2 | 2 | 5 | No spanning two zones; no Esc to cancel; no cycling windows in one zone |
| [Zone resize](zone-resize.md) | Resizing a zoned window moves the divider | 12 / 4 / 1 | 4 | 9 | Neighbours follow only on release; apps with a minimum size overlap |
| [Build mode and templates](build-mode-and-templates.md) | Build mode, the panel, the seven built-in templates | 10 / 4 / 0 | 3 | 5 | No hand-drawn zones; no saved templates; picker targets the main display only |
| [Displays](displays.md) | Display identity, plugging and unplugging, the main display | 17 / 5 / 1 | 6 | 0 | Only the main display is managed; parked windows can show on a display to the right of or below it |
| [Persistence and recovery](persistence-and-recovery.md) | The runtime state file, quit, crash, logout, reboot | 7 / 6 / 5 | 4 | 7 | After an app or Mac restart, windows do not go back to their workspaces |
| [Menu bar and login](menu-bar-and-login.md) | Menu bar label, menu items, launch at login, single instance, Debug | 11 / 4 / 2 | 0 | 7 | Launch-at-login failures are only logged; no Settings or About |
| [Permissions and setup](permissions-and-setup.md) | Accessibility trust, setup window, native tiling detection | 10 / 2 / 2 | 2 | 6 | Quitting while the permission is revoked leaves windows parked |
| [Focus border](focus-border.md) | Outline around the focused zoned window | 14 / 2 / 2 | 7 | 0 | Zoned windows only; settings read once at launch; never hand-checked as shipped |
| [Bar bridge](bar-bridge.md) | Snapshot file, change notification, `koko://switch` URL, top inset | 7 / 7 / 3 | 5 | 8 | One inset for every display; a URL that launches koko does not switch |

## Multiple displays at a glance

koko manages the main display only (the one with the menu bar). Windows on any other display are left alone, stay visible in every workspace, and leave their workspace when moved there. Zones, build mode and the focus border exist on the main display only. Parked windows always go to the main display's bottom-right corner, so they can show on a display to the right of, below or diagonally below-right of it.

No hand check with more than one display is recorded for any capability. Release gate items 5 and 14 name a second display, but the ledger records only that the whole gate passed, with no per-item notes. Hardening Issue 05 (parked positions with an external display) is still `ready-for-human`. Most multi-display behavior rests on core tests, and only the random-sequence tests mix one to three displays (checking invariants, not what you see). See [Displays](displays.md) for the full list.

## Divergences found

Places where a resolved Issue, an ADR or the glossary says one thing and the code does another:

- **Workspaces**: Issue 20 and release gate item 15 describe deleting a workspace that is not active; the app can only delete the active one.
- **Displays**: on returning to a display configuration seen before, a free placement off the main display is centred, not mapped proportionally (Issue 21). A Dock change alone does not re-assert the desk (hardening Issue 07 Notes).
- **Parking and rescue**: the glossary says unparking puts a window back at its last shown frame; a switch uses its placement, and only show all and quit use the last shown frame.
- **Persistence and recovery**: ADR-0005 and the glossary say crash recovery runs only after an unclean exit; the code runs it on every launch (as resolved Issue 12 asks).
- **Permissions and setup**: the tiling menu row opens the whole setup window, not its tiling section.
- **Zones, drag and snap**: the 6 pt highlight rule and the moment ⇧ is read differ slightly from Issues 14 and 15, with no visible effect in most cases.
- **Zone resize**: left-alone windows in a changed zone are skipped, a deliberate refinement of Issue 02.

Each file's "Open points" section lists what the code alone could not settle and needs a check on the real Mac.
