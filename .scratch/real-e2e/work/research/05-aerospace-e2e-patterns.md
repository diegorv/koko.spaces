# Patterns from the aeroespace-spaces e2e suite

Source: `/Users/diegorv/dev/workspace-ai/aeroespace-spaces` (Bun/TS, `presets` CLI + daemon + Tauri app around AeroSpace). Read only; nothing was run. Paths below are relative to that repo. Docs: `docs/testing.md`; lessons: `.scratch/e2e/live-triage-2026-11-17.md`, `live-triage-2026-11-18.md`, `issues/17`, `issues/46`.

The suite is about 25k lines of TS under `test/e2e` (harness 8k). It is far larger than koko needs. The architecture is what to take, not the volume.

## Architecture

```text
test/live.ts                 describeE2E(name, body): skip unless PRESETS_E2E=1; lazy-imports session; runs preflight once per process
test/e2e/
  harness/
    session.ts               one run per process: preflight, temp dir $T, fresh binaries, caffeinate, report; block(suite, ids)
                             -> beforeAll baseline+restore log, check() with invariants, afterAll replay+verdict
    preflight.ts             read-only refusals (locked, asleep, extra monitors, HID idle < 20 s, TCC perms, stale restore file)
    shim/guard.ts            the `aerospace` shim on PATH: allow/refuse every call; exit 99 "REFUSED"; JSONL log
    windows.ts               register-then-open throwaways; pid + window id registry; openRealWindow/closeWindow/openKitty
    throwaway-window.swift   tiny AppKit app, 1x1 min size, title read from a file every 100 ms, built per run
    restore.ts / cleanup.ts  restore file (entries written BEFORE use), replay in fixed order, `bun run e2e:cleanup`
    baseline.ts              person-state snapshot + compare() after every check
    report.ts                rows.jsonl + report.md: PASS/FAIL/CHECK/SKIP, settle p50, leftovers, diff
    oracles.ts, drive.ts, fakes.ts, teardown.ts (signals, retire), bins.ts, home.ts (temp HOME)
    *.test.ts                unit tests of every one of the above, against fakes
  apply/ gather/ daemon/ lifecycle/ cli/ app/ contract/   one dir per product area
    live.ts   world()/checkWith(): per-check helpers (apply, settle, until, probe)
    steps.ts  thin wrappers: aerospace commands used to set a scene (float, minimize, scramble...)
    judge.ts  PURE judges: log parsers, call-order, `Steps` class that folds steps into one verdict
    fixtures.ts / texts.ts   scenario presets built from src/, expected strings imported from src/
    real-apps.ts + real-apps.test.ts   opt-in real apps; logic in a pure module with injected deps
    *.unit.test.ts           judges and fixtures unit-tested with fakes
```

## How the pieces work

- Scenario declaration: a block declares its check ids up front, then each check is `checkWith(b, id, {requires}, {presets}, async (w) => { open windows; act; w.steps.expect(name, problems[]) })`. A declared id with no row becomes `FAIL no result recorded`.
- Real apps: a purpose-built throwaway app (own pid, own title file) is the default. Real apps (VS Code, Chrome, kitty) are opt-in, one new window each, and only when the app already has a window.
- Ownership: every pid and window id is written to the registry and the restore file before any command names it. Teardown closes a window only if registered, still present and the same app. It kills a pid only if the start time and command still match.
- Desk snapshot/restore: `takeBaseline` before each block; `compare` after each check; restore log replayed in `afterAll` and by signal handlers.
- Judging: pure functions return `string[]` of problems; `Steps.expect(name, problems)` makes PASS or FAIL. Status worst-wins. Reasons are the non-PASS steps joined.
- Reporting: `report.md` has git sha (+ dirty flag), a count line, one row per check, settle times, leftovers, diff. Per-check `steps/<id>.txt` lists every step with its status.
- Gating: `PRESETS_E2E=1` for all live suites; extra vars per risky tier (see list below). Plain `bun test` collects the files and runs only fakes-based tests.

