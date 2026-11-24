// `bun run e2e`: the live suite. It is a plain script, never `bun test`, so the self-tests can never drive the desk.
import { appendFileSync } from "node:fs";
import { homedir } from "node:os";
import { join, relative, resolve } from "node:path";
import { realClock, type Clock } from "./core/clock";
import { makeProc, type Proc, type ProcLogRecord } from "./core/proc";
import type { Scenario } from "./dsl/scenario";
import { listLines, select, type Filters } from "./dsl/select";

export type ScenarioEntry = { scenario: Scenario; file: string };

export type MainDeps = {
  /** Makes the run's proc; every record it logs goes to the run's logs/harness.ndjson. */
  proc?: (log: (r: ProcLogRecord) => void) => Proc;
  clock?: Clock;
  loadScenarios?: () => Promise<ScenarioEntry[]>;
  runsRoot?: string;
  latestLink?: string;
  repoRoot?: string;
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

  const { runScenarios, abortReasonOf } = await import("./dsl/runner");
  const { makeReport } = await import("./report/model");
  const { makeRunDir, writeReport } = await import("./report/write");
  const clock = deps.clock ?? realClock;
  const repoRoot = deps.repoRoot ?? resolve(e2eRoot, "..");
  const runsRoot = deps.runsRoot ?? join(homedir(), "Library", "Application Support", "koko-spaces-e2e", "runs");
  const latestLink = deps.latestLink ?? join(e2eRoot, "out", "latest");

  // Records wait in memory until the run folder exists: the git reads that name the run come first.
  const pending: ProcLogRecord[] = [];
  let logFile: string | null = null;
  const log = (r: ProcLogRecord) => (logFile === null ? pending.push(r) : appendFileSync(logFile, JSON.stringify(r) + "\n"));
  const proc = deps.proc?.(log) ?? makeProc({ guardContext: () => ({ backupHeld: false }), clock, log });

  const startedAt = clock.now();
  const git = await gitFacts(proc, repoRoot);
  const runId = runIdOf(startedAt, git.sha);
  const runDir = makeRunDir(runsRoot, runId);
  logFile = join(runDir, "logs", "harness.ndjson");
  for (const r of pending.splice(0)) log(r);

  const selected = select((await load()).map((e) => e.scenario), args.filters);
  const scenarios = await runScenarios(selected, { clock, ports: {}, spawns: () => proc.spawned, runDir });
  const model = makeReport({ runId, startedAt, finishedAt: clock.now(), git, filters: args.shown, scenarios, abortReason: abortReasonOf(scenarios) });
  const written = writeReport(model, { runsRoot, latestLink });
  out(written.md);
  return model.verdict === "PASS" ? 0 : 1;
}

if (import.meta.main) process.exit(await main(process.argv.slice(2), process.env));
