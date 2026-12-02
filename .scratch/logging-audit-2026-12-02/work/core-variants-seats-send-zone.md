# Logging audit: core-variants-seats-send-zone (KokoCore)

Slice: variants, variant definitions (settings copy), seats, send, zone snap, and the two data types Variant and Placement.
Repo root: /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github

Vocabulary used below.
- "Engine line" = `EventLogLine.processed` (Sources/KokoPlatform/Engine/EventLogLine.swift), written by `Engine.process` (Engine.swift:427-433): `#n <kind> queued q [shown a -> b] effects N`. `shown` only appears for a switch or when `desk.shown` changed. The kind text carries ids and numbers only.
- "Decision" = proposed pure value the core appends to an out-parameter (see section 4). The Engine formats it with a new `EventLogLine` function and writes it through `eventLog` (category `events`, so it reaches the day file at `.default`/`.error`).
- "diff" = the Engine compares `before` and `state` (it already holds both, Engine.swift:415) and prints what changed; no core change.
- Public means ids, numbers, window keys, zone ids, display keys, reason slugs. Private (SW-28) means bundle ids, variant names, workspace names, HUD text, frames.

## 1. Files read

All read in full.

| File | Lines |
|---|---|
| Sources/KokoCore/Workspace/WorkspaceState+Variants.swift | 272 |
| Sources/KokoCore/Workspace/WorkspaceState+VariantDefinitions.swift | 152 |
| Sources/KokoCore/Workspace/WorkspaceState+Seats.swift | 227 |
| Sources/KokoCore/Workspace/WorkspaceState+Send.swift | 232 |
| Sources/KokoCore/Workspace/WorkspaceState+Zone.swift | 101 |
| Sources/KokoCore/Workspace/Variant.swift | 13 |
| Sources/KokoCore/Workspace/Placement.swift | 9 |
| Total | 1006 |

Also read for context only (not part of the slice): EventLogLine.swift, Engine.swift `process` (398-474), Engine+Variants.swift, EventLog.swift, WorkspaceState+Relaunch.swift 100-150, +Handle.swift 270-320, +Observed.swift 395-420, +Pointer.swift 110-135, +Membership.swift 80-142, +Switch.swift 390-440, Workspace.swift 115-140.

## 2. Existing logs

`grep -n "Logger\|logger\|EventLog\|import os"` over the seven files returns nothing. KokoCore has no logging by design (ADR-0002). Zero log calls in the slice.

| file:line | category | level | public | private | reaches day file | problem |
|---|---|---|---|---|---|---|
| (none) | - | - | - | - | - | The only trace of anything in this slice is the Engine's per-event line: kind (e.g. `addVariant display K`, `seatApp zone 2 variant 1 in 7`, `sendFrontWindow 3`, `putFrontWindowInZone 2`), queue depth and `effects N`. It is written at `.default` for every one of the events this slice handles (EventLogLine.level, `.cycleVariant`, `.chooseVariant`, `.applyVariant`, `.gather`, `.addVariant`, `.renameVariant`, `.deleteVariant`, `.createVariant`, `.nameVariant`, `.removeVariant`, `.seatApp`, `.unseatApp`, `.sendFrontWindow`, `.sendWindow`, `.putFrontWindowInZone`, `.putWindowInZone`), so it does persist; but a refusal and a success look the same (`effects 0` for a refusal and for `addVariant`/`rename`/`seatApp`, which never return effects) and the line never says which window moved where. |
| HUD (LiveHUD.swift:53, outside slice) | HUD | .default | `announce on <screen>` | HUD text (private) | the public part only, so "No workspace 7", "No zone 4", "<bundle> went to zone 2 (seat) of <ws>" never reach the file | The announcements this slice returns (Send.swift:226, 231, 159, 171; Seats.swift:153-155; Zone.swift:72) are the only refusal reasons the core states, and the file drops their text. Numbers inside them ("No workspace 7") are non-sensitive and could go public. |

Existing-log problems counted: 2 (the per-event line cannot distinguish refusal from success for this slice; the HUD announcements, the only stated reasons, are private-only and so absent from the day file).

## 3. Gaps, ordered by priority

Common shape for the proposed lines. `Decision` lines are written by the Engine right after the existing `processed` line, same `#index`, so they join on it: `#<index> <what> ...`. Category `events` unless stated. "Day file" = yes means `.default` or above through EventLog.

### P1

