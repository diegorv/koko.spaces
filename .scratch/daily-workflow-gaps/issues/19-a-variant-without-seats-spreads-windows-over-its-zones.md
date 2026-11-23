# 19: A variant without seats spreads windows over its zones

**What to build:** Found in the hand test on the owner's Mac (2026-11-23, `.scratch/aeroespace-fork/hand-test.md`, test 3 and finding 3). On workspace 3 on the MacBook (1470 pt), KokoBrain and Claude came from "stacked" (one Full zone, accordion) into "thirds by hand" (three 1/3 zones, no seats, added by hand in `settings.json`). The hand test: "both windows land in the first third (490 pt) and overflow: KokoBrain 800 pt wide, Claude 600 pt. Back in Variant 1, both pile up in zone 5." Zone 5 is the id of Variant 1's first zone, the 60 zone (Variant 1 is 60 / 40 on workspace 3, Issue 01's 2026-11-23 regression; KokoBrain is seated there, and Claude's seat in zone 6 was written only later, by test 5).

The cause is step 3 of a variant change. A window the incoming variant does not remember and does not seat goes to the incoming zone that overlaps its old zone most (Issue 01). A zone that covers the whole display overlaps every third equally, and a tie picks the first zone (Issue 11). Nothing checks whether that zone already holds a window.

With this Issue, step 3 picks among the zones that are still empty. A window the incoming variant neither remembers nor seats goes to the empty zone that overlaps its old zone most. On a tie, or when no empty zone overlaps it, that is the first empty zone in layout order. A zone is not empty when the incoming variant already places a window there (by memory, by seat, or earlier in this step) or seats an app there. When every zone is taken, the window goes to the zone that overlaps its old zone most, as today. The windows are placed oldest first (member id order), after every remembered and seated window. A free window still stays free. Memory and seats still come first, so a round trip still puts each window back where it was (Issue 01). The new place becomes the variant's memory, as every placement does. It records no seat. Template choice in build mode does not change.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Variants.swift, Tests/KokoCoreTests/VariantTests.swift, Tests/KokoCoreTests/VariantDefinitionsTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift (only if the `spreads` counter needs a higher `.cycleVariant` weight), docs/spec/build-mode-and-templates.md, docs/spec/persistence-and-recovery.md, GLOSSARY.md

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Line numbers are from main at 3223f9c (Issue 16 done). Find the code by the names given if they moved.
- Issue 16 changed `WorkspaceState+Observed.swift`, not the variant change. Issues 17 and 18 also edit `RandomSequenceTests.swift`, `RandomEvents.swift` and `GLOSSARY.md`, and 18 edits `docs/spec/build-mode-and-templates.md`: not blocked by them, but do not run them in parallel with this one.

What happens today (KokoCore):
- Every variant change goes through `activateVariant(_:ofWorkspaceAt:outgoing:gathers:)` (`Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:32-90`). Its callers are `cycleVariant` (⌃⌥⌘L, `:96-103`), `chooseVariant` (the panel, `:110-113`), `deleteVariant` of the active variant (`:153-165`, with the deleted arrangement as `outgoing` at `:164`) and the relaunch's return to the first variant (`WorkspaceState+Relaunch.swift:96`, with `gathers: false`). The event switch is `WorkspaceState+Handle.swift:107-118`.
- The loop at `WorkspaceState+Variants.swift:41` visits only members with `incoming.placements[id] == nil`. A member with a remembered place keeps it. That is the memory, Issue 01's round-trip guarantee.
- For each other member, in one pass:
  - Seat (`:42-49`): the first zone whose `seats` list holds the member's app.
  - Mapping (`:50-61`): an outgoing `.zone` goes to `incoming.zoneLayout?.zone(overlappingMost: from.rect)` on the outgoing placement's display. An outgoing `.free` placement is copied.
  - Fallback (`:62-68`): a free placement at the window's shown frame, else its last shown frame.