## Patterns worth porting (14)

1. **Two-level gate with a loud skip.** `describeE2E` skips the block without `PRESETS_E2E=1`, runs preflight once per process, prints `SKIP <name>: <reason>` and writes each reason into the report. `test/live.ts:19-34`. Opt-in sub-gates (`PRESETS_E2E_REAL_APPS`, `_LAUNCHD`, `_FULLSCREEN`) sit on top: `apply/real-apps.ts:23-26` takes `env`, `e2e` and `skip` as injected deps, so the gate is itself unit-testable (`harness/gate.test.ts` spawns a child `bun test` and expects `0 pass / 1 skip` vs `1 pass`). Koko: gate on one env var, and never let plain `swift test` touch the desktop.

2. **Read-only preflight that refuses with named reasons.** `harness/preflight.ts:54-145`. Checks: screen locked, display asleep, monitor count, permission dialog on screen, app under test already running, HID idle at least 20 s (`:30,105-109` via `ioreg IOHIDSystem`), TCC grants (each message names the Settings pane), leftover restore file. A refusal skips everything; an unmet requirement skips only checks that `requires` it. Koko: same list; the HID-idle check protects the owner from being typed into, and protects the run from the owner.

3. **Fresh binaries into a temp dir, never the dev build.** `harness/bins.ts`, `session.ts:98`. Builds the CLI and the throwaway app into `$T/bin`. Koko: build the app under test into the temp dir and record the git sha (plus a dirty flag) in the report header (`session.ts:88-91`).

4. **Register-before-use ownership.** `harness/windows.ts:195-245` (`openThrowaway`) records the new pid first, then the window id, in the registry file and restore file, then names them in commands. Windows are found by `--pid` rather than by title, so a stray window cannot be adopted. If any unregistered new window shows up in the sandbox, it aborts and leaves everything untouched (`:224-226`). Koko: assign ownership by pid, take a before/after window-list diff and abort on any stranger.

5. **A guard shim between the suite and the real tool.** `harness/shim/guard.ts` (`refusal()` at `:120-160`). The suite only ever reaches AeroSpace through a PATH shim that classifies each call: read-only passes; mutating calls pass only with `--window-id` of a registered window that sits on sandbox workspaces 6 or 7; a bare `focus` is refused because it acts on whatever is focused; `eval` is split and each command is checked. Refused calls exit 99 and are logged, and a REFUSED row inside a check fails the check. Koko has no CLI to shim; the equivalent is a single window-mover/AX-call wrapper that the e2e uses, which refuses any `AXUIElement` whose pid or window id is not registered. The idea to keep: enforcement lives in code between test and desk, not in test discipline.

6. **Window-level ownership predicates, not workspace-level.** Same file, `byWindowId` set (`guard.ts:~46-60`) lists verbs that need a registered id. Mutations are bound to ids from the registry AND to the current location (`where` is looked up live, `:151-153`). Koko: check both "is it mine" and "is it where I expect" on every move.

7. **Throwaway app built for testing.** `harness/throwaway-window.swift`. One AppKit window, `contentMinSize` 1x1, `isRestorable = false`, title re-read from a file every 100 ms (a test retitles it with a file write), quits when the window closes. Koko is Swift, so this is a near copy and the cheapest, safest source of windows with no minimum width. Lesson in issue 17: Finder throwaways left the owner's Finder at 100% CPU and imposed a 580 pt minimum width that distorted shapes. Never use a process that belongs to the owner.

8. **Person-state baseline compared after every check.** `harness/baseline.ts:83-193`, `compare` at `:142`. Snapshots window rows (workspace, layout, parent), sha256 of owner's config files, focus, dark mode, cursor, clipboard, launchd state, notifications, and new crash reports. A change FAILs the check, a vanished window is CHECK (the owner may have closed it). This makes "never touch my windows" a measured invariant of every check, not only of teardown. Koko: snapshot all non-owned windows (id, frame, space, z-order, focus) before and diff after each scenario.

