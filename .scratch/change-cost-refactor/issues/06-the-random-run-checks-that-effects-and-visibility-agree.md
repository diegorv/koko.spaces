# 06: The random run checks that each step's restores and parks agree with the stored visibility

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** After every step of the core's random sequence test, a new check compares the step's effects with the state: the last `restore` of a window in that step leaves it stored as shown at that frame, and a window whose last move in the step is a `park` is stored as parked. The 14 reducer files that write visibility are then held to one rule without being rewritten. Tests only, unless the check finds a fault.

Source: [spec](../spec.md), M3. Discovery: [work/06/discovery.md](../work/06/discovery.md). Review: [work/06/ticket-review.md](../work/06/ticket-review.md).
Decisions:
- The check looks at each window's last restore or park of the step, because the executor keeps the latest move per window.
- A park carries a position and no frame, so for a park the check can only say "stored as parked".
- A window named by an effect and missing from the state fails the check.
- No exemption is written in advance. The discovery and the review found none that is deliberate; a quit needs none, since it stores each window as shown beside its restore.
- The Engine's random run gets no copy: it drives the same reducer.
- Not built here, the owner's call: the converse check, that a window whose stored visibility changed in a step has a matching last move. It would catch a write with no effect.

## Problem and evidence

At eb97bf0a nothing compares effects with stored visibility. After the rule runs, the reducer's `handle` writes two bookkeeping fields from each restore and never the visibility; each rule writes that itself, next to the effect it returns.

The discovery and the review read every site that returns a restore or a park. Each writes visibility beside its effect, and the order of effects matches the order of writes, except in one place. An observation lists the restores of its fills and seats before the parks of its comeback, but writes them after. A window the comeback parks and a give-back then moves into a shown workspace would end parked on the desk while the state says shown. It is unproven that this can happen, or that the random run reaches it.

The rule that keeps windows below the bar lists its restore first on purpose: every other restore is already below the bar. The random run has no bar inset, so it never moves a window there, and this check says nothing about that rule.

Multiple displays: the random run builds its own displays. Nothing here was tested by hand on two displays.

## Acceptance criteria

- [ ] **The check:** a test support function takes the state after a step and that step's effects and returns the disagreements. It has unit tests on hand-built cases: agreeing, a restore over a window stored as parked, a restore at another frame, a park over a window stored as shown, two effects for one window, a window missing from the state.
- [ ] **In the random run:** the 20,000-step test calls it after every step, right after its invariant check, for its three seeds, and the run checks at least one window.
- [ ] **It catches a fault:** it is seen failing in the random run on each of two temporary edits that keep the invariants, then reverted: a visibility write deleted beside a zone restore, and a restore that stores the window's previous frame beside a variant change.
- [ ] **If it passes at the base:** it is committed as `test:` and the Issue is done. No file under `Sources/` changes.
- [ ] **If it fails at the base:** the function and its unit tests are committed as `test:`, not called from the random run. The smallest failing seed and step, with the events that lead to it, go under `## Comments`, and a `needs-triage` Issue is filed in this folder for the fault. That Issue's fix adds the call. Nothing in `Sources/` changes here.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: tests only.
- 2026-12-03: Ticket review applied. The suspect the Issue first named, the bar rule, is deliberate; the review found the real one, the order of an observation's effects. The failure path no longer asks for a "known failure", which could not be built: the random run stops at its first failing step.
