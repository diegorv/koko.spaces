# 11: The Engine's step ends in one of three named endings

**Status:** needs-triage
**Blocked by:** 10

**What to build:** The three ways the Engine's step ends each become a private method with a name and a doc comment that states its order rule: a quit (dispatch the restores, wait for them, then write the state), an observation (write, then the re-parks and the park-point and window-list work), and every other Event (write, then dispatch). The step then reads as prepare, handle, follow-ups and one of three endings. koko behaves exactly as before.

**Order:** after Issue 10, and so after everything Issue 10 waits for. The status moves to `ready-for-agent` when Issue 10 is resolved, unless Issue 10 was closed by its measure. Re-read the step at that commit: line numbers and the log calls will have moved.

Source: [spec](../spec.md), M4. Discovery: [work/11/discovery.md](../work/11/discovery.md), with the split point, the arguments of each ending and the proposed names.
Decisions:
- The split point is right after the step's `didHandle` hook. Everything before it is shared by the three endings and none of them skips any of it.
- The two deferred statements at the top of the step (the handled count and the revision bump) stay in the step: they must cover every exit and run after the last suspension.
- The increment of the foreground order stays where it is, after the foreground notice is accepted (which compares against the old value) and before the first suspension (a notice stamped during the write would otherwise be refused). It gets a comment saying both.
- The check for a stopped dispatcher keeps its place in each ending. The spec said it comes after the state write in all three; in a quit it comes before the restores and so before the write.
- A quit keeps saving no variant or profile settings. Whether that is deliberate is not written anywhere; a quit changes neither, so it cannot be seen. The quit's doc comment says so.
- If Issue 10 leaves the state write and the settings saves as one call, the two non-quit endings call it directly and no fourth helper is added.

## Problem and evidence

At eb97bf0a the quit is an early return in the middle of the step, and the other two endings are the branches of a final `if`. ADR-0005's rule and its exception are readable only by following all three. A hand count puts the step at cognitive complexity 19 to 25 after Issues 04 (log architecture) and 10; measure it.

## Acceptance criteria

- [ ] **Three methods:** each ending is a private method whose doc comment states its order rule and names ADR-0005 where it applies. The step calls exactly one of them.
- [ ] **The comment on the foreground order** is there and says why it sits between the two points.
- [ ] **Measured:** `scripts/health.sh` shows the step's cognitive complexity before and after, recorded under `## Comments` and in the folder's README.
- [ ] **Nothing changes:** Issue 09's order test, log architecture Issue 04's pinning tests and every other existing test are unchanged and green. The Engine's initializer keeps its parameters.

## Comments

- 2026-12-03: Filed from the spec as `needs-triage` only because it waits, through Issue 10, for Issues outside this folder. No `E2E:` line: nothing changes on the desk.
