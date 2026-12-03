# 12: The reducer's `apply` is one call per Event, each naming its rule

**Status:** ready-for-agent
**Blocked by:** 04, 08

**What to build:** Every case of the reducer's `apply` is its `case` line and one line that calls a named rule. The cases that hold logic inline today move it into a method in the reducer file of their topic. `apply` stays one exhaustive switch and becomes the index of what koko can do. A replay recorded at this Issue's base guards the moves. koko behaves exactly as before.

**Order:** waits for `log-architecture-2026-12-03` Issues 02 and 03, which rewrite the observation case and add a parameter to `handle` and `apply`. Start it only after both have merged. A relay-lite build that picks this Issue before then must refuse it (`refused: true`) and change nothing. Issues 04 and 08 of this folder edit the same file (the pre-launch gate, the show-all announcement and the landed-park case) and land first.

Source: [spec](../spec.md), M5. Discovery: [work/12/discovery.md](../work/12/discovery.md), with a table of every case, the target file and a method name for each inline one. Review: [work/12/ticket-review.md](../work/12/ticket-review.md).
Decisions:
- The five cases with real logic are the point: the launch, the observation, the landed park, the four switch events and the display-profiles change. The eight small ones (two or three lines each) move only if the five are done with room left; if they stay, the notes say so.
- One `refactor:` commit per case family, so the review can read each move alone.
- Two lines per case, the `case` and the call. The cases that are already two lines are not joined into one: several would pass 120 columns, and joining the rest rewrites 74 lines for layout alone.
- `handle` keeps its shape. What it does after the switch reads only the Event and the effects.
- In the observation case the query of log architecture Issue 03 must still be asked before the displays are adopted; the move keeps that order.
- The switch group's rule takes the whole Event, as the existing switch-route query does, because a refused switch by number reads its number again.
- The two helpers private to the handle file move with their only caller: the first launch with the launch, the joining helper with the observation.
- Names: the three moved rules that resolve a display take it under the label the existing display lookup uses, so that none differs from an existing method only by the order or optionality of its labels. A call with the wrong labels would otherwise call itself. The delete keeps its fallback to the target display when the named one is gone; it does not use the lookup that refuses.

## Problem and evidence

At eb97bf0a `apply` is 181 lines with 50 case clauses for the 53 events. 37 clauses are already one call. Thirteen clauses (16 events, 103 lines) hold logic inline: the launch (5 lines), the observation (18), the landed park (15), the switch group (11), the display-profiles change (33) and eight small ones. No inline case shares a local variable with another.

The gain is real and small. About 80 lines of rules leave the dispatcher and sit beside their neighbours, and the handle file keeps only `handle`, `apply` and two display lookups. `apply` stays a 50-clause switch: its cyclomatic complexity goes from 76 to about 51, and its cognitive complexity from 32 to about 3 because it moves into the new methods, not because any goes away. Both are estimates. The review calls this a narrow tidy to do last.

Multiple displays: no behavior changes. The moved cases that concern several displays (the observation's display-change gate, the profiles change, and the focus, create, delete and switch cases that name a display) are tested on built states only; the owner has not tested them by hand on two displays.

## Acceptance criteria

- [ ] **A replay guards the moves, on this branch only:** before the first move, a test records, for the three seeds of the random sequence test, a digest of the encoded state and of every step's effects (design: part (A) of [work/07/discovery.md](../work/07/discovery.md)). It is recorded twice at the base, in two processes. If the two differ, it is dropped and the notes say which digest differed. It is seen failing on one deliberate wrong edit, compared after each family, and deleted with its fixture in the last commit, so the merge never brings it to `main`.
- [ ] **Each family guarded before it moves:** one deliberate wrong edit of each inline body fails an existing test and is reverted. The launch: treat every persisted state as not resumable. The observation: compute the settled test after the observation is applied. The landed park: drop the park-point test. The switch group: drop the "No workspace" announcement. The profiles change: drop the first-time guard. The notes name each edit and the test that failed. A body that no test guards gets a test first, committed as `test:`.
- [ ] **One call per case:** every case of `apply` that this Issue moves is its `case` line and one `return` line that calls its rule, and holds no other statement.
- [ ] **In its own file:** each moved rule sits in the file and under the name the discovery's table gives, with the renames above, or the notes say why not.
- [ ] **Nothing changes:** every existing test is unchanged and green after each family; the notes list the runs.
- [ ] **Measured:** the cyclomatic complexity of `apply` from `scripts/health.sh` and its cognitive complexity from `lizard -l swift -Ecognitive` on the handle file, before and after, recorded under `## Comments` and in the folder's README.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: nothing changes on the desk.
- 2026-12-03: Ticket review applied. Issue 07 no longer builds a replay, so this Issue records its own and deletes it on its branch. The "one line per case" of the spec became one call per case on two lines. The guard edits, the helper moves and the names are from the review. The status is `ready-for-agent` with a gate in the Order line: relay treats every status except `resolved` and `wontfix` as to do, so `needs-triage` held nothing back.
