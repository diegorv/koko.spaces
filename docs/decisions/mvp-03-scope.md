# MVP 03 scope

This plan records the owner’s decisions on 2026-11-21, after MVP 02 shipped. See the [as-built spec](../spec/README.md) for current behavior. The [display spec](../spec/displays.md) and archived MVP 02 Issues [22](../../.scratch/archived/mvp-02-daily-polish/issues/22-a-dragged-window-stays-while-the-button-is-down.md) and [23](../../.scratch/archived/mvp-02-daily-polish/issues/23-the-spec-records-the-multi-display-hand-checks.md) record that day’s two-display hand checks.

In MVP 02, koko managed only the main display. Windows on other displays were untracked and stayed visible in every workspace. Moving a window off the main display removed it from its workspace. [ADR-0007](../adr/0007-one-desk-across-displays.md) specified one desk across all displays.

## The owner's Mac

- MacBook Air M4, built-in display 1470×956, main.
- AW2724HF, 1920×1080, above it at (-242,-1080). This is arrangement A. Arrangement B is the AW as main at (0,0) with the MacBook at (242,1080).
- Sometimes the laptop alone; sometimes the lid closed with the AW alone.
- sketchybar draws a bar on both displays. "Displays have separate Spaces" is on.

## Owner decisions, 2026-11-21

These are settled.

1. **A workspace per display**, like AeroSpace. Each display shows its own workspace and switches on its own. This replaces ADR-0007 with ADR-0010.
2. **Zones on the external display too**, in Issues separate from membership. First every display's windows become members with free placements; then zones, snap and build mode work on every display.
3. **The bar shows on both displays**, so the top inset applies to both. The existing global `barTopInset` applied to every display, so the owner asked for checks on both. See [`LiveDisplayProvider.currentDisplays()`](../../Sources/KokoPlatform/Displays/LiveDisplayProvider.swift).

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
- **Persistence**: no migration. The owner chose on 2026-11-21 to start `state.json` from zero. The schema goes to 2 when the desk becomes per display and to 3 when zone layouts collapse to one per arrangement; each step refuses the older file, which is set aside as `state.json.bad`, and koko runs a first launch (every open window joins Workspace 1). `settings.json` (hotkeys, border, inset, your templates) is kept. No backup file. Going back to an MVP 02 build likewise sets the file aside and starts from zero (ADR-0010).

Consequences the owner sees:

- There are always at least as many workspaces as connected displays. koko may create an empty workspace for a display, and Delete is refused while workspaces ≤ displays.
- If focus drifts (a late activation, a click into a dialog), a hotkey switches the wrong display. That is visible and recoverable, so it is accepted.

## In MVP 03

In this order, each step usable for daily work when merged (owner decision 2: membership first, zones after). The step numbers match the [archived issues](../../.scratch/archived/mvp-03-multi-display/issues/). [Issue 17](../../.scratch/outdated/mvp-03-multi-display-17-two-display-hand-check-and-spec.md) is filed separately.

1. ADR-0010 and the glossary.
2. The desk becomes per display, with `state.json` schema 2 (an MVP 02 file starts from zero) and no other behaviour change.
3. Every connected display shows a workspace. The external gets its own empty workspace while its windows are still untracked.
4. Windows on every display become members with free placements. Hidden windows still park at the main display's corner. A window moved to another display still leaves its workspace, as in MVP 02.
5. Hidden windows park at their own display's corner.
6. Moving a window between displays moves its workspace.
7. Display changes keep each display's workspace: unplug, replug, lid, main-display change.
8. The core names a display for every workspace read, with no behaviour change.
9. Switching, back, ⌘Tab and comeback act on the focused display.
10. Send, delete and cycle per display.
11. Status menu, bar snapshot, `koko://switch` and `koko state` per display.
12. One zone layout per workspace that follows it (schema 3).
13. Snap, zone overlay and focus border on every display.
14. Build mode, new workspace and templates on the focused display.
15. The build panel and the name prompt open on their display.
16. Divider resize on any display.
17. A two-display hand check and a spec rewrite.

The surfaces in step 11:

