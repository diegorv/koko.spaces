# MVP 03 scope

Owner decisions from 2026-11-21, taken against the as-built spec in [`docs/spec/`](../spec/README.md) after MVP 02 shipped. The two-display hand checks of the same day are in [`docs/spec/displays.md`](../spec/displays.md) and in MVP 02 Issues [22](../../.scratch/mvp-02-daily-polish/issues/22-a-dragged-window-stays-while-the-button-is-down.md) and [23](../../.scratch/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md).

Today koko manages the main display only. Windows on any other display are untracked, stay visible in every workspace, and leave their workspace when moved there. [ADR-0007](../adr/0007-one-desk-across-displays.md) keeps one desk across all displays.

## The owner's Mac

- MacBook Air M4, built-in display 1470×956, main.
- AW2724HF, 1920×1080, above it at (-242,-1080). This is arrangement A. Arrangement B is the AW as main at (0,0) with the MacBook at (242,1080).
- Sometimes the laptop alone; sometimes the lid closed with the AW alone.
- sketchybar draws a bar on both displays. "Displays have separate Spaces" is on.

## Owner decisions, 2026-11-21

These are settled.

1. **A workspace per display**, like AeroSpace. Each display shows its own workspace and switches on its own. This replaces ADR-0007 with ADR-0010.
2. **Zones on the external display too**, in Issues separate from membership. First every display's windows become members with free placements; then zones, snap and build mode work on every display.
3. **The bar shows on both displays**, so the top inset applies to both. The single global `barTopInset` already applies to every display (`LiveDisplayProvider.swift:30`), so this needs checks, not settings work.

## The model

KokoCore stays the source of truth and `WorkspaceState` stays a pure reducer (ADR-0002).

- **One global pool** of workspaces with global numbers 1...9. A workspace has no home display. Each connected display shows exactly one workspace, and no workspace is shown on two displays.
- **The desk is per display**, keyed by `DisplayID` (`uuid#index`), never by "main", because main flips to the AW when the lid closes:
  - `shown`: the workspace each connected display shows.
  - `previous`: per display, the workspace it showed before (⌃⌥⌘B, cancel, delete destination).
  - `returning`: for a display that is gone, the workspace it gets back on replug.
  - `view`: unchanged and desk-wide (normal, building, show all).
  - `buildDisplay`: optional, added with build mode, no schema step.
- **Focused display**: transient, in the pure core, never saved. It is the display of the last activated tracked window, the last click or the last switch. Hotkeys and menu actions act on it; without one they act on the main display.
- **Collision**: switching to a workspace already shown on the other display moves focus there and moves no window (AeroSpace `workspace N`).
- **Membership follows the display.** A shown window belongs to the workspace shown on the display that holds it. Moving it to another display (drag, send or Accessibility) moves its membership; it never leaves koko. A parked window seen on a display is an escape and is re-parked.
- **Parking**: a hidden window parks at the corner of the display it was last shown on, or of the main display when that one is gone. This amends ADR-0003.
- **Display changes**: a display that goes away hides its workspace, keeps its memberships and keeps it as its returning workspace. A survivor whose workspace has no members takes the lost display's workspace until the lost display comes back. A display that appears gets its returning workspace back, taking it from another display that shows it (that display goes back to its previous workspace when hidden, else gets one by the assignment rule). Without a returning workspace it gets the lowest-numbered empty hidden workspace, else a new empty one. A main-display change with the same displays switches nothing.
- **Arrangements stay per display configuration** (UX-5). From the zones stage on, a workspace has one zone layout per configuration, and the layout follows the workspace to whichever display shows it.
- **Persistence**: `state.json` gets its first migration (schema 1 → 2) when the desk becomes per display, and a second (2 → 3) when zone layouts collapse to one per arrangement. No backup file. Going back to an MVP 02 build sets the file aside and loses every workspace.

Consequences the owner sees:

- There are always at least as many workspaces as connected displays. koko may create an empty workspace for a display, and Delete is refused while workspaces ≤ displays.
- If focus drifts (a late activation, a click into a dialog), a hotkey switches the wrong display. That is visible and recoverable, so it is accepted.

## In MVP 03

In this order, each step usable for daily work when merged (owner decision 2: membership first, zones after):

1. ADR-0010 and the glossary.
2. The desk becomes per display, with the first `state.json` migration and no behaviour change.
3. Every connected display shows a workspace. The external gets its own empty workspace while its windows are still untracked.
4. Windows on every display become members with free placements. Hidden windows park at their own display's corner. A window moved to another display still leaves its workspace, as in MVP 02.
5. Moving a window between displays moves its workspace.
6. Display changes keep each display's workspace: unplug, replug, lid, main-display change.
7. Switching, back, ⌘Tab and comeback act on the focused display.
8. Send, delete and cycle per display.
9. Status menu, bar snapshot, `koko://switch` and `koko state` per display.
10. One zone layout per workspace that follows it (schema 3).
11. Snap, zone overlay and focus border on every display.
12. Build mode, new workspace and templates on the focused display.
13. Divider resize on any display.
14. A two-display hand check and a spec rewrite.

