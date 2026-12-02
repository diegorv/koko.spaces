# 10. A workspace per display

Status: accepted, 2026-11-21. Supersedes [ADR-0007](0007-one-desk-across-displays.md). Amended by [ADR-0011](0011-a-workspace-may-prefer-a-display.md), [ADR-0014](0014-move-hides-swap-is-explicit.md) and the 2026-11-25 owner decisions on crossings ([below](#amendment-2026-11-25-only-a-drag-moves-a-window-to-another-displays-workspace)) and on replugs ([below](#amendment-2026-11-25-a-replug-takes-back-only-a-hidden-or-held-workspace)). Amended by [ADR-0015](0015-waiting-places-live-beside-members.md) (an empty workspace has no members and no waiting or provisional place). Amended by [ADR-0017](0017-a-number-switch-shows-a-hidden-workspace-on-its-own-display.md) (a pill, a number hotkey or `koko switch` without `--display` shows a hidden workspace on its own display, not on the focused one).

## Context

ADR-0007 gave koko one desk across all displays: one active workspace, and every switch restored and parked windows on every display together. It said that showing one display's workspace while another stays put would need a new ADR and a change to the desk's type.

The owner works on a MacBook Air M4 (1470×956, main) with an AW2724HF (1920×1080) above it at (-242,-1080). Sometimes the laptop is alone, and sometimes the lid is closed with only the external. sketchybar draws a bar on both displays, and "Displays have separate Spaces" is on.

On 2026-11-21 the owner decided on AeroSpace-like behaviour: each display shows its own workspace and switches independently. Zones on the external display come in Issues after membership, and the bar's top inset applies to both displays.

AeroSpace keeps one global pool of workspaces. Each monitor shows one, a workspace is visible on at most one monitor, and `workspace N` on a visible workspace only moves focus there (tree/shimContainers.swift, WorkspaceCommand.swift, focus.swift). AeroSpace identifies monitors by their top-left point and forgets a lost monitor's workspaces. koko already has a display identity that survives a replug (DisplayID, a CoreGraphics UUID plus an index).

## Decision

- Workspaces stay one global pool with global numbers 1...9. Each connected display shows exactly one workspace, and no workspace is shown on two displays. A workspace has no home display: it is shown wherever a switch puts it.
- The desk holds, keyed by DisplayID (never by "main"): `shown` (connected displays), `previous` (per display), `returning` (displays that are gone), the global `view` (normal, building, show all) and an optional build display.
- A transient focused display, held in the pure core, is the target of hotkeys and menu actions. It is the display of the last activated tracked window, the last click, or the last switch; it defaults to the main display. koko://switch may name a display. Hotkey bindings carry no display.
- Switching to a workspace already shown on another display moves focus there and moves no window.
- A shown window belongs to the workspace shown on the display that holds it. Moving a window to another display by a drag or a send moves its membership; a move by another app or macOS is put back (amended 2026-11-25, below). It never takes the window out of koko. A parked window seen on a display is an escape and is re-parked.
- A hidden window parks at the corner of the display it was last shown on (this amends ADR-0003's "main display"). If that display is gone, it parks on the main display.
- A display that goes away leaves its workspace hidden, with its memberships kept, as its returning workspace. A survivor whose workspace has no members takes the lost display's workspace until the lost display comes back.
- A display that appears gets its returning workspace back, even when another display shows it then; that display goes back to its previous workspace if it is hidden. A display left without a workspace this way, or one with no returning workspace (none, or deleted), gets the lowest-numbered empty hidden workspace, else a new empty one. (Amended 2026-11-25, below: only from a display that took it by itself at the unplug.)
- A main-display change with the same displays switches nothing.
- Show all stays global. Build mode works on one display at a time, fixed when build mode starts.
- Arrangements stay per display configuration (UX-5). From the zones stage on, a workspace has one zone layout per configuration and carries it to whichever display shows it.

## Consequences

- There are always at least as many workspaces as connected displays. koko can create an empty workspace for a display, and Delete is refused while workspaces ≤ displays.
- No `state.json` migration, by owner decision (2026-11-21): the schema goes to 2 with the per-display desk and to 3 with one zone layout per arrangement, and each step refuses the older file. It is set aside as `state.json.bad` and koko starts from zero (a first launch); `settings.json` is kept. There is no backup file.
- Rolling back is the same path: an MVP 02 build cannot read schema 2 or 3, so it sets the file aside as `state.json.bad` and starts from zero, with `settings.json` kept. The workspaces built with MVP 03 are lost.
- Invariant 8 ("every window on the main display") is replaced by "every tracked window is on a connected display". Invariant 4 becomes per display. A new invariant says no workspace is shown on two displays.
- The bar snapshot and `koko state` describe every display. The sketchybar side is updated in the dotfiles repo, and the old `active` field keeps working meanwhile.
- A hotkey acts on the display you are working on. If focus drifts (a late activation, a click into a dialog), the wrong display switches. That is visible and recoverable, so it is accepted.
- Cross-display restores and parks through Accessibility become routine. They need real-Mac checks, because macOS clamps sizes and y positions per display.
- Multi-display behaviour has been hand-checked only in the 2026-11-21 checks (MVP 02 Issues 22 and 23). Unplug, replug and the lid have not been checked by hand.
- Not built: AeroSpace's summon-workspace and workspace-to-monitor force assignment, next/prev monitor, focus-follows-mouse, per-display settings. (Move-workspace-to-monitor was built by [ADR-0014](0014-move-hides-swap-is-explicit.md).)

## Owner answers, 2026-11-21

The owner answered the fourteen questions of `docs/decisions/mvp-03-scope.md` ("Owner answers, 2026-11-21"): nine, then five from the planning review.

- What ⌃⌥⌘ + digit N does when workspace N is shown on the other display: move focus there, move nothing.
- Which display a hotkey acts on: the focused display, not the display under the pointer.
- What a lid close or unplug does: the lost display's workspace hides and comes back on replug, unless the survivor shows a workspace with no members, which then takes it until the lost display comes back.
- Whether koko may create an empty workspace for a display, and refuse Delete while workspaces ≤ displays: yes to both.
- Where the keyboard goes after sending a window to the other display's workspace: it stays on the source display.
- Whether a zone layout follows its workspace to the other display: yes, one layout per workspace and display configuration.
- What the menu bar label shows: both shown workspaces, main display first.
- Whether build mode works on one display or both: one, fixed at entry.
- Whether AeroSpace's monitor commands are needed: a "move this workspace to the other monitor" command is needed, after MVP 03. Summon, force assignment and next/prev monitor stay future candidates.
- At a relaunch windows never change workspace: each goes back to the display that shows its workspace.
- A window shown only by show all and moved to the other display keeps its workspace.
- Deleting the workspace shown on the other display leaves the keyboard where you are working.
- The build panel keeps MVP 02's placement on whichever display it opens.
- The menu label shortens an unnumbered workspace's name with … when the label is past 12 characters.

## Amendment, 2026-11-25: only a drag moves a window to another display's workspace

Owner decision 1 of `.scratch/crossings-and-rules/spec.md`. A shown window that another app or macOS moves onto another display (Rectangle, Raycast, the app itself, a script) no longer joins the workspace shown there: koko puts it back where its placement says on its own display (its zone, or its free frame), keeping its workspace, member and placements, and the HUD says "<app> moved back to <display>". Only the owner's own drag, and a send, move a window to another display's workspace. A display change (unplug, replug, lid) is not a crossing. During show all a hidden workspace's window moved to the other display still takes that display and keeps its workspace, and a window left alone (minimized, hidden, native fullscreen), which koko never moves, still joins the other display's workspace.

## Amendment, 2026-11-25: a replug takes back only a hidden or held workspace

Owner decision 6 of `.scratch/crossings-and-rules/spec.md`, narrowed the same day. The owner's reason: a command does what it says. A workspace the owner switched or moved onto a display stays there when its old display comes back, instead of being pulled away by the replug. Decision bullet 8 now reads:

- A display that appears gets its returning workspace back when it is hidden, or when the display showing it took it by itself at the unplug (bullet 7's takeover) and nothing has switched that display since; that display goes back to its previous workspace if it is hidden, else gets one by the assignment rule. The desk marks that takeover (`held`, per display): a switch on that display that changes its workspace, ⌃⌥⌘N there, a workspace move or a swap from or onto it clears the mark. A switch away and back counts as the owner's.
- A returning workspace shown on a display without the mark stays there. The display coming back is filled as a workspace move fills the display it left (ADR-0014): the lowest-numbered hidden workspace that prefers it, else the lowest-numbered empty hidden one that prefers no other connected display, else a new empty one.
- A display with no returning workspace (none, or deleted), or one left without a workspace by a takeback, still gets the lowest-numbered empty hidden workspace, else a new empty one.

Bullet 7 and the owner's 2026-11-21 answer ("until the lost display comes back") are unchanged: the flap and the lid close and open still end with each display on its own workspace. No `state.json` migration: a file without the mark reads as having none (owner: koko's files reset freely).

## Note, 2026-12-01: a number switch reads the workspace's own display

[ADR-0017](0017-a-number-switch-shows-a-hidden-workspace-on-its-own-display.md) amends "a workspace has no home display" and "the focused display is the target of hotkeys" for one case: a pill (`koko://switch?number=N` with no display), a number hotkey (⌃⌥⌘1–9 by default) or `koko switch <workspace>` without `--display` shows a hidden workspace on its own display (its connected preferred display, else the display where its most recently focused member's window is parked, else the main display). The pointer follows for a pill or hotkey; the CLI leaves it in place. Every other switch keeps the rules above.
