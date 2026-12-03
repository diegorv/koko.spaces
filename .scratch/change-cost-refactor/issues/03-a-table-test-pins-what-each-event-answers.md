# 03: A table test pins what each Event answers to the five lists that Issue 04 replaces

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** One test file with a sample of every Event and, for each, today's answer to five questions: its log level, whether it is a switch, the display it names, whether the unlaunched core takes it, and whether it announces that show all ended. A new Event breaks the test build until its answers are written there. Tests only.

Source: [spec](../spec.md), M2. Discovery: [work/03/discovery.md](../work/03/discovery.md), with today's full answer per list.
Decisions:
- The expected values are exhaustive switches over `Event` inside the test, with no `default:`, so the compiler asks about a new case.
- One file in the platform tests, which can reach both the core and the log line builder. No `@testable`: the private lists are seen through what they do (a switch adds the shown-before-and-after part to the processed line; a named display that is not connected adds `not connected`).
- The log text (`kind`) is not pinned: nothing in this effort touches it, and a literal would be one more copy of each line.
- The Engine's two lists (which events re-sync the numbered rule settings, which may save the chosen profile) are left to Issue 05. Seeing that an Event is *not* in them needs an Engine run per Event; the exhaustive switch of Issue 05 pins them at compile time.

## Problem and evidence

At eb97bf0a, `Event` has 53 cases and is not `CaseIterable`; no helper lists them all. The level and switch lists are already exhaustive switches in the log line builder; the named display, the pre-launch gate and the show-all announcement use `default:`. Existing tests pin the level for about 8 events.

One answer cannot be seen from outside for most events: the show-all announcement shows only on an Event that really ends show all.

## Acceptance criteria

- [ ] **Every Event sampled:** the file holds one sample of each of the 53 cases, and a check fails when a case has no sample.
- [ ] **Level:** all 53, in the three situations that decide it (nothing changed, the shown workspaces changed or the Event had effects, and for an observation whether the displays changed).
- [ ] **Switch and named display:** seen in the processed line for all 53.
- [ ] **Pre-launch gate:** on an unlaunched state, each of the 49 refused events returns no effects and leaves the state equal; each of the 4 accepted ones is shown to be taken.
- [ ] **Show all:** on a state that is showing all, each Event that ends it is checked for the announcement. The Issue's notes list the events whose answer could not be observed.
- [ ] **It guards:** each table is seen failing on one deliberate wrong edit of the list it pins, then the edit is reverted. No file under `Sources/` changes.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: tests only.
