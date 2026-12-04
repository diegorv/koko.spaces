# 03: A table test pins what each Event answers to the four lists that Issue 04 replaces

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** Tests that hold a sample of every Event and, for each, today's answer to four questions: its log level, whether it is a switch, whether the unlaunched core takes it, and whether it announces that show all ended. A new Event breaks the test build until its answers are written there. Tests only.

Source: [spec](../spec.md), M2. Discovery: [work/03/discovery.md](../work/03/discovery.md), with today's full answer per list. Review: [work/03/ticket-review.md](../work/03/ticket-review.md).
Decisions:
- The expected values are exhaustive switches over `Event` inside the tests, with no `default:`, so the compiler asks about a new case.
- The level, switch and gate tables are one new file in the platform tests, which can reach both the core and the log line builder. The show-all rows join the core's existing show-all tests, which have the desk fixtures they need.
- No `@testable`: the private lists are seen through what they do. A switch adds the shown-before-and-after part to the processed line.
- The log text (`kind`) is not pinned: nothing in this effort touches it, and a literal would be one more copy of each line.
- The Engine's two lists (which events re-sync the numbered rule settings, which may save the chosen profile) belong to Issue 05, which has its own table.

## Problem and evidence

At eb97bf0a, `Event` has 53 cases and is not `CaseIterable`; no helper lists them all. The level and switch lists are already exhaustive switches in the log line builder; the named display, the pre-launch gate and the show-all announcement use `default:`. Existing tests pin the level for about 8 events.

The show-all answer can be seen only on an Event that really ends show all. Seventeen can: three end it silently (`showAll`, `launched`, `observed`) and fourteen announce it (the four switch events, `createWorkspace`, `newWorkspace`, `setBuildMode`, `toggleBuildMode`, `sendFrontWindow`, `moveShownWorkspace`, `moveWorkspaceToDisplay`, `swapShownWorkspaces`, `delete`, `applyArrangement`). Seven of the seventeen have a test today. For the other 36 events only the compiler holds the answer.

Multiple displays: the named-display, move, swap and two-display show-all rows run on built states only. None is tested by hand on two displays.

## Acceptance criteria

- [ ] **Every Event sampled:** one sample per case, names unique, and their count equal to a literal 53 written beside the samples, with a comment that a new case raises it. The expected switches force a new case's answers; only the literal reminds of its sample.
- [ ] **Level:** for every Event, all eight combinations of the three flags the level takes (the shown workspaces changed, the displays changed, the Event had effects).
- [ ] **Switch:** seen in the processed line for all 53. Samples with an optional display carry one, and `switchTo` and `switchToNumber` also have a row without.
- [ ] **Pre-launch gate:** on an unlaunched state, each of the 49 refused events returns no effects and leaves the state equal; each of the 4 accepted ones is shown to be taken. A refused sample that carries data carries data the Event would store if it were taken (non-empty rules and profiles at least), and the four accepted samples carry values that differ from the defaults. Otherwise a row passes whether the Event is refused or not.
- [ ] **Show all:** each of the seventeen events that can end show all is checked on a desk showing all, for the announcement or its absence, by a new row or by an existing test named in the Issue's notes. The ten with no test today get rows.
- [ ] **It guards:** each table is seen failing on one deliberate wrong edit of the list it pins (for the gate: the rule-settings event added to the accepted ones), then the edit is reverted. No file under `Sources/` changes.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: tests only.
- 2026-12-03: Ticket review applied: the sample check says what it can and cannot force, the gate rows carry payloads that would show a wrongly accepted Event, the level runs over all flag combinations, and the show-all rows name their seventeen events and moved to the core tests. Not verified by the review: whether an activation can end show all; if it can, it gets a row too.
- 2026-12-03: The named display is no longer pinned here. The owner chose on 2026-12-03 to drop the processed line's ` not connected` marker, and `log-architecture-2026-12-03` Issue 10 deletes the builder's `namedDisplay` list and the `connected:` parameter. This table therefore answers four questions, not five, and the named-display parts of [work/03/discovery.md](../work/03/discovery.md) (item (c) among them) no longer apply. Either landing order works: if this Issue runs first, `processed` still takes `connected:`, the rows pass any value, and Issue 10 there removes the argument.
