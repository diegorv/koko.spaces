# 03: A live run judges the events of koko's own process only

**Status:** resolved
**Blocked by:** none

**What to build:**
- **The oracle.** The e2e oracle streams koko's events with `process == "KokoSpaces"` in its predicate, so lines another process logs under koko's subsystem, such as a `swift test` of this repo, never reach a scenario's checks.
- **The two readers that count failures.** The same term goes into the `log show` step of `skills/koko/SKILL.md` and into `scripts/smoke/unplug.py`.
- **Nothing else.** No Swift change.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 03). Cut at triage on 2026-12-03 to the process term, after the MVP review ([validate-03-04-09](../work/mvp-ranking/validate-03-04-09.md); [ranking](../work/mvp-ranking/ranking.md), sections 5 and 8). Replaces e2e-events-source Issue 01 (`.scratch/e2e-events-source/issues/01-a-swift-test-on-the-mac-logs-into-the-events-a-live-run-judges.md`).
Decisions: D10, the process half only, recommended and taken at triage. The test subsystem half is cut (see Comments).

## Problem and evidence

The harness reads koko's events with `log stream --level debug --style ndjson --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'` (`e2e/src/oracles/events.ts:119`), and its unit test pins that string (`e2e/src/oracles/events.test.ts:121`). The predicate names no process. koko's tests build Engines whose default `EventLog(.events)` logs under the same subsystem and category (`Sources/KokoPlatform/Engine/Engine.swift:208`), so while a `swift test` runs, its lines arrive in the run's events as if koko had logged them.

Live zones-01 runs on 2026-12-02 (koko 0.2.709-0354a05, the MacBook left of the AW2724HF), while another session ran `swift test` in the worktree `.worktrees/fix-status-menu-submenu-click`:

| Run | Events from KokoSpaces | Events from `swiftpm-testing-helper` | FAILed |
|---|---|---|---|
| 20261202-123906-a76ea74 | 268 | 22,690 | c5, c7, c8 |
| 20261202-125001-a76ea74 | 437 | 28 | c3, c8 |
| 20261202-125303-a76ea74 | 442 | 17,478 | c3 |

Each FAIL reads "koko moved windows again within 5 s" and quotes a test's event, for example `#6 newWorkspace queued 1 shown [37D8832A-…#0:1] -> [37D8832A-…#0:2]`, logged by `swiftpm-testing-helper`. 37D8832A-… is also the MacBook's real display UUID, which the tests use as a fixture, so a test line cannot always be told from koko's by its text; the process can. The relay runs `swift test` in a worktree for every Issue, so the clash recurs whenever an e2e run overlaps a relay run.

The same holds for the two readers that count `effect not carried out` over the whole subsystem:
- `skills/koko/SKILL.md:124`: `/usr/bin/log show --last 10m --info --predicate 'subsystem == "dev.diegorv.koko-spaces"'`. In 6 h of 2026-12-02, 991 of the 1,021 such lines came from the test runner ([validate-03-04-09](../work/mvp-ranking/validate-03-04-09.md), fact 2), so an agent following the skill chases `restore of window 1 (unknown app)` as a koko failure.
- `scripts/smoke/unplug.py:109`: `log show --predicate 'subsystem == "dev.diegorv.koko-spaces"' --start …`, which counts those lines too.

Checked on 2026-12-03: `log help predicates` lists `process` (string), and `log show --last 30m --predicate 'subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"'` returned koko's 25 lines. `KokoSpaces` is the bundle's executable (`scripts/bundle.sh:45`; the running app is `/Applications/koko.spaces.app/Contents/MacOS/KokoSpaces`).

Multiple displays: the predicate does not depend on displays. The evidence runs had two displays.

## Acceptance criteria

- [x] **The oracle** streams with `subsystem == "dev.diegorv.koko-spaces" AND category == "events" AND process == "KokoSpaces"`, and nothing else in its `log stream` arguments changes.
- [x] **The skill:** the `log show` step at `skills/koko/SKILL.md:124` carries `AND process == "KokoSpaces"`, and the sentence at `:127` that adds `AND category == "events"` still reads correctly with it.
- [x] **The smoke script:** `scripts/smoke/unplug.py:109` carries the same term, and `python3 -m py_compile scripts/smoke/unplug.py` passes.
- [x] **Tests, written first and seen failing:** the oracle unit test in `e2e/src/oracles/events.test.ts` (the `toEqual` at `:121`) expects the process term. It pins the predicate, which is what leaves another process's lines out; only a live run proves that `log stream` applies it.
- [ ] **Live, after the merge:** a zones-01 run while a `swift test` of this repo runs does not FAIL on the test's events.

E2E: zones-01

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: The evidence table and the live criterion come from e2e-events-source Issue 01, found while checking e2e-kh-bundle Issue 01 live. This Issue replaces it. Its criterion "a test shows a line from another process is left out" became the predicate-string test plus the live run, because the filtering is done by `log stream`, not by the oracle.
- 2026-12-03: Triaged to `ready-for-agent` on the owner's choice, cut as the MVP review proposed. Cut:
  - **the test subsystem** (`dev.diegorv.koko-spaces.tests` for the Engine, HUD and socket defaults): it changes labels, not volume, and the process term already covers every reader. "Tests that build a HUD" was wrong: no test builds `LiveHUD`;
  - **the recording sink:** no criterion here used it. It lands with the first Issue whose tests need it;
  - **the other docs** (`docs/swift.md:81`, `docs/manual-checks.md`, `docs/spec/persistence-and-recovery.md:242`): Issue 20 rewrites them around `koko log`.
  `work/03/discovery.md` was written for the uncut Issue; its triage note says what no longer applies.
- 2026-12-03: Not covered: the process term does not tell two koko builds apart (`work/persistence.md` L12). `processImagePath` of the build under test would; not needed while one koko runs at a time.
- 2026-12-03: The block this Issue put on 07-10 is soft (the new lines parse as `other`, and the oracle reads no level), so 07 and 09 no longer wait on it.

- 2026-12-03, branch `issue/03-keep-tests-out-of-kokos-unified-log`: docs(scratch): rewrite Issue 03 discovery for the process term; fix(e2e): the events oracle streams koko's own process only; fix: the koko skill and the unplug smoke read koko's own process only; docs(scratch): review Issue 03; docs(scratch): record review resolution for Issue 03. Deliver: Review round 1 (claude): APPROVED. It had no blocker, major or minor findings, so nothing needed fixing. Both nits were left as they are and recorded under "## Resolution" in .scratch/logging-audit-2026-12-02/work/03/review.md: - not fixed (nit): `skills/koko/SKILL.md:127`: the added sentence "The `process` term leaves out the lines koko's own tests log under the same subsystem." was not asked by the Issue. It is accurate and helps an agent understand the predicate, so keep it; noted only as a small doc addition beyond the criteria. - not fixed (nit): `.scratch/logging-audit-2026-12-02/work/03/discovery.md` (Plan, step 1) names `scripts/test-file.sh e2e/src/oracles/events.test.ts`, but that script only runs Swift files under `Tests/` (it exits 1 with "is not under Tests/"); the e2e file runs with `cd e2e && bun test src/oracles/events.test.ts`. Workflow record only; fix the wording if discovery is revisited. These nits are not tracked further. Checks: no code changed after the review, so no targeted checks were re-run. `relay after-review` returned [] (exit 0). Tests: exit=0 at 4a6e4f47 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/03-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/03/review.md, by claude).
