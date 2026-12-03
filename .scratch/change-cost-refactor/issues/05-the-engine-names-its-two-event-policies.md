# 05: The Engine names its two Event policies, and the compiler asks about every new Event

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** Two decisions the Engine's step makes about an Event each become an exhaustive, documented property of the Event in the platform module: whether the Engine re-syncs the numbered rule settings after it, and whether the Engine may save the chosen display profile after it. The step reads them. A new Event cannot be left out of either by accident. koko behaves exactly as before.

**Order:** can start now. It changes only the heads of two switches, so it lands before `bug-audit-2026-12-01` Issue 10, which rewrites what the renumber does: that Issue then finds one exhaustive switch whose doc explains the cancel case. If that Issue or `log-architecture-2026-12-03` Issue 04 has merged first, re-read both blocks there.

Source: [spec](../spec.md), M2. Discovery: [work/05/discovery.md](../work/05/discovery.md). Review: [work/05/ticket-review.md](../work/05/ticket-review.md).
Decisions:
- These are Engine policies, not core facts, so they are declared in the platform module and not in the core's traits of Issue 04: one file that extends `Event` with two `package` properties. `package`, because the tests use no `@testable`.
- The profile list stays an explicit list of two events (an observation, a display-profiles change). It is never derived from a grouping: the launch and the launch's rule-settings event leave the core's chosen profile empty until the launch's profiles event, so either one in the list would save an empty choice over the stored one. a1281ea8 fixed the same loss for a scan handled before the launch, with a guard on the launched state; that guard stays in the step.
- The re-sync list stays reorder, renumber and delete. Cancelling a new workspace frees its number and stays out of the list: the number may carry a rule from before the new workspace took it (after a state reset, or a hand edit), and a re-sync would erase it. For every other event the list changes nothing, because no number moves.
- Each property's doc comment says why each event is in or out.

## Problem and evidence

At eb97bf0a both decisions are `default:` branches of a switch inside the Engine's step, against SW-40. Existing tests catch an event removed from either list. No test catches an event added to one: the launch test of a1281ea8 checks the saves only before the launch, and no platform test sends a cancelled new workspace.

Found while reviewing and not fixed here: a rule set by the CLI on the new workspace's number while its name prompt is open stays on a free number after a Cancel. The spec of windows coming and going says only a hand edit leaves a rule on a number no workspace holds. Whether to close that gap is the owner's call.

Multiple displays: the profile policy decides when a display change may save the chosen profile. Nothing changes; the existing tests of it run on built displays, not on two real ones.

## Acceptance criteria

- [ ] **Pinning test first, the cancel:** an Engine launched with settings that rule an app to the number a new workspace will take, where no workspace holds that number, handles a new workspace and then its cancel. The rule stays in the Engine's settings and in the core's rules, and no rule settings are saved. It passes at the base, is seen failing with the cancel added to the re-sync list, and is committed as `test:` before any change to `Sources/`.
- [ ] **Table test:** over one sample of every Event, both properties are checked against expected values that the test writes as its own exhaustive switches (re-sync true for 3 cases, profile true for 2). It is seen failing on one case flipped in the source.
- [ ] **Two exhaustive properties:** each is one switch over `Event` with no `default:`, with the doc comment described above.
- [ ] **The step reads them** and holds neither case list.
- [ ] **Nothing changes:** every existing test is unchanged and green.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: nothing changes on the desk. Whichever of Issues 04 and 05 merges second fills the `default:` row of the README's measures. It ends at 3, not 0: the action lines and the switch and front-window checks keep theirs, by Issue 04's decision.
- 2026-12-03: Ticket review applied. It was filed to wait for `bug-audit-2026-12-01` Issue 10; the review turned the order round, since that Issue needs a desk sign-off to be resolved and this one is two switch heads. The table test and the setup of the cancel test are from the review.
- 2026-12-03: From the audit of `log-architecture-2026-12-03`: its Issue 04 moves the log lines of `process` into a `StepLog` called at named points, and the renumber switch whose head this Issue rewrites sits between its `handled` and `changed` points. Whichever lands second re-reads `process` first.
