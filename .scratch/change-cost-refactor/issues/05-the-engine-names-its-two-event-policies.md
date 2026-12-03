# 05: The Engine names its two Event policies, and the compiler asks about every new Event

**Status:** needs-triage
**Blocked by:** none

**What to build:** Two decisions the Engine's step makes about an Event each become an exhaustive, documented property of the Event in the platform module: whether the Engine re-syncs the numbered rule settings after it, and whether the Engine may save the chosen display profile after it. The step reads them. A new Event cannot be left out of either by accident. koko behaves exactly as before.

**Order:** waits for `bug-audit-2026-12-01` Issue 10, which changes the renumber block these lines sit in. The status moves to `ready-for-agent` when that Issue is resolved. Re-read both blocks at that commit.

Source: [spec](../spec.md), M2. Discovery: [work/05/discovery.md](../work/05/discovery.md).
Decisions:
- These are Engine policies, not core facts, so they are declared in the platform module and not in the core's traits of Issue 04.
- The profile list stays an explicit list of two events (an observation, a display-profiles change). It is never derived from a grouping: the launch's settings events arrive while the state's chosen profile is still empty, and saving then erased the stored choice once already (a1281ea8).
- The re-sync list stays reorder, renumber and delete. Cancelling a new workspace frees its number and is not in the list on purpose: a rule may sit on a number no workspace holds, and a re-sync would erase it. The doc comment says so.
- Each property's doc comment says why each event is in or out.

## Problem and evidence

At eb97bf0a both decisions are `default:` branches of a switch inside the Engine's step, against SW-40. Existing tests catch an event removed from either list. No test catches an event added to one, and no platform test sends a cancelled new workspace.

## Acceptance criteria

- [ ] **Pinning test first:** an Engine test shows that cancelling a new workspace keeps an app rule that sits on its number. It passes at the base and is committed as `test:` before any change to `Sources/`.
- [ ] **Two exhaustive properties:** each is one switch over `Event` with no `default:`, in the platform module, with the doc comment described above.
- [ ] **The step reads them** and holds neither case list.
- [ ] **Nothing changes:** every existing test is unchanged and green, including the launch test of a1281ea8.

## Comments

- 2026-12-03: Filed from the spec as `needs-triage` only because it waits for an Issue outside this folder, which relay's `Blocked by` cannot name. No `E2E:` line: nothing changes on the desk.
- 2026-12-03: From the audit of `log-architecture-2026-12-03`: its Issue 04 moves the log lines of `process` into a `StepLog` called at named points, and the renumber block this Issue rewrites sits between its `handled` and `changed` points. Whichever lands second re-reads `process` first.
