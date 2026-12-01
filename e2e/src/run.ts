// `bun run e2e`: the live suite. It is a plain script, never `bun test`, so the self-tests can never drive the desk.
import { appendFileSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join, relative, resolve } from "node:path";
import { realClock, type Clock } from "./core/clock";
import type { GuardContext } from "./core/guard";
import { makeProc, type Proc, type ProcLogRecord } from "./core/proc";
import { until } from "./core/poll";
import type { Scenario } from "./dsl/scenario";
import type { Drivers } from "./drivers/wire";
import type { Koko } from "./drivers/koko";
import type { Events } from "./oracles/events";
import type { RunReport, ScenarioResult } from "./report/model";
import type { OwnerPollRecord, OwnerWatch } from "./safety/owner";
import type { Paths } from "./safety/paths";
import type { SessionProbe } from "./safety/preflight";
import type { RunnerHooks } from "./safety/session";
import { inFinalReplay } from "./safety/recovery-scope";
import type { SignalName } from "./safety/signals";
import { catalogue } from "./catalogue";
import { listLines } from "./dsl/select";
import { parseArgs, planLines, planOf, UsageError, withNotWritten, type Args, type Plan } from "./selection";

export type ScenarioEntry = { scenario: Scenario; file: string };

export type MainDeps = {
  /** Makes the run's proc; every record it logs goes to the run's logs/harness.ndjson. */
  proc?: (log: (r: ProcLogRecord) => void, guard: () => GuardContext) => Proc;
  clock?: Clock;
  /** The owner watch's clock; a self-test passes one whose waits never end. */
  watchClock?: Clock;
  loadScenarios?: () => Promise<ScenarioEntry[]>;
  /** Every path of the safety layer and the reports folder comes from it (safety/paths.ts). */
  home?: string;
  /** Where koko is installed; /Applications unless a self-test passes its temp one. */
  applications?: string;
  latestLink?: string;
  repoRoot?: string;
  harnessPid?: number;
  /** Issue 04's `kh session` by default; null refuses every live run at preflight. */
  sessionProbe?: SessionProbe | null;
  installSignals?: (onAbort: (signal: SignalName) => Promise<void>) => void;
  /** Builds the native helpers (build-native.ts); a self-test passes one that compiles nothing. */
  ensureNative?: () => Promise<void>;
  out?: (line: string) => void;
  err?: (line: string) => void;
};

const e2eRoot = resolve(import.meta.dir, "..");

const gateMessage =
  "koko e2e: the live suite drives this Mac's desk. Set E2E_LIVE=1 to run it; a relay build never does. --list works without it.";
/** How long the crash drill's pause waits for its `kill -9` before the run goes on. */
const pauseCapMs = 120_000;

/** Every `scenarios/**\/*.scenario.ts` under `root`, by its default export, with its path relative to `root`. */
export async function loadScenarios(root: string): Promise<ScenarioEntry[]> {
  const files = [...new Bun.Glob("scenarios/**/*.scenario.ts").scanSync({ cwd: root })].sort();
  const entries: ScenarioEntry[] = [];
  for (const file of files) {
    const mod = (await import(join(root, file))) as { default?: Scenario };
    if (mod.default === undefined) throw new Error(`${file} has no default export`);
    entries.push({ scenario: mod.default, file: relative(root, join(root, file)) });
  }
  return entries;
}

const pad = (n: number): string => String(n).padStart(2, "0");
/** `YYYYMMDD-HHMMSS-<sha7>` in local time (D1 §6). */
function runIdOf(ms: number, sha: string): string {
  const d = new Date(ms);
  return `${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}-${pad(d.getHours())}${pad(d.getMinutes())}${pad(d.getSeconds())}-${sha}`;
}