- **Status menu**: one item. The label shows both shown workspaces, main display first (the MacBook in arrangement A, the AW in B). The whole label must fit the 12-character notch budget (`labelLimit`): `1 Dev | 2 Ai` fits; longer names, the default "Workspace n" included, show as `1 | 2`. With one display it is unchanged. Every shown workspace is checked.
- **Bar snapshot**: keeps protocol version 1, `ready` and `active` (the main display's workspace), and adds `displays: [{id, frame, isMain, active}]`. Today's bar keeps working.
- **`koko://switch`** takes an optional `display=`, the display id with its `#` sent as `%23`; without it, it acts on the focused display.
- **`koko state`**: read model schema 2, with a `displays` list, and a `display` on every window and zone.

### Interim states

Each Issue states these per behaviour in the spec:

- After step 3: the external's workspace is always empty. Switching to it only takes the keyboard. Sending to it is refused with a HUD, and so is deleting it, until step 10.
- Step 4: hidden windows park at the main display's corner, as in MVP 02, until step 5.
- Steps 4 and 5: a window moved to another display leaves its workspace, as in MVP 02, until step 6.
- Steps 4 to 6: until step 7 lands, a display change follows today's one-desk rule for the main display, and the external's workspace hides. Its windows are not lost and can be shown by number.
- Until step 12: snap in arrangement B (AW as main) is lost for a workspace with no AW layout.
- Until step 13: drags on the external record free placements only.
- Until step 14: New workspace (⌃⌥⌘N) and build mode act on the main display. Until step 15 their panels open on the first screen.

## Out of MVP 03

- **AeroSpace's monitor commands**: move-workspace-to-monitor, summon-workspace, workspace-to-monitor force assignment, next/prev monitor. Move-workspace-to-monitor is requested for after MVP 03 (answer 9); the others are not requested. Recorded in [`future-candidates.md`](future-candidates.md).
- **New hotkeys** to focus or move to the other display. Not requested; the settings schema, recorder rows and tests would follow.
- **Focus-follows-mouse.**
- **Per-display settings**, the bar inset included. One `barTopInset` already applies to every display, and `settings.json` does not change.
- **Per-display show all and per-display build mode**, and building both displays at once. Show all stays global; build mode works on one display at a time.
- **Per-display template lists or aspect hints.** Templates are fractions.
- **More surfaces**: a workspace-name HUD, a per-display HUD, a status item per display, a second focus border, clipping the border at a display edge unless the hand check shows a spill.
- **A `state.json` migration or backup**: the owner chose to start `state.json` from zero (2026-11-21). The loss is documented instead.
- **Tuning the re-park cap** (3 per 60 s) without a docking log.
- **Three or more displays**, identical twin monitors, mirroring, and displays without a UUID beyond today's handling.
- **The sketchybar change** in the dotfiles repo (read `displays`, send `display=`). It is a follow-up there; the additive snapshot keeps today's bar working.
- **Placing the delete alert** on a chosen display. AppKit keeps placing it; only its wording and its "is current" check change.

## Owner answers, 2026-11-21

The owner answered all nine questions on 2026-11-21: the recommendation for 1 to 8. For 9 the owner needs a "move this workspace to the other monitor" command; it stays out of MVP 03 and is the first candidate after it. The Issues build these answers.

| # | Question | Recommendation | Other options | Issues |
| --- | --- | --- | --- | --- |
| 1 | Workspace N is already showing on the other monitor. What does ⌃⌥⌘ + digit N do? | Move focus there and change nothing (AeroSpace `workspace N`). Pressing it twice never moves windows. | Pull N onto this monitor and give the other one its previous or an empty workspace (AeroSpace summon). Swap the two monitors' workspaces. | 03, 09 |
| 2 | Which monitor does a hotkey act on? | The monitor of the window you are typing in or last clicked. Each bar's pills act on their own monitor through `display=`. | The monitor under the pointer. | 09 |
| 3 | You close the lid or unplug the monitor. What happens to the lost screen's workspace? | It hides with its windows, can be shown by number, and comes back on replug or lid open. If the remaining screen shows an empty workspace, it takes the lost one, so closing the lid while docked keeps your work visible on the AW. | Always hide it. The remaining screen always takes it. Its windows join the remaining screen's workspace (grouping lost). | 07 |
| 4 | May koko create an empty workspace for a display that needs one, and refuse Delete while workspaces ≤ screens? | Yes to both. The new workspace takes the lowest free number; past 9 it is unnumbered and reachable from the menu. | Reuse the lowest-numbered hidden workspace even if it has windows (they would appear on the new screen). | 03, 10 |
| 5 | ⌃⌥⌘⇧ + digit sends the front window to the workspace on the other monitor. Where does the keyboard go? | It stays on this monitor: the next window here, or koko when none is left. Pressing it again sends the next window. | It follows the moved window. | 10 |
| 6 | A workspace arranged on the AW (say Quarters) is later shown on the MacBook. What does it look like? | The same layout scaled to the MacBook, snapped windows back in their zones. One layout per workspace and display configuration. | A separate layout per monitor (Halves the first time); snapped windows come back at their last free frame. | 12 |
| 7 | With two monitors, what does the koko label in the menu bar show? It is the same text in both menu bars. | Both workspaces, main display first (the MacBook in arrangement A, the AW in B). Names only when the whole label fits 12 characters (`1 Dev \| 2 Ai`), else numbers (`1 \| 2`). | Only the workspace of the monitor you are working on. | 11 |
| 8 | In build mode, are the panel, zones and picker on one monitor at a time or both? | One at a time: the monitor you were working on when you entered. | Both at once, one panel each, Esc ends both. | 14 |
| 9 | Did you rely on AeroSpace's move-workspace-to-monitor or workspace-to-monitor force assignment? | Leave both out and record them as future candidates. A hidden workspace already shows on the monitor you are working on. | Plan a "move this workspace to the other monitor" command after MVP 03. | 01 |

The planning review of 2026-11-21 raised five more questions; the owner answered each with the recommendation:

| # | Question | Answer | Issues |
| --- | --- | --- | --- |
| 10 | Windows of a display moved by macOS while koko was stopped: what happens at relaunch? | Windows never change workspace at a relaunch: each goes back to the display that shows its workspace (or stays parked with it when that display is gone). | 06, 07 |
| 11 | During show all, a window of a hidden workspace is moved to the other display. | It keeps its workspace and parks on the new display when show all ends. | 06 |
| 12 | Deleting the workspace shown on the other display: where does the keyboard go? | It stays on the display you are working on, as for send. | 10 |
| 13 | Where does the build panel open on its display? | MVP 02's placement (12 pt below macOS's visible frame top), on whichever display it opens. | 15 |
| 14 | The menu label with an unnumbered workspace past 12 characters. | Numbered parts show their number; the unnumbered part shows its name shortened with … so the label fits ("1 \| Work…"). | 11 |