#### core-variants-seats-send-zone-01: variant switch refusals (cycle, choose, apply, activate)
- Where: WorkspaceState+Variants.swift:41 (`activateVariant` index not in `variants`), :117-124 (`cycleVariant`: show all, no target display, nothing shown there, one variant), :131-134 (`chooseVariant`: display is not the build display, or shows no workspace), :142-147 (`applyVariant`: unknown workspace id, or show all while a display shows it).
- Silent today: all return `[]`. Engine line reads `#41 applyVariant 2 to 5 queued 1 effects 0`, identical to a hidden-workspace success (which also returns `[]`, see -03).
- Undiagnosable bug: "koko variant 2 does nothing on workspace 5". Was the index out of range, was show all on, did the workspace id not exist? Likewise ⌃⌥⌘L "does nothing": single variant? show all? no target display?
- Proposed line: `#<i> refused <kind>: <reason>` with reason one of `index-out-of-range`, `show-all`, `single-variant`, `no-target-display`, `no-workspace-shown`, `not-build-display`, `unknown-workspace`. Public. Private: none. Example: `#41 refused applyVariant 2 to 5: index-out-of-range (variants 2)`. Placeholders: kind, variant index, workspace id, variant count.
- Who logs: Engine, from a `Decision.refused(reason)` the core appends where it now returns `[]`.
- Day file: yes, `.default`. Volume: rare (user or CLI action refused).
- Priority: P1.

#### core-variants-seats-send-zone-02: variant add/create/rename/name/delete/remove refusals
- Where: Variants.swift:156-159, :165-168, :175-178, :183-186, :196-199, :207-212 (workspace not found, not the build display, show all with a shown active variant), :227-230 (`addVariant`: tenth variant, blank name, name taken), :239-242 (`renameVariant`: bad index, blank, taken), :248-250 (`deleteVariant`: last variant or bad index). Also `workspaceOnBuildDisplay` :263-266.
- Silent today: `[]`, no state change. The panel prevalidates (Engine+Variants.swift:43, 98-100) but the CLI twins run after `CommandResolver` checked a state that may have moved, and the core re-checks silently.
- Undiagnosable bug: "koko variant-add \"Focus\" said ok and no variant appeared" (name taken in another case, or nine variants, or build mode ended between the resolver check and the event).
- Proposed line: `#<i> refused <kind>: <reason>`; reasons `name-blank`, `name-taken`, `max-variants 9`, `last-variant`, `index-out-of-range`, `not-build-display`, `unknown-workspace`, `show-all-active-variant`. Public. The name itself is private and stays out (a typed name); log only its length class if wanted (`name-blank` already says it).
- Who logs: Engine, Decision from the core. Day file: yes. Volume: rare.
- Priority: P1.

