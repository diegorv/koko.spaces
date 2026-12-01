# 10 discovery: run the four desk checks where a scenario step finishes

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, an eligible step can finish with all authored checks passing even if an unrelated owner's window moved. The production runner accepts additional verdicts (`e2e/src/dsl/runner.ts:279`), but the session hook returns an empty list (`e2e/src/safety/session.ts:254-257`). `createDesk()` (`e2e/src/oracles/desk.ts:33`) is only called from its unit tests. The original oracle issue explicitly deferred this integration (archived `real-e2e/issues/03-the-koko-driver-and-the-independent-oracles.md:138`).

This is the **lean** version, chosen by the owner: wire the existing oracle into production with the inputs that already exist. It does not redesign the oracle, add per-source availability, a process census, or touch the native kh reader. Detection only: `core/guard.ts` already refuses commands that would harm Herdr or T3 Code.

See [code evidence](evidence.md), [independent validation](validation.md) and [issue 10](../../issues/10-unwired-desk-oracles.md). The evidence and validation files describe the fuller design; where they go beyond this file, they are deferred, not required.

## Files that change

- `e2e/src/dsl/runner.ts`: pass the running scenario to `afterEachStep` (at least its `id` and `mayMove`) so the hook knows which bundles may move and when a new scenario starts. Keep the hook optional. Only completed steps call it (today's behaviour: skipped and cut steps never reach line 279); keep that.
- `e2e/src/dsl/scenario.ts`: one optional scenario field to opt out of desk sampling (for example `desk: "off"`), with a reason string shown in the report. Default is on.
- `e2e/src/safety/session.ts`: `afterEachStep` keeps `fresh = false`, then builds `DeskInputs` and returns `desk.check(inputs)`. Inputs, all from readers that already exist in the session:
  - `state`: the live `koko state` the session already reads (`koko.stateJson()`), parsed with the existing `oracles/state.ts` types.
  - `windows`, `displays`: the kh driver's existing `windows()` (title-free) and displays readers, converted to `MacWindow`/`MacDisplay` as `oracles/join.ts` and `oracles/frames.ts` expect.
  - `owned`: CG ids of the registry's window entries (`drivers/registry.ts` `guardFacts().ownedWindows`).
  - `mayMove`: the scenario's.
  - `protectedApps`: Herdr/T3 Code identities (pid + lstart) the run already read at preflight/registry start; read once per run, never re-read per step.
  - `alive`: the existing `lstartOf` (`safety/lock.ts`) compared with the saved lstart.
- One `createDesk()` per scenario (new instance when the scenario id changes), so owner-window history never carries across scenarios.
- `scenarios/harness/harness-00-the-report-and-nothing-else.scenario.ts`: opt out (report-only, zero spawns).
- `scenarios/build/build-01-koko-starts-with-nothing.scenario.ts`: while Koko is deliberately quit, there is no `koko state`. Lean rule: when Koko is not running, `afterEachStep` returns the two rows that need state (`desk.parked-not-visible`, `desk.owner-windows-still`) as INFO with "koko is not running", and still runs `desk.on-some-display` (treating every window as unmanaged) and `desk.protected-apps-running`. If that adds more than a few lines to `desk.ts`, opting build-01 out instead is acceptable; say which in the commit.

## Plan (test first, one commit each)

1. Production boundary test in `e2e/src/run.test.ts` (FakeMac through production main, `e2e/src/safety/run-harness.ts`): a two-step scenario with green authored checks and an unowned, unregistered Notes window outside `mayMove` at x=40 on step one and x=50 on step two. Read `report.json`: four desk rows on each completed step, `desk.owner-windows-still` FAIL on step two, the authored checks still PASS, scenario and run FAIL, non-zero exit, teardown completed. It fails today on the row count.
2. Runner: pass the scenario to `afterEachStep`; scenario field for opt-out. DSL unit test that the hook gets the scenario and is not called for skipped steps.
3. Session: build `DeskInputs` and return the four rows; one `createDesk()` per scenario. Make test 1 pass. Add a control: the same move inside `mayMove` passes; a move of exactly 2 pt passes.
4. harness-00 opt-out (test: zero extra spawns, no desk rows) and the build-01 Koko-not-running rule (test: no `koko state` call while Koko is quit, the INFO rows, no crash).

Targeted checks from `e2e/`: `bun test src/run.test.ts src/dsl/ src/oracles/desk.test.ts` and `bun run typecheck`.

## Defaults taken

- A reader that throws (kh, `koko state`) turns the four rows into CHECK with the reader named, and never fails the step by itself or aborts the run. The authored checks and earlier steps stay as they are.
- A latched owner/driver stop wins: when `shouldStop` already has a reason, the hook returns no rows.
- Desk rows use the runner's existing worst-status rule. No new gate or abort.

## Build re-check (at 53b1d367)

The file:line references above still hold (`session.ts:254-257`, `runner.ts:279`, `run.ts:360`). Choices made at build time:

- The session has no kh or registry, so `SessionDeps` gets an optional `desk` reader set (koko state, kh windows, kh displays, owned CG ids, protected apps, alive), wired in `run.ts` from `kokoCli`, `drivers.kh` and `drivers.registry` (protected apps: `registry.startSnapshot` filtered by `protectedBundles`). The session builds the inputs and owns the per-scenario `createDesk()`. No reader set (session-harness) keeps today's empty hook.
- Opt-out field: `deskOff?: string` (the reason), noted once on the scenario's first completed step. build-01 opts out (no `desk.ts` change); harness-00 opts out.
- FakeMac gets a default `kh displays` answer, so existing FakeMac runs through main (harness-01 and test scenarios) get passing desk rows instead of CHECK; their exact-row assertions now list the four desk rows.

## Deferred (not this Issue)

Per-source availability per row, a shared process census, PID/CG reuse handling, launch-restored owner windows, a pre-action baseline before step one (the first step seeds history, as `desk.ts` does today), nil-vs-empty reporting in the native kh reader (`e2e/native/kh/Windows.swift`), and coordination with Issues 11/12. Write a follow-up Issue if a desk run shows these matter.

## Risks / not done

A move during step one is not detected, because the first completed step seeds the history. The cost of sampling every step was not measured. Nothing here was run during discovery.
