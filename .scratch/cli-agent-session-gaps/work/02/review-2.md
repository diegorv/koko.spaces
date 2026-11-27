VERDICT: APPROVED

## Previous findings

| # | Previous severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `e2e/src/oracles/events.ts:119` now streams `--level debug`; `e2e/src/oracles/events.test.ts:103` matches. The zones scenarios wait for `/^#\d+ pointer\b/` (`e2e/scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts:82, 345, 437, 484`), which are `.debug` lines and now streamed. The spec does not yet say the oracle reads at debug (finding 2). |
| 2 | minor | resolved | `Sources/KokoPlatform/Engine/EventLogLine.swift:59-62`: `shownChanged` returns first, and `displaysChanged` is read only in the `.observed` case. The comment at :57 matches. The pre-fix line `if shownChanged \|\| displaysChanged` would return `.default` for `.activated` with `displaysChanged: true`, so the new test at `EventLogLineTests.swift:274-280` fails on the pre-fix code. I reasoned this from the old line and did not run it. |
| 3 | minor | resolved | `Tests/KokoPlatformTests/EventLogLineTests.swift:265-272` covers `.launched` (debug) and `.quit` (notice). Flipping either level fails one of these `#expect`s. |
| 4 | minor | resolved | `docs/spec/persistence-and-recovery.md:246` now names the kinds the tests cover. Each named kind has an assertion: switch (:211), observation (:217), activation (:229), pointer (:236), landed park (:247), launch and quit (:265), renumber and app rule (:254), displays-changed-only-for-observation (:274). |
| 5 | minor | resolved | `docs/manual-checks.md:337` now says `log stream --level debug`. The pointer, activated and unchanged-observed lines that check reads are `.debug` and need that level. |
| 6 | minor | rejection stands | `git diff main...HEAD -- e2e/bun.lock` is empty, and `git show main:e2e/bun.lock` has the same `"lockfileVersion": 2`. The failure predates this branch. It still blocks the e2e typecheck in this run (finding 1). |

## Acceptance criteria