9. **Restore file written before use, replayed in fixed order.** `harness/restore.ts:36-60` (`RestoreLog.add` rewrites atomically on every entry), plan order in `docs/testing.md` ("Restore and cleanup"). Refuses to start over an unreplayed file; renames to `.done.json` on success. `bun run e2e:cleanup [--dry-run]` replays after a crash (`cleanup.ts`). Process-guard: kill only when `lstart` and `comm` still match (pid reuse). Signal handlers replay the open block on SIGINT/SIGTERM (`session.ts:112-119`, `teardown.ts` `onSignal`). Koko: do all of it, plus a `--dry-run` that prints the plan.

10. **`block()` owns the lifecycle; checks stay small.** `harness/session.ts:160-245`. `beforeAll` takes the baseline and opens the restore log, `afterAll` replays the plan, takes snapshot and diff, runs leftovers, verifies "no registered window remains", and records a teardown row. `check()` wraps each scenario in: lock check, `requires` skip, log slice offsets, `fn`, then `compare`. A thrown error records FAIL and rethrows. Scenario authors never write setup or teardown.

11. **Judges are pure functions returning problem lists; one `Steps` accumulator.** `apply/judge.ts:393-433`, `apply/real-apps.ts:78-118`. `expect(name, problems)` is PASS if empty. `worst()` ranks statuses. `result(dir)` writes `steps/<id>.txt` and returns `{status, reason, artifacts}`. The judges parse the shim log (`parseShimLog`, `callOrder`, `onlyCalls`, `noEval`), so "what did the product send" is asserted without mocking. Each judge has a `*.unit.test.ts` with fabricated inputs, so wrong verdicts are caught without a desktop.

12. **Four statuses: PASS / FAIL / CHECK / SKIP.** `harness/report.ts:5-8`. CHECK means "environment-dependent or needs a person's eyes" and never silently passes. SKIP always carries a reason; for "requires X" it reads `requires X: <why>` (`Requirements.skipReason`, `report.ts:~125`). Koko: stops flaky desktop facts becoming red or silently green.

13. **Settle by polling stability, never by sleeping.** `tools/probe/probe.ts:296-316` `waitStable`: read the frames of all ids every 150 ms, return PASS when two reads are equal, CHECK at a 3 s cap. The elapsed ms goes into the report's "Settle" section (p50 and max per scenario), which also tells you where the timing budget lies. Generic `until(ms, fn)` for condition waits (`apply/live.ts:341`). Open paths use `poll` with `timeoutMs` (default 5 s; 15 s for real apps).

14. **Oracles independent from the code under test.** `harness/oracles.ts`: frame inside the screen (1 pt), sizes match the preset weights (2 pt), gaps, accordion padding, DFS order. `docs/testing.md` rule: "Results are judged with the engine's own code and the probe, never with numbers copied into the test"; expected strings are imported from `src/` (`apply/texts.ts`) and a `fragments.test.ts` fails if static strings from `src` are pasted into tests. Koko: measure the real window frame via AX and compare to the layout the engine computes, with a stated tolerance, and import the expected text from the app's source.

