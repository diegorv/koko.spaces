// `bun run e2e`: the live suite. It is a plain script, never `bun test`, so the self-tests can never drive the desk.
import { appendFileSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join, relative, resolve } from "node:path";
import { realClock, type Clock } from "./core/clock";
import type { GuardContext } from "./core/guard";
import { makeProc, type Proc, type ProcLogRecord } from "./core/proc";
import type { Scenario } from "./dsl/scenario";
import type { ScenarioResult } from "./report/model";
import type { SessionProbe } from "./safety/preflight";
import type { SignalName } from "./safety/signals";
import { listLines, select, type Filters } from "./dsl/select";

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
  latestLink?: string;
  repoRoot?: string;
  harnessPid?: number;
  /** Issue 04's `kh session`; with none, preflight refuses every live run. */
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
const usage = "usage: bun run e2e [--only <glob>]... [--tag <tag>]... [--list]";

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

function parseArgs(argv: string[]): { list: boolean; filters: Filters; shown: string[] } | null {
  const filters: Filters = { only: [], tags: [] };
  const shown: string[] = [];
  let list = false;
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--list") list = true;
    else if (a === "--only" || a === "--tag") {
      const value = argv[++i];
      if (value === undefined) return null;
      (a === "--only" ? filters.only : filters.tags).push(value);
      shown.push(`${a} ${value}`);
    } else return null;
  }
  return { list, filters, shown };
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