- The loop walks `members`, a `[MemberID: Member]` dictionary (`Workspace.swift:14`), so its order is not fixed. Today that does not matter, because each member is mapped on its own.
- `ZoneLayout.zone(overlappingMost:)` (`Sources/KokoCore/Zones/ZoneLayout.swift:24-33`) keeps the first zone unless a later one overlaps more by more than `tieTolerance` (1e-9, `:39`, Issue 11). Mapping reads only the zone's `rect`, so an accordion mark plays no part.
- `:70` writes `incoming` back into the target variant. So the pile becomes that variant's memory on the first visit, and every later visit takes the memory branch.
- The restores (`:76-87`) use `frame(of:window:in:on:)` (`WorkspaceState+Switch.swift:256-266`) and `zoneFrame` (`WorkspaceState+Accordion.swift:42-50`). A zone without an accordion mark gives every window in it the same full-zone frame. That is the overlap seen on the Mac.
- The gather (`:88-89`, `gatherSeatedApps` at `WorkspaceState+Seats.swift:81`) runs after the restores. It snaps a seated app's window from a hidden workspace into its seated zone. This is why a zone that seats an app counts as taken below.

Why Variant 1 piled again (not confirmed): Claude had no seat in Variant 1 at test 3, since a seat wins over the mapping and Claude did not go to zone 6. Before test 2 Claude had left workspace 3, and a member that leaves a workspace loses its places there in every variant (`Workspace.forgetPlacements`, `Workspace.swift:56-62`, called by `moveMember` at `WorkspaceState+Membership.swift:49`). The gather of test 2 brought it back with a place in the active variant's arrangement only (`:53-54`). So Claude most likely had no memory in Variant 1. It was mapped from thirds zone 1, which overlaps the 60 zone most, where KokoBrain sits by its seat. The other possible path is that Claude already remembered the 60 zone in Variant 1; then this Issue does not change that return. The owner's `state.json` from that session would tell. It was not read.

The change (KokoCore only):
- Only the mapping step of `activateVariant` changes. `ZoneLayout.zone(overlappingMost:)` does not change. `chooseTemplate` and `Arrangement.replaceZones` (`Sources/KokoCore/Workspace/Arrangement.swift:38-59`, overlap calls at `:47` and `:54`) keep the overlap rule, as `docs/spec/build-mode-and-templates.md:125` and Issue 11's hand check accepted.
- Split the loop at `:41-69` into two passes:
  1. Every member `incoming` does not place and whose app it seats gets that seat's zone (today's `:42-49`).
  2. Every member still unplaced, in ascending member id, takes the mapping and the fallback. For an outgoing `.zone`, the target is the zone that overlaps `from.rect` most among the incoming zones not taken yet, the first on a tie. With every zone taken, it is `zone(overlappingMost:)` over all zones, as today. An outgoing `.free` placement and the free fallback do not change.
- A zone is taken when some member's placement in `incoming` is `.zone(id: zone, _)` on any display (zone frames ignore the display, `WorkspaceState+Switch.swift:256-266`), or when `incoming.seats[zone]` is not empty. Each pass-2 placement marks its zone taken for the next member.
- Restricting the overlap search to the zones not taken can reuse `zone(overlappingMost:)` on `ZoneLayout(zones:)` (`ZoneLayout.swift:7`) built from the untaken zones. Overlaps of 0 then pick the first untaken zone, because the comparison starts from `-.infinity`. Keep the helper private in `WorkspaceState+Variants.swift`.
- The order must be explicit (member id), not dictionary order. Swift does not fix a dictionary's order (it can differ between launches, and between two dictionaries with the same keys), and with this rule the order changes the result. `RandomSequenceTests` replays each seed and expects the same state.
- No seat is written. A spread place is a placement only. So `variantDefinitions` does not change on a cycle, and the Engine writes no `settings.json` (`EngineVariantsTests."an event that changes no definition writes nothing"`, `Tests/KokoPlatformTests/EngineVariantsTests.swift:201`, stays green).
- No new state, no new invariant, no schema step. Invariant 3 `everyMemberPlaced` and invariant 11 `variantsWellFormed` still hold: every member is still placed, and only members are placed.
- KokoPlatform, the Engine and the app do not change. The fix only changes which frames come out of the core as `.restore` effects. A variant change still announces nothing.
- Update the doc comment of `activateVariant` (`WorkspaceState+Variants.swift:8-19`): steps 2 and 3 become the two passes above.

