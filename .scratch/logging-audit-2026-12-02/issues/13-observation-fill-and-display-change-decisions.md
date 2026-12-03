# 13: A window koko does not manage says why, and a window whose CoreGraphics id changed says so

**Status:** resolved
**Blocked by:** none

**What to build:**
- **The unmanaged line.** `<n> window pid <p> cg <id> unmanaged: <reason>`, in category `events` at notice, with the bundle id private.
  - **When:** written once per window id, only after the window has been listed and stayed unmanaged past the 5 s settling time. A minimized window writes nothing until it is restored. An id that leaves the list and comes back is written again.
  - **Reasons:** `settled` (refused during its first 5 s, though it passes the rule now), `role`, `subrole`, `layer`, `small`, `not settable`, `window id 0`, `not regular`, `koko`.
  - **Where the reason comes from:** an `Eligibility` instance method that reads its private `managed` and `firstSeen` state and the observation time. `isManaged` itself uses it, so the reason cannot drift from the decision. A static helper next to `passesRule` cannot give `settled`.
  - **Bookkeeping:** the Engine keeps the set of window ids it has written, and prunes an id once it is no longer listed.
- **The id-change line.** `<n> window <k> cg <old> -> <new>` in `EventChangeLines.windowLines`, when a window keeps its key and its `binding.windowID` changes (P1-126, a native-tab swap).

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 13, rows P1-129 and P1-126). Cut at triage on 2026-12-03 after the review of the remaining Issues ([review](../work/review-2026-12-03/review.md), Issue 13).
Decisions: D4, recommended and taken at triage: new lines with no oracle prefix. D6 dropped: the reason comes from a pure query the core itself uses, with no `DecisionNotes`.

## Problem and evidence

- **B2 is open.** In the late-first-window bug, Claude's window was never tracked. It was not reproduced in two attempts (`late-first-window` Issue 01, `needs-triage`). After a koko relaunch, `koko state` listed the window at once.
- **The 5 s refusal fits B2.**
  - `Eligibility.isManaged` (`Sources/KokoCore/Eligibility/Eligibility.swift:30-43`) tests an unmanaged window again only for 5 s after its first sighting.
  - After that it returns false until the window's id leaves the list or the app quits (`forgetWindows`, `:47-53`).
  - Eligibility is transient and starts fresh at a relaunch (`WorkspaceState.swift:39-40, :210`).

  So a window first scanned while small or not standard, with no moved or resized notification inside 5 s, is refused for the rest of the run. A refusal line written before it happens again is the only way to confirm this or rule it out.
- **What the file says today.** Issue 23's activation line writes `window untracked cg <id>` when an app's focused window is untracked (`Sources/KokoPlatform/Engine/EventLogLine.swift:155-158`), but not why.
- **With Issue 15, the two causes of B2 can be told apart.**
  - A refusal line means eligibility.
  - No refusal line, plus `untracked cg` and a registration-failure line, points to the Accessibility side.
- **A changed CoreGraphics id is silent.** A native-tab swap changes a window's id under the same key. Issue 24's window lines compare keys and workspaces only (`EventChangeLines.swift:169-211`).

Lines (category `events`, notice):

```
<n> window pid 502 cg 4711 unmanaged: settled
<n> window 7 cg 4711 -> 4790
```

The bundle id is the private part of the first line. Neither starts with an oracle prefix.

Multiple displays: both lines are per window and do not depend on the display count. Nothing here was read on two displays.

## Acceptance criteria

- [x] **Unmanaged:**
  - a window of an answering app that is listed and still unmanaged after the settling time writes one line, with its reason;
  - later observations write nothing more for that id;
  - an id that leaves the list and comes back is written again.
- [x] **The reason matches the decision:**
  - the reason comes from the `Eligibility` method that `isManaged` uses;
  - `settled` is written for a window refused within its first 5 s that passes the rule now.
- [x] **No line** for a managed window, a minimized one, or one still within its settling time.
- [x] **The id change:** a window that keeps its key while its `cg` changes writes `window <k> cg <old> -> <new>`.
- [x] **No oracle prefix,** and the bundle id is private.
- [x] **Tests, written first and seen failing:**
  - an `Eligibility` reason test per case, `settled` included;
  - pure line tests;
  - an Engine wiring test with `FakeWindowSystem` through a temp-folder `EventLogFile`: a window first seen small, then normal after 5 s, writes `unmanaged: settled` once;
  - an `EventChangeLinesTests` case for the id change;
  - `e2e/src/oracles/events.test.ts`: fixtures for the lines, parsed as `other`.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Re-checked at 62443f28: `Sources/` is unchanged since the audit's 1af3eea8 and every cited range exists. The reason lists per row come from the audit's work files (`core-observed.md`, `core-fill-activated-relaunch.md`, `core-waiting-displays-invariants.md`, `core-arrangements-membership-misc.md`) and were not compared guard by guard with the code. The audit did not open several `co` and `cfar` sub-items (report section 9).