Bonus patterns:
- **Positive control for "nothing happened".** Daemon `quiet` steps name a later `check` as control, so a quiet log is never proof alone (`docs/testing.md`, Daemon section; `session.quiet`). Use for "koko did not move window X".
- **Fault injection through control files** in `$T/state/control/` (`down`, `fail-argv`, `slow-eval`, `swallow-move`...) read by the shim. Gets error paths without breaking the real tool.
- **Temp HOME** for the product (`harness/home.ts`), config files seeded from fixtures, so the owner's config is never read or written. `osascript` and `launchctl` are shimmed too (notifications logged, only `launchctl print` passes).
- **Real-app opt-in done carefully** (`windows.ts:262-310`): only when the app already has a window (so a launch cannot restore the owner's old windows); focus a sandbox workspace BEFORE opening; shoot candidate workspaces BEFORE the open; abort and close by id if the window lands on an owner workspace; leave a window open if a dialog blocks close (no force kill) and report CHECK.
- **Per-app measured minimum** recorded in the report header (`minimumRow`, `real-apps.ts:~70`), so a shape failure caused by an app's minimum size is a recorded fact and not a red test.

## Scenario declaration style

Check = id + requirements + presets fixture + steps with named expectations (`apply/basics.test.ts:19-45`):

```ts
await describeE2E("e2e apply: basics", () => {
  const b = block("apply-basics", [...idsByScenario.basics]);   // ids declared up front

  checkWith(b, "cli-apply-nothing-applied", {}, {}, async (w) => {
    const ids = await throwaways(w, ["a", "b"]);                 // registered, on ws 7
    const nothing = async (label: string, presetsText: string) => {
      writePresets(w, presetsText);
      await settle(w, ids);                                      // waitStable, not sleep
      const before = await ws7State(w.s);
      const r = await apply(w, label);                           // runs the real binary via the shim
      w.steps.expect(`${label}: exactly the nothing-applied line, exit 0`,
        r.code === 0 && r.out === `${texts.nothingApplied()}\n` ? [] : [`exit ${r.code}: ${JSON.stringify(r.out + r.err)}`]);
      w.steps.expect(`${label}: no eval`, noEval(r.rows));       // judged from the shim log
    };
    await nothing("E36 absent bundle id", scenarioPresets("absent-app").presets);
  });
});
```

Real-app part: a pure function with its world injected, so fakes can drive it (`apply/real-apps.ts:78-118`, `PartDeps`):

```ts
export async function realAppPart(app: RealAppSpec, steps: Steps, d: PartDeps) {
  if (!d.exists(app.path)) return steps.skip(app.name, `not installed: ${app.path}`);
  let w: RegisteredWindow | string;
  try { w = await d.open(); }
  catch (e) { if (e instanceof LandedElsewhere) return steps.check(`${app.name} window`, e.message); throw e; }
  if (typeof w === "string") return steps.skip(app.name, w);
  try { /* apply, d.shape(), steps.pass/expect */ }
  finally { const left = await d.close(w); if (left) steps.check("close", left); }
}
```

The live test file is thin glue that wires `PartDeps` to the session. The same `realAppPart` is driven with fakes in `real-apps.unit.test.ts`.

## What is unit-tested in the harness itself

Almost every harness file has a sibling test that runs on fakes without a desktop: `guard.test.ts` (339 lines, every allow/refuse rule), `restore.test.ts` (272), `windows.test.ts` (445), `baseline.test.ts`, `preflight.test.ts`, `report.test.ts`, `teardown.test.ts`, `gate.test.ts` (child `bun test`), `oracles.test.ts`, `home.test.ts`, `no-finder.test.ts` (asserts no Finder code path remains). Judges in `apply/judge.unit.test.ts` (450), fixtures, steps against the guard predicate (`steps.unit.test.ts` records each command against the guard, so a step can't be written that the guard would refuse). The `*.unit.test.ts` files run in plain `bun test`; the live ones run only with the gate.

## Timing and settle

- `waitStable` (150 ms gap, 3 s cap) after any action that moves windows; elapsed time goes to the report.
- Open waits: `poll` with a 5 s default and per-call override (`timeoutMs: 15000` for real apps); `realSettleMs` sleep after a real app's first window appears so a second window can be noticed.
- Per-check bun timeout 120 s (`checkTimeoutMs`, `session.ts:~150`; real-apps 180 s). Heavy lifecycle checks (soak 300 events at 100 ms) are bounded by explicit CPU/RSS budgets in the judge.
- `caffeinate -d -w <pid>` keeps the display up (`holdAwake`, `preflight.ts:221`). A per-check lock probe turns a mid-run screen lock into SKIP, not a flood of FAIL.

## What went wrong in the real runs (lessons)

- Issue 17: Finder throwaways. The owner's process, never registered, got 100% CPU and stopped answering Apple events; every query hung, 120 s timeouts; relaunching Finder restored the test windows onto the owner's workspace. Min width 580 pt broke shape tests. Fix: a purpose-built app. Koko: do not use any owner-owned app as a fixture.
- Issue 46: a real Chrome window landed on the owner's workspace 1; moving it off reflowed the owner's layout and took focus; the "before" shot was taken after the landing, so the compare was wrong. Fix: shoot before opening, focus the sandbox first, abort without moving if it lands elsewhere.
- 11-17 triage: 97 failures, of which only 3 root causes were product bugs; 7 were harness bugs (34 failing tests), 9 test drift. A harness failure leaves no leftover but poisons later blocks ("Later blocks skipped because of the restore file"): one crash left `e2e-restore.json`, and every later block refused to start.
- 11-18 triage: a new key gate (wait for `AXFocused`) never saw true on the Tauri window, so every key became a `nokey` CHECK in 26 places: a gate premise was never verified on the real app. Also: a close-save block judged a result it should have skipped, giving a false FAIL. Lesson: probe the attribute on the real app before building a gate on it; a CHECK that appears everywhere is a bug.
- Test expectations pinned current product behaviour (a unit test asserted `['boom','boom']` for eval errors, hiding P1). Expected-call lists drifted when the product changed (Issue 27).
- Apply sizes off by about 0.5% were suspected as a product bug but only fitted to one run; the triage says "confirm first on the live machine". Reproduce before patching.
- Per-run oracles that were too strict in the wrong place (accordion padding, cursor within 1 pt, ws2 settle at final compare): Issues 24, 31, 42. Compare with tolerances measured, not guessed.
- Teardown treated an already-closed window as a failure (Issue 37); a timed-out flow still needs teardown (Issue 44). Teardown must be idempotent and tolerate "already gone".
- The daemon/lifecycle tier needed Issue 49 for timing; the full suite is long. A full live pass was run by hand by the owner's session, never by agents.

## Patterns to avoid

- **Scale.** About 25k lines and 50 issues for a 2-app tool. Koko should start with one area (one scenario family) and grow.
- **Opt-in matrix.** 10 env vars (`FULLSCREEN`, `RULE_WS2`, `ODD_WS`, `LAUNCHD`, `LAUNCHD_STRESS`, `DOCK`, `LIVE_SUITE`...). Each is another half-tested tier. Use one gate plus one for real apps.
- **Parsing text output from the shim log and CLI as the oracle** (`parseShimLog`, regexes for warning lines such as `sizeWarning` in `real-apps.ts:~75`). It couples tests to message wording. Koko can read structured state from AX and CGWindowList instead.
- **Real-app tier by default.** Even careful, it was the most fragile part (issues 17 and 46). Keep to the throwaway app and make real apps strictly opt-in, with a measured minimum, not an assertion.
- **Shimming a tool you do not have.** The guard design is tied to the AeroSpace CLI; koko needs the same invariant at the AX/CG call layer, not a PATH trick.
- **Giant test files with a `Steps` that logs everything as steps.** Good for narrative, but `basics.test.ts` mixes setup, shim-log assertions and prose in one 170-line check. Prefer small checks with a one-line declared expectation each.
- **Hand-run live tier with no CI.** Nothing runs automatically, so drift (Issues 25-27, 48) accumulated between runs. Schedule a nightly or on-demand run on a dedicated Mac session.
- **Screen-lock, HID and display state as global preconditions** can make every check SKIP. Surface the first reason at the top of the report, not as 100 identical skips.

## Narrative output

The report is a table, not a story: `report.md` = header (git sha, dirty flag, preflight info) + `PASS n · FAIL n · CHECK n · SKIP n` + one line per check `STATUS id reason artifacts` + settle + leftovers + diff. The readable narrative lives in `steps/<id>.txt` (`PASS step name: detail` per line). For koko, a better target: a per-scenario "what I did / what I saw / what the owner's desk looked like before and after" text, written by the same `Steps` object.
