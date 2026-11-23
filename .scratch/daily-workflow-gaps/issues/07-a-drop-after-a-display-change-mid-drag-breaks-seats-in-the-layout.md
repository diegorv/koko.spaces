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
