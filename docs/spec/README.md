# As-built spec

These chapters describe what koko.spaces does on the desk and which code, tests or checks on a Mac support each behavior. For the terms shared across the chapters, see the [glossary](../../GLOSSARY.md).

## How to read a behavior

The chapters use `core` for an everyday path, `corner case` for an unusual situation and `safety` for a protection against losing a window or state. The `multi-display` tag identifies behavior that depends on more than one connected display.

Each chapter lists its **Behaviors**, then **Not covered** (what a user might expect that koko does not do), **Multiple displays**, **Fixed values** (hard-coded timings, limits and defaults), **Divergences** (where a resolved Issue, an ADR or the glossary says one thing and the code does another; Persistence and recovery has none) and **Open points** (questions the code alone cannot settle).

A `tested` entry names an automated test. An `untested` entry describes behavior found in the implementation. A `hand-checked` entry points to an observation on a real Mac. Read the build, display arrangement and steps in that record to see what was verified. The [manual checks](../manual-checks.md) give the procedures for operations such as unplugging a display, using the physical keyboard, revoking Accessibility permission and rebooting.

## Capabilities

| Capability | What to look up |
| --- | --- |
| [Workspaces](workspaces.md) | Create, name, rename, reorder, renumber and delete workspaces. |
| [Switching and show all](switching-and-show-all.md) | Switch to a workspace, request focus on the display already showing a workspace, go back, or temporarily show parked windows on every display. |
| [Parking and rescue](parking-and-rescue.md) | How koko chooses a parking corner, re-parks a window or brings a stray window back on screen. |
| [Eligibility and first launch](eligibility-and-first-launch.md) | Which windows koko manages, and how the first observation assigns windows to workspaces. |
| [Windows come and go](windows-come-and-go.md) | New, closed, minimized, hidden and fullscreen windows. How reopened windows fill waiting places before app rules and seats are considered. |
| [Send and hotkeys](send-and-hotkeys.md) | Sending a window to another workspace, cycling a zone, default shortcuts and recording new bindings. |
| [Zones, drag and snap](zones-drag-and-snap.md) | The zone overlay, snapping and free placement, crossing displays, accordion zones and windows that cannot fit their zone. |
| [Zone resize](zone-resize.md) | Moving a divider by resizing a zoned window and applying the layout to its neighbours on release. |
| [Build mode and templates](build-mode-and-templates.md) | The build display, template picker, variants, seats, accordion marks and gathering windows. |
| [Displays](displays.md) | Display identity, slots and profiles, the workspace each display shows, saved arrangements and what happens when displays disconnect or return. |
| [Persistence and recovery](persistence-and-recovery.md) | Runtime state, settings, quit, crash, logout and reboot. Waiting places give apps time to reopen their own windows. |
| [Menu bar and Settings window](menu-bar-and-login.md) | Status menu, launch at login, settings for workspaces, displays, hotkeys and appearance, and the Debug submenu. |
| [Permissions and setup](permissions-and-setup.md) | Accessibility permission, what happens when it is revoked and how koko detects native window tiling. |
| [Focus border](focus-border.md) | Which focused windows get a border and how the border is drawn. |
| [Bar bridge](bar-bridge.md) | The desk snapshot, change notification, switch URL and top inset for an external bar. |
| [koko state](koko-state.md) | The live read model and its revision, the file fallback, and fields for displays, workspaces, waiting places, window placement and recorded visibility. |
| [koko CLI](cli.md) | Commands and selectors for querying and changing the desk, dry runs, revisions, replies and exit codes. |

## Multiple displays at a glance

Each display shows one workspace. A number hotkey (⌃⌥⌘1–9), a bar pill or `koko switch` without `--display` leaves an already shown workspace on its display. When switching across displays, koko records the destination as focused and asks macOS to focus a shown member or activate koko if there is none. For a hidden workspace, koko first tries the workspace's preferred display. It then tries the display where its most recently focused member is parked, falling back to the main display. The CLI leaves the pointer in place. [Switching and show all](switching-and-show-all.md)

The zone overlay follows a drag across displays. Dropping a window on another display can move it into the workspace shown there. Build mode uses the display on which it started, and a parked window uses the corner of its last shown display while that display is connected. Moving a whole workspace hides the workspace previously shown at its destination. Use `koko swap` to exchange two displayed workspaces. [Displays](displays.md) · [Build mode and templates](build-mode-and-templates.md) · [Parking and rescue](parking-and-rescue.md)

## Checks on a Mac

| Date and build | What the record covers |
| --- | --- |
| 2026-11-21, `f8e1447` | Two physical unplug/replug cycles with the MacBook main and the AW2724HF above. The second cycle checked that parked windows stayed parked and workspace membership was preserved. [Display-change record](../../.scratch/archived/mvp-02-daily-polish/issues/03-a-failed-move-says-which-window-and-effect.md) |
| 2026-11-22, `c0e28dc` | Border and window frames measured on both displays with each display set as main in turn. The measurements describe the border implementation in that build. [Border measurements](../../.scratch/archived/daily-workflow-gaps/issues/09-the-focus-border-sits-on-the-right-display.md) |
| 2026-11-23, `11c065d` | Accordion window edges appeared 30 pt apart with the MacBook main and the AW2724HF above. Cycling focus and clicking an exposed edge brought the matching window forward. [Accordion check](../../.scratch/archived/daily-workflow-gaps/issues/05-an-accordion-zone.md) |
| 2026-11-24, koko 0.5.0 (1) | Nine release-gate items passed, including 41 CLI smoke checks, loading the installed skill and reading the desk with the lid closed. The focus check ran from the agent's process. Focus from a terminal and a first install without a previous Accessibility grant were still open. [CLI release gate](../../.scratch/archived/cli-evolution/work/release-gate.md) |
| 2026-12-02, koko 0.2.709-0354a05 | The nine-step check covered workspace and pointer destinations for switches between displays. The owner also checked the next pointer move and click. [Manual check 24](../manual-checks.md#24-the-pointer-follows-a-switch-to-another-display) |

## Limits when verifying the desk

When the CLI executes a mutation, a success reply reports what koko accepted in memory. A dry run can report `changed: true` for a change on a copy of the desk while the live desk and its revision stay the same. A failed runtime-state write is logged, and window effects can still run. During a clean quit, koko attempts the restores before its final state write. [Persistence and recovery](persistence-and-recovery.md) · [koko CLI](cli.md)

A window's `visibility` in `koko state` reports what koko recorded. macOS can refuse a move or an activation. To check where the window landed or which app has the keyboard, observe the window or keyboard focus separately. [koko state](koko-state.md) · [Send and hotkeys](send-and-hotkeys.md)
