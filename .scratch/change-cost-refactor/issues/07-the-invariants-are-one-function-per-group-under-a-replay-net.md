# 07: The invariants are one function per group, and a fixed-seed replay guards the reducer refactors

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** Two things that ship together. First, a replay test: for a few fixed seeds of the random event generator, a recorded digest of the final state and of every effect is compared on each run, so a reducer refactor that changes any outcome fails across builds and not only inside one. Second, `invariantViolations` becomes a short function that concatenates one function per invariant group. It reports the same violations, with the same text, in the same order.

Source: [spec](../spec.md), M3. Discovery: [work/07/discovery.md](../work/07/discovery.md), parts (A) and (C).
Decisions:
- The replay fixture is one small text file read by its path from the test: per seed, the step count, the effect count and two digests (the encoded persistent state with sorted keys, and the effects' text). The transient fields of the state are in no digest; the effects carry what they decide.
- The replay is temporary. It guards this Issue, Issue 08 and Issue 12, and Issue 12 deletes it. A feature that changes reducer behavior before then regenerates it; the test's failure message says how.
- Groups are contiguous ranges in today's order, so the order of violations cannot change: desk (invariant 1), membership (2), placements (3), visibility (4 to 6), numbers and the three desk checks that follow them today (7 to 10), variants and seats (11 and 12), waiting places (13). The spec listed the groups by topic; three desk-like invariants sit after the numbers, and moving them would reorder the output.
- What the groups share today (the workspace ids, the configuration, the connected displays, a local helper) is passed in or recomputed, whichever reads plainer.

## Problem and evidence

At eb97bf0a `invariantViolations` is one function of 208 lines, cognitive complexity 117. It is called after every non-pointer event by the Engine, which logs each newly broken invariant keyed by its text, and by more than a thousand test assertions. Only one test pins an order (invariant 4 before 8), and most detail strings are pinned by none.

The random generator is seeded and sorts before each draw, but the existing "same seed replays" test compares two runs inside one process. Hash seeds differ per process and the reducer iterates dictionaries in places, so stability across processes is not shown yet.

## Acceptance criteria

- [ ] **The replay is stable before it is trusted:** the fixture is recorded twice in separate processes and the two recordings are identical. If they differ, the Issue records which digest differs and why under `## Comments`, files a `needs-triage` Issue for the non-determinism, and continues with the invariant split using only the pinning test below.
- [ ] **The replay guards:** it is seen failing on one deliberate change to a reducer rule, then the change is reverted. Committed as `test:`.
- [ ] **Pinning test first:** a test builds states that break each of the 13 invariants and compares the full ordered list of violations, text included, with a literal list. It passes at the base, is seen failing on a deliberate swap of two groups, and is committed as `test:` before any change to `Sources/`.
- [ ] **One function per group:** `invariantViolations` only concatenates the seven group functions. No group function is over cognitive complexity 15, or the Issue's notes say which one is and why it was left.
- [ ] **Nothing changes:** every existing test is unchanged and green. The only source file that changes is the invariants file.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: nothing changes on the desk. No pending Issue edits the invariants file or the random tests.
