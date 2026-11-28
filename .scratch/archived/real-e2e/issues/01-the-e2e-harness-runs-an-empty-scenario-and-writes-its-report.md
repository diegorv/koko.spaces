# 01: The e2e harness runs an empty scenario and writes its report

**What to build:** The skeleton of the real e2e suite (`.scratch/real-e2e/spec.md`), with nothing that touches the desk. A self-contained Bun + TypeScript project in `e2e/` gives:

- `core/proc.ts`, the only place that spawns a process, with `core/guard.ts` classifying every argv before it runs: the guard refuses any argv that could quit, close, kill or activate Herdr or T3 Code, every `pkill` and `killall`, and every argv it cannot classify;
- `core/clock.ts` and `core/poll.ts`, the only waits (`until`, `stable`), so the suite never sleeps blind;
- `dsl/scenario.ts`, the scenario shape the owner reads (story, catches, a start with `holds()` and `build()`, steps each with an owner-worded `why`, named checkpoints, `never`, `leaves`), with a runner and the filters `--only`, `--tag` and `--list`;
- `report/{model,markdown,json}.ts`: one model rendered as `report.md` for the owner and `report.json` for an agent, with the statuses PASS, FAIL, CHECK, SKIP and INFO and the section "Works as built, maybe not as you expect";
- static self-tests: only `proc.ts` spawns, only `poll.ts` sleeps, and every scenario passes a lint (an as-built checkpoint cites the spec; an "unchanged" checkpoint names the log line that proves koko handled the input);
- one scenario, `harness-00`, that touches nothing and proves the report end to end;
- the gate: `bun run e2e` refuses to run anything without `E2E_LIVE=1`, so a relay build can never drive the desk; `--list` works without it.

The harness's own tests join every Issue's checks (owner decision 18): `.agent-relay-lite/config.json` `checks.suite` becomes `swift test && cd e2e && bun test && bun run typecheck`.

**Files:** .gitignore, .agent-relay-lite/config.json, e2e/package.json, e2e/bun.lock, e2e/bunfig.toml, e2e/tsconfig.json, e2e/src/run.ts, e2e/src/run.test.ts, e2e/src/core/proc.ts, e2e/src/core/proc.test.ts, e2e/src/core/guard.ts, e2e/src/core/guard.test.ts, e2e/src/core/clock.ts, e2e/src/core/poll.ts, e2e/src/core/poll.test.ts, e2e/src/dsl/scenario.ts, e2e/src/dsl/runner.ts, e2e/src/dsl/select.ts, e2e/src/dsl/lint.ts, e2e/src/dsl/scenario.test.ts, e2e/src/dsl/select.test.ts, e2e/src/report/model.ts, e2e/src/report/markdown.ts, e2e/src/report/json.ts, e2e/src/report/write.ts, e2e/src/report/report.test.ts, e2e/src/static/no-spawn.test.ts, e2e/src/static/no-sleep.test.ts, e2e/src/static/scenario-lint.test.ts, e2e/scenarios/harness/harness-00-the-report-and-nothing-else.scenario.ts

**File notes:** Every file under `e2e/` is new. The spec's module list (spec §Architecture) names `dsl/scenario.ts` only; `dsl/runner.ts`, `dsl/select.ts`, `dsl/lint.ts` and `report/write.ts` split it so each part has its own tests. `e2e/bun.lock` is the lockfile `bun install` writes; commit it. `.gitignore` and `.agent-relay-lite/config.json` get the lines given in Notes and nothing else.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Read first: `.scratch/real-e2e/spec.md` §Owner decisions (1, 5, 6, 15, 18 and the implementer decisions below them), §Architecture with §Settle, §Scenario DSL and report, §Verification model; `.scratch/real-e2e/work/design/D1-harness.md` §1 (layout), §5 (DSL rules), §6 (report), §7 (self-tests); `.scratch/real-e2e/work/review/R3-safety-quality-slicing.md` §2.2 (positive control), §2.3 (as-built), §3 "01". Patterns to copy, as data: research note `.scratch/real-e2e/work/research/05-aerospace-e2e-patterns.md`, patterns 5, 10, 11, 12, 13; the owner's earlier suite at `/Users/diegorv/dev/workspace-ai/aeroespace-spaces` (`tsconfig.json`, `bunfig.toml`, `test/e2e/harness/report.ts`, `guard.test.ts`).
- Never run `bun run e2e` with `E2E_LIVE=1` in a relay build. Nothing in this Issue needs it: every check runs on fakes.

