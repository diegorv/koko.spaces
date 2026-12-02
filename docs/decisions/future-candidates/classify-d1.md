# Classification, group d1: MVP 03 several displays (Issues 01, 02 and spec items with no Issue)

This classification records the November 20, 2026 review of MVP 03 against the implementation at [`5e6579f7`](https://github.com/diegorv/koko.spaces/commit/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f). “Today,” the hardware checks and the recommendations below refer to that review.

The review covers archived Issues [01](../../../.scratch/archived/mvp-03-several-displays/issues/01-second-display-windows-become-members.md) and [02](../../../.scratch/archived/mvp-03-several-displays/issues/02-parking-corner-clear-of-neighbours.md), plus requirements in the [MVP 03 spec](../../../.scratch/archived/mvp-03-several-displays/spec.md) without an Issue.

Context that weighs on every unit below:

- **How often a second display is in use.** The MVP 03 problem statement says the owner "often" works with the MacBook plus one or two external monitors. Owner answer E1 says every arrangement is in use "including occasional": one display only; external to the right reaching below main's bottom; external to the right, bottom-aligned or higher; external below, left or above. The only recorded hand check with an external display ran in clamshell mode with one external display ([bar-bridge.md, Multiple displays](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#multiple-displays)), and that is a single-display setup, which MVP 01 handles fully. No hand check with two displays at once is recorded anywhere ([displays.md, Multiple displays](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#multiple-displays)). So it is not settled whether "laptop lid open plus an external display" is a daily setup or an occasional one. That answer decides whether Issue 01 is Tier 1 or Tier 3. **Ask the owner first.**
- **Today a second display is a "shared, always-visible" display.** Windows there are left alone and stay visible in every workspace ([displays.md, Windows on another display are left alone](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#windows-on-another-display-are-left-alone)). Some people want exactly that (a reference or chat monitor). The plan assumes the owner wants the opposite. Nothing in the files records the owner saying so after living with MVP 01.
- **MVP 02 builds a bridge that Issue 01 tears down.** mvp-02-apps-come-back #06 (E15: a window moved to another display becomes a missing member) and #15 (keep such members out of the HUD and relaunch) exist only because MVP 01 manages the main display alone. Issue 01 removes or narrows them (spec note B10). If Issue 01 is likely to be built soon, those two MVP 02 Issues are throwaway work. If it is not, they are the permanent behavior.

---

### mvp-03-several-displays / 01-second-display-windows-become-members.md: Windows on every display become members

Class: bundled
- core part (windows on any display are members; a switch restores and parks on every display in one batch; a member moved to another display stays in its workspace): `discuss`
- part "zones on every display while dragging, drop snaps to that display's layout": `discuss`, only after the core part, and it can ship later
- part "seeding: new display gets Halves, matched displays keep their layout, members on removed displays map onto main": `already covered` for the most part. Today frames and free placements already map proportionally onto the main display, and a new configuration is seeded from the last one. Only "a new display gets Halves" is new, and that is a one-line default.
- part "bar top inset only on displays that show the bar": `corner case`

Reviewer: seeding part `already covered` → `discuss` (part of the core, it cannot be split off), because "covered" holds only for one managed display. On every display change `adoptDisplays` sets every tracked window's display to the main display and maps every shown and last shown frame onto the main display's visible frame ([`WorkspaceState+DisplayChange.swift:28-62`](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift#L28-L62); [displays.md, Frames follow the new main display](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#frames-follow-the-new-main-display)). Seeding copies only the old main display's zone layout ([A configuration seen for the first time…](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#a-configuration-seen-for-the-first-time-is-seeded-from-the-one-just-left)), and zone frames always resolve on the main display whatever display the placement names ([`WorkspaceState+Switch.swift:148-153`](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/Sources/KokoCore/Workspace/WorkspaceState+Switch.swift#L148-L153)). Once windows on the second display are members, plugging in a third display or closing the lid would pull them onto the main display. So Issue 01 needs per-display frame mapping, per-display seeding and a per-display re-assert. That is real work inside the core part, not a one-line Halves default. It also contradicts today's lid-closed rule: an external display that is already known and becomes main would keep its own layout under "matched displays keep theirs", whereas today the old main display's layout is copied onto it (see C7).

Reviewer note (inset): this stays a corner case only under the cheap version (a), because the inset never moves free placements. With zones on the second display (full Issue 01), every zoned window on a display without the bar has a 54 pt gap at the top, every day. The owner already chose "only where the bar shows" (spec, Implementation Decisions), so alternative (b) should ride along with the zones part.

What the user gets: one switch changes the whole desk, the external monitor included, instead of leaving its windows visible in every workspace. Dragging a window to the other monitor keeps it in its workspace instead of dropping it out.

Today (as-built): windows centred on another display never join and stay visible in every workspace ([displays.md, Windows on another display are left alone](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#windows-on-another-display-are-left-alone)). Moving a member there removes it from every workspace ([displays.md, Moving a window to another display takes it out of its workspace](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#moving-a-window-to-another-display-takes-it-out-of-its-workspace)). Zones show only on the main display ([displays.md, Zones show only on the main display](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#zones-show-only-on-the-main-display)). On a display change, frames are mapped onto the new main display and new configurations are seeded silently ([displays.md, Frames follow the new main display](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#frames-follow-the-new-main-display), [A configuration seen for the first time is seeded](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#a-configuration-seen-for-the-first-time-is-seeded-from-the-one-just-left)). The inset applies to every display ([bar-bridge.md, The top inset](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/bar-bridge.md#the-top-inset)).

Cost signals:
- Removes a core invariant (invariant 8, "every tracked window on the main display"). The spec lists these silent single-display assumptions: zone frames always use the main display's visible frame; the park point and every "is it on screen" check use the main display.
- Replaces tests that pin the old rule (ObservedTests "leaves", DropTests other-display drop, ZoneOverlayModelTests, InvariantTests, RandomSequenceTests `leaves > 0`). The spec requires owner approval for that (note B10).
- Has to unwind MVP 02 #06 and #15 (E15 rule) and hardening #04's "left for another display" list.
- Has to make the hardening park-point rule (#01, #03) per display (note A10). Without that, a stale-frame defect comes back.
- The spec itself calls it large and proposes a three-way split (B9).
- Engine tests are single-display today. The behavior has never been hand-checked with two displays, so it carries real platform uncertainty (macOS moving windows late on plug or wake is an open point).

Why this class: if a lid-open laptop plus an external display is daily use, this is the single change that makes koko cover "the whole desk", which is the product's core promise. That makes it everyday and worth discussing. The cost is high, though: it touches the most invariants and tests of any MVP 03 item. The per-display bar inset is a cosmetic 54 pt band lost on a display without the bar, and it is visible and harmless. The seeding work is mostly already there (see the Reviewer line above: it is not).

Simpler alternative:
- (a) Cheapest: members on any display with free placements only, parking at the main display's corner, and no zones on the second display yet. That defers the drag-zones part and Issue 03.
  - Reviewer note: (a) still has to make the display-change mapping and re-assert per display (see the Reviewer line above). Without that, the first plug, unplug or lid change moves every second-display member onto the main display. That is the main cost of (a), and it carries the untested platform risk.
- (b) For the inset: apply `barTopInset` to the main display only, or add one `defaults` key listing the display ids that get it, the same mechanism as the inset itself. No detection.
- (c) If the owner actually likes the "always visible" second monitor, keep today's behavior and drop the Issue.

Depends on: the owner's answer on daily use; MVP 01 gate (done); hardening #01–#04; in practice Issue 02 too. Without per-display parking, second-display windows park at the main display's corner, which works but carries the visible-spill defect of Issue 02.

---

### mvp-03-several-displays / 02-parking-corner-clear-of-neighbours.md: Parking corner clear of neighbour displays

Class: bundled
- core part (pure corner function, AeroSpace's probe rule, picks bottom-right or bottom-left so parked windows do not spill onto a neighbour): `discuss`
- part "re-park a parked window whose display disappears, remap its last shown frame": `already covered`. On every display change, the desk re-assert already parks every non-active window at the new main display's park point and remaps last shown frames proportionally ([displays.md, After a display change](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#after-a-display-change-every-window-keeps-its-workspace-and-the-desk-is-put-back), [Frames follow the new main display](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#frames-follow-the-new-main-display)). It only becomes a new case once Issue 01 parks windows on other displays, and then the same re-assert handles it.

Reviewer note: `already covered` is right for today, where every parked window is on the main display. "Then the same re-assert handles it" holds only after Issue 01 makes the re-assert per display: today it parks every non-active window at the main display's park point. That is Issue 01 work, not something covered already.

What the user gets: parked windows never show as slivers or whole windows on the external monitor. Owner answer E1 confirms two arrangements in use where this happens today: an external display to the right reaching below the MacBook's bottom, and an external display below. Both are listed in the spec as shown-today cases.

Today (as-built): parking always uses the bottom-right of the main display. A display to the right reaching below, diagonally bottom-right, or below and reaching past the right edge shows parked windows. koko does not re-park them there, so there is no loop. A drag of one is not fought ([displays.md, Parked windows can show on a display to the right or below](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#parked-windows-can-show-on-a-display-to-the-right-or-below), [parking-and-rescue.md, Multiple displays](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/parking-and-rescue.md#multiple-displays)). The hardening Issue 05 external-display checks were never run, so the owner may not have seen how visible this is on his desk.

Cost signals:
- One pure function, replacing `ParkingGeometry`'s fixed answer, plus table tests over the E1 arrangements. Low cost.
- Bottom-left parking subtracts the window width. That is a new position class for macOS to accept. Hardening already found macOS refusing parked y by 27–51 pt, so the real result needs a hand check (AeroSpace does it, which lowers the risk).
- The "parked window recognized at its recorded park point / centred off main" logic must still hold for bottom-left.
- Residual (B12): with an external display below and wider than the MacBook, both bottom corners touch it, so the rule cannot win there. Release gate 1 may fail by design.
- Recompute on display change comes for free, because the re-assert already runs then.

Why this class: unlike Issue 01, this fixes a visible defect in arrangements the owner says he uses, and it is valuable even under MVP 01's main-display-only rule. It does not need Issue 01: the corner of the main display alone already decides where today's parked windows go. The cost is small and well-bounded (a pure function with table tests). It is the cheapest everyday win in MVP 03.

Reviewer note: the class holds, and the code confirms that a main-display-only version is cheap. `ParkingGeometry.corner(for:among:)` already receives every display's frame and is called from `parkPosition(of:on:)`, so only its body and the `ParkingCorner` / `parkPoint` switch change. "Everyday" is inferred, not observed: the owner has not hand-checked parking with an external display (hardening #05 criteria 2 and 3 not run, release gate item 5 has no notes). Run those checks before ranking it Tier 1.

Simpler alternative:
- A `defaults` key `parkCorner` (bottom-right or bottom-left) like `barTopInset`. It is wrong when the arrangement changes, and E1 says several are in use.
- A two-probe rule: bottom-right unless a display intersects the parked area there, then bottom-left. That is barely simpler than the six-probe rule, so take AeroSpace's rule.
- Either way, ship it main-display-only first, ahead of Issue 01.

Depends on: none for the main-display version; Issue 01 for "every display".

---

## Spec items with no Issue

Mapping of the spec's user stories to Issues: story 1 → 01; story 2 → 03 (+01 seeding); story 3 → 01; story 4 → 02; stories 5, 6, 7, 8 → 04. Every numbered story has an Issue. The items below are requirements in the spec's Implementation Decisions, Testing Decisions, Release gate and Further Notes that no Issue's acceptance criteria carry.

### mvp-03-several-displays / spec Testing Decisions: random-sequence generator gains second-display windows, cross-display drags, plug and unplug sequences

Class: bundled
- plug and unplug sequences: `already covered`. RandomSequenceTests already move between six setups, identical monitors and relaunch included ([displays.md, Multiple displays](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#multiple-displays)).
- second-display windows and cross-display drags: belongs inside Issue 01. It has the same class as Issue 01's core part (`discuss`), and is not a unit of its own.

What the user gets: nothing visible. It guards the invariants once windows live on several displays.
Today (as-built): random sequences mix one to three displays and check invariants, including "every tracked window on the main display".
Cost signals: generator changes plus new invariants. Moderate, and only meaningful with Issue 01.
Why this class: the plug/unplug half exists. The other half has value only as Issue 01's safety net, so it should be an acceptance line of Issue 01 (or 01b), not separate work.
Simpler alternative: add one acceptance line to Issue 01.
Depends on: Issue 01.

### mvp-03-several-displays / spec Release gate: four hand checks on real displays

Class: `discuss` (as a scoping question, not as code)
What the user gets: confidence that docking and undocking are safe on the real desk.
Today (as-built): no multi-display hand check is recorded. MVP 01 gate items 5 and 14 have no per-item notes, and hardening #05's external-display checks are still `ready-for-human` ([displays.md, Multiple displays](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#multiple-displays)).
Cost signals:
- Owner time with real hardware.
- Gate 3 (two identical monitors) needs two identical monitors on the desk. The files do not say the owner has them; if he does not, the gate cannot be run.
- Gate 1 may fail by design (B12).
Why this class: the gate should shrink to what the owner's desk can test. Before any MVP 03 code, running hardening #05's pending external-display checks would also show how bad the parking spill really is today, which is the evidence Issue 02's priority rests on.
Simpler alternative: run hardening #05 criteria 2 and 3 now; drop gate 3 unless the owner owns identical monitors.
Depends on: none.

### mvp-03-several-displays / spec note A10: park-point rule and report use the window's own display and corner

Class: `discuss` (only as part of Issue 01, and the reason Issue 01 cannot ship without it)
What the user gets: a window being restored on the second display is not dropped or given a stale frame.
Today (as-built): the "shown window still at its own park point keeps its workspace" rule uses the main display's park point ([parking-and-rescue.md, A restored window still at its park point stays in its workspace](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/parking-and-rescue.md#a-restored-window-still-at-its-park-point-stays-in-its-workspace)).
Cost signals: touches hardening #01/#03 logic, already parameterized by display (B9 says `parkPosition(of:on:)` already takes a display).
Why this class: this is not a separate feature. It is a correctness condition of Issue 01 that no Issue lists, and it should become an acceptance line there (it fits B9's "01a").
Simpler alternative: none. It comes with Issue 01.
Depends on: Issue 01, Issue 02 (for the corner).

### mvp-03-several-displays / spec note B10: remove the E15 "moved to another display becomes missing" rule and hardening #04's "left for another display" list

Class: `discuss` (as a sequencing decision now, not as MVP 03 code)
What the user gets: nothing new. It is the cleanup once Issue 01 lands.
Today (as-built): moving a member to another display drops it from every workspace. MVP 02 #06 and #15 plan to turn that into a missing member.
Cost signals: unwinding MVP 02 code plus test replacement with owner approval.
Why this class: the real decision is upstream. If Issue 01 is likely, building MVP 02 #06/#15 first means writing machinery to throw away. If Issue 01 is far off or dropped, #06/#15 is the lasting behavior. The owner should decide this before running MVP 02.
Simpler alternative: postpone MVP 02 #06/#15 until the Issue 01 decision; the lost member is a visible, recoverable glitch (drag it back and it rejoins as a newcomer).
Depends on: the Issue 01 decision.

Reviewer note: the owner has already ordered MVP 02, with the E15 rule as its own Issue, ahead of the D1 slice, the CLI and then MVP 03 (roadmap owner-decisions, "Resulting order"; answers E15 and 6a). The owner kept B10 as a note for this triage, so the question is fair, but "postpone #06/#15" reopens a decision the owner already made, and it should be framed that way. "Drag it back and it rejoins as a newcomer" is accurate: it rejoins the active workspace with a free placement ([displays.md, Moving a window onto the main display…](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#moving-a-window-onto-the-main-display-adds-it-to-the-active-workspace), untested). It may not be the workspace the window came from.

### mvp-03-several-displays / spec note C6: placements on a removed display kept for when it returns, with a fallback rule meanwhile

Class: `corner case`
What the user gets: unplug, work, replug, and second-display windows go back to the second display.
Today (as-built): mostly provided by per-configuration arrangements. Replugging returns to the stored arrangement of that configuration unchanged ([displays.md, Coming back to a configuration seen before](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#coming-back-to-a-configuration-seen-before)). The open question is only what those members do in the smaller configuration, and the mapping onto the main display already answers it.
Cost signals: a fallback rule plus the interplay with missing members' placements.
Why this class: per-configuration arrangements already do the main job. What remains is a fallback for an unusual state.
Simpler alternative: keep the existing mapping onto the main display.
Depends on: Issue 01.

### mvp-03-several-displays / spec note C7: a new main display that matches no id gets Halves or the old main's layout

Class: `already covered`
What the user gets: a sensible zone layout on a never-seen main display (lid closed on a new monitor).
Today (as-built): the old main display's zone layout is copied onto the new main display ([displays.md, A configuration seen for the first time is seeded](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/displays.md#a-configuration-seen-for-the-first-time-is-seeded-from-the-one-just-left)). The spec's "Halves" line conflicts with this.
Cost signals: none if today's rule is kept.
Why this class: today's rule is the more useful one (it keeps the user's layout) and it works. The Issue 01 seeding text should say "new non-main displays get Halves" and leave main as is.
Simpler alternative: keep as is.
Depends on: none.

Reviewer note: this is accurate for a main display that matches no id. The more common lid-closed case is a known external display becoming main, and that one is not covered once Issue 01 gives the external display its own layout. Today's rule would overwrite that layout with the laptop's, which conflicts with Issue 01's "matched displays keep their zone layouts". That case belongs to Issue 01's seeding work (see the Reviewer line there).

---

## Group summary

| Class | Units |
|---|---|
| `discuss` | Issue 01 core, per-display seeding and display-change mapping included (and its drag-zones part, later), Issue 02 core, release-gate scoping, A10 (inside 01), B10 (sequencing decision) |
| `corner case` | Issue 01 per-display bar inset, C6 |
| `too complex` | none (Issue 01 is the closest, but the cheap version (a) is proportionate) |
| `already covered` | Issue 02 re-park on disappeared display (today's single-display case), random-test plug/unplug half, C7 (unmatched new main display only) |

Reviewer: Issue 01 seeding moved from `already covered` to the core part (`discuss`), because today's display-change code maps every window onto the main display.

Discuss first:
1. **Issue 02 core, main-display-only.** A small pure function fixes a visible defect in two arrangements the owner reports using. It does not need Issue 01. Run hardening #05's external-display checks first to confirm how visible the spill is.
2. **Ask the owner how often a lid-open laptop plus an external display is real daily use.** That decides whether Issue 01 is next-MVP or "only if a need shows up", and whether MVP 02 #06/#15 (E15) are worth building at all.
3. **If the answer is "daily": Issue 01 in its cheap form.** Members on every display with free placements, A10 included, and zones on the second display later.
