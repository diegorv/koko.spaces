# 28: A gone window whose place was filled in the same event says so, and a place that ended says why

**Status:** resolved
**Blocked by:** none

**What to build:** Two corrections to Issue 24's change lines in `Sources/KokoPlatform/Engine/EventChangeLines.swift`, from the states before and after, with no core change.
- **Filled in the same event.** In `windowLines` (`:169-211`), a gone window whose membership (the same workspace and member) is held after the event by another window writes `window <k> gone -> filled by window <j> ws <w>` instead of `gone -> forgotten`.
- **Why a place ended.** In `placeLines` (`:277-297`), a place that ended with no window in it writes:
  - `place <m> expired ws <w>` only when it was waiting (not provisional) and its workspace still exists after the event;
  - `place <m> dropped ws <w>: window closed` when it was provisional and its workspace still exists. Its app kept running past the provisional window, so the window was closed.
  - `place <m> dropped ws <w>: workspace gone` when its workspace no longer exists after the event (a delete, or a cancelled new workspace).
- **The spec.** The change-line paragraph of `docs/spec/persistence-and-recovery.md:251` lists the new texts.

Source: the review of the remaining logging-audit Issues on 2026-12-03 ([review](../work/review-2026-12-03/review.md), Issues 12 and 13). The Issue 13 and Issue 12 verifiers found both while checking Issue 24's lines against the core.
Decisions: D4, as in Issue 24: no oracle prefix.

## Problem and evidence

- **`gone -> forgotten` is wrong on the give-back path.**
  - The give-back path (3099b4c2, bounded by a1682097, on the reboot bugs B4 and B5): a filled window that vanishes during its app's start gives back its place, and a newcomer moves into the returned place in the same event. `moveWindow` reuses the place's member id (`WorkspaceState+Membership.swift:44-57`; `WorkspaceState+WaitingPlaces.swift:138-144`).
  - The place was never in `before.waitingPlaces`, so `placeLines` writes nothing for it.
  - `windowLines` looks for the gone window's place in `after.waitingPlaces`, finds none, and writes `window <k> gone -> forgotten` next to `window <j> ws a -> b`.

  A reader concludes the window was dropped. A give-back refilled by a newcomer reads the same way. Issue 12 needs the right line for the launch, where fills happen inside the `launched` event (`WorkspaceState+Relaunch.swift:114`).
- **`expired` covers four different endings.** `place <m> expired` is written for every place that ended without a filler:
  - a waiting place whose validity ended (`settlePlaces`, `WorkspaceState+WaitingPlaces.swift:167-170`);
  - a provisional place dropped because its app kept running (`:160-165`). This is the common case, after an ordinary window close.
  - a workspace delete (`WorkspaceState+Delete.swift:77-78`);
  - a cancelled new workspace (`WorkspaceState+Switch.swift:273-274`).

  Each of the last two drops the places, then removes the workspace.
- **What pins today's texts:** `Tests/KokoPlatformTests/EventChangeLinesTests.swift:149, :265`, `e2e/src/fixtures/events.ts:111, :123` and the spec paragraph.

Lines (category `events`, notice):

```
<n> window 7 gone -> filled by window 12 ws 2
<n> place 4 expired ws 1
<n> place 4 dropped ws 1: window closed
<n> place 4 dropped ws 3: workspace gone
```

None starts with an oracle prefix (`#<digits> `, `hotkey `, `url `, `announce on`, `dropped park of window`).

Multiple displays: both lines are per window and per place, and do not depend on the display count. Nothing here was read on two displays.

## Acceptance criteria

- [x] **Filled in the same event:**
  - a gone window whose member is held after the event by another window, in the same workspace, writes `gone -> filled by window <j> ws <w>`, and no `forgotten` line;
  - a gone window with no place and no filler still writes `gone -> forgotten`.
- [x] **Place endings:** an ended place with no filler writes:
  - `expired` when it was waiting and its workspace remains;
  - `dropped: window closed` when it was provisional and its workspace remains;
  - `dropped: workspace gone` when its workspace was removed.
- [x] **Unchanged:** `settled` and `filled by window` place lines are unchanged.
- [x] **The spec** paragraph lists the new texts.
- [x] **Tests, written first and seen failing:**
  - `EventChangeLinesTests` cases for a give-back refilled in one event, a newcomer filling a returned place, and each place ending;
  - the e2e fixtures updated, and parsed as `other` in `e2e/src/oracles/events.test.ts`.

## Comments

- 2026-12-03: Filed on the owner's choice from the review of the remaining Issues, at 4d1f67b2. Line numbers are at that commit. Not reproduced live: the give-back path is read from the code and from 3099b4c2. Issue 12 builds on the `filled by` line for the launch.

- 2026-12-03, branch `issue/28-a-gone-window-whose-place-was-filled-and-why-a-place-ended`: docs(scratch): discovery for the filled gone window and place endings; feat: name the window that filled a gone window's place, and why a place ended; docs: list the filled gone window and place endings in the change lines; docs(scratch): review of the filled gone window and place endings; test: pin that a filler must hold the member in the gone window's workspace; docs(scratch): resolution of the review of the filled gone window; docs(scratch): re-review of the filled gone window and place endings. Deliver: Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit, and both are fixed. Finding 1 (minor, EventChangeLinesTests.swift:152): the "same workspace" part of the filled-by rule is now pinned. A new case has member 4 held by window 8 in ws 2 after the event and expects `window 7 gone -> forgotten`. A mutation that finds the member in any workspace makes this case fail, so the test catches that bug. Finding 2 (nit, EventChangeLines.swift:168-171): the doc comment and the matching test comment now say "so no place is left after the event". The resolution is recorded in .scratch/logging-audit-2026-12-02/work/28/review.md. Checks: the EventChangeLinesTests.swift test file passed (exit 0, 42 tests), and the typecheck with lint passed (exit 0). Tests: exit=0 at a22b57b0 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/28-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/28/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/28/review-2.md, by claude).