async function gitFacts(proc: Proc, repoRoot: string): Promise<{ sha: string; dirty: boolean }> {
  const git = (args: string[]) => proc.run(["git", ...args], { timeoutMs: 10_000, cwd: repoRoot }).catch(() => null);
  const head = await git(["rev-parse", "--short=7", "HEAD"]);
  const status = await git(["status", "--porcelain", "--untracked-files=no"]);
  const sha = head?.exit === 0 && head.stdout.trim() !== "" ? head.stdout.trim() : "nogit";
  return { sha, dirty: status?.exit === 0 && status.stdout.trim() !== "" };
}

/** What a live run's body gets: the runner hooks of the session, and the run's drivers and oracles. */
export type LiveContext = {
  hooks: RunnerHooks;
  drivers: Drivers;
  koko: Koko;
  events: Events;
  owner: OwnerWatch;
  clock: Clock;
  proc: Proc;
  paths: Paths;
  runDir: string;
  runId: string;
};

/**
 * Everything a live run shares, `bun run e2e` and `bun run e2e:probe` alike: the native build, preflight, the
 * lock, the backup, a fresh koko, `body`, the replay and the report. `selected` decides whether the session
 * backs up and starts koko fresh; `body` runs once the fresh start is done.
 */
export async function liveRun(o: {
  deps: MainDeps;
  selected: Scenario[];
  filters: string[];
  /** The crash drill's `E2E_PAUSE_AFTER=backup` (Issue 07). */
  pauseAfterBackup?: boolean;
  /** The probe run's guard allowances (core/guard.ts `probeMode`). */
  probeMode?: boolean;
  body: (c: LiveContext) => Promise<ScenarioResult[]>;
  /** Fills the report model before it is written. */
  finish?: (model: RunReport) => void;
}): Promise<number> {
  const { deps } = o;
  const out = deps.out ?? ((l: string) => console.log(l));
  const err = deps.err ?? ((l: string) => console.error(l));
  await (deps.ensureNative ?? (await import("./build-native")).ensureNative)();

  const { makeReport } = await import("./report/model");
  const { makeRunDir, writeReport } = await import("./report/write");
  const { pathsOf } = await import("./safety/paths");
  const { makeKokoLife } = await import("./safety/koko-life");
  const { createOwnerWatch } = await import("./safety/owner");
  const { catalogueDisplays, defaultChecks } = await import("./safety/preflight");
  const { createSession } = await import("./safety/session");
  const { installSignals, signalExitCodes } = await import("./safety/signals");
  const { createKoko, kokoPreflight } = await import("./drivers/koko");
  const { makeDrivers } = await import("./drivers/wire");
  const { createEvents } = await import("./oracles/events");
  const { recordOwnerDesk, runRehome } = await import("./safety/rehome");
  const { ownerStateLive } = await import("./safety/restore");
  const { rectOf, SEED_TEMPLATES } = await import("../scenarios/fixtures");
  const { protectedBundles } = await import("./drivers/app-catalog");
  const clock = deps.clock ?? realClock;
  const repoRoot = deps.repoRoot ?? resolve(e2eRoot, "..");
  const paths = pathsOf(deps.home ?? homedir(), deps.applications);
  const latestLink = deps.latestLink ?? join(e2eRoot, "out", "latest");
  const harnessPid = deps.harnessPid ?? process.pid;

  // Records wait in memory until the run folder exists: the git reads and preflight come first.
  const pending: string[] = [];
  let logFile: string | null = null;
  const write = (line: string) => (logFile === null ? pending.push(line) : appendFileSync(logFile, line));
  // Every record is logged when it ends, `ms` after it started; `at` is its start, to place a stray HID event.
  const log = (r: ProcLogRecord | OwnerPollRecord) => write(JSON.stringify({ at: new Date(clock.now() - r.ms).toISOString(), ...r }) + "\n");
  const guard: import("./safety/session").GuardState = { backupHeld: false, pendingDir: paths.pending, arrangementArgs: null as string[] | null };
  // Built after the session, which owns the restore file the registry writes to; read lazily per spawn.
  let drivers!: Drivers;
  // Issue 04's `kh session`, unless a self-test gives its own; a display asleep anywhere counts.
  const probe: SessionProbe | null =
    deps.sessionProbe !== undefined
      ? deps.sessionProbe
      : {
          async read() {
            const s = await drivers.kh.session();
            return { locked: s.locked, displayAsleep: Object.values(s.displayAsleep).some(Boolean), hidIdleS: s.hidIdleS, wm: s.wm };
          },
        };

  const startedAt = clock.now();
  const owner = createOwnerWatch({
    session: probe,
    clock: deps.watchClock ?? clock,
    startMs: startedAt,
    input: () => ({ inFlight: drivers?.kh.inFlight ?? 0, lastEnd: drivers?.kh.lastOwnInputEnd ?? null }),
    log,
  });
  const guardContext = (): GuardContext => ({
    ...guard,
    abortReason: owner.aborting ?? guard.abortReason,
    ...drivers?.registry.guardFacts(),
    ownerStateLive: ownerStateLive(paths),
    ...(o.probeMode === true ? { probeMode: true } : {}),
  });
  const rawProc = deps.proc?.(log, guardContext) ?? makeProc({ guardContext, clock, log });
  let activeInput = 0;
  let uncertainInput = false;
  const proc: Proc = {
    get spawned() { return rawProc.spawned; },
    start: (...args) => rawProc.start(...args),
    async run(argv, options) {
      if (!argv[0]?.endsWith("/kh") || !["keys", "mouse"].includes(argv[1] ?? "")) return rawProc.run(argv, options);
      if (inFinalReplay()) throw new Error("recovery cannot post experimental input");
      if (owner.aborting !== null || guard.abortReason != null) return rawProc.run(argv, options);
      session.inputMayBeHeld(true);
      activeInput++;
      let released = false;
      try {
        const result = await rawProc.run(argv, options);
        released = result.exit === 0 && !result.timedOut && result.signal === null;
        return result;
      } finally {
        uncertainInput ||= !released;
        if (--activeInput === 0 && !uncertainInput) session.inputMayBeHeld(false);
      }
    },
  };
  const git = await gitFacts(proc, repoRoot);
  const runId = runIdOf(startedAt, git.sha);
  const koko = makeKokoLife({ proc, paths, clock });
  const inputSafety = {
    assertActive: owner.assertActive,
    assertMayPost: owner.assertMayPost,
    abort(reason: string) {
      if (!inFinalReplay()) owner.abort(reason);
    },
  };
  const kokoCli = createKoko({ proc, clock, paths, onFatal: inputSafety.abort });
  const events = createEvents({ proc, clock });
  // Started once preflight passed, before any input, and awaited before the body.
  let eventsUp: Promise<void> | null = null;
  let runDir = "";
  let preparedDisplays: ReturnType<typeof catalogueDisplays> | undefined;
  const session = createSession({
    paths,
    proc,
    guard,
    clock,
    runId,
    git,
    harnessPid,
    selected: o.selected,
    seedTemplates: SEED_TEMPLATES,
    checks: [
      ...defaultChecks({
        paths,
        proc,
        session: probe,
        apps: {
          skippedQuits: async () => drivers.apps.preflightInfo(await drivers.registry.start()),
        },
      }),
      ...kokoPreflight(kokoCli),
      ...(o.selected.some((s) => catalogue.some((entry) => entry.id === s.id)) ? [{
        name: "display-arrangement",
        async run() {
          const [state, displays] = await Promise.all([kokoCli.state(), drivers.kh.displays()]);
          preparedDisplays = catalogueDisplays(state.displays, displays);
          return { ok: true as const, fact: `MacBook and AW2724HF: ${preparedDisplays.main} main; initial workspaces MB ${preparedDisplays.ai}, AW ${preparedDisplays.spare}` };
        },
      }] : []),
    ],
    koko,
    owner,
    releaseInput: async () => void (await drivers.kh.releaseAll()),
    recordDesk: () => recordOwnerDesk(kokoCli, drivers.kh, clock),
    closeWindow: (w) => drivers.apps.closeWindow(w),
    quitApp: (a) => drivers.apps.quitOwned(a),
    relaunchApp: (e) => drivers.apps.relaunch(e),
    chromeTitles: () => drivers.apps.chromeTitles(),
    rehome: (record, relaunch) => runRehome({ koko: kokoCli, kh: drivers.kh, clock }, record, relaunch),
    desk: {
      state: () => kokoCli.state(),
      displays: async () => (await drivers.kh.displays()).map((d) => ({ uuid: d.uuid ?? "", cgId: d.cgId ?? 0, main: d.main, name: d.name, frame: rectOf(d.frame), visible: rectOf(d.visible) })),
      windows: async () => (await drivers.kh.windows()).map((w) => ({ id: w.id, pid: w.pid, bundle: w.bundle, layer: w.layer, onscreen: w.onscreen, frame: rectOf(w.frame) })),
      owned: () => new Set(drivers.registry.guardFacts().ownedWindows),
      // registry.start() read these at preflight; the desk compares against that read for the whole run.
      protectedApps: () => drivers.registry.startSnapshot.filter((a) => protectedBundles.includes(a.bundleId)),
      alive: async (pid, lstart) => (await drivers.registry.lstartOf(pid)) === lstart,
    },
    onStarted() {
      runDir = makeRunDir(paths.runs, runId);
      logFile = join(runDir, "logs", "harness.ndjson");
      for (const line of pending.splice(0)) write(line);
      eventsUp = events.start();
      eventsUp.catch(() => undefined);
    },
    async boundary(b) {
      if (b !== "backup" || o.pauseAfterBackup !== true) return;
      // The crash drill kills the harness here, with the backup in pending/ and koko not started fresh yet.
      out(`paused after backup: pid ${harnessPid}`);
      await until(async () => undefined, { everyMs: 1_000, capMs: pauseCapMs, what: "a kill during the pause", clock });
    },
    async runScenarios(hooks) {
      await eventsUp;
      if (preparedDisplays) {
        hooks.ports.catalogueDisplays = preparedDisplays;
        hooks.ports.onDisplayMismatch = owner.abort;
      }
      return o.body({ hooks, drivers, koko: kokoCli, events, owner, clock, proc, paths, runDir, runId });
    },
  });

  drivers = makeDrivers({ run: { proc, clock, runsDir: paths.runs }, runId, restore: session, koko: kokoCli, events, owner: inputSafety });

  // A signal's exit waits until the replay has run and the report is written.
  let reported!: () => void;
  const written = new Promise<void>((r) => (reported = r));
  (deps.installSignals ?? ((onAbort) => installSignals({ process, onAbort })))(async (signal) => {
    session.abort(`received ${signal}`, signal);
    await written;
  });

  let outcome: Awaited<ReturnType<typeof session.run>>;
  try {
    outcome = await session.run();
  } finally {
    // `log stream` has no `-w <pid>`: a session that throws after onStarted would leave it running.
    await events.stop();
  }
  if (outcome.kind === "refused") {
    err("koko e2e: preflight refused the run; nothing was changed.");
    for (const r of outcome.refusals) err(`- ${r.name}: ${r.refusal}. Fix: ${r.fix}`);
    reported();
    return 2;
  }
  const model = makeReport({ runId, startedAt, finishedAt: clock.now(), git, filters: o.filters, scenarios: outcome.scenarios, abortReason: outcome.abortReason, recovery: outcome.recovery });
  model.banners = outcome.banners;
  model.header.facts = outcome.facts;
  model.leftovers = outcome.leftovers;
  model.teardown = outcome.teardown;
  o.finish?.(model);
  const report = writeReport(model, { runsRoot: paths.runs, latestLink });
  out(report.md);
  reported();
  if (outcome.signal !== null) return signalExitCodes[outcome.signal];
  return model.verdict === "PASS" ? 0 : 1;
}

