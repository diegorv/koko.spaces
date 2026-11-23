# 07: A drop after a display change seen mid-drag breaks seatsInTheLayout

**What to build:** Found in Issue 02's review (`.scratch/daily-workflow-gaps/work/02/review.md`, finding 1). With the `workspaceMove` weight in `Tests/KokoCoreTests/Support/RandomEvents.swift` lowered from 0.012 to 0.005, `RandomSequenceTests` seed 1 breaks invariant 12 (`seatsInTheLayout`) at step 4285:

`seed 1, step 4285, .pointer(.up…): [seatsInTheLayout: WorkspaceID(rawValue: 4) … seats zone 5]`

The reviewer's trace of steps 4225–4285: the last workspace move is at step 4233. Four relaunches follow, and by step 4260 workspace 4's windows have new keys. At step 4282 a display change arrives with the mouse button down and puts workspace 4 on the new display `8F2A#0`, while its windows still name `37D8#0`. The drop at step 4285 then snaps one of them into workspace 1's layout. The move is not in that chain: the bug is in the drop after a display change seen mid-drag (`WorkspaceState+Pointer.swift`, `WorkspaceState+Zone.swift` `snap`), and was there before Issue 02. Issue 02 kept the weight at 0.012, which hides it from the three seeds.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Reproduce first: reduce the seed-1 run to a fixed event sequence (launch, the relaunches, the mid-drag display change at step 4282, the drop at 4285) in a core test that fails on `seatsInTheLayout`, independent of `RandomEvents` weights.
- Multiple displays: the failure needs a display change during a drag; not hand-checked.

- [x] Test first: a fixed-sequence core test reproduces the `seatsInTheLayout` failure of a drop after a display change seen mid-drag, and passes after the fix.
- [x] With the fix, `RandomSequenceTests` passes for the three seeds at `workspaceMove` weight 0.005 as well as 0.012.

## Comments
- 2026-11-22, owner: run it after Issue 08 (triaged to ready-for-agent).
- 2026-11-22, issue/07-a-drop-after-a-display-change-mid-drag-breaks-seats-in-the-layout: a snap now joins the workspace whose zone the window is dropped on, so a drop after a replug seen mid-drag keeps seats in the layout; fixed-sequence core test added; spec states the free drop while a re-assert is pending and the seed's weight. Tests: `swift build --build-tests` 0, `scripts/lint.sh` 0, DisplayChangeKeepsWorkspacesTests 0; full suite at 8072e9d exit=0 (295 tests in 39 suites and 852 tests in 72 suites passed). Reviews: round 1 APPROVED, round 2 APPROVED (one optional nit on an untested spec sentence, left as is).
- 2026-11-22, hand check by the agent on the owner's Mac (main at 3ded00b installed, arrangement A at the start): `scripts/smoke.sh` setup, desk_check, zones, inset, parking, prompts, displays (A and B) and teardown pass; race fails only its known run 9 (Spotify, a switch 0 ms later). A replug cannot be done without hands, so the display change mid-drag was an arrangement change: the smoke's Terminal window held by its title bar on the MacBook, `displayplacer` switched to arrangement B (AW2724HF main, MacBook below at (242,1080)) with the button still down, the drag went on and dropped.
  - Dropped on the MacBook's right half: workspace 1, zone 2, frame (977,1167,734,805) in B (the right half), (735,87,734,805) back in A.
  - Dropped on the AW2724HF's left half: the window joined workspace 2 (the one the AW showed), zone 25, below the bar at (0,84,958,1000) in B and (-242,-996,958,1000) back in A; the zone's apps list Terminal.
  - Not checked by hand: a real unplug and replug during a drag, which is the case the fixed-sequence test covers.
- 2026-11-23, full regression on the owner's Mac (main at 11c065d installed, arrangement A; smoke setup, desk_check, zones (4 of 5: one run saw the border a moment after focusing a free window), inset, parking, prompts, race (20 of 20) and displays passed; displays failed once in B on the owner's T3 Code window, free and 1712 pt wide on the AW, which comes back 1920 wide after a round trip through the 1470 pt MacBook): Pass. a display arrangement change (A → B) with the button down, then a drop on a MacBook zone and on an AW zone: both land in the shown workspace's zone, and back in A.
