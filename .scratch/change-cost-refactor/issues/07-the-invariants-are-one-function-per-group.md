# 07: The invariants are one function per group

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** `invariantViolations` becomes a short function that concatenates one function per invariant group. It reports the same violations, with the same text, in the same order. Adding an invariant then means finding its group and reading that group alone.

Source: [spec](../spec.md), M3. Discovery: [work/07/discovery.md](../work/07/discovery.md), part (C). Review: [work/07/ticket-review.md](../work/07/ticket-review.md).
Decisions:
- Groups are contiguous ranges in today's order, so the order of violations cannot change: desk (invariant 1), membership (2), placements (3), visibility (4 to 6), numbers and the three desk checks that follow them today (7 to 10), variants and seats (11 and 12), waiting places (13). The spec listed the groups by topic; three desk-like invariants sit after the numbers, and moving them would reorder the output.
- Each group function is a pure move of today's lines. What the groups share today (the workspace ids, the configuration, the connected displays) is passed in or recomputed, whichever reads plainer.
- No group is split further here. Three groups stay well over the usual mark for cognitive complexity; getting them under it means helpers per window or per arrangement, a design choice this Issue does not make.
- No replay fixture. The spec asked for one here; the review showed it would guard nothing in this Issue, since the reducer never calls the invariants, and that every reducer fix before Issue 12 would have to regenerate it. Issue 12 carries its own comparison.

## Problem and evidence

At eb97bf0a `invariantViolations` is one function of 208 lines, cognitive complexity 117. The Engine calls it after every non-pointer event and logs each newly broken invariant keyed by its text; more than a thousand test assertions call it. Only one test pins an order (invariant 4 before 8), and most detail strings are pinned by none.

The review cut a copy of the function into the seven ranges and measured each: desk 7, membership 7, placements 3, visibility 34, numbers 5, variants and seats 44, waiting places 17.

Inside a group, the order of violations follows the iteration of a dictionary or a set, which Swift varies from run to run. A test that expects two violations from one loop in a fixed order would be flaky.

Multiple displays: nothing changes. The desk invariants about connected displays keep their text and order.

## Acceptance criteria

- [ ] **Pinning test first:** one state breaks all 13 invariants, with at most one violation from each loop over a dictionary or set, and the test compares its full ordered list, text included, with a literal list. Further states pin the other detail strings, one violation each. It passes at the base, is seen failing when two blocks of today's function are swapped, and is committed as `test:` before any change to `Sources/`.
- [ ] **One function per group:** `invariantViolations` only concatenates the seven group functions. The cognitive complexity of each, from `lizard -l swift -Ecognitive` on the invariants file, is recorded under `## Comments` and in the folder's README. Expected: none over 44.
- [ ] **Nothing changes:** every existing test is unchanged and green. The only source file that changes is the invariants file.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: nothing changes on the desk. No `ready-for-agent` Issue edits the invariants file.
- 2026-12-03: Ticket review applied: the replay left this Issue, the complexity criterion records numbers and no longer asks for a mark the pure move cannot reach, and the pinning test has a shape that can show a swap and cannot be flaky.