export async function main(argv: string[], env: Record<string, string | undefined>, deps: MainDeps = {}): Promise<number> {
  const out = deps.out ?? ((l: string) => console.log(l));
  const err = deps.err ?? ((l: string) => console.error(l));
  // Usage errors come before the gate and the preflight: nothing is spawned, backed up or touched.
  let args: Args;
  let plan: Plan;
  try {
    args = parseArgs(argv);
    const all = (await (deps.loadScenarios ?? (() => loadScenarios(e2eRoot)))()).map((e) => e.scenario);
    plan = planOf(args, all, deps.repoRoot ?? resolve(e2eRoot, ".."));
  } catch (e) {
    if (!(e instanceof UsageError)) throw e;
    err(e.message);
    return 2;
  }

  if (args.list) {
    for (const line of plan.rows === null ? listLines(plan.scenarios) : planLines(plan)) out(line);
    return 0;
  }
  // The gate comes before the runner is loaded or anything is spawned (spec §Safety, Run lock; R3 S1-2).
  if (env.E2E_LIVE !== "1") {
    err(gateMessage);
    return 2;
  }
  const pause = env.E2E_PAUSE_AFTER;
  if (pause !== undefined && pause !== "backup") {
    err(`koko e2e: E2E_PAUSE_AFTER takes only "backup", not ${JSON.stringify(pause)}; nothing was changed.`);
    return 2;
  }

  const { runScenarios } = await import("./dsl/runner");
  const selected = plan.scenarios;
  return liveRun({
    deps,
    selected,
    filters: args.shown,
    pauseAfterBackup: pause === "backup",
    finish: (model) => void (model.selection = plan.selection),
    async body(c) {
      // Each scenario the runner reached, with the events-log mark it started at.
      const begun: { id: string; from: number }[] = [];
      const results = await runScenarios(selected, {
        clock: c.clock,
        ports: { ...c.hooks.ports, koko: c.koko, kh: c.drivers.kh, apps: c.drivers.apps, desktop: c.drivers.desktop, events: c.events },
        spawns: () => c.proc.spawned,
        runDir: c.runDir,
        events: c.events,
        freshStart: c.hooks.freshStart,
        // Trust lost or koko quitting ends the run rather than failing every later scenario (D1 §2a).
        shouldStop: () => c.hooks.shouldStop() ?? c.koko.aborted(),
        abortReason: () => c.owner.aborting,
        afterEachStep: c.hooks.afterEachStep,
        unmet: (needs) => c.koko.unmet(needs?.cli),
        onScenarioStart: (id) => void begun.push({ id, from: c.events.mark() }),
        onStepStart: (id, n) => c.owner.setPlace(`${id} step ${n}`),
        cuts: plan.cuts,
      });
      c.owner.setPlace(null);
      writeSlices(c, begun, results);
      return plan.rows === null ? results : withNotWritten(plan.rows, results);
    },
  });
}

/** Each scenario that ran gets its slice of the events log in `logs/<id>.events.ndjson`. */
function writeSlices(c: LiveContext, begun: { id: string; from: number }[], results: ScenarioResult[]): void {
  const end = c.events.mark();
  for (const [i, b] of begun.entries()) {
    const r = results.find((x) => x.id === b.id);
    if (r === undefined || r.status === "SKIP") continue;
    const file = join("logs", `${b.id}.events.ndjson`);
    const lines = c.events.slice(b.from, begun[i + 1]?.from ?? end + 1);
    writeFileSync(join(c.runDir, file), lines.map((l) => `${l.raw}\n`).join(""));
    r.events = file;
  }
}

if (import.meta.main) process.exit(await main(process.argv.slice(2), process.env));