The surfaces in step 9:

- **Status menu**: one item. The label shows both shown workspaces, main display first (the MacBook in arrangement A, the AW in B). The whole label must fit the 12-character notch budget (`labelLimit`): `1 Dev | 2 Ai` fits; longer names, the default "Workspace n" included, show as `1 | 2`. With one display it is unchanged. Every shown workspace is checked.
- **Bar snapshot**: keeps protocol version 1, `ready` and `active` (the main display's workspace), and adds `displays: [{id, frame, isMain, active}]`. Today's bar keeps working.
- **`koko://switch`** takes an optional `display=`, the display id with its `#` sent as `%23`; without it, it acts on the focused display.
- **`koko state`**: read model schema 2, with a `displays` list, and a `display` on every window and zone.

### Interim states

Each Issue states these per behaviour in the spec:

- After step 3: the external's workspace is always empty. Switching to it only takes the keyboard. Sending to it is refused with a HUD, and so is deleting it, until step 8.
- Step 4: a window moved to another display leaves its workspace, as in MVP 02, until step 5.
- Steps 4 and 5: until step 6 lands, a display change follows today's one-desk rule for the main display, and the external's workspace hides. Its windows are not lost and can be shown by number.
- Until step 10: snap in arrangement B (AW as main) is lost for a workspace with no AW layout.
- Until step 11: drags on the external record free placements only.
- Until step 12: New workspace (⌃⌥⌘N) and build mode act on the main display.

## Out of MVP 03

- **AeroSpace's monitor commands**: move-workspace-to-monitor, summon-workspace, workspace-to-monitor force assignment, next/prev monitor. Not requested. Recorded in [`future-candidates.md`](future-candidates.md).
- **New hotkeys** to focus or move to the other display. Not requested; the settings schema, recorder rows and tests would follow.
- **Focus-follows-mouse.**
- **Per-display settings**, the bar inset included. One `barTopInset` already applies to every display, and `settings.json` does not change.
- **Per-display show all and per-display build mode**, and building both displays at once. Show all stays global; build mode works on one display at a time.
- **Per-display template lists or aspect hints.** Templates are fractions.
- **More surfaces**: a workspace-name HUD, a per-display HUD, a status item per display, a second focus border, clipping the border at a display edge unless the hand check shows a spill.
- **A `state.json` backup** before migrating. The rollback loss is documented instead.
- **Tuning the re-park cap** (3 per 60 s) without a docking log.
- **Three or more displays**, identical twin monitors, mirroring, and displays without a UUID beyond today's handling.
- **The sketchybar change** in the dotfiles repo (read `displays`, send `display=`). It is a follow-up there; the additive snapshot keeps today's bar working.
- **Placing the delete alert** on a chosen display. AppKit keeps placing it; only its wording and its "is current" check change.

## Owner answers, 2026-11-21

The owner answered all nine questions on 2026-11-21: the recommendation for 1 to 8. For 9 the owner needs a "move this workspace to the other monitor" command; it stays out of MVP 03 and is the first candidate after it. The Issues build these answers.

| # | Question | Recommendation | Other options | Issues |
| --- | --- | --- | --- | --- |
| 1 | Workspace N is already showing on the other monitor. What does ⌃⌥⌘ + digit N do? | Move focus there and change nothing (AeroSpace `workspace N`). Pressing it twice never moves windows. | Pull N onto this monitor and give the other one its previous or an empty workspace (AeroSpace summon). Swap the two monitors' workspaces. | 03, 07 |
| 2 | Which monitor does a hotkey act on? | The monitor of the window you are typing in or last clicked. Each bar's pills act on their own monitor through `display=`. | The monitor under the pointer. | 07 |
| 3 | You close the lid or unplug the monitor. What happens to the lost screen's workspace? | It hides with its windows, can be shown by number, and comes back on replug or lid open. If the remaining screen shows an empty workspace, it takes the lost one, so closing the lid while docked keeps your work visible on the AW. | Always hide it. The remaining screen always takes it. Its windows join the remaining screen's workspace (grouping lost). | 06 |
| 4 | May koko create an empty workspace for a display that needs one, and refuse Delete while workspaces ≤ screens? | Yes to both. The new workspace takes the lowest free number; past 9 it is unnumbered and reachable from the menu. | Reuse the lowest-numbered hidden workspace even if it has windows (they would appear on the new screen). | 03, 08 |
| 5 | ⌃⌥⌘⇧ + digit sends the front window to the workspace on the other monitor. Where does the keyboard go? | It stays on this monitor: the next window here, or koko when none is left. Pressing it again sends the next window. | It follows the moved window. | 08 |
| 6 | A workspace arranged on the AW (say Quarters) is later shown on the MacBook. What does it look like? | The same layout scaled to the MacBook, snapped windows back in their zones. One layout per workspace and display configuration. | A separate layout per monitor (Halves the first time); snapped windows come back at their last free frame. | 10 |
| 7 | With two monitors, what does the koko label in the menu bar show? It is the same text in both menu bars. | Both workspaces, main display first (the MacBook in arrangement A, the AW in B). Names only when the whole label fits 12 characters (`1 Dev \| 2 Ai`), else numbers (`1 \| 2`). | Only the workspace of the monitor you are working on. | 09 |
| 8 | In build mode, are the panel, zones and picker on one monitor at a time or both? | One at a time: the monitor you were working on when you entered. | Both at once, one panel each, Esc ends both. | 12 |
| 9 | Did you rely on AeroSpace's move-workspace-to-monitor or workspace-to-monitor force assignment? | Leave both out and record them as future candidates. A hidden workspace already shows on the monitor you are working on. | Plan a "move this workspace to the other monitor" command after MVP 03. | 01 |

## Smoke checks

`scripts/smoke.sh` drives the installed app. The owner plugs, unplugs and moves the lid; the scripts do the rest.

- **Every Issue from the desk refactor on**: the existing suite (setup, desk_check, parking, zones, prompts, race) passes unchanged in arrangement A. From step 7, `kk.switch(n)` without a display sends the main display's id (`#` as `%23`), so the suite keeps acting on the main display wherever focus is.
- **Migration** (desk refactor): install the branch build over the owner's MVP 02 `state.json`. Every workspace, name, zone layout and parked window survives, and `koko state` succeeds.
- **`unplug`** (new, human-driven, steps 3 and 6): prints what to do, waits for the screen count to change, and asserts desk_check, "no tracked window lost" and "every parked window shows on no display" before and after. It scans the last five minutes of the `dev.diegorv.koko-spaces` log for `effect not carried out`, tolerating only the known Calculator restore line. `--lid` waits for the MacBook to disappear, so the AW becomes main. From step 6 it also asserts the AW gets its workspace back on replug and that no tracked window changed workspace across the replug (`koko state` before the unplug and 10 s after the replug).
- **`displays`** (new in step 5, extended in steps 7 and 8): an Accessibility move or a drag onto the AW joins the AW's workspace; a switch on the MacBook leaves the AW's windows in place; from step 7, a click on the AW's bare desktop then a ⌃⌥⌘ + digit hotkey switches only the AW, a switch on the AW leaves the MacBook untouched and its old windows park on no display; from step 8, a send to the AW's workspace restores the window there. Runs in arrangements A and B; displayplacer restores A at the end.
- **`parking`** (steps 4 and 7): parked windows of both displays show on no display, in arrangements A and B and the six existing arrangements. A window parked at the AW's bottom-right corner (y clamped to -32) stays parked and is not rescued.
- **`inset`** (new, step 11): reads `barTopInset` from `settings.json` and asserts a zoned window's y is the visibleFrame top plus the inset on each display (87 on the MacBook, -996 on the AW with inset 54).
- **`zones`** (step 11): loops over screens, snaps into both halves of each display, and checks the focus border.
- **`prompts` and `race`** (step 12): run once with the pointer and focus on each display.
- **Tooling**: `probe.swift` prints each screen's visibleFrame (step 3); `kk.py` gains `screens()` (step 3), `screen_of(window)` and `shown_on(display)` (step 4) and `switch(n, display=None)` (step 7); `scripts/smoke/pointer.swift` is new in step 7, clicks the bare desktop of a given display, and `smoke.sh` builds it.

## Docs this changes

- New [ADR-0010](../adr/0010-a-workspace-per-display.md), superseding ADR-0007 and amending ADR-0003's parking corner.
- [`ux-decisions.md`](ux-decisions.md): both clauses of UX-4 are superseded (one desk; a zone layout per display); UX-5 stays.
- [`future-candidates.md`](future-candidates.md): D3 is answered (daily dual-display use), the per-display inset candidate is closed, and AeroSpace's monitor commands are added.
- [`GLOSSARY.md`](../../GLOSSARY.md): Desk, Shown workspace, Focused display, Returning workspace, Switch, Main display, Tracked window, Send, Zone layout, Parking corner, Park point, Show all, Build mode, Rescue, Missing app, Effect, Invariant and Read model change; "per-display workspace" leaves _Avoid_.
- Every `docs/spec/` "Multiple displays" section is rewritten in the last Issue, each behaviour tagged core-tested, Engine-tested, smoke-checked, hand-checked (with arrangement and date) or not checked.