export async function main(argv: string[], env: Record<string, string | undefined>, deps: MainDeps = {}): Promise<number> {
  const out = deps.out ?? ((l: string) => console.log(l));
  const err = deps.err ?? ((l: string) => console.error(l));
  const args = parseArgs(argv);
  if (args === null) {
    err(usage);
    return 2;
  }
  const load = deps.loadScenarios ?? (() => loadScenarios(e2eRoot));

  if (args.list) {
    for (const line of listLines(select((await load()).map((e) => e.scenario), args.filters))) out(line);
    return 0;
  }
  // The gate comes before the runner is loaded or anything is spawned (spec §Safety, Run lock; R3 S1-2).
  if (env.E2E_LIVE !== "1") {
    err(gateMessage);
    return 2;
  }
  await (deps.ensureNative ?? (await import("./build-native")).ensureNative)();

  const { runScenarios } = await import("./dsl/runner");
  const { makeReport } = await import("./report/model");
  const { makeRunDir, writeReport } = await import("./report/write");
  const { pathsOf } = await import("./safety/paths");
  const { makeKokoLife } = await import("./safety/koko-life");
  const { createOwnerWatch } = await import("./safety/owner");
  const { defaultChecks } = await import("./safety/preflight");
  const { createSession } = await import("./safety/session");
  const { installSignals, signalExitCodes } = await import("./safety/signals");
  const { createKoko, kokoPreflight } = await import("./drivers/koko");
  const { makeDrivers } = await import("./drivers/wire");
  const { createEvents } = await import("./oracles/events");
  const { recordOwnerDesk, runRehome } = await import("./safety/rehome");
  const { ownerStateLive } = await import("./safety/restore");
  const clock = deps.clock ?? realClock;
  const repoRoot = deps.repoRoot ?? resolve(e2eRoot, "..");
  const paths = pathsOf(deps.home ?? homedir());
  const latestLink = deps.latestLink ?? join(e2eRoot, "out", "latest");
  const probe = deps.sessionProbe ?? null;

  // Records wait in memory until the run folder exists: the git reads and preflight come first.
  const pending: ProcLogRecord[] = [];
  let logFile: string | null = null;
  const log = (r: ProcLogRecord) => (logFile === null ? pending.push(r) : appendFileSync(logFile, JSON.stringify(r) + "\n"));
  const guard = { backupHeld: false, pendingDir: paths.pending, arrangementArgs: null as string[] | null };
  // Built after the session, which owns the restore file the registry writes to; read lazily per spawn.
  let drivers!: ReturnType<typeof makeDrivers>;
  const guardContext = (): GuardContext => ({ ...guard, ...drivers?.registry.guardFacts(), ownerStateLive: ownerStateLive(paths) });
  const proc = deps.proc?.(log, guardContext) ?? makeProc({ guardContext, clock, log });

  const startedAt = clock.now();
  const git = await gitFacts(proc, repoRoot);
  const runId = runIdOf(startedAt, git.sha);
  const selected = select((await load()).map((e) => e.scenario), args.filters);
  const koko = makeKokoLife({ proc, paths, clock });
  const owner = createOwnerWatch({ session: probe, clock: deps.watchClock ?? clock, startMs: startedAt });
  const kokoCli = createKoko({ proc, clock, paths });
  const events = createEvents({ proc, clock });
  // Started once preflight passed, before any input, and awaited before the first scenario.
  let eventsUp: Promise<void> | null = null;
  // Each scenario the runner starts, with the events-log mark it started at. The runner asks `unmet` once for
  // each scenario in `selected` order until the run stops, so the nth call is the nth scenario.
  const begun: { id: string; from: number }[] = [];
  let runDir = "";
  const session = createSession({
    paths,
    proc,
    guard,
    clock,
    runId,
    git,
    harnessPid: deps.harnessPid ?? process.pid,
    selected,
    checks: [
      ...defaultChecks({
        paths,
        proc,
        session: probe,
        apps: {
          async processes() {
            const ps = await proc.run(["ps", "-A", "-o", "pid=,args="], { timeoutMs: 5_000 });
            const args = new Map(ps.stdout.split("\n").flatMap((l) => {
              const m = /^\s*(\d+)\s+(.*)$/.exec(l);
              return m === null ? [] : [[Number(m[1]), m[2] as string] as const];
            }));
            return (await drivers.kh.appList()).map((a) => ({ pid: a.pid, bundleId: a.bundle, args: args.get(a.pid) ?? "" }));
          },
          skippedQuits: async () => drivers.apps.preflightInfo(await drivers.registry.start()),
        },
      }),
      ...kokoPreflight(kokoCli),
    ],
    koko,
    owner,
    recordDesk: () => recordOwnerDesk(kokoCli, drivers.kh, clock),
    relaunchApp: (e) => drivers.apps.relaunch(e),
    rehome: (record, relaunch) => runRehome({ koko: kokoCli, kh: drivers.kh, clock }, record, relaunch),
    onStarted() {
      runDir = makeRunDir(paths.runs, runId);
      logFile = join(runDir, "logs", "harness.ndjson");
      for (const r of pending.splice(0)) log(r);
      eventsUp = events.start();
      eventsUp.catch(() => undefined);
    },
    async runScenarios(h) {
      await eventsUp;
      const results = await runScenarios(selected, {
        clock,
        ports: { ...h.ports, koko: kokoCli },
        spawns: () => proc.spawned,
        runDir,
        events,
        freshStart: h.freshStart,
        // Trust lost or koko quitting ends the run rather than failing every later scenario (D1 §2a).
        shouldStop: () => h.shouldStop() ?? kokoCli.aborted(),
        afterEachStep: h.afterEachStep,
        unmet(needs) {
          begun.push({ id: selected[begun.length]?.id ?? "", from: events.mark() });
          return kokoCli.unmet(needs?.cli);
        },
      });
      writeSlices(results);
      return results;
    },
  });

  drivers = makeDrivers({ run: { proc, clock, runsDir: paths.runs }, runId, restore: session, koko: kokoCli, events });

  /** Each scenario that ran gets its slice of the events log in `logs/<id>.events.ndjson`. */
  function writeSlices(results: ScenarioResult[]): void {
    const end = events.mark();
    for (const [i, b] of begun.entries()) {
      const r = results.find((x) => x.id === b.id);
      if (r === undefined || r.status === "SKIP") continue;
      const file = join("logs", `${b.id}.events.ndjson`);
      const lines = events.slice(b.from, begun[i + 1]?.from ?? end + 1);
      writeFileSync(join(runDir, file), lines.map((l) => `${l.raw}\n`).join(""));
      r.events = file;
    }
  }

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
  const model = makeReport({ runId, startedAt, finishedAt: clock.now(), git, filters: args.shown, scenarios: outcome.scenarios, abortReason: outcome.abortReason });
  model.banners = outcome.banners;
  model.header.facts = outcome.facts;
  model.leftovers = outcome.leftovers;
  model.teardown = outcome.teardown;
  const report = writeReport(model, { runsRoot: paths.runs, latestLink });
  out(report.md);
  reported();
  if (outcome.signal !== null) return signalExitCodes[outcome.signal];
  return model.verdict === "PASS" ? 0 : 1;
}

if (import.meta.main) process.exit(await main(process.argv.slice(2), process.env));