## Smoke checks

The plan called for the following checks with `scripts/smoke.sh` driving the installed app. The owner would connect and disconnect the monitor and open and close the lid.

- **Every Issue from the desk refactor on**: the existing suite (setup, desk_check, parking, zones, prompts, race) passes in arrangement A, with its workspaces chosen among those shown on no other display. From step 9, `kk.switch(n)` without a display sends the main display's id (`#` as `%23`), so the suite keeps acting on the main display wherever focus is.
- **Fresh start** (desk refactor): install the branch build over the owner's MVP 02 `state.json`. The old file is in `state.json.bad`, koko starts from zero with every open window in Workspace 1, `settings.json` is unchanged, and `koko state` succeeds.
- **`unplug`** (new, human-driven, steps 3 and 7): prints what to do, waits for the screen count to change, and asserts desk_check, "no tracked window lost" and "every parked window shows on no display" before and after. It scans the `dev.diegorv.koko-spaces` log since the script started for `effect not carried out`, tolerating only the known Calculator restore line. `--lid` waits for the MacBook to disappear, so the AW becomes main. From step 7 it also asserts the AW gets its workspace back on replug and that no tracked window changed workspace across the replug (each workspace's member window keys in `state.json` before the unplug and 10 s after the replug).
- **`displays`** (new in step 6, extended in steps 9 and 10): an Accessibility move or a drag onto the AW joins the AW's workspace; a switch on the MacBook leaves the AW's windows in place; from step 9, a click on the AW's bare desktop then a ⌃⌥⌘ + digit hotkey switches only the AW, a switch on the AW leaves the MacBook untouched and its old windows park on no display; from step 10, a send to the AW's workspace restores the window there. Runs in arrangements A and B; displayplacer restores A at the end.
- **`parking`** (steps 5 and 9): parked windows of both displays show on no display, in arrangements A and B and the six existing arrangements. A window parked at the AW's bottom-right corner (y clamped to -32) stays parked and is not rescued.
- **`inset`** (new, step 13): reads `barTopInset` from `settings.json` and asserts a zoned window's y is the visibleFrame top plus the inset on each display (87 on the MacBook, -996 on the AW with inset 54).
- **`zones`** (step 13): loops over screens, snaps into both halves of each display, and checks the focus border.
- **`prompts` and `race`** (step 15): run once with the pointer and focus on each display.
- **Tooling**: `probe.swift` prints each screen's visibleFrame (step 3); `kk.py` gains `screens()` and `main_numbers()` (step 3), `screen_of(window)` and `shown_on(display)` (step 4) and `switch(n, display=None)` (step 9); `scripts/smoke/pointer.swift` is new in step 9, clicks the bare desktop of a given display, and `smoke.sh` builds it.

## Docs this changes

- New [ADR-0010](../adr/0010-a-workspace-per-display.md), superseding ADR-0007 and amending ADR-0003's parking corner.
- [`ux-decisions.md`](ux-decisions.md): both clauses of UX-4 are superseded (one desk; a zone layout per display); UX-5 stays.
- [`future-candidates.md`](future-candidates.md): D3 is answered (daily dual-display use), the per-display inset candidate is closed, and AeroSpace's monitor commands are added.
- [`GLOSSARY.md`](../../GLOSSARY.md): Desk, Shown workspace, Focused display, Returning workspace, Switch, Main display, Tracked window, Send, Zone layout, Parking corner, Park point, Show all, Build mode, Rescue, Missing app, Effect, Invariant and Read model change; "per-display workspace" leaves _Avoid_.
- Every `docs/spec/` "Multiple displays" section is rewritten in the last Issue, each behaviour tagged core-tested, Engine-tested, smoke-checked, hand-checked (with arrangement and date) or not checked.