The relaunch and hand-added variants:
- The relaunch's return to the first variant runs `activateVariant`, so it takes the new rule too. A variant added by hand in `settings.json` starts with no placements (`WorkspaceState+VariantDefinitions.swift:78-86`). This is how "thirds by hand" got its first, piled, visit. With this Issue its first visit spreads.
- The pile already stored for "thirds by hand" in the owner's `state.json` stays. It is memory now, and memory wins. The owner can re-place the windows (⌃⌥⌘F1–F3), or delete `state.json` (no compatibility, `.scratch/daily-workflow-gaps/spec.md`). The manual check below therefore uses variants that have no memory yet.

Out of scope:
- Windows wider than their zone (KokoBrain 800 pt, Claude 600 pt, a 490 pt third). With this Issue they still overlap in part. That is hand-test finding 1 (gap g-delta-15), its own Issue.
- Template choice in build mode (owner question 4).
- Free windows: they stay free (Issue 04 owner answer 4, "keep").
- Display changes: `adoptDisplays` fills members with no placement as free (`WorkspaceState+DisplayChange.swift`), not through this step.

Owner questions (each answer may change "What to build"; until then the recommended default is written above):
1. What should a variant change do with a zoned window the incoming variant neither remembers nor seats?
   - A. Keep today: the zone that overlaps most, the first on a tie. Nothing to build. Leaving a Full or accordion variant keeps piling every window into zone 1.
   - B. The empty zone that overlaps most, else the first empty zone; with none empty, today's rule. Keeps each window on its side (Halves → Thirds still sends the right half to zone 3). Changes only the mapping step.
   - C. The next empty zone in layout order, ignoring overlap. Simplest to explain. Moves a right-hand window to the left (Halves → Thirds puts it in zone 2).
   - D. Free, at its current frame. Nothing moves, but windows from a Full or accordion zone stay overlapped at full size, so finding 3 is not fixed.
   - Recommended: B. Why: it fixes both piles of finding 3, keeps Issue 01's "each window on its side", and keeps Issue 11's first-on-a-tie for the first window.
2. When there are more such windows than empty zones, and in what order are they placed?
   - Options: the rest go by today's overlap rule (they pile in that zone); or the rest become free at their frame. Order: member id (oldest first), or the outgoing zones' layout order then member id, or left to right by frame.
   - Recommended: the overlap rule, in member id order. Why: one rule, no wrap-around, the same input gives the same result, and `VariantTests:194` and `:486` already pin the overlap fallback. Member id order is the order windows joined, like aeroespace-space's "others appended oldest first" (`.scratch/aeroespace-fork/work/gaps.json:77`).
3. Which zones count as taken?
   - A. A zone that holds a placed window or seats an app, even an app with no window to bring; an accordion zone like any other.
   - B. As A, but a seated zone counts only when the gather right after will bring a window into it (its app has a parked window in a hidden workspace, and never on a relaunch, which gathers nothing). Fewer zones left empty, but the mapping step repeats the gather's search.
   - C. As A, but an accordion zone is never taken: every window mapped to it stacks there, as an accordion is meant to.
   - D. A placed window only. The gather right after can snap a seated app into a zone the spread just filled, which piles again.
   - Recommended: A. Why: a seated zone left free would be filled by the gather right after (`WorkspaceState+Variants.swift:88-89`), which piles again, and one rule for every zone is simplest. The cost: a zone seated for an app that is not running stays empty while another window may pile.
