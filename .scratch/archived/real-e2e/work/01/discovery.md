# 01 discovery: the e2e harness runs an empty scenario and writes its report

## Files that change

- `.gitignore:25` (end): add `e2e/node_modules/` and `e2e/out/`.
- `.agent-relay-lite/config.json:6,9`: `checks.setup` and `checks.suite` as the Issue's Notes give them; nothing else.
- Everything under `e2e/` is new: the Issue's **Files** list, one module per file.

## Plan (smallest change that meets every criterion)

1. Project files (`package.json`, `bunfig.toml`, `tsconfig.json`, `bun.lock`) copied from `aeroespace-spaces` with the Issue's values; `bun install` resolves `@types/bun` 1.4.5 and `typescript` 7.0.2.
2. `core/clock.ts`, then `core/poll.ts` + test (FakeClock makes every wait deterministic).
3. `core/guard.ts` + test: one named rule per refusal, pure function.
4. `core/proc.ts` + test: narrow `Spawner` interface (`cmd`, `cwd`, `env`, `stdin`, `timeout`, `killSignal` in; `pid`, `stdout`, `stderr`, `exited`, `signalCode`, `kill` out); the default adapts `Bun.spawn`. The wait for exit is `Promise.race(exited, until(...))`, the `until` aborted on exit, so a fast child returns at once and nothing sleeps outside `poll.ts`.
5. `report/model.ts`, `markdown.ts`, `json.ts`, `write.ts` + `report.test.ts`.
6. `dsl/scenario.ts` (types and constructors), `runner.ts`, `select.ts`, `lint.ts` + tests.
7. `scenarios/harness/harness-00-…scenario.ts`, the three static tests, `run.ts` + `run.test.ts`.

## Prior art

- Owner's suite `aeroespace-spaces`: `tsconfig.json`, `bunfig.toml`, `package.json` versions. Test style: `bun:test` `describe`/`test`, fakes passed as deps.
- No earlier Issue of this feature; nothing in this repo is TypeScript.

## Defaults taken (beyond the Issue's own)

- `osascript` with no `-e` (a script file or stdin) is refused as unclassifiable: its text cannot be read from the argv.
- `koko` read-only markers (`--help`, `--version`, `--dry-run`) count only before a `--` separator, so an operand named `--dry-run` cannot unlock a mutation; `koko` with no subcommand is treated as a mutation (refused before the backup).
- `defaults` and `agent-desktop` verbs are the first argv token after the program that does not start with `-` (`defaults -host <h>` skips its value).
- `open` is refused when any of its arguments names a protected app (covers `-a`, `-b` and a path alike).
- Proc's log records are buffered until `run.ts` has made the run folder, then appended to `logs/harness.ndjson` one line each; the git calls that name the run come before the folder exists.
- `T.runDir` is the run folder made before the scenarios run; `writeReport` creates it again idempotently.

## Risks

- Bun's `timeout` fires its own SIGTERM; proc's 1000 ms SIGKILL follow-up runs on its own clock, so the two can differ by one poll interval. Tested only with the fake spawner plus a real `/bin/echo`.
- TypeScript 7 (`tsc` native) is new; if it rejects module augmentation of `Ports`, the typecheck shows it at once.
