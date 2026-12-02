# 03: A live run judges koko's own events only, and `swift test` no longer logs into them

**Status:** needs-triage
**Blocked by:** none

**What to build:** A live run reads koko's events through a predicate that names koko's process, so lines another process logs under koko's subsystem, such as a `swift test` of this repo, never reach the scenario's checks. Tests that build an Engine, a HUD or a socket server stop logging under koko's subsystem, and a test sink that reads back what an `EventLog` wrote becomes available to later Issues. The docs that tell a reader how to read koko's log give one predicate, with the process.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 03). Replaces e2e-events-source Issue 01 (`.scratch/e2e-events-source/issues/01-a-swift-test-on-the-mac-logs-into-the-events-a-live-run-judges.md`).
Decisions: D10 (tests log under `dev.diegorv.koko-spaces.tests`, and every predicate adds `process == "KokoSpaces"`; both): recommended, open at triage.

## Problem and evidence

The harness reads koko's events with `log stream --level debug --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'` (`e2e/src/oracles/events.ts:119`). The predicate names no process. koko's tests run the Engine, which logs its events under the same subsystem and category, so while a `swift test` runs, its lines arrive in the run's events as if koko had logged them.

Live zones-01 runs on 2026-12-02 (koko 0.2.709-0354a05, the MacBook left of the AW2724HF), while another session ran `swift test` in the worktree `.worktrees/fix-status-menu-submenu-click`:

| Run | Events from KokoSpaces | Events from `swiftpm-testing-helper` | FAILed |
|---|---|---|---|
| 20261202-123906-a76ea74 | 268 | 22,690 | c5, c7, c8 |
| 20261202-125001-a76ea74 | 437 | 28 | c3, c8 |
| 20261202-125303-a76ea74 | 442 | 17,478 | c3 |

Each FAIL reads "koko moved windows again within 5 s" and quotes a test's event, for example `#6 newWorkspace queued 1 shown [37D8832A-…#0:1] -> [37D8832A-…#0:2]`, logged by `swiftpm-testing-helper`, or `#8 swapShownWorkspaces from D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0`, a fixture display. 37D8832A-… is also the MacBook's real display UUID, which the tests use as a fixture, so a test line cannot always be told from koko's by its text alone; the process can.

Every other check of those runs passed, apart from c9, which is unsure in every run.

Displays: seen with two displays; nothing suggests it depends on them.

Measured on the Mac over 72 h (`work/persistence.md`): the test runner wrote 241,127 of the 243,476 lines under koko's subsystem. 216,987 of them are in category `events`, and 69,470 of those match the oracle's `processed` regex.

| ID | Where | Silent or broken today | Fix |
|---|---|---|---|
| P1-07 | `Sources/KokoPlatform/Engine/Engine.swift:208`; `Sources/KokoPlatform/HUD/LiveHUD.swift:26`; `Sources/KokoPlatform/CommandSocket/LiveCommandSocketServer.swift:50` | The defaults are `EventLog(.events)` and `EventLog(.socket)`, which log under the real subsystem. About 20 test files under `Tests/KokoPlatformTests` build an Engine and none passes `eventLog:`. The app passes its own (`KokoSpacesApp.swift:34, 105`), so only tests use the defaults | Tests use the test subsystem or the recording sink |
| P1-07 | `e2e/src/oracles/events.ts:119`; `e2e/src/oracles/events.test.ts:103` | The predicate has no process term, and the unit test pins it as it is | `AND process == "KokoSpaces"` in the predicate and in its test |
| M3 | `docs/swift.md:81`; `docs/manual-checks.md:37, 63, 363, 430`; `docs/spec/persistence-and-recovery.md:242`; `skills/koko/SKILL.md:124-127`; `scripts/smoke/unplug.py:109` | Three different `log stream` and `log show` forms, none with a process term. A reader running `log show` during a `swift test` reads fixture lines as koko's | One form, with the process term |

What this Issue cannot finish alone: the 19 bare `Logger` categories (`effects`, `trust`, `socket` lifecycle and the rest, listed in Issue 05) also log under the real subsystem whenever a test reaches them. By the 72 h count, 24,140 of the runner's 241,127 lines were outside category `events`. Issue 05 puts those calls behind `EventLog`, which can switch subsystem. Until then the check below is made on category `events`, the one the oracle reads.

## Acceptance criteria

- [ ] An Engine, a `LiveHUD` or a `LiveCommandSocketServer` built in a test with no explicit `EventLog` writes no line under `dev.diegorv.koko-spaces` in category `events`. It logs under the test subsystem, or into the recording sink.
- [ ] After `swift test`, `log show --last 10m --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'` shows no `swiftpm-testing-helper` line. (Section 8 states this check for the whole subsystem. That holds once Issue 05 has moved the bare Loggers.)
- [ ] The oracle streams with `subsystem == "dev.diegorv.koko-spaces" AND category == "events" AND process == "KokoSpaces"`, so a live run's events hold only lines koko's own process logged, whatever else logs under koko's subsystem during the run.
- [ ] The docs and the one script named above each carry `process == "KokoSpaces"` in their predicate, and give the live form the spec and the oracle use (`log stream --level debug`), so `docs/swift.md`, `docs/manual-checks.md` and `skills/koko/SKILL.md` no longer show three different incantations.
- [ ] A recording sink for tests exists: an `EventLog` over an `EventLogFile` in a temporary folder, read back after `finish()`, as `Tests/KokoPlatformTests/EventLogTests.swift` does by hand today. Later Issues use it.
- [ ] A live zones-01 run during a `swift test` of this repo does not FAIL on the test's events (live).
- [ ] Tests, written first and seen failing:
  - [ ] the oracle unit test for the predicate string (`events.test.ts`);
  - [ ] the recording sink itself: a line written through it is read back with its category, level and text, and the temporary folder is removed.
  The unit test pins the predicate, which is what leaves another process's lines out. Only the live run proves that the filter works; no fake stream can.

E2E: zones-01

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: The evidence table and the live criterion come from e2e-events-source Issue 01, found while checking e2e-kh-bundle Issue 01 live. This Issue replaces it. Its criterion "a test shows a line from another process is left out" became the predicate-string test plus the live run, because the filtering is done by `log stream`, not by the oracle.
