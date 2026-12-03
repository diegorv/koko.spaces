# 12: The reducer's `apply` is one line per Event, each naming its rule

**Status:** needs-triage
**Blocked by:** 04, 08

**What to build:** Every case of the reducer's `apply` calls one named rule. The thirteen cases that hold logic inline today move it into a method in the reducer file of their topic. `apply` stays one exhaustive switch and becomes the index of what koko can do. The replay fixture of Issue 07 is deleted at the end. koko behaves exactly as before.

**Order:** waits for `log-architecture-2026-12-03` Issues 02 and 03, which rewrite the observation case and add a parameter to `handle` and `apply`. The status moves to `ready-for-agent` when they are resolved. Issues 04 and 08 of this folder edit the same file (the pre-launch gate, the show-all announcement and the landed-park case) and land first.

Source: [spec](../spec.md), M5. Discovery: [work/12/discovery.md](../work/12/discovery.md), with a table of every case, the target file and a method name for each of the thirteen.
Decisions:
- One Issue, one `refactor:` commit per case family: first the eight cases that are one expression or one field, then the display-profiles change, the landed park, the four switch events, the observation and the launch.
- `handle` keeps its shape. What it does after the switch reads only the Event and the effects.
- In the observation case the query of log architecture Issue 03 must still be asked before the displays are adopted; the move keeps that order.
- Four cases are too long for one line at 120 columns and keep a `case` line and a `return` line.
- A helper that is private to the handle file and used only by the launch moves with it.

## Problem and evidence

At eb97bf0a `apply` is 181 lines with 50 case clauses for the 53 events. 37 clauses are already one call. Thirteen clauses (16 events, 103 lines) hold logic inline; five of them carry real logic: the launch (5 lines), the observation (18), the landed park (15), the switch group (11) and the display-profiles change (33). No inline case shares a local variable with another. Cyclomatic complexity is 76 and stays about 51 afterwards, since a flat switch counts each case; cognitive complexity goes from 32 to about 3. Both are estimates.

## Acceptance criteria

- [ ] **Each family guarded before it moves:** for each of the five cases with real logic, one deliberate wrong edit of the inline body is shown to fail an existing test, then reverted. A body that no test guards gets a test first, committed as `test:`.
- [ ] **One line per case:** no case of `apply` holds a statement other than the call of its rule, apart from the four that need two lines.
- [ ] **In its own file:** each moved rule sits in the reducer file of its topic, named in the style of its neighbours.
- [ ] **Nothing changes:** Issue 07's replay is green after every commit, and every existing test is unchanged and green.
- [ ] **The replay is deleted** in the last commit: the test, the fixture and any note on regenerating it.
- [ ] **Measured:** `scripts/health.sh` numbers for `apply` before and after are recorded under `## Comments` and in the folder's README.

## Comments

- 2026-12-03: Filed from the spec as `needs-triage` only because it waits for Issues outside this folder, which relay's `Blocked by` cannot name. No `E2E:` line: nothing changes on the desk. If it runs long, split it into the eight trivial cases and the five with real logic.
