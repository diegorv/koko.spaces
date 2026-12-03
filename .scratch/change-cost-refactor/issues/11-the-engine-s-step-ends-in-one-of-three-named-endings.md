# 11: The Engine's step ends in one of three named endings

**Status:** ready-for-agent
**Blocked by:** 05, 09

**What to build:** The three ways the Engine's step ends each become a private method with a name and a doc comment that states its order rule: a quit (dispatch the restores, wait for them, then write the state), an observation (the re-parks and the park-point and window-list work, after the write) and every other Event (dispatch, after the write). The step then reads as prepare, handle, follow-ups and one of three endings, with ADR-0005's rule and its exception written once in a few lines. koko behaves exactly as before.

**Order:** waits for `log-architecture-2026-12-03` Issue 04, which moves the log lines out of the same function. Start it only after that Issue has merged. A relay-lite build that picks this Issue before then must refuse it (`refused: true`) and change nothing. Re-read the step at that commit: line numbers and the log calls will have moved. Also re-read for `focus-border-crossing` Issue 04 and `logging-audit-2026-12-02` Issue 30 if they have landed; both may add a line to the shared part.

Source: [spec](../spec.md), M4. Discovery: [work/11/discovery.md](../work/11/discovery.md). Review: [work/11/ticket-review.md](../work/11/ticket-review.md).
Decisions:
- The split point is right after the step's `didHandle` hook. Everything before it runs for every Event.
- The quit's ending writes the state inside itself, after its restores. The other two begin after the write: the step calls the state write and the settings saves that follow it once, then one of the two. No fourth helper, and the discovery's shared `persist` helper is not built.
- The two deferred statements at the top of the step (the handled count and the revision bump) stay in the step: they must cover every exit and run after the last suspension.
- The increment of the foreground order stays where it is: after the foreground notice is accepted, which compares against the old value, and before the first suspension, since a notice stamped during the write would otherwise be refused. It gets a comment saying both.
- The check for a stopped dispatcher keeps its place in each ending: before the restores in a quit, after the state write in the other two.
- A quit's step saves no settings. The Engine's quit call then waits for the last save and retries the variant mirror. The quit ending's doc comment says both.

## Problem and evidence

The doc comment of the step states ADR-0005's rule and the quit's exception. The code shows them only through an early return in the middle of the step and a final `if` forty lines below. At eb97bf0a the step measures cognitive complexity 43; a hand count puts the three endings at 8 to 10 of that. The review calls the risk low and the value modest, and names this the first Issue of the effort to cut if time is short.

Multiple displays: no change in behavior. The observation's ending holds the per-display window-list read, which keeps its place.

## Acceptance criteria

- [ ] **Each ending's order is pinned before it moves:** by Issue 09, by the pinning tests of log architecture Issue 04 or by the random Engine run's check of ADR-0005, named under `## Comments`. An order none of them pins gets a test, seen failing on a swap and committed as `test:` before the move.
- [ ] **Three methods:** each ending is a private method whose doc comment states its order rule and names ADR-0005 where it applies. The step calls exactly one of them, and calls the state write for the two non-quit endings in one place.
- [ ] **The comment on the foreground order** is there and gives both reasons.
- [ ] **Measured:** `lizard -Ecognitive -l swift` on the Engine's file gives the cognitive complexity of the step (the row of the private function with three parameters) before and after, and of each ending. Both numbers are recorded under `## Comments` and in the folder's README. If the step's number does not go down, the change is reverted and the Issue closed as `wontfix` with both numbers.
- [ ] **Nothing changes:** every existing test is unchanged and green. The Engine's initializer keeps its parameters.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: nothing changes on the desk.
- 2026-12-03: Ticket review applied. It was blocked by Issue 10, now `wontfix`; it is blocked by 05 and 09, which edit and guard the same lines. The shape with one state write in the step and the `lizard` command are from the review: `scripts/health.sh` prints no cognitive complexity. The status is `ready-for-agent` with a gate in the Order line: relay treats every status except `resolved` and `wontfix` as to do, so `needs-triage` held nothing back.