Project files:
- `e2e/package.json`: `{"name": "koko-spaces-e2e", "private": true, "type": "module", "scripts": {"e2e": "bun src/run.ts", "test": "bun test", "typecheck": "tsc --noEmit"}, "devDependencies": {"@types/bun": "^1.4.4", "typescript": "^7.0.2"}}`, the versions the owner's earlier suite uses (`aeroespace-spaces/package.json`; Bun 1.4.4 is installed). No runtime dependency. Issues 02 and 04 add their own scripts (`e2e:restore`, `e2e:build`).
- `e2e/bunfig.toml`: `[test]` with `root = "src"`, so `bun test` never collects `scenarios/` (the owner's suite does the same with `root = "test"`).
- `e2e/tsconfig.json`: the owner's suite's compiler options (`target`/`module` `ESNext`, `moduleResolution` `bundler`, `moduleDetection` `force`, `lib` `["ESNext"]`, `types` `["bun"]`, `strict`, `noUncheckedIndexedAccess`, `noFallthroughCasesInSwitch`, `resolveJsonModule`, `allowImportingTsExtensions`, `verbatimModuleSyntax`, `skipLibCheck`, `noEmit`), with `"include": ["src", "scenarios"]`, so the typecheck covers scenarios too.
- `.gitignore` gains `e2e/node_modules/` and `e2e/out/`. The existing `.build/` rule already covers `e2e/.build/` (where Issue 04 puts `kh`).
- `.agent-relay-lite/config.json`: `checks.suite` becomes exactly `swift test && cd e2e && bun test && bun run typecheck` (spec, What exists table; owner decision 18). Default taken: `checks.setup` becomes `swift package resolve && cd e2e && bun install --frozen-lockfile`. Decision 18 names only the suite, but `bun run typecheck` needs `typescript` installed in a fresh worktree, and `e2e/node_modules/` is ignored.

`core/clock.ts`:
- `interface Clock { now(): number; sleep(ms: number): Promise<void> }` (ms since the epoch), `realClock`, and `class FakeClock implements Clock` whose `sleep` advances `now` by `ms` and resolves at once, so every wait in the self-tests is deterministic.
- The only file allowed to call `setTimeout`, `setInterval`, `Bun.sleep` or `Bun.sleepSync`.

`core/poll.ts`, the only caller of `clock.sleep` (spec §Settle):
- `type Settled<T> = { ok: true; value: T; ms: number } | { ok: false; last: T | undefined; ms: number; what: string }`.
- `until<T>(probe: () => Promise<T | undefined>, o: { everyMs: number; capMs: number; what: string; clock?: Clock; signal?: AbortSignal }): Promise<Settled<T>>`: calls `probe` at once and then every `everyMs` until it returns a value; at the cap, or when `signal` aborts, `ok: false` with the last value seen.
- `stable<T>(read: () => Promise<T>, o: { reads: number; everyMs: number; capMs: number; same: (a: T, b: T) => boolean; what: string; clock?: Clock }): Promise<Settled<T>>`: returns once `reads` reads in a row are `same`; a different read restarts the count.
- Assertions are never retried. A cap that runs out is returned, never thrown; the caller reports it.

`core/guard.ts`, argv classification only (spec §Safety, Herdr guard, second layer; D1 §4; R3 §1 S1-1 and S2-9):
- `type GuardContext = { backupHeld: boolean }`; `classify(argv: readonly string[], ctx: GuardContext): { allow: true } | { allow: false; rule: string; reason: string }`. The program is `basename(argv[0])`.
- Protected apps: bundle ids `dev.herdr.app`, `dev.herdr.core`, `com.t3tools.t3code`; names matched case-insensitively anywhere in a token: `herdr`, `t3 code`, `t3code`.
- Refuse, each as its own named rule:
  - `pkill` and `killall`, whatever the arguments: they match by name, and the harness never kills by name;
  - `kill`, always, here; the Issue that first needs it opens it for a pid it registered, with a matching start time (R3 S2-9);
  - `osascript` whose script text (every `-e` value joined) holds `quit`, `close`, `kill`, `delete`, `activate`, `reopen`, `keystroke` or `key code` (word match, case-insensitive) and names a protected app; and any `osascript` that addresses an app by name (`tell application "…"`) instead of `application id "…"` (R3 S2-9);
  - `open` naming a protected app by `-a`, `-b` or path (activating Herdr would hand it the keyboard, R3 S1-1);
  - `sh`, `bash` or `zsh` with `-c`, `env`, `xargs`, `nohup` and `sudo`: their real argv cannot be classified;
  - `rm`, `rmdir`, `unlink`, `trash`, `srm`: files are deleted in-process only (Issue 02 adds `safety/fs.ts`);
  - `defaults write`, `defaults delete`, `defaults import`, `defaults rename` (Issue 02 opens the few it needs); `defaults read` and `defaults export` pass;
  - `agent-desktop` with `--headed`, or with a verb `press`, `type`, `drag`, `set-value`, `right-click`, or one starting with `key` or `mouse` (D1 §4; Issue 05 relies on this list);
  - a `koko` argv that is a mutation while `ctx.backupHeld` is false, so the owner's real state is never mutated before the backup (D1 §4). Not mutations: `ping`, `state`, `templates`, `rules`, any argv containing `--help` or `--version`, and any argv containing `--dry-run` (preflight's dry run comes before the backup). The program is `koko` when `basename(argv[0])` is `koko`.
