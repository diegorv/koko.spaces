# 06: The random run checks that each step's restores and parks agree with the stored visibility

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** After every step of the core's random sequence test, a new check compares the step's effects with the state: the last `restore` of a window in that step leaves it stored as shown at that frame, and a window whose last move in the step is a `park` is stored as parked. The 14 reducer files that write visibility are then held to one rule without being rewritten. Tests only, unless the check finds a fault.

Source: [spec](../spec.md), M3. Discovery: [work/06/discovery.md](../work/06/discovery.md).
Decisions:
- The check looks at each window's last restore or park of the step, because the executor keeps the latest move per window.
- A park carries a position and no frame, so for a park the check can only say "stored as parked".
- A window named by an effect and missing from the state fails the check.
- No exemption is written in advance. The discovery found none that is deliberate; a quit needs none, since it stores each window as shown beside its restore.
- The Engine's random run gets no copy: it drives the same reducer.

## Problem and evidence

At eb97bf0a nothing compares effects with stored visibility. After the rule runs, the reducer's `handle` writes two bookkeeping fields from each restore and never the visibility; each rule writes that itself, next to the effect it returns.

The discovery read every site that returns a restore or a park. One looks suspect, unproven: the rule that keeps windows below the bar runs after the other moves have written the state, and its restore is listed first. If it moves a window that another rule also restored in the same step, the state and the executor would end on different frames.

## Acceptance criteria

- [ ] **The check:** a test support function takes the state after a step and that step's effects and returns the disagreements. It has unit tests on hand-built cases: agreeing, a restore over a window stored as parked, a restore at another frame, a park over a window stored as shown, two effects for one window, a window missing from the state.
- [ ] **In the random run:** the sequence test calls it after every step, for all its seeds, beside the invariant check.
- [ ] **If it passes at the base:** it is committed as `test:` and the Issue is done. No file under `Sources/` changes.
- [ ] **If it fails at the base:** the smallest failing seed and step are recorded under `## Comments`, with the events that lead to it. A new `needs-triage` Issue is filed in this folder for the fault. The check is committed with that one case named as a known failure, so the rest of the run keeps guarding. Nothing in `Sources/` is fixed here.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: tests only. Multiple displays: the random run places displays itself; nothing here was tested by hand on two displays.
