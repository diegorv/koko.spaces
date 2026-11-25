# Future candidates

A triage of everything planned after MVP 01: what deserves a discussion for the next MVPs, what is a corner case, what is too complex for a personal tool, and what already exists. It is input for the owner's decisions, not a plan. Nothing here is decided.

The plans it covers are archived under `.scratch/archive/`: `mvp-02-apps-come-back`, `mvp-02-templates-with-apps`, `mvp-03-several-displays`, `mvp-04-edit-and-share`, `mvp-05-polish` and `cli-control`. The baseline for "what exists today" is the as-built spec in [`docs/spec/`](../spec/README.md).

## How this was made

Twelve agents each classified a slice of the archived plans (every Issue, plus every spec story or requirement no Issue covers) against the as-built spec. Six other agents, who had not seen the classifiers' reasoning, challenged every class and edited it where they disagreed. Two more agents then ranked the result independently, with different lenses:

- **Ranking A**: everyday value to one owner on one Mac; setup-time features and unverified platform behavior count for less.
- **Ranking B**: smallest shippable slices, each a visible change on its own, so the owner can build one, live with it, and pick the next.

The two rankings agree on almost everything. The places where they differ are listed under [Where the rankings differ](#where-the-rankings-differ). The full per-unit analyses and both rankings are in [`future-candidates/`](future-candidates/).

Classes:

- `discuss`: worth a real discussion for a next MVP; changes an everyday experience at a proportionate cost.
- `corner case`: an unusual situation; fine to drop, postpone, or accept a visible, recoverable glitch.
- `too complex`: real value, but the cost is out of proportion for a personal tool, or a much simpler alternative exists.
- `already covered`: the as-built spec shows it exists.

Many Issues mix an everyday need with corner-case machinery. Those were split, so one Issue can appear in several lists below.

## The finding in one paragraph

The core of MVP 02 is worth building and is smaller than its 15 Issues suggest: an app that quits keeps its place, its reopened window goes back to its zone, a reboot puts windows back in their workspaces, and the build-mode panel lets you see and clear what is missing. Most of the rest (launch claims, scored matching after a reboot, settle timers, the "+" pickers, the display-left rules) exists to support one choice: matching a returning window by **exact title**. If a returning window is matched **by app** instead, most of that machinery is no longer needed. That single decision shrinks MVP 02 more than any other. Templates with apps and the CLI are setup-time features; whether they come before or after the display work depends on how the owner actually uses koko.

## Before any code: checks on the real Mac

Each takes minutes to an hour, and each changes what gets built.

| Check | Cost | Decides |
| --- | --- | --- |
| **⌘Q probe**: log each observation while quitting Chrome, Slack, kitty and Terminal, and see whether the quit arrives as "app quit" or as "window gone, app still running" | about an hour | Whether "an app that quits keeps its place" works at all. An app that closes its windows while quitting can trigger a scan before macOS drops it from the running list, and then koko forgets it as a closed window. Swapping the read order does not fix this; a short pending-close step or a ~2 s grace does. |
| **Hardening Issue 05, criteria 2 and 3**: park windows with an external display to the right and below | under an hour, at the desk | Whether parked windows really show on the external display, and so whether the parking-corner fix is Tier 1 |
| **Display configurations in `state.json`**: read which display setups koko has stored since MVP 01 shipped | minutes | Whether "laptop open plus an external display" is daily use (decision D3) |
| **Logout order**: does koko see apps quit before it does at logout? | minutes | Whether saving a frame snapshot when an app quits (MVP 02 Issue 08) is needed |

## Decisions for the owner

These gate several units at once. The first one matters most.

| # | Decision | What hinges on it |
| --- | --- | --- |
| D1 | **Fill rule for a returning window**: exact title only (owner answer Q5 as it stands), or match by app (one missing member and one new window of the same app pair up whatever the titles; the title only breaks ties). | Whether reopened kitty, Terminal and Chrome windows ever fill their zones (their titles rarely match). Whether missing members pile up after every quit and reopen. Whether an already-running app gets offered as missing (Q-G). Whether launch claims, and with them MVP 02 Issues 04, 10, 11 and 14, are needed. Whether the reboot re-match needs Issues 08 and 09. Whether a template member stored by app can fill without a launch. |
| D2 | **How hard should a reboot re-match?** Simple: records whose window is gone become missing members, and D1's rule fills them as apps restore their windows. Or the scored assignment (Issues 08 and 09: frame, document, normalized title, creation order, a `guessed` flag), with guessed windows parked out of sight (Q9). | MVP 02 Issues 03, 08, 09. Both rankings recommend the simple form first and a real reboot test before anything more. |
| D3 | **Is a lid-open laptop plus an external display daily use?** Answered on 2026-11-21: daily dual-display use. | All of MVP 03 except the parking corner; MVP 02 Issues 06 and 15 (skip them, since `.scratch/mvp-03-multi-display/` Issues 04-06 replace them); templates per display configuration. |
| D4 | **Should koko launch apps for you at all?** (an Open button, a reopen policy) | MVP 02 Issues 04 (reopen), 10, 11, 12 (the button), 14; templates applying apps; the CLI no-launch rule. The alternative is a reminder only: you reopen the app and D1's rule puts it back. |
| D5 | **How often is a workspace built from scratch, or would you ask an agent to arrange one, once apps come back?** Also: apply a template only to an empty workspace, or merge, instead of decision 4b's replace. | Templates with apps; the whole CLI group; the MVP 04 zone editor (now `.scratch/zone-layout-editor/`, wanted by the owner, 2026-11-23). |
| D6 | **Shared windows: is one frame shown in every workspace enough** (an "always visible" app list), or must each workspace place the window differently? | MVP 04 Issue 03. The app list is in no Issue yet. |
| D7 | **The missing-apps offer: on every entry, or once per quit / with a dismiss?** | MVP 02 Issues 04 and 12, and how urgent the ✕ in build mode is. |
| D8 | **The per-workspace closed-app policy picker: now, or only with reopen?** | MVP 02 Issue 01's picker. The alternative is a fixed "show missing" plus the ✕ in build mode. |
| D9 | Quick yes/no questions: do you stack windows of different apps in one zone? Has a zone shape been missing since MVP 01? Has a hotkey ever clashed with another app? | MVP 04 Issue 04 (cycle), MVP 04 Issue 01 (editor), MVP 05 Issue 01 (configurable hotkeys). Editor part answered 2026-11-23: wanted, see `.scratch/zone-layout-editor/spec.md`. |

## Ordered list

Both rankings agree on Tier 1 and on the order within it. Each entry names the cheapest version.

### Tier 1: next MVP

1. **A quit app comes back to its zone** (MVP 02 Issue 01 core + Issue 02). Quit Slack, reopen it, and its window goes back to its zone in its own workspace (parked if that workspace is not active), instead of landing on the current desk.
   - Cheapest version: fixed "show missing", no policy picker. The frame of a missing member is remapped on a display change, because an invariant needs it.
   - Needs: the ⌘Q probe, D1.
2. **See and clear what is missing** (MVP 02 Issue 13 core + Issue 07). In build mode each zone lists its members, missing ones marked, and ✕ forgets a missing app; the bar shows missing apps dimmed.
   - Ships with item 1, or soon after it: without the ✕, missing members pile up and the window count keeps counting them. Fill by app (D1) makes this less urgent but does not remove it.
   - Issue 07 is already the owner's choice and only waits on a check that the bar's reader in the dotfiles accepts the new field.
   - Cheapest version: rows plus ✕, no "+" picker.
3. **After a reboot, windows go back to their workspaces** (MVP 02 Issue 03, simple form). Records whose window is gone become missing members, and item 1's rule fills them as apps restore their windows, including windows restored after koko launched at login.
   - Cheapest version: no Issue 08, no Issue 09, no `guessed` flag, no new saved field. Nearly free: drop the boot-session gate so a logout behaves the same.
   - Needs: item 1, D2. Then a real reboot test; only a miss justifies Issues 08 and 09.
4. **Parked windows stop showing on the external display** (archived MVP 03 Issue 02, main display only). One pure function: bottom-right corner, else bottom-left, chosen so parked windows do not spill onto a neighbour.
   - Independent of everything else, and does not need archived MVP 03 Issue 01.
   - Needs: hardening Issue 05 criteria 2 and 3 to show the spill, and a check that macOS accepts a bottom-left park.

### Tier 2: after that

5. **A missing-apps reminder, no button** (MVP 02 Issue 04 offer + Issue 12 as a plain message). Entering a workspace shows "Chrome and Slack missing"; you reopen them and item 1 fills their zones.
   - Uses today's click-through HUD. Only worth it if the bar's dimmed apps are too easy to miss.
   - Needs: items 1 and 2, D7. Works well only with fill by app (D1).
6. **An Open button that launches the missing apps** (MVP 02 Issues 04 + 10 core + 11 core + 12's button). One click relaunches missing apps in the background and their windows land in their zones.
   - The costliest MVP 02 slice even when slimmed: the first app-launch API, a give-up timer, a clickable HUD that does not take focus. It also rests on platform behavior nobody has checked (whether apps honor "launch in the background", apps that bring themselves forward).
   - Cheapest version: fill by app instead of launch claims, one launch call per app, no queue, restore as soon as the window appears (no settle or re-check), one give-up timer per app.
   - Needs: item 5, D1, D4.

The rankings place the rest differently; see [Where the rankings differ](#where-the-rankings-differ).

### After MVP 03 (owner-requested)

- **Move this workspace to the other monitor** (AeroSpace's move-workspace-to-monitor). The owner asked for it on 2026-11-21 (answer 9 in [`mvp-03-scope.md`](mvp-03-scope.md)). Built after MVP 03 by daily-workflow-gaps Issue 02 as a swap (owner answers 2026-11-22), then made a move by workspace-move-swap Issue 01 (ADR-0014, owner decisions 2026-11-24): ⌃⌥⌘⇧→ and ⌃⌥⌘⇧← move the focused display's workspace to the next or previous display and hide the one shown there, and the keyboard goes with it; `koko swap` is the explicit swap (see [Displays](../spec/displays.md#moving-the-shown-workspace-to-the-next-display)). Summon, force assignment and next/prev monitor focus stay candidates (below); a workspace's preferred display (daily-workflow-gaps Issue 03) is a separate feature.

## Where the rankings differ

| Unit | Ranking A | Ranking B | Why they differ |
| --- | --- | --- | --- |
| **Templates with apps** (applied to an empty workspace) | Tier 3 | Tier 2, after a "save a zone layout as a template" step | A discounts setup-time features; B keeps the owner's order but builds the smaller zones-only template first. Both note that most zones stay empty on apply, because running apps already belong to other workspaces. |
| **Save a zone layout as your own template** (no Issue yet) | Tier 3, as the first step of templates | Tier 2, its own slice | Same reason. It needs a new Issue either way. |
| **CLI, first version** (an agent reads the state, sends windows and places them in zones) | Tier 3 | Tier 2 | A: arranging is a setup task, and presets cover the repeatable case. B: the owner placed the CLI right after MVP 02 and templates. Both cut it to a much smaller first version (no revision guards, dry-run, watch stream, apply plans or exit-code table). (2026-11-23: the owner took up the CLI in `.scratch/cli-evolution`, which keeps dry-run, revision guards, the confirmation flag and the exit-code table; see ADR-0013.) |
| **Cycle the windows in a zone** (MVP 04 Issue 04) | Tier 2 | Tier 3 | Cheap either way. Its place depends only on D9: if you stack windows, it moves to Tier 1. |
| **An "always visible" app list** (instead of MVP 04 shared windows; no Issue yet) | Tier 2 | Tier 3 | An everyday need for Slack or Music, but nothing shows the owner wants it. Depends on D6. |
| **Swap two workspace numbers** (MVP 05 Issue 02) | Tier 3 | Tier 2 | Tiny and pure, but needed once after setup, and rename plus send already works around it. (2026-11-25: built as the reorder, ⌃⌥⌘→/⌃⌥⌘←, in `.scratch/workspace-move-swap` Issue 03; see [Workspaces](../spec/workspaces.md#a-reorder-gives-the-workspace-the-next-number).) |

Both rankings put these in Tier 3, "only if a need shows up":

- **Every display's windows become members** (archived MVP 03 Issue 01, cheap form: free placements only, no zones on the second display). The largest item in any plan: it removes an invariant, needs per-display mapping and seeding, and has never been hand-checked on two displays. Moves to Tier 2 only if D3 says daily. D3 said daily, so it is planned in `.scratch/mvp-03-multi-display/` (Issues 04-06). Then a template per display (archived MVP 03 Issue 03, picker follows the cursor's display) and zones on the second display.
- **Scored reboot re-match** (MVP 02 Issues 08 and 09, simplified to exact title, then the only window of its app, then frame, then guess). Only if item 3's real reboot test puts windows in the wrong place.
- **Missing zone shapes** (MVP 04 Issue 01's need). Cheapest version: add the shape to the built-in templates (one table entry, no UI). Split and delete in build mode only if many custom shapes are wanted (D9). (Superseded 2026-11-23: the owner wants the zone layout editor; see `.scratch/zone-layout-editor/spec.md` and ADR-0012.)
- **Reopen on enter and the per-workspace policy picker** (MVP 02 Issue 04 reopen + Issue 01 picker). After item 6, if D4 and D8 say yes.

## Corner cases

What happens if each is never built.

**Apps come back (MVP 02)**

- Window moved to another display (Issues 06 and 15, one decision): it leaves its workspace and rejoins the active one, free, when dragged back. Visible, fixed with one send or drag. `.scratch/mvp-03-multi-display/` Issues 04-06 replace both.
- Per-workspace policy picker (Issue 01): every workspace uses "show missing".
- Restart or logout in the same boot: every window joins the active workspace, as today. Nearly free once item 3 lands.
- The ~2 s quit grace: needed only if the ⌘Q probe shows the race.
- The `guessed` flag (Issue 03): no record of which windows were guessed.
- An already-running app offered as missing (Q-G, Issue 04): a stale offer. Under exact-title matching this becomes the normal case rather than a corner; under fill by app it mostly goes away.
- Reopen on enter (Issue 04): you click Open yourself.
- Document, title cleanup and creation order (Issue 08); the document and cleaned-title levels and the tie-break order (Issue 09): rare ties after a reboot fall back to a simpler guess or to the active workspace.
- Focus hand-back while an app launches, parking a launched window when its workspace is no longer active, apps with several processes (Issue 10): a rare desk switch during a launch. Visible and recoverable.
- The launch queue, handling a permission revoked mid-launch, the log hooks, the "could not be opened" message (Issue 11): launches run side by side; a failure shows only in the log.
- Left-alone and same-workspace windows in the "+" picker (Issue 13): reached by ⌘Tab and a drag.

**Templates with apps**

- Moving `barTopInset` into a settings file: nothing changes; `defaults` keeps working.
- Template buttons skip the Accessibility check: with the permission revoked in build mode, a click records frames that never land. A one-line fix whenever that panel is touched.
- A report for apps whose window is in another workspace, and the "forget" policy case: the empty zone is the report.

**Several displays (MVP 03)**

- A per-display bar inset: closed. One global `barTopInset` already applies to every display (`Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:28-30`), and the bar shows on both of the owner's displays.
- AeroSpace's summon-workspace and next/prev monitor: nobody requested them (answer 9, 2026-11-21). A hidden workspace already shows on the display you are working on when you switch to it. Workspace-to-monitor force assignment came back as a preferred display, read only when a ruled app's window opens (daily-workflow-gaps Issue 03, [ADR-0011](../adr/0011-a-workspace-may-prefer-a-display.md)) and when a workspace move fills the display it left ([ADR-0014](../adr/0014-move-hides-swap-is-explicit.md)).
- Placements of a removed display: mapped onto the main display, as today.
- Drawing every display's zones at once in build mode: zones show on one display at a time.
- The "Arrange" HUD for a new display setup, settle steps, placeholder displays: a new setup is seeded silently, and ⌃⌥⌘M enters build mode. When a dock sends several display changes in a row, the limit of 3 re-parks per window per minute can leave parked windows visible; take a docking log before building anything.

**Edit and share (MVP 04)**

- Esc reverting the zone editor, Done, snapping to neighbouring edges: re-pick a template to undo. (Superseded 2026-11-23: the owner wants the zone layout editor; see `.scratch/zone-layout-editor/spec.md` and ADR-0012.)
- ⌘Tab remembering a shared window's last workspace, a template apply that shares a window, shared windows on another display or missing from two workspaces: these exist only if full sharing is built.

**Polish (MVP 05)**

- Hotkeys as data read at launch: change the constant the day a clash appears; a refused key already shows as "unavailable" in the menu.
- An unnumbered workspace taking a number, a second entry point in the panel: matters only past nine workspaces.
- A keyboard-only switcher: the digit hotkeys already do this.
- Menu rows cut off (MVP 01 Issue 29, wontfix): cosmetic; shorter titles would fix it.

**CLI**

- Dry-run and revision guards, a confirmation flag, the exit-code table, extra verbs, a verify step, retiring `snapshot.json`, an MCP server, most open questions: the agent acts, re-reads the state and corrects itself. Keep `snapshot.json`; the bar depends on it.
- The no-launch rule for a CLI switch: the owner chose it knowingly ("differs from the hotkey by design"); it costs an origin field threaded through two tested paths.
- 2026-11-23: the owner took up the CLI in `.scratch/cli-evolution`, which keeps dry-run, revision guards, the confirmation flag and the exit-code table (see [ADR-0013](../adr/0013-cli-over-a-per-user-socket.md)).

## Too complex

Each line names the simpler alternative.

| Unit | Simpler alternative |
| --- | --- |
| MVP 02 Issue 03's scored assignment (via Issues 08 and 09) | Item 3's simple form, refilled by D1's rule |
| MVP 02 Issue 04's launch-claim layer (claims state, a new invariant, claims across workspaces) | Fill by app plus a plain background launch |
| MVP 02 Issues 10 and 11's settle and re-check timers | Restore as soon as the window appears. Hardening Issue 06 found no app moving its window late. |
| MVP 02 Issue 13's searchable "+" window picker | ⌘Tab bring-in plus a drag, or a plain menu of other workspaces' windows |
| MVP 02 Issue 14, "+" with an app | Launch the app yourself and drag its window. If kept, list only apps that are not running. |
| Templates per display configuration | One entry; bump the schema when MVP 03 lands |
| Templates "replace" removes members (decision 4b) | Apply only to an empty workspace, or merge |
| MVP 04 Issue 03 full sharing (a placement per workspace, refit on switch, share on drop, about nine code paths that assume one owner per window) | The "always visible" app list. Share on drop cannot work as specified: a window from another workspace is parked, so there is nothing to drag. |
| MVP 04 Issue 01's separate full-screen editor with Esc revert | More built-in templates; split and delete inside build mode if needed. (Superseded 2026-11-23: the owner wants the zone layout editor; see `.scratch/zone-layout-editor/spec.md` and ADR-0012.) |
| MVP 05 Issue 01's settings window, key recorder, conflict warnings, live rebinding | Bindings read from data at launch, or edit the constant |
| MVP 05 Issue 03's zone-layout and window-snapshot thumbnails | The bar already shows each workspace's number and apps. Snapshots would also need the Screen Recording permission. |
| CLI `watch` stream | The existing change notification plus `koko state` |
| CLI `apply plan.json` | Run commands in sequence, or save and apply a template |

## Already covered

- **Putting a tracked window in a zone** (MVP 02 Issue 05): in build mode, ⌘Tab brings the window in and a drag snaps it. Outside build mode it takes send, switch, drag. The event itself only matters for whatever uses it (the CLI `place`, templates, the "+" picker).
- **Seeing workspaces with their apps and clicking to switch** (MVP 05 Issue 03's need): the owner's bar does this through the [bar bridge](../spec/bar-bridge.md).
- **Switching from a launcher** (CLI): `koko://switch?number=N`.
- **One way in for every input** (CLI prerequisite): every input is already an `Event`.
- **Dragging a divider with snap points** (MVP 04 Issue 01): covered enough by [zone resize](../spec/zone-resize.md); a divider between two empty zones cannot be moved. (Superseded 2026-11-23: the owner wants the zone layout editor; see `.scratch/zone-layout-editor/spec.md` and ADR-0012.)
- **Per-configuration arrangements, identical monitors told apart, re-park when a display disappears, unmatched new main display, random tests with plug and unplug** (MVP 03): covered, but only while koko manages the main display alone. See [Displays](../spec/displays.md).
- **Save a layout as a template** (MVP 04 Issue 02): not built. It was closed as `wontfix` and moved to templates with apps; its ledger row still says `todo`.

## Where this departs from earlier owner answers

These are flagged for the owner, not overridden:

- **Q5, exact-title matching.** Most of MVP 02's machinery follows from it. D1 asks to revisit it.
- **Q9, guessed windows parked out of sight.** A wrong guess after a reboot would hide a window in an inactive workspace; today every window at least stays on the current desk.
- **Decision 4b, templates replace members.** Nothing says where removed windows go; "empty workspace only" or "merge" avoids the question.
- **Roadmap order: templates and CLI before MVP 03.** Ranking A moves the parking corner up and templates and the CLI down; ranking B keeps templates and the CLI in Tier 2 but after the parking corner.
- **B10: MVP 02 Issues 06 and 15 before MVP 03.** Both exist only until `.scratch/mvp-03-multi-display/` Issues 04-06; build them only if those Issues are far away.
