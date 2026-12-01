# 07 discovery: lay out windows admitted in the same observation from the final accordion stack

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, a single AX answer can admit two windows to the same seat. The first snap calculates its frame with one member, the second with two. The final accordion pass sees both keys in the restore list and skips them. The first window can cover the edge the second should expose. The reported sizes below follow from the reducer. Their frequency and appearance on a real desktop remain unmeasured. See the [evidence](evidence.md) and [regression design](validation.md).

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:32` — in `handle(_:acceptedFreePlacement:)`, capture the next window key before applying an observation and pass the range of keys minted by that event to `relayoutAccordions`. Supply an empty range for other event kinds. `IDCounters.swift:21` mints keys consecutively. A native tab that just rebinds an existing key falls outside the range.
- `Sources/KokoCore/Workspace/WorkspaceState+Accordion.swift:80` — normalize the final restore in place for newly tracked windows in changed, currently shown accordion zones. Keep the existing insertion path for previously tracked members that need a restore. Update the method's comment, which currently assumes every existing restore already has the correct geometry.
- `Tests/KokoCoreTests/AccordionZoneTests.swift:127` — add single-event, two-window tests against the reducer's ordered effects and its state. The existing helper collapses restores into a dictionary. Count requests in the original array first.
- `Tests/KokoCoreTests/SeatsTests.swift:1121` — add a case for two in-place ruled newcomers and extend the existing intermediate-seat/park control if necessary. Keep the existing assertion about the relative positions of the announcement and park.
- Read `WorkspaceState+Observed.swift:324–359`, `WorkspaceState+Seats.swift:122–155` and `WorkspaceState+AppRules.swift:98–122` when checking which effects arrive at the shared pass. These paths decide membership, rule precedence, focus and the order of announcements. The proposed fix uses their results.

## Plan (test first, one commit each)

1. **Final frames for ordinary seat admissions.** Add a reducer regression before editing the shared pass. Launch with empty `Fixtures.arrangementA`, choose Halves on the MacBook, mark zone 2 vertical and seat Terminal there. End build mode. Deliver one settled observation containing two eligible Terminal windows on the MacBook (CG IDs 11 and 12, distinct center points inside the display, default padding 30). The first window currently receives height 857. With both keys in order, expect these values:

   | Zone 2 direction | First window (x, y, width, height) | Second window (x, y, width, height) |
   | --- | --- | --- |
   | Vertical | (735, 33, 735, 827) | (735, 63, 735, 827) |
   | Horizontal | (735, 33, 705, 857) | (765, 33, 705, 857) |

   Require exactly one restore for each binding, in the original seating order. Both members have the same zone and display. Their shown frames and `unansweredRestore` equal the requested frames. The batch emits no focus or park in this fixture. Check the workspace invariants. Then implement the normalization below in the same commit.

   - Capture the range minted by this observation, scoped to this call to `handle`. If empty, keep the existing relayout path. Iterate changed layouts as the current pass does and retain its pending-reassert guard. For a newly minted key, eligibility for replacement requires a marked final zone on its shown workspace, a participating stack member, a live matching binding, final shown visibility and a key outside the active grab.
   - Index the **last positional effect** for each eligible key in the original array. Both a park and a restore count as positional. An announcement or focus leaves the index unchanged. When the final positional effect is a restore, compute `zoneFrame(of:in:of:on:)` for the completed stack. If it differs, replace only the frame at that index and set the window's shown frame to that same value. Return the edited array even if no additional restores were inserted. A final park leaves every earlier effect for that window intact.
   - Run the existing logic for changed-stack members that still need a new restore, in its current order. An in-place correction counts as an existing restore. Preserve all earlier moves, announcements and the final focus. The post-pass loop at `WorkspaceState+Handle.swift:42` will record the corrected request as `unansweredRestore`.
2. **Rule routing and effect ordering.** Set up a hidden workspace with a seat and a switch rule for the app. Have two new windows open on the display that will switch to that workspace in the same observation. This exercises `followAppRules`'s `inPlace` branch. Assert the final per-key targets and the focus of the last eligible ruled window. For the existing mixed case where an away seat is immediately hidden, assert the seated window's restore, announcement and subsequent park occur in the original order, it finishes parked, and only the deciding window receives focus. Do not deduplicate intentional intermediate moves.
3. **Stable observations and controls.** Compare batched admission with two separate observations. Report the landed first-window frame in the second observation and compare the final geometry. A single window fills the zone. In an unmarked zone two windows both retain its full frame. After the corrected two-window batch, a settled observation reporting both landed frames must issue no additional restore. Exercise the existing minimum-size, left-alone, drag, display-change and single-drop tests as checks on the shared pass.

   Future unit checks after implementation: `swift test --filter AccordionZoneTests`, `swift test --filter SeatsTests`, `swift test --filter AppRulesTests` and `swift test --filter GatherTests`.

## Defaults taken

- Use the showing display's visible frame and existing ascending window-key order. `ZoneGeometry+Accordion.swift:10` already computes the common length, offsets and 120-point minimum correctly.
- Keep encounter-order membership decisions. For an away seat, the first new member can determine where the next window of the same app opens. Gathering has its own two-pass placement and an existing regression at `GatherTests.swift:177`.
- Limit the correction to keys admitted by the current observation. Existing windows with an in-flight restore, windows held by a drag, parked windows, and apps that reported a clamped frame retain their existing handling.
- No issue blocks implementation. Issue 03 also changes how observations reach the reducer. If it lands first, use its successful inventory fixture for this issue.

## Risks / not done

- `quick, day-01` exercises the vertical stack and horizontal minimum-size behavior at `e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts:577,621`. It cannot schedule both AX arrivals into one observation. The reducer fixture supplies that exact input. Live sign-off belongs to the owner after implementation.
- The shared pass currently returns its original input when it has no new restores to insert. Keeping that early return after editing a local copy would lose the correction in the two-newcomer case.
- No implementation or runtime checks were performed during discovery.

## Re-check at `b12d4a44` (build step)

- References still hold: `WorkspaceState+Handle.swift:32–44`, `WorkspaceState+Accordion.swift:80–114`, `IDCounters.swift:21`, `WorkspaceState+Membership.swift:21` (the one mint site), `WorkspaceState+Observed.swift:322–356`, `WorkspaceState+Seats.swift:122–155`, `WorkspaceState+AppRules.swift:98–122`, `AccordionZoneTests.swift:127`, `SeatsTests.swift:1121`.
- Issue 03 has landed; `Fixtures.observation` already lists every answered window in the CG list, so the fixture needs no change.
- A first launch already gives the MacBook Halves (`BuiltInTemplates.defaultName`), so the regression only marks zone 2 and seats Terminal in build mode.
- The minted range is passed only for `.observed`; every other event passes an empty range, so a launch that resets `nextIDs` cannot produce a bogus range.
