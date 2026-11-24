# 03 discovery: the koko driver and the independent oracles

Builds on `work/01/` (`core/proc.ts`, `core/poll.ts`, `dsl/scenario.ts` `Verdict`/`Ports`, `dsl/runner.ts` `EventsPort`/`unmet`) and `work/02/` (`safety/preflight.ts` `PreflightCheck`, `safety/fake-mac.ts`, `run.ts` live path). Only what differs is listed.

## Files that change

- New, as the Issue's **Files**: `drivers/koko.ts`, `oracles/{state,join,frames,events,desk}.ts`, `fixtures/{koko-state,koko-replies,events}.ts`, each with its test, and `fixtures/fixtures.test.ts`.
- `e2e/src/run.ts:139-160` (live path): `createKoko` + `kokoPreflight` appended to `defaultChecks`; `createEvents` started in `onStarted` (after preflight, before the lock and any input), awaited before the runner, stopped after `session.run()`; the runner gets `events`, `ports: { ...h.ports, koko }` and `unmet`; slices written to `<runDir>/logs/<id>.events.ndjson`, `events` set relative to the run folder so the report link works.
- `e2e/src/safety/fake-mac.ts:160-200` (test helper): answers the resolved app binary as well as the symlink, a full schema-6 ping and state (from the show-all fixture, made live), `koko <cmd> --help`, the preflight dry-run and `log stream`.
- `e2e/src/run.test.ts:94,107,111`: harness-00's spawn count grows by the koko preflight (ping, state, 24 probes, dry-run) and the log stream: 8 → 36.

## Plan (one commit each, test first)

1. `oracles/state.ts` + `fixtures/koko-state.ts`: combinator validator (`ContractDrift` with the key path), queries.
2. `drivers/koko.ts` + `fixtures/koko-replies.ts`: `mutate`, sugar, reads, waits, probe, `kokoPreflight`; `Ports.koko?` by augmentation.
3. `oracles/join.ts`, `oracles/frames.ts`, `oracles/events.ts` + `fixtures/events.ts`, `oracles/desk.ts`.
4. `fixtures/fixtures.test.ts`.
5. `run.ts` wiring, fake-mac, run.test.

## Merged code that differs from the Issue (merged code wins)

- `ping`, `state`, `templates` and `rules` take no `--json` (a usage error, `KokoCommandTests` offlineCommands), so the reads run bare and branch on the exit: 0 parse, 69 `KokoDown`, else `HarnessBug`. Their exit-69 errors have no JSON, so `KokoDown.code` is null there.
- Every command's `--help` prints the whole help (`KokoCommand.help`), and an unknown command's `--help` is a usage error (exit 2), so the probe works; `send`/`zone` look for `--window` on their own `koko send `/`koko zone ` usage line.
- `KokoCommandTests.specExits` has no `usage` or `path_too_long`; those exits come from its `outputs` table (2 and 69).
- `CommandErrorCode` has `protocol_mismatch` too (a server reply); the client-decided list keeps it as well.

## Defaults taken (beyond the Issue's own)

- Mutation flags go right after the command name, so they stay before any `--` (`MutationFlags.read` treats all after `--` as operands).
- Scenario boundaries for the event slices come from `unmet`, which the runner calls once per scenario it starts, in order; the runner is not changed.
- No `Frames` port exists until Issue 05, so `afterEachStep` stays the session's; Issue 05 wires `desk.check` with `owned` and `protectedApps`.
- A window counts as minimized when macOS lists it off screen (`onscreen: false`), since `MacWindow` has no minimized flag.
- A CLI call that times out (7 s) throws `KokoDown` with a null code.
- `needs.cli` naming a command outside the Contract table is reported as lacking, with no Issue number.

## Risks

- `log stream --style ndjson` keys and timestamp format are unverified until live run 1 (Issue 07).
- Event `at` uses the log's wall-clock timestamp and `mark()` the harness clock; both are `Date.now()` live.
