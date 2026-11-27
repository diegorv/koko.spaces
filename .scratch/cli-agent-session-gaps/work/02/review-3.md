VERDICT: APPROVED

## Previous findings

| # | Previous finding (review-2) | Status | Evidence |
|---|---|---|---|
| 1 | minor, environment: e2e typecheck cannot run in the worktree | still open (owner decision) | `cd e2e && bun install --frozen-lockfile` exits 1 at `e2e/bun.lock:2` ("Unknown lockfile version", bun 1.3.14). `e2e/bun.lock` is not in `git diff main...HEAD --stat`, so the failure predates the branch. The typecheck itself passes: in a scratch copy of `e2e/` outside the repo (`bun.lock` removed, fresh `bun install` exit 0), `bun run typecheck` (`tsc --noEmit`) exits 0. |
| 2 | nit, docs: name the events oracle's `--level debug` | resolved | `docs/spec/persistence-and-recovery.md:236` now says the e2e events oracle reads the live stream at `--level debug`. `e2e/src/oracles/events.ts:119` passes `--level debug`, which matches. |
| 3 | nit, `Sources/KokoPlatform/Engine/EventLogLine.swift:53-57`: the doc comment reads as if the exceptions also apply when `shown` or the displays changed | still open | Lines 53-57 are unchanged this round. The behavior is right: `level(for:)` returns `.default` for `shownChanged` before the switch (line 59). Wording only. |
| 4 | nit, record: the Issue's Files list omits the oracle, its test and `docs/manual-checks.md` | still open | The Issue file is unchanged this round. It is a record the main session may update. The list also omits `e2e/src/fixtures/events.ts`, which this branch changes. |
| 6 (round 1) | minor: `e2e/bun.lock` version | rejection stands | `e2e/bun.lock` is absent from `git diff main...HEAD --stat`. Same failure as row 1. |

Fix for the full-suite failure (reported by the ship driver, not a review-2 finding): resolved. `e2e/src/fixtures/events.ts:79` now expects `EventLogLine.logger.notice(...)`, and `Sources/KokoPlatform/HUD/LiveHUD.swift:50` is that line with `.notice`. `fixtures.test.ts` passes at HEAD (relay record, below).

## Acceptance criteria re-checked

- [met] Test first: `EventLogLineTests` covers `level(for:…)`, failing first because the function does not exist: — `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift` exits 0 at HEAD, 27 tests pass. The cases are at `EventLogLineTests.swift:211-272`. The red step is still not evidenced in history (59c3b5a holds tests and code together), as review-2 said.
- [met] Every `events` call site and the lifecycle lines above use the new levels, and a review reads each call site. — Re-checked after the fixture change: no `logger.info` under `Sources`. `AppDelegate.swift:43`, `HotkeyService.swift:137`, `EffectDispatcher.swift:128, 133` and `LiveHUD.swift:50` are `.notice`. `Engine.swift:414` is the `logger.log(` call, unchanged this round.
- [met] No existing log text changes: every existing `EventLogLineTests` expectation passes unedited. — `EventLogLineTests` passes at HEAD (27 tests, exit 0). No test file changed in the fix rounds since review-2: `git diff 53849e5..HEAD` lists only `docs/spec/persistence-and-recovery.md` and `e2e/src/fixtures/events.ts`.
- [met] The "Event log" passage says what persists and how to read it. — `docs/spec/persistence-and-recovery.md:236` names the `.notice` and `.debug` lines, the `log show --last 2h` read-back, the `log stream --level debug` live read, and the oracle's `--level debug`. Its kinds match `EventLogLine.level(for:)` (`EventLogLine.swift:58-72`).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exits 0 and `scripts/lint.sh` exits 0 in the worktree. `bun run typecheck` exits 0 in the scratch copy with a fresh install. Targeted tests pass (EventLogLineTests run here, two e2e files cited from records). The full suite is the ship driver's to run. The frozen install fails in the worktree (finding 1), so the typecheck here used different dependency versions.

## Findings

1. [minor] `e2e/bun.lock:2`: the frozen install fails (bun 1.3.14 reads `"lockfileVersion": 2` as unknown), so `cd e2e && bun run typecheck` cannot run in the worktree. Pre-existing on main, not caused by this branch and not a blocker. Fix: the owner picks the bun version or regenerates the lockfile as a separate change; then run `cd e2e && bun install --frozen-lockfile && bun run typecheck`.
2. [nit] `Sources/KokoPlatform/Engine/EventLogLine.swift:53-57`: the doc comment still reads as if the launch, activation, pointer, observation and landed-park exceptions also apply when `shown` or the displays changed. They apply only when nothing changed. Fix: state the exceptions for a line where nothing changed, e.g. "A line where `shown` or the displays changed is `.default`. Otherwise a launch, an activation, a pointer event, an observation or a landed park is `.debug`, and every other event is `.default`."
3. [nit] `.scratch/cli-agent-session-gaps/issues/02-useful-event-lines-persist-and-noise-stays-in-debug.md` (Files list): it omits `e2e/src/oracles/events.ts`, `e2e/src/oracles/events.test.ts`, `e2e/src/fixtures/events.ts` and `docs/manual-checks.md`, which this branch changes. Fix: the main session adds them to the list. This is a record, not code.

## Other checks

- Relay records (`check-records`, worktree clean at HEAD): `bun test src/fixtures/fixtures.test.ts` (e2e, exit 0) and `bun test src/oracles/events.test.ts` (e2e, exit 0). Test files cited from records: 2, both cited for the e2e fixture and oracle files. The record for `bun run typecheck` is exit 2 (the frozen install, finding 1) and is not used as evidence.
- Test files run here: 1 (`scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift`, exit 0). Other commands: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, `bun install --frozen-lockfile` exit 1 (finding 1), scratch `bun install` exit 0, scratch `bun run typecheck` exit 0. No command stopped at its bound (no exit 124).
- Not run: the full suite (ship driver); `bun test` for the other e2e files; the live scenarios and `bun run e2e` (they need the Mac). Not verified: the typecheck under the worktree's own lockfile (finding 1).