- Everything else is allowed. The guard has no state of its own and spawns nothing.

`core/proc.ts`:
- `type RunResult = { argv: string[]; exit: number | null; signal: string | null; stdout: string; stderr: string; ms: number; timedOut: boolean }`.
- `interface Proc { run(argv: string[], o: { timeoutMs: number; stdin?: string; cwd?: string; env?: Record<string, string> }): Promise<RunResult>; start(argv: string[], o?: { cwd?: string }): Child; readonly spawned: number }` and `type Child = { pid: number; lines(): AsyncIterable<string>; stop(): Promise<void> }` (`start` is for long-lived children: Issue 02's `caffeinate`, Issue 03's `log stream`).
- `makeProc({ guardContext: () => GuardContext, spawn?, clock?, log? }): Proc`. `spawn` defaults to `Bun.spawn` and is a narrow injected interface so the tests use a fake. Every argv goes through `classify` first; a refusal throws `class Refused extends Error { argv; rule; reason }` and never reaches `spawn`.
- Timeout: `Bun.spawn`'s `timeout` with `killSignal: "SIGTERM"` (bun-types 1.4.4, `docs/runtime/child-process.mdx`, "Using timeout and killSignal"), then `poll.until` for the exit with a 1000 ms cap, then `SIGKILL` (R3 S1-1: a killed `kh` must get the chance to release its keys). `Child.stop()` does the same.
- `log` receives one record per run: `{ argv, exit, ms, timedOut, refused? }`; `run.ts` appends it to the run's `logs/harness.ndjson`. `spawned` counts every `run` and `start` that reached `spawn`.

