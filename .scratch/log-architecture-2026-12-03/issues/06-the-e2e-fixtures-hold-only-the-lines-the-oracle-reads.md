# 06: The e2e fixtures hold only the lines the oracle reads

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** `e2e/src/fixtures/events.ts` keeps a fixture for a log line only when the events oracle must classify it: a line the oracle parses (`#<n> …` processed lines, `hotkey`/`url` lines, `announce on`, `dropped park of window`), or a line that starts like one of those and must not be taken for it. The groups that exist only to assert "this line parses as `other`" go, with their tests. One structural test takes their place: a line that starts with a digit is `other`. That the oracle streams only category `events` is already tested through its stream predicate (`e2e/src/oracles/events.test.ts:156`), and the parser takes no category. No Swift file, no builder, no spec and no scenario changes.

Source: the log architecture review ([work/evaluation.md](../work/evaluation.md), costs C3 and C4), which called these fixtures accidental and weighed only a separate log category (O7) as the remedy. The 2026-12-03 audit measured the cost and found this cheaper cut.
Decisions (added by the 2026-12-03 audit; the owner triaged the Issue on 2026-12-03, knowing it deletes tests):
- The spec texts and the Swift test literals stay. They are the log's catalogue for a person and the builders' real tests.
- O7 (a category of their own for the change, drag and stacking lines) stays closed: this cut gives the same gain without touching Swift or old day files.

## Problem and evidence

Measured at 0adecdf6 by importing the fixture and oracle modules; re-count at the run, since `logging-audit-2026-12-02` Issues 11 and 18 added more (`acted`, `tapAndHotkeys`).

- **Most fixtures prove only that the oracle ignores a line.** 93 of the 129 event fixtures parse as `other`, and 82 of them exist only for that assertion: `changed` (62), `dragged` (12), `stacked` (3), `quitTimeout` (1) and `accessibility` (4).
- **The oracle cannot read them by construction.** Its four shapes are anchored on `^#\d+ `, `^(hotkey|url) `, `^announce on ` and `^dropped park of window ` (`e2e/src/oracles/events.ts:38-41` on main), and the change, drag and stacking lines all start with the event number, a digit. `quitTimeout` is in category `termination` and the `accessibility` lines in `effects` and `observing`; the oracle streams only `category == "events"`.
- **No scenario reads them.** The only importers of these groups are `e2e/src/oracles/events.test.ts` and the fixture self-test.
- **They tax every log Issue.** `fixtures.test.ts` ties each fixture to a named Swift test and its literal, so a Swift test rename forces an e2e edit (7406ae25 edited `events.ts` only for that). `events.ts` took +203/−7 lines across 11 commits of the logging audit, every added fixture parsing as `other`. This folder's Issues 01, 02 and 03 each carry a criterion about these copies.

Multiple displays: no behavior changes.

## Acceptance criteria

- [ ] The run first lists, for every exported group of `events.ts`, how many fixtures the oracle parses and how many are `other`, and which `other` fixtures share a prefix with a parsed shape. That list is in the build's report and in the Issue's final comment (delivery is a merge, with no PR).
- [ ] `changed`, `dragged`, `stacked`, `quitTimeout`, `accessibility` and any other group whose fixtures all start with a digit or belong to a category other than `events` are deleted, with the tests in `e2e/src/oracles/events.test.ts` that only loop over them. At 3f0656a8 that also takes `acted` and `tapAndHotkeys` (the oracle never streams `mouse-tap` or `hotkeys`). Only whole groups go: `tested` stays whole, with the fixtures in it that parse as `other` and their tests.
- [ ] An `events` fixture that starts like a parsed shape and must stay `other` stays, with its test; the list of the first criterion names each one, or says there is none (at 3f0656a8 there is none).
- [ ] One new test in `events.test.ts` shows that a line starting with `<digits> ` is `other` whatever follows, with three literal examples (a change line, a drop line, a stacking line) written in the test itself.
- [ ] The header comment of `events.ts` states the rule: a fixture is for a line the oracle parses, for an `events` line that shares a prefix with one, or for one of the `EventLogLineTests` texts kept in `tested`.
- [ ] `cd e2e && bun test && bun run typecheck` passes. `bun run e2e --profile full --list` lists the same scenarios as before.
- [ ] Nothing under `Sources/`, `Tests/` or `docs/spec/` changes.

## Comments

- 2026-12-03: Filed by the audit of this folder at b1b32487. No discovery file. If this lands before Issue 02, Issue 02 adds no fixture for its new reason; Issues 01 and 03 lose nothing (their "fixtures unchanged" criteria then cover fewer fixtures). No `E2E:` line: harness self-tests only.
- 2026-12-03: Triaged to `ready-for-agent` by the owner.
- 2026-12-03: After a second audit, the criteria no longer contradict each other: the refused hotkey fixtures go with `tapAndHotkeys`, `tested` stays whole, and the list goes in the report, not a PR. Counts at 3f0656a8: 144 fixtures, 108 of them `other`. Run this Issue first in the folder (`/relay-lite:run log-architecture-2026-12-03 06`), so Issue 02 adds no fixture to a group this Issue deletes. Issue 10 later removes three fixtures of `tested`.