- 2026-12-02: Moved to the MVP cut ([ranking](../work/mvp-ranking/ranking.md)):
  - to Issue 24: the Engine-side rows P2-68, P1-118 and P1-124;
  - to Issue 23: the first half of P1-10, the pid and the window.

  Still here: P1-10's branch reasons and every row that needs a core note.
- 2026-12-02: One part of P2-68 comes back here from Issue 24: the timed close, a burst that closes by time while its process keeps running (`burst pid <p> closed`). The Engine reads only `restoreBursts.startedAt` and cannot see that close without copying the core's `isRestoreBurstOpen`, so it is a core note owned by this Issue. Issue 24 writes `closed` only when the process ended. Decided at Issue 24's fix step; the owner confirms or overrules it (then the Engine computes the close in Issue 24's follow-up).
- 2026-12-03: Triaged to `ready-for-agent` on the owner's choice, cut to P1-129 and P1-126 after the review of the remaining Issues, at 4d1f67b2. Line numbers are at that commit. The blocks on 06 and 10 are gone. Part B (P1-141 and P1-144, why a window did not fill its place) moved to Issue 30, `needs-triage`, with the open decision on the timed burst close from the comment above. Cut, kept in the report (section 8, Issue 13): every other row and every `.debug` row. Corrections from the review: landed parks are applied before the Engine takes its `before` state (`Engine.swift:448`) and write no line at any level; P1-10's silent returns are three (a shown window focused, owner shown, no target display), all rare; P1-164's late display name already shows as Issue 24's `profile a -> b` line on an event with no `display change` line (`bug-audit-2026-12-01` Issue 03). The two misleading Issue 24 lines found by this review are Issue 28.
- 2026-12-03: No `E2E:` line: no scenario makes a window fail eligibility, and the lines change nothing on the desk.

- 2026-12-03, branch `issue/13-observation-fill-and-display-change-decisions`: docs(scratch): discovery for the unmanaged and cg change lines; feat: eligibility names why a window is refused for good; feat: the engine writes once why a listed window stays unmanaged; feat: a window whose CoreGraphics id changed under its key says so; docs: the unmanaged and cg change lines in the events log; docs(scratch): review of the unmanaged and cg change lines; test: cover the listed filter and a resumed launch's cg line; docs(scratch): re-review of the unmanaged and cg change lines. Deliver: Review round 1 (claude): APPROVED, with 2 minor findings and 1 nit. Fixed, finding 1 (minor): a resumed launch writes `window <k> cg <old> -> <new>` for each re-matched window whose CoreGraphics id changed. That line is kept, because it reports exactly that re-match. docs/spec/persistence-and-recovery.md now names it in the resumed-launch sentence: after a reboot or an app relaunch, every re-matched window writes it. The new EventChangeLinesTests case `a resumed launch writes a re-matched window whose CoreGraphics id changed` covers it. Fixed, finding 2 (minor): the gone case in EventLogLineTests now uses a state where 4711 is refused for good (sightings at 10 s and 15 s). It asserts that an observation that answers 4711 but does not list it writes no line, with and without a prior report. With the `listed` filter removed, the test now fails. - not fixed (nit): Sources/KokoPlatform/Engine/Engine.swift:619-620: the edited `logChanges` doc comment leaves a line much longer than its neighbours (not re-wrapped). The `process` doc (Engine.swift:428-438), which lists the lines each event writes, does not mention the unmanaged line. These nits are not tracked further. Checks: typecheck and lint pass (exit 0). EventLogLineTests: 66 passed. EventChangeLinesTests: 54 passed. Mutation check on the `listed` filter: the test caught it. Tests: exit=0 at 37d36641 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/13-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/13/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/13/review-2.md, by claude). not fixed (nit): nit, Sources/KokoPlatform/Engine/Engine.swift:619-620: re-wrap the over-long logChanges doc comment line, and name the unmanaged line in the process doc (Engine.swift:428-438). These nits are not tracked further.