- [met] Test first: `EventLogLineTests` covers `level(for:…)`, failing first because the function does not exist: — Tests cover every listed case (`EventLogLineTests.swift:211-272`), plus the launch, quit and displays-changed-only-for-observation cases added in this round. The red step is still not evidenced in history: 59c3b5a holds the tests and the implementation together, and the displays-changed test was written after the code. Its discrimination against the pre-fix code is reasoned above (row 2), not run.
- [met] Every `events` call site and the lifecycle lines above use the new levels, and a review reads each call site. — `Engine.swift:415` uses `EventLogLine.level(for:…)`. The other `events` call sites are `.notice`: `AppDelegate.swift:43`, `HotkeyService.swift:137`, `LiveHUD.swift:50`, `EffectDispatcher.swift:128, 133`. Lifecycle lines are `.notice`: `KokoSpacesApp.swift:82, 97, 108`, `Engine+Trust.swift:20, 28`, `LiveCommandSocketServer.swift:99, 120`, `SingleInstance.swift:15`, `TCCAccessibilityEntryResetter.swift:19`. `git diff main..HEAD -- Sources` shows each of these lines changed only in its level. No `logger.info` remains under `Sources`.
- [met] No existing log text changes: every existing `EventLogLineTests` expectation passes unedited. — `git diff main...HEAD -- Tests/KokoPlatformTests/EventLogLineTests.swift` has only added lines. The file passes at HEAD (relay record, below).
- [met] The "Event log" passage says what persists and how to read it. — `docs/spec/persistence-and-recovery.md:236` names the `.notice` lines and the `.debug` lines, the `log show --last 2h` read-back, and the `log stream --level debug` live read.
- [not met] The typecheck check and the full suite pass. — Met on the parts run here: `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0. Not met: `cd e2e && bun run typecheck` was not run, because `e2e/node_modules` is absent and the frozen install fails on the pre-existing lockfile (finding 1). The full suite is the ship driver's to run.

## Findings

1. [minor] `e2e/bun.lock:2` (environment, pre-existing): `cd e2e && bun run typecheck` cannot run here, so that step of the check command is unverified. This branch changes two string literals in e2e, and I see no type risk in them. Fix: the owner picks the bun version or regenerates the lockfile (a separate change). Then run `cd e2e && bun run typecheck` before delivery.
2. [nit] `docs/spec/persistence-and-recovery.md:236`: the "Event log" passage does not say the live events oracle (`e2e/src/oracles/events.ts`) streams at `--level debug`, as the round 1 fix suggested. Fix: add one clause naming the oracle and its level.
3. [nit] `Sources/KokoPlatform/Engine/EventLogLine.swift:53-57`: the doc comment reads as if the launch, activation, pointer, observation and landed-park exceptions also apply when `shown` or the displays changed. They apply only when nothing changed; a `.launched` with `shown` changed is `.default`. Fix: reword so the exceptions are stated for a line where nothing changed.
4. [nit] `.scratch/cli-agent-session-gaps/issues/02-useful-event-lines-persist-and-noise-stays-in-debug.md` (Files list): it omits `e2e/src/oracles/events.ts`, its test, and `docs/manual-checks.md`, which this branch changes. The main session may add them. This is a record, not code.

## Other checks

- Relay records (`check-records`, worktree clean at HEAD): two records, both exit 0. Cited from records: `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift` (EventLogLineTests, 7.3 s) and `bun test src/oracles/events.test.ts` run from `e2e` (events oracle). Test files cited: 2. Test files run by this review: 0.
- Build: `swift build --build-tests` exit 0 (log at /tmp/koko-issue02-build.log). Lint: `scripts/lint.sh` exit 0.
- No command stopped at its bound (no exit 124).
- Not run: `bun run typecheck` in `e2e` (finding 1); the full suite (ship driver); the live scenarios and `bun run e2e` (they need the Mac). `e2e/src/run.test.ts:230` matches `log stream --level` by a prefix, so the level change does not affect it. No test outside EventLogLineTests asserts a log level.
- Scope: the fix commits touch `e2e/src/oracles/` and `docs/manual-checks.md`, which the Issue's Files list omits. Both are needed by finding 1 and by round 1 finding 5, so I judge them in scope.

## Resolution

- Finding 1 (minor, environment, not fixed here): the owner must still pick the bun version or regenerate `e2e/bun.lock`, which this step does not change. Checked: the frozen install in the worktree fails with `Unknown lockfile version` at `bun.lock:2` (bun 1.3.14, same lockfile on main). In a scratch copy of `e2e/` outside the repo, a fresh `bun install` (new lockfile, not committed) and `bun run typecheck` exit 0. `e2e/bun.lock` is unchanged on this branch.
- Finding 2 (nit): fixed. `docs/spec/persistence-and-recovery.md` now names `e2e/src/oracles/events.ts` as reading the live stream at `--level debug`.
- Finding 3 (nit): not fixed (nit). The fix is a comment in a Swift file, which relay after-review counts as `code`, so it would need a re-review. The comment only misstates when the exceptions apply; behavior is unchanged.
- Finding 4 (nit): not fixed (nit). It is a record under `.scratch/`, which the main session may update.
- Findings 5 and 6: no change (review's own status: resolved, rejection stands).
- Full suite failure (ship driver): `e2e/src/fixtures/fixtures.test.ts` found that `e2e/src/fixtures/events.ts` (`announceLogged`) still expected `logger.info` for the announce line in `Sources/KokoPlatform/HUD/LiveHUD.swift`, which 76f4889 moved to `.notice`. Fixed: the fixture now expects `.notice`, matching the source. Checked: `fixtures.test.ts` and `oracles/events.test.ts` exit 0.
- `- not fixed (nit): \`Sources/KokoPlatform/Engine/EventLogLine.swift:53-57\`: the doc comment reads as if the launch, activation, pointer, observation and landed-park exceptions also apply when \`shown\` or the displays changed. They apply only when nothing changed; a \`.launched\` with \`shown\` changed is \`.default\`. Fix: reword so the exceptions are stated for a line where nothing changed.`
- `- not fixed (nit): \`.scratch/cli-agent-session-gaps/issues/02-useful-event-lines-persist-and-noise-stays-in-debug.md\` (Files list): it omits \`e2e/src/oracles/events.ts\`, its test, and \`docs/manual-checks.md\`, which this branch changes. The main session may add them. This is a record, not code.`