`dsl/scenario.ts` (the shape; spec §Scenario DSL and report; D1 §5 rules):
- Default taken: the scenario is data, with steps and checks declared in arrays, not D1 §5's imperative `run(t)` body. The lint, `--list` and the rule "a declared checkpoint with no result is FAIL no result recorded" (D1 §6) then work without running anything.
- Types:
  - `type Status = "PASS" | "FAIL" | "CHECK" | "SKIP" | "INFO"` (exported from `report/model.ts`).
  - `type Verdict = { status: "PASS" | "FAIL" | "CHECK" | "INFO"; expected: string; actual: string; seenBy: string; tolerance?: string; facts?: string[]; shot?: string }`, with helpers `pass`, `fail`, `unsure` (gives CHECK) and `info`, each taking `{ expected, actual, seenBy, … }`.
  - `interface Ports {}`: later Issues add their drivers to it by module augmentation (`declare module "../dsl/scenario" { interface Ports { koko: Koko } }`) in their own files, so no Issue edits this file to add a driver.
  - `type T = { clock: Clock; ports: Ports; note(line: string): void; settled(s: { kind: "revision" | "log" | "frames" | "none"; ms: number; capped: boolean }): void; spawns(): number; runDir: string }`.
  - `type Driver = "cli" | "hotkey" | "drag" | "click" | "panel" | "menu" | "app" | "ax" | "none"`.
  - `type Check<C> = { name: string; expect: string; judge(t: T, ctx: C): Promise<Verdict>; gate?: boolean; asBuilt?: string } & ({ kind?: "plain" } | { kind: "unchanged"; handledBy: RegExp })`. `asBuilt` is a spec reference, `"<repo-relative path>.md"` or `"<path>.md#<heading text>"`, under `docs/spec/` or `.scratch/` (R3 §2.3).
  - `type Step<C> = { text: string; driver: Driver; why: string; run(t: T, ctx: C): Promise<void>; checks: Check<C>[] }`.
  - `type Fixture<C> = { kind: "nothing" | "fresh" | "after"; after?: string; holds(t: T, ctx: C): Promise<Verdict>; build(t: T, ctx: C): Promise<void> }`, with constructors `nothing()` (holds passes, build does nothing), `fresh()` (koko restarted on an empty state through the `freshStart` port Issue 02 provides) and `after(id, { holds, build })`.
  - `type Never<C> = { name: string; text: string; judge?(t: T, ctx: C): Promise<Verdict> }`: what the scenario must never touch, in plain words (the brief's "Never:" line); with a `judge`, it is checked after every step.
  - `type ScenarioDef<C extends object> = { id: string; title: string; story: string; catches: string; tags: string[]; needs?: { cli?: string[]; apps?: string[] }; start: Fixture<C>; mayMove: string[]; context(): C; steps: Step<C>[]; never: Never<C>[]; leaves: string }`. `mayMove` lists the bundle ids of owner windows the scenario may move (Issue 03's desk invariant reads it). `context()` makes the object the steps share, so a later step can use what an earlier one found.
  - `scenario<C extends object>(def: ScenarioDef<C>): Scenario` returns the definition with its type erased for the runner. A scenario module only calls `scenario(...)` at the top level and exports it as `default`; importing it has no other effect.
- Ids: `<family>-<nn>` (`harness-00`, `day-01`); files `e2e/scenarios/<family>/<id>-<slug>.scenario.ts` (spec §Architecture). Checkpoint names: `<id without the dash>.c<k> <kebab-name>`, for example `day01.c4 chrome-seated-right-half` (spec §Scenario DSL).

`dsl/runner.ts`: `runScenarios(selected: Scenario[], deps: RunnerDeps): Promise<ScenarioResult[]>`, with `RunnerDeps = { clock; ports: Ports; spawns(): number; runDir: string; events?: EventsPort; freshStart?(): Promise<void>; afterEachStep?(t: T): Promise<{ name: string; verdict: Verdict }[]>; unmet?(needs): string | null; shouldStop?(): string | null }` and `EventsPort = { mark(): number; waitFor(pattern: RegExp, o: { after: number; capMs: number }): Promise<boolean> }`. Issue 03 implements `EventsPort` and `afterEachStep` (the desk invariants), Issue 02 `freshStart` and `shouldStop`. Rules:
- Before a scenario: `unmet(needs)` returns a reason → the scenario is SKIP with it. `shouldStop()` returns a reason → this and every later scenario are SKIP "run stopped: <reason>" and the run's verdict is ABORTED.
- Start: `nothing` is recorded as "nothing to build". `fresh` calls `freshStart`; with no `freshStart` wired the scenario is SKIP "a fresh start needs the session of Issue 02". `after`: when the predecessor ran in this run with PASS and `holds()` passes, the desk is carried ("carried from <id>, verified"); otherwise `build()` runs, then `holds()`, and the start says why ("rebuilt, because <id> failed / was filtered out / did not hold: <actual>"). A `build()` that throws, or a `holds()` that fails after it, makes the scenario FAIL with that reason and every step SKIP "the start was not built". Default taken: D1 does not say what a failed build is; FAIL, because a CLI build that fails is a real failure.
- Steps in order. Before each, `shouldStop()`. `events?.mark()` is taken before `run`. A step whose `run` throws is FAIL with the error message as its reason; its own checks are SKIP "the step did not finish", and every later step is SKIP "because step <n> failed".
- Checks after the step's `run`. An `unchanged` check first calls `events.waitFor(handledBy, { after: mark, capMs: 3000 })`; when the line is not seen, or no `EventsPort` is wired, the check is CHECK "koko's handling of the input was not seen (handledBy /…/)" and its judge does not run (R3 §2.2: a lost key never passes as "nothing moved"). A judge that throws is FAIL with actual "judge threw: <message>". A `gate` check that is not PASS or INFO makes every later step SKIP "because gate <name> did not pass"; other checks never stop the scenario (D1 §5).
- After each step that finished: each `never` with a judge becomes a check named `never.<name>`, then `afterEachStep` adds its checks, all on that step.
- Status: a step is FAIL if it threw or any check is FAIL, else CHECK if any check is CHECK, else PASS; SKIP when skipped. A scenario is the worst of its steps and start (FAIL, then CHECK, then PASS), SKIP when skipped before its first step. INFO never changes a status (R3 §2.6). After the run, any declared check with no result is FAIL "no result recorded".

`dsl/select.ts`:
- `--only <glob>` (repeatable; `*` matches any run of characters; matched against ids), `--tag <tag>` (repeatable; keeps a scenario with any of the tags). Both given: the intersection. Default taken: the spec names the flags only; OR within `--tag`, AND between the two.
- Order: by id, then each scenario with an `after` moved behind its predecessor when both are selected. Issue 17 adds run profiles and their order.
- `--list` prints one line per selected scenario in run order, tab-separated: `<id>\t<title>\ttags: <comma list>\tstart: <nothing | fresh | after <id>>`, and exits 0.

`dsl/lint.ts`: `lintScenarios(entries: { scenario: Scenario; file: string }[], repoRoot: string): string[]` returns every problem as one sentence naming the scenario and the field:
- id matches `^[a-z]+-\d{2}$`, is unique, and the file is `scenarios/<family>/<id>-<slug>.scenario.ts` with `<family>` the id's prefix;
- `title`, `story`, `catches` and `leaves` are non-empty after trimming; `never` has at least one entry, each with a name and text; `mayMove` is an array;
- at least one step; every step has non-empty `text` and `why` and a known driver (checked at run time too, because modules are loaded); the last step has at least one check (D1 §5: no step after the last checkpoint);
- check names match `^<idNoDash>\.c\d+ [a-z0-9]+(-[a-z0-9]+)*$` and are unique in the scenario; every `expect` is non-empty;
- `asBuilt` matches `^(docs/spec/|\.scratch/)[^#]+\.md(#.+)?$`, the file exists under `repoRoot`, and a `#heading` names a Markdown heading line of that file (case-insensitive, `#` marks and surrounding spaces stripped);
- an `unchanged` check's `handledBy` is a `RegExp` that does not match the empty string (`!handledBy.test("")`), so `/.*/` cannot pass as a positive control;
- an `after` names a scenario that exists, and the `after` links have no cycle.

`report/model.ts` (D1 §6, spec §Scenario DSL and report):
- `type RunVerdict = "PASS" | "FAIL" | "CHECK" | "ABORTED"`: FAIL with any FAIL scenario, else CHECK with any CHECK, else PASS; ABORTED when the run stopped early, whatever the rest. SKIP and INFO do not fail a run.
- `type CheckResult = { name; expect; status: Status; expected; actual; seenBy; tolerance?; facts: string[]; shot?; asBuilt?; reason? }`, `type StepResult = { n; text; driver; why; status; ms; settle?; checks: CheckResult[]; notes: string[]; reason? }`, `type ScenarioResult = { id; title; story; catches; tags; status; ms; start: { kind: "nothing" | "fresh" | "carried" | "rebuilt"; why: string }; reason: string | null; never: string[]; steps: StepResult[]; leaves; events: string | null }`.
- `type RunReport = { schema: 1; runId; verdict: RunVerdict; abortReason: string | null; banners: string[]; header: { startedAt; finishedAt; ms; git: { sha; dirty: boolean }; filters: string[]; facts: string[] }; counts: Record<Status, number> /* scenario statuses */; scenarios: ScenarioResult[]; asBuilt: { scenario; check; expect; actual; ref; status }[]; leftovers: { ownerWindowsNotRehomed: string[]; appsNotRelaunched: string[]; settingsNotRestored: string[]; restoreMismatch: string[]; other: string[] }; probeFacts: string[]; teardown: string[] }`. Later Issues fill `facts` (koko version, `kh` stamp, displays), `banners`, `leftovers`, `probeFacts` and `teardown`; this Issue leaves them empty.
- `asBuilt` is derived from the checks that carry `asBuilt`, so a line can never be listed without its reference.

`report/markdown.ts`, in this order (spec §Scenario DSL and report):
1. `# koko e2e run <runId>`, each banner as a `> **<banner>**` line, then `Verdict: **<verdict>**` with the scenario counts and the total time, then bullets for the date, `Git: <sha> (clean|dirty)`, the filters and each header fact.
2. `## Summary` with `| Scenario | Title | Result | Checks ✔/✘/? | Time |` and one row per scenario.
3. Per scenario: `## <id>: <title>`, `Story:`, `Catches:`, `Start:`, `Never:` (the texts joined with `; `), then numbered steps `<n>. <text> (<driver>: <why>), <status>[, settled in <ms> ms]`, each followed by its checks: `✔ <name>: <expect>: <actual>` (plus the tolerance when given) for PASS, `ℹ <name>: <actual>` for INFO, `– <name>: skipped, <reason>` for SKIP, and for FAIL (`✘`) and CHECK (`?`) the three-line form of D1 §5: the first line `<symbol> <name>: <expect>`, then `  expected  <expected>`, `  actual    <actual>`, `  seen by   <seenBy>`. Screenshots as relative links. Then `Leaves:`.
4. `## Works as built, maybe not as you expect`: `- <scenario> <check>: <expect>: <actual>. As built: <ref> (<status>)`, or `None in this run.` (owner decision 15).
5. `## Leftovers`, one bullet per leftovers list (`none` when empty); `## Probe facts`; `## Teardown`.

`report/json.ts`: `JSON.stringify(model, null, 2) + "\n"`; `report/write.ts`: `writeReport(model, { runsRoot, latestLink })` writes `<runsRoot>/<runId>/report.md` and `report.json`, creates `logs/` and `shots/` beside them, and points `latestLink` at the run folder by creating a symlink under a temporary name and renaming it over the old one (a rename, never a delete). Reports live in `~/Library/Application Support/koko-spaces-e2e/runs/<runId>/` with `e2e/out/latest` the symlink (spec, implementer decisions), not D1's `e2e/out/<runId>`.

`run.ts`:
- `main(argv: string[], env: Record<string, string | undefined>, deps?): Promise<number>`, with `deps` injecting the proc, the clock, the scenario loader, `runsRoot`, `latestLink` and the repo root, so `run.test.ts` drives it in-process.
- `--list` (with any filters) prints the list and returns 0, with or without `E2E_LIVE`.
- Anything else without `env.E2E_LIVE === "1"` prints on stderr `koko e2e: the live suite drives this Mac's desk. Set E2E_LIVE=1 to run it; a relay build never does. --list works without it.` and returns 2, before loading the runner or spawning anything (spec §Safety, Run lock; R3 S1-2).
- Unknown flags print usage and return 2. With `E2E_LIVE=1`: load scenarios with `Bun.Glob("scenarios/**/*.scenario.ts")`, select, read the git sha (`git rev-parse --short=7 HEAD`) and dirty flag (`git status --porcelain --untracked-files=no` non-empty) through `proc`, run, write the report, print its path, and return 0 for PASS and 1 for any other verdict. Default taken: the spec gives no exit codes for the run; 0 for PASS, 1 otherwise, 2 for usage and the gate.
- `runId` is `YYYYMMDD-HHMMSS-<sha7>` in local time (D1 §6), with `nogit` when git fails.

`harness-00` (`e2e/scenarios/harness/harness-00-the-report-and-nothing-else.scenario.ts`):
- title "The harness writes its report and touches nothing"; story: before any scenario drives the desk, the owner needs to see that a run says what each step was for and what it saw; catches: a report that drops a step, a checkpoint or its reason, or a harness that spawns a process when the scenario asked for none; tags `["harness"]`; `start: nothing()`; `mayMove: []`.
- One step, "Read the harness clock twice", driver `none`, why "the owner wants each step's reason in the report before trusting any scenario". Checks: `harness00.c1 clock-moves-forward` (the second reading is not earlier than the first), `harness00.c2 nothing-spawned` (`t.spawns()` is the same before and after the step), `harness00.c3 run-folder` (INFO: the run folder's path).
- `never: [{ name: "no-process", text: "no process is spawned and no key, click or drag is posted", judge: spawns unchanged since the scenario started }]`; leaves: "the desk as it was; nothing was touched".

Static self-tests (`e2e/src/static/`), each scanning every `.ts` file under `e2e/src` and `e2e/scenarios` (not `node_modules`), excluding the test file itself:
- `no-spawn.test.ts`: `Bun.spawn`, `Bun.spawnSync`, `Bun.$`, `node:child_process`, `child_process`, `execSync`, `execFile` appear only in `src/core/proc.ts` (D1 §4).
- `no-sleep.test.ts`: `setTimeout(`, `setInterval(`, `Bun.sleep`, `Bun.sleepSync`, `Atomics.wait` appear only in `src/core/clock.ts`, and a call `.sleep(` only in `src/core/poll.ts` and `src/core/clock.ts` (spec §Settle). Tests are scanned too: they use `FakeClock`.
- `scenario-lint.test.ts`: every scenario under `e2e/scenarios` passes `lintScenarios`; a table of bad scenarios built in the test is rejected; no file under `e2e/scenarios` has a name bun would collect as a test (`.test.`, `_test.`, `.spec.`, `_spec.`).

Test first (each fails before the change):
- `core/guard.test.ts`: "pkill and killall are refused whatever their arguments"; "kill is refused"; "an osascript that quits, closes, kills or activates Herdr or T3 Code is refused, by bundle id or by name"; "an osascript that addresses an app by name instead of by id is refused"; "open of Herdr or T3 Code is refused"; "a shell -c string, env, xargs, nohup and sudo are refused because their argv cannot be classified"; "rm, rmdir, unlink and trash are refused"; "defaults write, delete, import and rename are refused, and defaults read and export pass"; "agent-desktop --headed and its input verbs are refused"; "a koko mutation is refused until the backup is held, and ping, state, templates, rules, --help, --version and --dry-run pass"; "git, ps and an osascript that asks whether an app id is running pass".
- `core/proc.test.ts`: "a refused argv never reaches the spawner and throws Refused naming the rule"; "run returns exit, stdout, stderr and ms from the spawner"; "a run past its timeout is sent SIGTERM, then SIGKILL after one second, and reports timedOut"; "start streams stdout lines and stop ends the child"; "the spawn counter counts every run and start that reached the spawner"; "proc runs /bin/echo for real and returns its output".
- `core/poll.test.ts`: "until returns the first value the probe gives, with the ms it took"; "until gives ok false with the last value and what it waited for when the cap runs out"; "an aborted until stops at the next poll"; "stable returns after the given number of equal reads in a row"; "stable restarts its count when a read differs, and gives ok false at the cap with the last read".
- `dsl/scenario.test.ts`: "steps run in order and each check's verdict is recorded with its expected, actual and seen by"; "a step that throws fails, and its checks and the remaining steps skip with the reason"; "a gate check that does not pass skips the remaining steps"; "an unchanged check whose handledBy line is not seen is CHECK and its judge does not run"; "an unchanged check whose handledBy line is seen runs its judge"; "a judge that throws is FAIL with the error as actual"; "never rules with a judge are checked after every step"; "a carried start is used only when the predecessor passed and holds passes, otherwise build runs and the start says why"; "a start whose build fails fails the scenario and skips its steps"; "a scenario whose needs are unmet is SKIP with the reason"; "a fresh start with no fresh-start port is SKIP with the reason"; "a stop request skips the remaining scenarios and the run is ABORTED"; "INFO checks never change a status".
- `dsl/select.test.ts`: "--only takes globs on ids, --tag keeps scenarios with any given tag, and both together keep the intersection"; "a scenario runs after the one it carries from, otherwise in id order"; "--list prints one tab-separated line per selected scenario in run order".
- `report/report.test.ts`: "the JSON report parses back to the same model"; "the Markdown report opens with the verdict and the summary table, then one section per scenario"; "a failed or unsure check prints expected, actual and seen by on three lines"; "as-built checks are listed again under Works as built, maybe not as you expect, each with its spec reference"; "the leftovers, probe facts and teardown sections say none when empty"; "the run verdict is FAIL with any FAIL, CHECK with any CHECK and no FAIL, ABORTED when stopped, else PASS"; "writing a report creates report.md, report.json, logs and shots in the run folder and points the latest link at it".
- `static/no-spawn.test.ts`: "only core/proc.ts spawns a process". `static/no-sleep.test.ts`: "only core/clock.ts uses a timer and only core/poll.ts sleeps". `static/scenario-lint.test.ts`: "every scenario passes the lint"; "the lint rejects a missing story, catches or leaves, an empty never, a step without a why, a last step without a check, a bad or repeated checkpoint name, an as-built reference to a missing file or heading, an unchanged check whose handledBy matches the empty line, and an after that names no scenario or makes a cycle"; "no file under scenarios has a name bun collects as a test".
- `run.test.ts`: "without E2E_LIVE=1 the run refuses with exit 2 and spawns nothing"; "--list works without E2E_LIVE and prints harness-00"; "with E2E_LIVE=1 harness-00 passes and writes report.md and report.json, and the scenario spawns nothing" (fake proc for git, temp `runsRoot` and `latestLink`).

- [x] Test first: every case named under Test first fails before the change and passes after.
- [x] `cd e2e && bun test` passes, including the three static self-tests, and `bun run typecheck` passes with `strict` and `noUncheckedIndexedAccess`.
- [x] `cd e2e && bun run e2e --list` prints exactly `harness-00\tThe harness writes its report and touches nothing\ttags: harness\tstart: nothing` and exits 0.
- [x] `.agent-relay-lite/config.json` has `"suite": "swift test && cd e2e && bun test && bun run typecheck"` and `"setup": "swift package resolve && cd e2e && bun install --frozen-lockfile"`; every other key is unchanged.
- [x] `.gitignore` has `e2e/node_modules/` and `e2e/out/`; `e2e/bun.lock` is committed.
- [x] `e2e/bunfig.toml` sets `[test] root = "src"`; `e2e/tsconfig.json` includes `src` and `scenarios`.
- [x] No file under `e2e/` spawns a process outside `src/core/proc.ts` or sleeps outside `src/core/poll.ts` (the static tests prove it).
- [x] `run.test.ts`'s report for `harness-00` holds the step's `why`, the three checkpoints with their statuses, the summary row and the empty sections.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-24, branch `issue/01-the-e2e-harness-runs-an-empty-scenario-and-writes-its-report`: the Bun/TypeScript e2e harness (clock, poll, guard, proc, scenario runner, Markdown and JSON report, static self-tests, scenario lint) runs `harness-00` behind `E2E_LIVE=1`; the relay suite and setup include the harness. Review fixes: guard refuses osascript shell strings (also JXA `doShellScript`), wrapper programs (`nice`, `time`, `timeout`, `exec`, `arch`, `command`, `caffeinate` with an operand, `find -exec`), launchctl stops of Herdr or T3 Code and domain-wide bootout/reboot; `start` drains stderr; a skipped scenario names what it comes after; `|` escaped in the summary table. Tests: full `swift test` at 97636cc exit 0 (1129 tests in 80 suites and 395 in 44 suites passed); `cd e2e && bun test` 74 pass, 0 fail; `bun run typecheck` exit 0. Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED, round 3 APPROVED (one minor and one nit left open: `find -delete` and the `login/` and trailing-slash launchctl domains).
