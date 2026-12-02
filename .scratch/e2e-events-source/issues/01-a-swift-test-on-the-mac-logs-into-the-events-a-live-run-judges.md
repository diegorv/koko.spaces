# 01: A `swift test` on the Mac logs into the events a live run judges

**What to build:** a live run judges koko's events only. Lines another process logs under koko's subsystem, such as a `swift test` of this repo running in another checkout, never reach the scenario's checks.

The harness reads koko's events with `log stream --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'` (`e2e/src/oracles/events.ts`). The predicate names no process. koko's tests run the Engine, which logs its events under the same subsystem and category, so while a `swift test` runs, its lines arrive in the run's events as if koko had logged them.

Live zones-01 runs on 2026-12-02 (koko 0.2.709-0354a05, the MacBook left of the AW2724HF), while another session ran `swift test` in the worktree `.worktrees/fix-status-menu-submenu-click`:

| Run | Events from KokoSpaces | Events from `swiftpm-testing-helper` | FAILed |
|---|---|---|---|
| 20261202-123906-a76ea74 | 268 | 22,690 | c5, c7, c8 |
| 20261202-125001-a76ea74 | 437 | 28 | c3, c8 |
| 20261202-125303-a76ea74 | 442 | 17,478 | c3 |

Each FAIL reads "koko moved windows again within 5 s" and quotes a test's event, for example `#6 newWorkspace queued 1 shown [37D8832A-…#0:1] -> [37D8832A-…#0:2]`, logged by `swiftpm-testing-helper`, or `#8 swapShownWorkspaces from D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0`, a fixture display. 37D8832A-… is also the MacBook's real display UUID, which the tests use as a fixture, so a test line cannot always be told from koko's by its text alone; the process can.

Every other check of those runs passed, apart from c9, which is unsure in every run.

Displays: seen with two displays; nothing suggests it depends on them.

**Blocked by:** none

**Status:** wontfix

- [ ] A live run's events hold only lines koko's own process logged, whatever else logs under koko's subsystem during the run.
- [ ] A test shows a line from another process is left out.
- [ ] A live zones-01 run during a `swift test` of this repo does not FAIL on the test's events (live).

E2E: zones-01

## Comments

- 2026-12-02: found while checking e2e-kh-bundle Issue 01 live.
- 2026-12-02: wontfix here. This work moves to logging-audit-2026-12-02 Issue 03 (`.scratch/logging-audit-2026-12-02/issues/03-keep-tests-out-of-kokos-unified-log.md`), which carries over this Issue's evidence, criteria and `E2E: zones-01` line. It also gives koko's tests their own subsystem, so a `swift test` stops logging under koko's.