#### core-variants-seats-send-zone-03: `activateVariant` restores: which members were skipped and why, and the no-effect branches
- Where: Variants.swift:86-88 (workspace not shown on a display, or the display is gone: returns `[]`; for a hidden workspace this is the documented "next switch restores"), :92-95 (per member `continue` when: window not tracked, left alone, not `.shown`, no placement for it, or `frame(of:)` returns nil because the placement's zone is not in the arrangement), :96-98 (the restores).
- Silent today: Engine line gives only `effects N`. A member skipped for any of the five reasons is indistinguishable from "variant has the same frames already".
- Undiagnosable bug: "I cycled the variant and one window stayed where it was". Possible causes: parked (another workspace's gather), left alone, a zone id dangling after a settings hand edit (`frame(of:)` nil, Switch.swift:399-404), or no placement because step 3 skipped it (-04). Today unknowable.
- Proposed line, one summary per activation: `#<i> variant <index> of workspace <ws> active on display <key>: restored <n> [<window keys>] skipped <m> [<window key>:<reason> ...]`; reasons `left-alone`, `parked`, `no-placement`, `zone-missing`, `untracked`. For a hidden workspace: `#<i> variant <index> of workspace <ws> active, hidden: no restores`. Public (keys, ids, slugs). Frames stay out.
- Who logs: Engine, from a Decision `.variantActivated(workspace, index, restored: [WindowKey], skipped: [(WindowKey, reason)], display: DisplayID?)`.
- Day file: yes `.default`. Volume: per variant change (rare), up to ~20 keys; cap the list at 12 keys and say `+n`.
- Priority: P1.

#### core-variants-seats-send-zone-04: `activateVariant` placement mapping, per member
- Where: Variants.swift:47-55 (step 2: seat gives a member a zone, only when the window has a display; otherwise silently no seat), :56-82 (step 3: for each unplaced member, oldest first: zone mapped to the best untaken zone; with every zone taken, to the zone overlapping most, `zone(in:overlappingMost:notIn:)` :106-111; free kept; or, when the incoming variant has no zones / the outgoing zone is not in the outgoing layout / no outgoing placement, a new free placement at the window's frame), :75 (`guard ... let window = windows[member.window] else { continue }`: a member whose window is not tracked gets NO placement and no trace).
- Silent today: every member's new placement is decided here and none of it is visible. This is where "which zone did this window land in" is decided.
- Undiagnosable bug: "after I made a new variant two windows swapped zones" or "a window became free-floating after a variant switch". Cannot tell whether it was the seat (step 2), the overlap mapping (and which source zone), the all-zones-taken fallback, or the no-layout fallback. Also a member without a tracked window silently stays without placement (invariant repair that did not happen).
- Proposed line, `.debug` per member plus one `.default` roll-up when any member took a non-memory route: `#<i> variant <index> place member <id> window <key>: <route>` with route `memory` | `seat zone <z>` | `mapped zone <from> -> <to>` | `mapped zone <from> -> <to> (all taken)` | `kept free` | `free (no zones)` | `free (outgoing zone gone)` | `free (no outgoing placement)` | `none (window untracked)`. Public: all ids.
- Who logs: Engine from Decision list; `.debug` for the per-member lines, `.default` for roll-up `placed <a> memory, <b> seat, <c> mapped, <d> free, <e> none`. Day file: roll-up yes, per-member no.
- Volume: per variant change x members (rare, ~5-20 lines at debug).
- Priority: P1 (it explains a window that landed in a surprise zone).

#### core-variants-seats-send-zone-06: `adoptVariantDefinitions` drops definitions and whole entries (settings.json variants)
- Where: VariantDefinitions.swift:63-64 (entry ignored when the workspace has no number, number outside 1...9, or settings has no entry), :134-151 `cleaned` (:139 stops at the ninth; :141-144 zone outside the unit square or non-positive size; :145 blank name or a name already seen ignoring case), :65-66 (every definition dropped: the whole entry ignored, the workspace keeps its variants).
- Silent today: all of it. Nothing at all is logged when a hand-edited settings.json loses a variant. Worse, the next `updateVariantDefinitions` (Engine+Variants.swift:11-17) rewrites `settings.variants` from state, so the dropped definition is erased from the file on the next write: a lost setting with no trace.
- Undiagnosable bug: "I added a 10th variant / typed a zone `x: 0.7, w: 0.4` in settings.json and after relaunch it is gone / nothing changed". Also a settings entry for workspace number 12 (outside 1...9), or for a number with no workspace, is ignored and then overwritten.
- Proposed line: `settings variants workspace <n>: dropped definition <k> of <count>: <reason>` reasons `name-blank`, `name-duplicate`, `zone-out-of-bounds zone <z>`, `zone-empty zone <z>`, `past-ninth`; `settings variants workspace <n>: every definition dropped, entry ignored`; `settings variants key <n>: ignored (<outside-1-9|no-workspace-numbered>)`. Public (number, index, reason slug). Names private (a typed name) and not printed; zone rect numbers private (frames) except `zone-out-of-bounds` is enough.
- Who logs: Engine at launch (Relaunch/firstLaunch calls this, +Relaunch.swift:122, +Handle.swift:308); `adoptVariantDefinitions` returns a `[AdoptNote]` next to its current `[WorkspaceID: Arrangement?]`, or the Decision out-param. Category `settings` (new) or `events`; must reach the day file: use `events` at `.default`, or `.error` for the unreadable entry.
- Day file: yes. Volume: launch only (rare).
- Priority: P1.

#### core-variants-seats-send-zone-07: `adoptVariantDefinitions` hand-edit detection rewrites zones, accordions, seats
- Where: VariantDefinitions.swift:90-118. Decision: `savedZones?.map(\.rect) != definition.zones || marks differ` -> in EVERY configuration the variant has: zones emptied (clears layout, seats, zone placements, :99-104) or `replaceZones` by the overlap rule (:106); `savedSeats != definition.seats` -> seats replaced in every configuration, zone n = n-th zone, numbers past the zones dropped (:112-118).
- Silent today. Subtle trap: when `saved` is nil or the variant has no arrangement in `saved`, `savedZones` is nil, `nil != []` is true, and a zoneless definition takes the empty-zones branch: it wipes zones and seats in every configuration of that variant. Nothing records that this branch ran, nor why it was taken.
- Undiagnosable bug: "after relaunch my seats are gone / my zones were remapped / a window changed zones". Cannot tell if koko thought settings.json was edited by hand (and which of zones, accordions, seats differed) or if the saved baseline was missing.
- Proposed line: `settings variants workspace <n> variant <k>: edited by hand: zones <same|differ|no-baseline> accordions <same|differ> seats <same|differ>; zones now <z>, configurations rewritten <c>, seats dropped <s>`. Public numbers only. Day file yes `.default`. Volume: launch only, once per edited variant.
- Who logs: Engine at launch, from adopt's notes (`.handEdit(workspace, index, zonesChanged, accordionsChanged, seatsChanged, noBaseline, configurations, seatsDropped)`).
- Priority: P1.

#### core-variants-seats-send-zone-08: `adoptVariantDefinitions` removes/creates variants and resets the active one; relaunch re-activates variant 0
- Where: VariantDefinitions.swift:72-89 (new variant from a definition: ids minted, zones laid out in the current configuration only, no placements), :119-127 (active variant kept if matched by name, else 0; variants the entry omits are removed; `adopted` records the removed active arrangement), and the caller +Relaunch.swift:121-130 which calls `activateVariant(0, ...)` for every workspace whose `activeVariant != 0` or that adopt changed ("A relaunch starts every workspace on its first variant").
- Silent today. A relaunch silently changes the active variant of every workspace and removes variants not listed in settings.json.
- Undiagnosable bug: "the Stacked variant I was using became Side by Side after an update/relaunch" (that is by design, but nothing says it ran); "variant X disappeared" (not listed in settings).
- Proposed line: `settings variants workspace <n>: variants <old> -> <new> (added <a> removed <r> kept <k>); active <oldIdx> -> <newIdx> (<matched|removed-active|relaunch-reset>)`. Public. Day file yes `.default`. Volume: launch, once per changed workspace.
- Who logs: Engine at launch from adopt's notes plus the relaunch loop's `variantActivated` Decision (-03).
- Priority: P1.

#### core-variants-seats-send-zone-10: `sendFrontWindow` refusals (hotkey ⌃⌥⌘F... send, front window)
- Where: Send.swift:37 (no main display), :39 (`targetDisplay` nil, or `frontWindow(on:)` nil: workspace shows nothing, `lastFocused` nil, member gone, window untracked, left alone, or window not `.shown`), :41-43 (no workspace with that number: HUD "No workspace n"), :44 (same workspace as source: silent). Query: `frontWindow` Send.swift:189-198.
- Silent today: Engine line `#9 sendFrontWindow 3 queued 1 effects 0` for every refusal.
- Undiagnosable bug: "I pressed the send hotkey and nothing happened". Was the front window left alone, parked, was `lastFocused` nil after a quit, was it already in workspace 3, is there no main display?
- Proposed line: `#<i> refused sendFrontWindow <n>: <reason>`; reasons `no-main-display`, `no-target-display`, `no-front-window:<no-workspace|no-last-focused|member-gone|window-untracked|left-alone|not-shown>`, `same-workspace`, `no-workspace-numbered`. Public. Day file: yes. Volume: per refused hotkey (rare).
- Who logs: Engine from `Decision.refused`; `frontWindow` must return the refusal reason (a `FrontWindowRefusal` enum) to avoid a second pass, and the same enum is reused by -14.
- Priority: P1.

#### core-variants-seats-send-zone-11: `sendKeyboardWindowDuringShowAll` refusals and the show-all exit
- Where: Send.swift:68 (focused window untracked: HUD only), :69 (not `sendable` or not shown: silent), :70-72 (no workspace of that number), :73 (same workspace), :77 (`desk.view = .normal`: show all ends), :78-82 (reassert, focus pick, `activateKoko` fallback).
- Silent today: view change is not part of the Engine line (only `shown` is). The Engine line for a successful show-all send shows `shown` only if it changed, so the end of show all as a side effect of a send is invisible.
- Undiagnosable bug: "show all ended by itself after I sent a window" or "send during show all did nothing".
- Proposed line: `#<i> sendFrontWindow <n> in show all: <window <key> from workspace <a> to <b>; show all ended|refused <reason>>`; and an Engine diff `view <old> -> <new>` appended to the `processed` line whenever `desk.view` changed. Public. Day file yes. Volume: rare.
- Who logs: Engine; the view diff needs no core change; the reasons come from Decision.
- Priority: P1.

#### core-variants-seats-send-zone-12: `sendWindow` refusals (`koko send --window`)
- Where: Send.swift:94-96 (window untracked or left alone, unknown workspace, or window already in that workspace). `sendable` :103-108.
- Silent today. The CLI resolver pre-checks (CommandResolver.swift:288) but the check and the event are two steps: a window that closed in between, or a workspace deleted, is dropped by the core without a trace.
- Undiagnosable bug: "koko send --window 123 --workspace 4 returned ok and the window did not move".
- Proposed line: `#<i> refused sendWindow <key> to <ws>: <window-untracked|left-alone|unknown-workspace|same-workspace>`. Public. Day file yes. Volume: rare.
- Who logs: Engine from Decision. Priority: P1.

#### core-variants-seats-send-zone-13: `move` outcome (the send of one window to another workspace)
- Where: Send.swift:144 (`mainDisplay` or the window gone: returns `[]` and the member did NOT move), :150-154 (picks display: the one showing the target, else the window's own; seat gives a zone placement instead of free), :151 (frame mapped onto the display, clamped/centred by `frame(_:mappedOnto:)`), :162-166 (zone frame replaces the mapped frame; when `frame(of:)` returns nil the window keeps the free frame while the placement is a zone), :167-173 (target shown: restore, "moved to <display>" announce when display changes), :174 (`guard desk.view != .showingAll, isShown else { return seatLine }`: two silent no-ops: show all defers the park, or the window is already parked), :175-180 (park).
- Silent today: the Engine line has the event kind and `effects N` (1 to 3) but not which of: restore on display D, park, stays parked, deferred by show all; nor the placement kind; nor that the target's seat chose a zone.
- Undiagnosable bug: "I sent a window to workspace 3 and it is still on screen" (show all deferral, :174) or "it went to the wrong display" or "it landed in a zone, I expected free" (seat) or "it vanished" (parked, no restore). Today you cannot tell which branch ran.
- Proposed line: `#<i> move window <key> member <id> workspace <a> -> <b>: <restore display <key> | park display <key> | stays parked | deferred (show all) | not moved (no main display / window gone)>; placement <zone <z>|free>[ (seat)][ remapped]`. Public (frames never, `remapped` is a boolean). App/workspace names stay private (the HUD announces already carry them).
- Who logs: Engine from `Decision.moved(...)` returned by `move`. Day file yes `.default`. Volume: per send (rare).
- Priority: P1.

#### core-variants-seats-send-zone-14: `putFrontWindowInZone` / `putWindowInZone` refusals
- Where: Zone.swift:14 (no target display, or show all: `[]`), :15 (zone number past the layout, or none: HUD "No zone n"), :16 (`frontWindow` nil: same six reasons as -10), :34 (`zoneTarget` nil: show all, untracked or left-alone window, workspace shown on no display), :35 (no zone), Zone.swift:63-68 (`zone(_:on:)`: number < 1 or too large; the socket accepts any Int).
- Silent today: Engine line `putFrontWindowInZone 2 queued 1 effects 0`.
- Undiagnosable bug: "⌃⌥⌘F2 did nothing" or "koko zone --window 99 3 ok but no move": layout has 2 zones? Front window left alone? show all?
- Proposed line: `#<i> refused <kind>: <reason>` reasons `show-all`, `no-target-display`, `no-zone <n> (layout has <z>)`, `no-front-window:<reason>`, `window-untracked`, `left-alone`, `workspace-hidden`. Public. Day file yes. Volume: rare.
- Who logs: Engine from Decision. Priority: P1.

#### core-variants-seats-send-zone-15: `snap` silent fallbacks
- Where: Zone.swift:86 (`windows[key]?.binding` nil: returns `[]`; the arrangement's placement is NOT set either), :87 (`arrangements[currentConfiguration]?` nil: the placement is not stored but the window is still restored below), :91-97 (frame: `zoneFrame` for the accordion stack position, or the flat `zone.frame` when the zone is not in this layout or the display is not found), :98-99 (window becomes `.shown`, restore).
- Silent today. Case 2 is an invariant break: the window is moved on screen to the zone but no placement says so; the next switch or variant change puts it somewhere else. Case 3 loses the accordion stack position silently.
- Undiagnosable bug: "I snapped a window into the zone, it was there, after switching back it was at its old frame" (placement never stored because the arrangement for the current display configuration was missing).
- Proposed line: `#<i> snap window <key> member <id> to zone <z> on display <key> workspace <ws>: stack <p> of <n>; seat <set|kept|none>; placement stored <yes|NO:no-arrangement>; frame <accordion|flat (zone-not-in-layout|no-display)>`. Public. `.error` when `placement stored NO` or `binding missing` (invariants), `.default` for the normal line. Day file yes. Volume: per snap (rare, user action; but a drop in build mode can be per drop).
- Who logs: Engine from `Decision.snapped`. Priority: P1.

#### core-variants-seats-send-zone-16: `seat` / `unseat` (koko seat, koko unseat) refusals and no-ops
- Where: Seats.swift:22-24 (unknown workspace, bad variant index, variant with no layout in this configuration (`variantZones` returns `[]` for it, :46-49), `number` < 1 or past the zones), :25 (`?.seat` on a variant with no arrangement here: no-op), :34-36 (unknown workspace or variant), :37 (`?.unseat`: no arrangement here or app not seated: no-op).
- Silent today: both always return `[]` so the Engine line is `seatApp zone 2 variant 1 in 7 queued 1 effects 0` whether it seated the app or refused.
- Undiagnosable bug: "koko seat said ok and the app is not seated" (zone number past the layout in the CURRENT display configuration, e.g. the variant has zones only in the laptop-only configuration), or "unseat did nothing" because the app was never seated.
- Proposed line: `#<i> seat app in zone <z> (number <n>) variant <v> workspace <ws>: <seated|moved from zone <old>|already there>`, `#<i> unseat variant <v> workspace <ws>: <removed from zone <z>|not seated>`, `#<i> refused seatApp: <unknown-workspace|variant-out-of-range|no-layout-in-this-configuration|zone-number-out-of-range zones <z>>`. Bundle id private: `| <bundle id>`. Day file yes. Volume: rare.
- Who logs: Engine from Decision. Priority: P1.

#### core-variants-seats-send-zone-17: seat edits by snap, free drop and `reseat` (lost seats)
- Where: Seats.swift:7-12 (`seatApp`: arrangement missing for the current configuration: silent return; otherwise "leaves every other list, goes last in that zone's": the previous seat is removed), :59-78 (`reseat` after a free drop in build mode: app not seated -> return; another member of the app sits in a zone -> the seat moves to that member's zone, lowest member id; none -> the app is UNSEATED), Zone.swift:88-90 (`seatsApp` in `snap`), caller Pointer.swift:128.
- Silent today. A free drop of the app's last windowed zone member silently deletes the seat (`arrangement.unseat(app)` :75).
- Undiagnosable bug: "my Terminal seat disappeared" or "my seat jumped from zone 1 to zone 3". The seat is part of the variant memory and of `settings.variants`, so a lost seat is a lost setting.
- Proposed line: `#<i> seat of app changed in workspace <ws> variant <v>: zone <old|none> -> <new|none> (<snap|drop-free reseat|seat command>)`; bundle id private. Public: ids. Could also be an Engine diff of `seats` per workspace (before/after `arrangement.seats` key counts), which covers all three paths without touching the core; a Decision gives the cause.
- Who logs: Engine (diff for the fact, Decision for the cause). Day file yes `.default`. Volume: per seat change (rare).
- Priority: P1.

#### core-variants-seats-send-zone-18: `seatingWorkspace`: which workspace a new window is sent to by a seat (and why not)
- Where: Seats.swift:98-114: guards `desk.view == .normal`, `namePrompt == nil`, non-empty bundle id, not left alone, no app rule for the app (the rule decides); :103-107 the workspace shown where the window opened already seats the app -> nil; :108-113 the FIRST workspace (in `workspaces` order) that is shown on another display, seats the app, and has no member of the app; nil otherwise. Callers: +Observed.swift:407.
- Silent today: a new window opens on display A, joins A's workspace, and nothing says the seat rule was considered and why it did not apply. When it applies, the Engine line says nothing about the destination.
- Undiagnosable bug: "Slack opened on the wrong display / did not go to its seat on display 2". Reasons: build mode, name prompt, an app rule existed, the opened workspace already seats the app, the seat workspace already had a Slack window, the seat's workspace is hidden. Today it is a guess.
- Proposed line, `.default` when a seat sends it, `.debug` when considered and not applied: `#<i> new window <key> opened on display <d>: seat sent to workspace <ws> display <d2>` / `... joined workspace <ws>: no seat (<view-not-normal|name-prompt|no-bundle-id|left-alone|app-rule|opened-workspace-seats-app|no-seating-workspace>)`. Bundle id private.
- Who logs: Engine from Decision (the caller at Observed.swift:407 owns the call). Day file: sent yes, not-applied no. Volume: per new window, scan-driven (several per minute at most; keep not-applied at `.debug`).
- Priority: P1.

#### core-variants-seats-send-zone-19: `seatNewcomer` places without moving the window
- Where: Seats.swift:123-126 (no workspace on the display, member not found, no seat for the app, window untracked: `[]`), :127-133 (left alone, or window not shown, or the display does not lay out the seat's zone (`zones(on:)` lacks it): the placement becomes the zone but NO restore is returned), :134 (`snap`, see -15).
- Silent today. Branch :130 records a zone placement for a window that is not moved: it will jump at the next switch, with no trace of why.
- Undiagnosable bug: "a seated app's new window opened in the wrong place and later jumped into its zone".
- Proposed line: `#<i> newcomer window <key> member <id>: <snapped to zone <z> | placement zone <z>, not moved (<left-alone|not-shown|zone-not-on-display>) | no seat>`. Public. Day file yes only for the not-moved branch (`.default`); snapped and no-seat at `.debug`. Volume: per new window.
- Who logs: Engine from Decision. Priority: P1.

#### core-variants-seats-send-zone-21: `gatherable` / `gather` (Gather button, `koko variant --gather`)
- Where: Seats.swift:177-179 (show all, no workspace on the display, no arrangement or layout: empty), :181-183 (a seat's zone the display does not lay out is skipped), :184 (app already a member: skipped), :185-195 (candidate windows: only parked, not left alone, in a HIDDEN workspace, not already picked; the lowest window key wins; none -> app skipped), :208 (empty -> `[]`), :214 (`guard let source ... else { continue }`: a missing source skips `moveMember` but the second loop STILL snaps that window, :220-223: a snap for a member that is not in the workspace), :221 (zone not in `targets`: the member is moved and placed in the zone but NOT snapped: the window stays parked).
- Silent today: "Gather brought 2 of my 3 seated apps": no record of the third (already present? none hidden? left alone? only in the workspace another display shows, which gather never touches?).
- Undiagnosable bug as above, and "gather moved the window but it stayed parked" (:221).
- Proposed line: `#<i> gather into workspace <ws> display <d>: took <n> [window <key> member <id> from workspace <src> to zone <z>] skipped <m> [<zone>:<present|no-hidden-parked-window|left-alone|zone-not-on-display>]`; `.error` for `source missing` and `zone missing, window left parked`. Bundle ids private (`| <apps>`). Public ids otherwise.
- Who logs: Engine from `Decision.gathered`. Day file yes `.default`. Volume: per gather click (rare).
- Priority: P1.

### P2

#### core-variants-seats-send-zone-05: active variant, variant count and desk view are not in the Engine line
- Where: Variants.swift:83-84 (`activeVariant` set), :123-124 (`deleteVariant` sets 0, or shifts it :254), :234-235 (`addVariant` appends and activates the copy), :243 (rename), Send.swift:77 (`desk.view = .normal`).
- Silent today: `addVariant`, `renameVariant`, `deleteVariant`, `createVariant`, `nameVariant`, `removeVariant` return `[]` or restores only, and none of `activeVariant`, `variants.count`, names changes show up in `processed`.
- Undiagnosable bug: "which variant was active when the windows went wrong?" Nothing in 30 days of day files says what variant a workspace was on.
- Proposed line (diff, no core change): after the `processed` line, when anything changed: `#<i> variants workspace <n>: count <a> -> <b>, active <x> -> <y>`; `#<i> view <old> -> <new>`. Public. Names private only if a rename: `| <old> -> <new>`.
- Who logs: Engine, comparing `before.workspaces[i].variants.count/activeVariant` and `before.desk.view` with `state`; `Engine.process` already holds both. Day file yes `.default`. Volume: per variant/view change (rare).
- Priority: P2.

#### core-variants-seats-send-zone-09: `variantDefinitions` write side (settings.variants)
- Where: VariantDefinitions.swift:13-14 (workspaces with no number skipped by design; numbers above 9 are written but never read back at :63: a workspace 10+ keeps its variants only in runtime state), :16-20 (a variant with no arrangement in the current configuration is written as zero zones, zero seats: on read-back that matches `nil != []` and takes the destructive branch of -07 for every configuration).
- Silent today: Engine+Variants.swift:11-17 rewrites `settings.variants` whenever the definitions change, with no line saying so.
- Undiagnosable bug: "my variant's zones changed after I plugged in a monitor": the definition written for the new configuration reflected the old arrangement set.
- Proposed line, by the Engine at the call site Engine+Variants.swift:16: `#<i> settings.variants rewritten: workspaces <list of numbers changed>, <count> variants` plus once at launch `variantDefinitions skipped workspace <id>: <unnumbered|number-above-9>` at `.debug`. Public. Day file: the rewrite yes at `.default`.
- Volume: per change to a variant name or zone (every divider drag; coalesce to the event, not per frame; `.default` once per event that changed it).
- Priority: P2.

#### core-variants-seats-send-zone-20: `seatNewcomerAway` drops a window that a seat picked
- Where: Seats.swift:149-151 (`shownOn` or `display` nil: returns `[]` before `joinWorkspace`; the caller +Observed.swift:408-410 has already `continue`d, so the newcomer joins NO workspace this scan).
- Silent today. Cannot happen while `seatingWorkspace` guarantees a shown workspace, but it is an unguarded invariant on a path that moves windows between displays, and a failure leaves an untracked window.
- Proposed line: `#<i> seat newcomer dropped: workspace <ws> shown nowhere` at `.error`.
- Who logs: Engine from Decision. Day file yes. Volume: never in normal operation.
- Priority: P2.

#### core-variants-seats-send-zone-22: `switchTo(number:)` and `switchToOwnDisplay(number:)` refusal by number
- Where: Send.swift:6-8, :17-19 (`noWorkspace(number)`: only a HUD "No workspace n").
- Silent today in the day file: `#7 switchToNumber 5 queued 1 shown [...] -> [...] effects 1` where the only difference from a success is that `shown` is equal before and after and the HUD private text carries the reason.
- Undiagnosable bug: "the pill / ⌃⌥⌘5 did nothing" (no workspace numbered 5 after a renumber).
- Proposed line: `#<i> refused <kind>: no-workspace-numbered <n>`. Public. Day file yes. Volume: rare.
- Who logs: Engine from Decision (or: promote the numeric part of the HUD text into the public part of LiveHUD.swift:53 for announces that carry only a number, but a Decision is cleaner).
- Priority: P2.

#### core-variants-seats-send-zone-23: `focusShownMember` choice and the `activateKoko` fallback
- Where: Send.swift:205-222 (picks the first preferred member that is shown and not left alone, else the lowest window key, else nothing; mutates `lastFocused` and `focusHistory`), :49-50 and :82 (no shown member left: koko is activated instead). Caller Zone.swift:21.
- Silent today. This decides which window gets the keyboard after a send or a snap.
- Undiagnosable bug: "after sending a window the keyboard went to the wrong window / to koko".
- Proposed line, `.debug`: `#<i> focus after <kind>: member <id> window <key> (<preferred|lowest-key>)` / `... none shown: activateKoko`. Public. Day file no (`.debug`), except `activateKoko` at `.default` since it takes the keyboard from the user's app.
- Who logs: Engine from Decision, or from the `.focus` effect that follows (a platform effect log, outside the slice). Volume: per send/snap (rare), `.debug`.
- Priority: P2.

#### core-variants-seats-send-zone-24: variant add / rename / delete outcomes
- Where: Variants.swift:231-236 (new variant: copy of EVERY configuration's arrangement, becomes active, no window moves), :243, :251-258 (delete: the active variant moves to 0 and `activateVariant` maps its members from the deleted arrangement; deleting a lower one shifts `activeVariant` down by one).
- Silent today: success lines identical to refusals (-02).
- Undiagnosable bug: "which variant is active after I deleted one"; "variant count 9, add refused".
- Proposed line: `#<i> variant added index <k> of <count> workspace <ws>` / `variant renamed index <k>` / `variant deleted index <k>: active <a> -> <b>, mapped from deleted arrangement <yes|no>`. Names private. Covered together with -05's diff; use the Decision only for `mapped from deleted`.
- Day file yes. Volume: rare. Priority: P2.

### P3

#### core-variants-seats-send-zone-25: stale seats are ignored without notice
- Where: Seats.swift:82-85 (`seatedZone` finds only a zone that is in the layout: a seat list for a zone id no longer in the layout is ignored, never cleaned; also :64 and :48 use layout membership).
- Silent today. A seat whose zone vanished after a template change is dead data that still counts in `seats.values.contains` (:62) and in `variantDefinitions` seats.
- Proposed line, `.debug`: `seats stale workspace <ws> variant <v>: zone <z> not in layout, apps <n>` once per template/variant change. Public. Day file no. Volume: rare.
- Priority: P3.

#### core-variants-seats-send-zone-26: `isVariant(_:named:ofWorkspace:shownOn:)` false
- Where: Variants.swift:218-225. A pure query for the panel's delete alert. False means the delete was not sent because the variant moved or was renamed while the alert was open.
- Proposed line at the platform caller (the panel / Engine+Variants delete path, not in the slice): `delete variant <index> not sent: variant changed while the alert was open` at `.default`. Public. Day file yes. Volume: rare.
- Priority: P3.

#### core-variants-seats-send-zone-27: `frame(_:mappedOnto:)` remaps in `move` and activation
- Where: Send.swift:151, Variants.swift:94 (via `frame(of:)`): a frame centred on another display is mapped proportionally; a centre in a menu bar is recentred; the result is lifted below the bar. Silent clamping.
- Undiagnosable bug: "the window landed at a different size after moving to another display".
- Proposed line, `.debug`, boolean only (frames are private): `remapped window <key> display <a> -> <b>`; frame numbers private if ever needed. Day file no. Volume: per restore.
- Priority: P3.

#### core-variants-seats-send-zone-28: Variant.swift and Placement.swift
- Where: Variant.swift:5-12, Placement.swift:2-9. Plain synthesized `Codable` structs/enums: no defaults, no clamping, no migration, no try?. A decode failure of any `Variant` or `Placement` fails the entire enclosing runtime state file; that path (loader, fallback to a fresh state) belongs to the runtime-state slice. `Placement.zone`'s `display` documents a fallback ("the main display when a display change carries the zone into a configuration without that one"): that decision is made in the display-change code, outside this slice, and is silent too.
- Proposed line: none in these files. Flag to the runtime-state and displays auditors: log the decode error code path and the carried-zone fallback.
- Priority: P3.

## 4. Cross-cutting notes for the lead

1. The pattern in this slice is almost entirely refusal-by-`return []`. One mechanism covers most: a `Decision`/`Refusal` out-parameter on `WorkspaceState.handle`, exactly like the existing `acceptedFreePlacement: &placed` (Engine.swift:419). The core appends small Sendable enum values (reason slug + ids), no strings, no os import; the Engine formats them in `EventLogLine` (public ids, slugs) and writes them next to the `processed` line with the same `#index`. Do not put the trace into `WorkspaceState` itself: `before`/`state` equality (bumpRevisionIfChanged, Engine.swift:407) would then see a change.
2. Cheap wins with no core change, all from `before` vs `state` in `Engine.process`: `desk.view` old -> new; per workspace `activeVariant`, `variants.count`, seat counts; windows whose owning workspace changed (`window <key> workspace a -> b`); the effect kinds list (`effects restore 2 park 1 announce 1` instead of `effects 4`). The effect-kind list alone would answer most of -03 and -13 partially, and it is a one-line change in `EventLogLine.processed`. Add the refusal Decisions for what the diff cannot see.
3. `frontWindow(on:)` (Send.swift:189) and `zoneTarget(of:)`/`sendable` return nil for six or four different reasons; return a reason enum instead of nil and reuse it for send, zone, snap and ⌃⌥⌘C. That one change gives -10, -11, -12 and -14 their reasons.
4. `adoptVariantDefinitions` is the settings-load path: it needs its own category line (`settings` or keep `events`) at `.default` or above so the day file shows lost settings. It returns data already; add `[AdoptNote]` next to `[WorkspaceID: Arrangement?]` (`@discardableResult` means firstLaunch ignores it today, +Handle.swift:308).
5. HUD announcements are the only refusal text the core produces and the day file drops them (LiveHUD.swift:53). For announces that carry only a number ("No workspace 7", "No zone 4") a public numeric part is safe; names ("<bundle> went to zone ...") stay private.
6. Level suggestions: refusals and decisions `.default` (they persist, they are rare); invariant breaks (snap without arrangement, gather source missing, seat newcomer dropped, zone not snapped) `.error`; per-member mapping and focus choice `.debug`. Nothing here is per-frame or per-mouse-move except the seat-edit on a free drop (-17), which is per mouse-up, not per move.
7. Spec cost: e2e/src/oracles/events.ts parses `events` lines. New lines should use a distinct prefix after `#<i>` (e.g. `#<i> refused ...`, `#<i> move ...`) and leave the `processed` line format untouched, so the oracle keeps working; only the appended diff fields (view/variant) change an existing line, so prefer separate lines for those as well.