4. Does a template choice in build mode spread too, or only a variant change?
   - Options: only a variant change (⌃⌥⌘L, the panel, deleting the active variant, the relaunch's return, a variant added by hand); or template choice too.
   - Recommended: only a variant change. Why: the owner accepted the template overlap rule (`docs/spec/build-mode-and-templates.md:89`, `:125`, `:209`, Issue 11's hand check), and `VariantTests."Halves, Full and Halves again inside one variant still go by the overlap rule, both left"` pins it. The cost: choosing Thirds over Full still piles windows in zone 1.
Defaults taken (small points the questions leave open, or that the spec already settles):
- Default taken (owner answer 5 in Comments): a spread place records no seat. The spec records a seat only from a snap, a drop or ⌃⌥⌘F1–F9 (`docs/spec/build-mode-and-templates.md:135`, "Recording", Issue 04), and neither today's mapping nor the gather records one (`recordsSeat: false`, `WorkspaceState+Seats.swift:106`). The new place is the variant's memory anyway, so the next visit brings it back, and `settings.json` is not written on a cycle.
- Default taken: the relaunch's return to the first variant, deleting the active variant, and the first visit of a variant added by hand all take the new rule. `activateVariant` stays the one entry point.
- Default taken: the spread place names the outgoing placement's display, as the mapping does today (`:55`).
- Default taken: a left-alone window gets its spread place and is not moved, as today. A hidden workspace gets the places and no effect, as today.
- Default taken: the pile already stored in the owner's "thirds by hand" is not cleared by koko.
- Default taken: Issue 11's criterion "A variant with three equal zones and no remembered placement puts a full-size window in zone 1" still holds for the first window. The second now goes to zone 2. Issue 11's 2026-11-23 regression line ("thirds by hand from stacked: both windows in the first third") no longer describes a variant with no memory. Issue 11's file is not edited; this Issue's Comments record both at build time.

Tests that change on purpose (the behaviour they pin changes; no other assertion changes):
- `VariantTests."going into a Thirds variant with no placements puts each Full window in the first third"` (`Tests/KokoCoreTests/VariantTests.swift:213-230`): it expects both members in `thirds.zones[0]`. It becomes the first test-first criterion below.
- `VariantDefinitionsTests."a variant missing from the entry is removed, and the active one's placements map into the first"` (`Tests/KokoCoreTests/VariantDefinitionsTests.swift:280-299`, assertions at `:292-297`) and `."after a display change while quit, a removed active variant still maps into the first"` (`:301-316`, assertions at `:314-315`). Both Terminal windows come from the one Full zone of "stacked" into "wide" (60 / 40). Member 1 still goes to `zones[0]`; member 2 now goes to `zones[1]`, because `zones[0]` is taken. Rename them "…map into the first, spread over its zones" and "…still maps into the first, spread over its zones". In the first, the restore for key 2 is at the frame of `wide[1]` in the main display's visible frame.

Tests that stay green and guard the rule:
- `VariantTests:121` (a stacked variant and back), `:159` (the divider of each variant comes back): memory only.
- `VariantTests:143` (Halves, Full and Halves inside one variant, both left): template rule, not `activateVariant`.
- `VariantTests:194` (a window that joined while another variant was active) and `:486` (deleting the active variant maps a member only it placed): both halves are taken by remembered members, so the overlap fallback applies. `:194` also keeps a free window free.
- `VariantTests:232` (a variant with no zones gives free placements).
- `VariantDefinitionsTests:250` (a new definition, member 1 in `zones[0]`).
- `GatherTests` (every case), `AccordionZoneTests:419`, `BuildModeTests`, `ZoneLayoutTests`, `EngineVariantsTests:201`.

Random tests: `RandomEvents.variantEvent` (`Tests/KokoCoreTests/Support/RandomEvents.swift:240-252`) already draws variant changes, and `RandomSequenceTests` checks every invariant after each step. Add a `spreads` counter next to `variantChanges` (`Tests/KokoCoreTests/RandomSequenceTests.swift:96-99`, counted at `:234-235`, checked at `:292-295`). It counts variant changes in which a member that the incoming variant neither placed nor seated before the change, and that had a zone in the outgoing variant, ends in a zone other than the one its outgoing zone overlaps most. It must be > 0 for the three seeds. If it is 0, raise the run length or the weight of `.cycleVariant` and say so in the Comments. Never remove a counter or change a seed.

Size: one buildable Issue. The code change is one function and one private helper. No split.

Multiple displays: the rule works per arrangement and does not depend on the display. A spread place names the window's display as the mapping does today, and its frame resolves in the visible frame of the display that shows the workspace. ⌃⌥⌘L still acts on the focused display's workspace, and the other display gets no effect. Status to record in the spec: core-tested on fixture A (the MacBook's workspace, `VariantTests`) and on the main display with a side display added while quit (`VariantDefinitionsTests`); the AW2724HF not tested separately; hand-checked on arrangement A on the MacBook in this Issue's manual check; arrangement B and three displays not checked.

- [ ] Test first (SW-20): `VariantTests."going into a Thirds variant with no placements spreads the Full windows over the thirds, the first in zone 1"`, replacing the `:213` test with the same setup (`desk()`, build mode, Full, a "thirds" variant appended with no placements and no seats, `.chooseVariant(1, on: macBook.id)`). Member 1 (KokoBrain) is `.zone(id: thirds.zones[0].id, display: macBook.id)` and member 2 (Claude) is `.zone(id: thirds.zones[1].id, display: macBook.id)`. The effects are exactly `[.restore(key(1), kokoBrain, f0), .restore(key(2), claude, f1)]`, where f0 and f1 are the frames of `thirds.zones[0]` and `[1]` in the MacBook's visible frame, and both windows are `.shown` at them. The "thirds" variant's `seats` is still `[:]`. It fails before the change (member 2 is in zone 1).
- [ ] Test first: `VariantTests."from stacked to a thirds variant without seats and back to a 60 / 40 variant, no two windows share a zone"`, the 2026-11-23 case. On `desk()`, set Variant 1's arrangement for the current configuration to a 60 / 40 layout (`ZoneRect(0, 0, 0.6, 1)`, `ZoneRect(0.6, 0, 0.4, 1)`) that places only member 1, in zone 1, and seats only KokoBrain there. Append "stacked" (Full with a horizontal accordion mark on its zone, as the owner's; both members in its zone; no seats) and "thirds" (Thirds, no placements, no seats), and make "stacked" active, then check the invariants. Then:
  - `.cycleVariant` to "thirds": member 1 in `thirds[0]`, member 2 in `thirds[1]`, restored to those frames in window-key order.
  - `.cycleVariant` to Variant 1: member 1 in the 60 zone, member 2 in the 40 zone, restored at `frame(0, 0.6)` and `frame(0.6, 0.4)` on the MacBook. No window is gathered.
  - `.cycleVariant` twice more ("stacked", then "thirds"): members 1 and 2 are back in `thirds[0]` and `thirds[1]` (the memory).
  - The invariants hold after each event. It fails before the change (both in `thirds[0]`, then both in the 60 zone).
- [ ] Test first: `VariantTests."a zone the incoming variant seats an app in is not given to another window"`. From Full on `desk()`, into an appended "thirds" variant with no placements whose `thirds[1]` seats Notes (`com.apple.Notes`, whose window sits in the workspace the AW2724HF shows, so it is not gathered): member 1 goes to `thirds[0]` and member 2 to `thirds[2]`. No effect names key 3. It fails before the change (member 2 in `thirds[0]`).
- [ ] Test first: `VariantTests."a seated window takes its seat before a window mapped by overlap, which goes to the next empty zone"`. From Full on `desk()`, into an appended "thirds" variant with no placements whose `thirds[0]` seats Claude (`com.anthropic.claudefordesktop`): member 2 goes to `thirds[0]` by its seat, and member 1 goes to `thirds[1]`. It fails before the change (both in `thirds[0]`).
- [ ] Guard (passes before and after): `VariantTests."a window with no place in the incoming variant keeps its side when that zone is empty"`. From `desk()` (KokoBrain left half, Claude right half), into an appended "thirds" variant with no placements and no seats: member 1 goes to `thirds[0]` and member 2 to `thirds[2]`. This pins that the rule is overlap first (option B), not layout order.
- [ ] Test first: `VariantDefinitionsTests."a variant added by hand with no seats spreads the windows over its zones when it is activated"`. Relaunch `desk()` with the entry `[side by side (halves, sideBySideSeats), stacked (full, stackedSeats), thirds (thirds, no seats)]`, then `.cycleVariant` twice ("stacked", then "thirds"): member 1 is in `zones[0]` and member 2 in `zones[1]` of "thirds", and the effects restore key 1 and key 2 to those frames in the main display's visible frame. It fails before the change (both in `zones[0]`).
- [ ] The two `VariantDefinitionsTests` listed above are renamed and expect member 2 in `zones[1]`, as described. Every test listed as staying green passes unchanged.
- [ ] `RandomSequenceTests`: the `spreads` counter is > 0 for the three seeds, every other guard counter stays > 0, the invariants hold at every step, and each seed replays to the same state.
- [ ] The doc comment of `activateVariant` describes the two passes and the "taken" rule.
- [ ] `docs/spec/build-mode-and-templates.md`: "The memory" bullet (`:123`) gives the new rule for a window with no place in the incoming variant (empty zones first, overlap first, oldest first, seated zones taken, today's rule when none is empty, free stays free). "A variant change" (`:139`) still says memory, then seat, then that rule. The Evidence line (`:127`) names the new tests. The Variants multi-display line (`:217`) gets the status above. `:89`, `:125` and `:209` (templates) do not change.
- [ ] `docs/spec/persistence-and-recovery.md:179`: one clause says the relaunch's return to the first variant places windows it has no place for by the same rule, so a variant added by hand spreads its windows on its first visit.
- [ ] `GLOSSARY.md` Variant entry (`:103-104`): one sentence says a window the variant has no place for takes the empty zone that overlaps its old zone most, and the overlap zone only when none is empty. No new term ("spread" is not a glossary word).
- [ ] The typecheck check and the full suite pass.
- [ ] Manual check after install (agent on the owner's Mac, arrangement A: MacBook main, AW2724HF above; recorded in Comments). Never close Herdr or T3 Code. Back up `settings.json` first and restore it byte for byte at the end, with koko quit. Quit only apps the check launched.
  1. With koko quit, add two variants to workspace 3's entry in `settings.json`: "thirds 19" (Thirds' three zones, no seats) and "wide 19" (`0.6 / 0.4`, KokoBrain seated in zone 1 by its bundle id as `koko state` shows it). Relaunch koko. Both variants have no memory yet.
  2. On workspace 3 on the MacBook, with KokoBrain and Claude in it (if it holds other windows, record them and judge only these two), choose "stacked" in the build panel, then "thirds 19". `koko state` shows them in different zones: KokoBrain at x 0 and Claude at x 490 (within 2 pt). They may still overlap in part, since both are wider than 490 pt (finding 1); the criterion is "no two windows share a zone".
  3. Choose "wide 19": KokoBrain in zone 1 (x 0) and Claude in zone 2 (x 882, within 2 pt).
  4. Choose "stacked", then "thirds 19" again: both come back to the zones of step 2.
  5. Record what "thirds by hand" shows (the pile the 2026-11-23 test stored is expected to stay).
  6. Quit koko, restore `settings.json`, relaunch, and check that workspace 3 is back on its own variants. Then the existing `scripts/smoke.sh` suite passes.

## Comments

- 2026-11-23: drafted from .scratch/aeroespace-fork/hand-test.md (finding 3); open questions in Notes.
- 2026-11-23, owner's answers: the recommended default for every owner question in Notes, so "What to build" stands as written:
  1. B (the recommended option in Notes).
  2. The overlap rule, in member id order.
  3. A zone with a placed window or a seated app is taken; an accordion zone is like any zone.
  4. Only a variant change spreads; a template choice in build mode does not.
  5. No: a window placed by this rule does not seat its app.
  Status set to ready-for-agent.
- 2026-11-23, review of the draft (written alongside the owner's answers, which it does not change): citations checked at 3223f9c; the hand-test quote ("zone 5") corrected; question 5 is now the first "Default taken" (the spec's "Recording" rule settles it, and answer 5 agrees); question 3 lists its options as A to D, and answer 3 is option A; test-first criterion 2 gives "stacked" the owner's accordion mark.
