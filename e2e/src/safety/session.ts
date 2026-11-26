// What `bun run e2e` runs with E2E_LIVE=1 (spec §Safety): preflight, the lock, the backup, a fresh koko,
// the scenarios, then the replay that puts the owner's state back. Owner input, a STOP file and signals all
// end in the same replay; a crash leaves `pending/` for `bun run e2e:restore`.
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import type { Clock } from "../core/clock";
import type { GuardContext } from "../core/guard";
import { until } from "../core/poll";
import type { Proc } from "../core/proc";
import type { Ports, Scenario, T, Verdict } from "../dsl/scenario";
import type { RunReport, ScenarioResult } from "../report/model";
import { recover } from "./recovery-scope";
import { backup } from "./backup";
import { moveAside, removeKokoFile, writeAtomic } from "./fs";
import type { KokoLife } from "./koko-life";
import { lstartOf, takeLock } from "./lock";
import type { OwnerWatch } from "./owner";
import type { Paths } from "./paths";
import { preflight, type PreflightCheck } from "./preflight";
import type { Entry } from "../drivers/registry";
import type { RehomeRecord } from "./rehome";
import { arrangementOf, makeExecutor, inspectBackup, rehomeFile, RestoreFile, restorePlan, runPlan, stepLines, type ExecDeps, type PlanMode, type RestoreEntry, type Sink } from "./restore";
import { seedSettings, type SeedFacts, type SeedTemplate } from "./seed";
import type { SignalName } from "./signals";

/** What a scenario can ask of the run's safety layer. */
export type SafetyPort = {
  paths: Paths;
  /** What the suite seeded, null before the first fresh start. */
  seed(): SeedFacts | null;
  /** The settings.json object the fresh start writes, null before the backup. */
  seeded(): Record<string, unknown> | null;
  seedTemplates: SeedTemplate[];
  /** koko quit, the run's state removed and the seed written; with `launch`, koko started again and ready. */
  freshStart(o: { launch: boolean }): Promise<void>;
  /** koko started as the fresh start does, then ready and trusted. */
  launch(): Promise<void>;
  ping(): Promise<string>;
  state(): Promise<string>;
  /** Records a change in the restore file before it happens (Issue 05's registry `persist`). */
  persist(entry: RestoreEntry): Promise<void>;
};

declare module "../dsl/scenario" {
  interface Ports {
    safety?: SafetyPort;
  }
}

/** Read into `pending/baseline-*.json` before koko is quit and again after (spec §Safety, Baselines; R3 S2-5). */
export type BaselineSource = { name: string; read(): Promise<unknown> };

export type GuardState = GuardContext & { pendingDir: string; arrangementArgs: string[] | null };

/** Where a crash test can stop the session. */
export type Boundary = "locked" | "baseline-before" | "quit" | "backup" | "fresh-start" | "scenarios";

export type RunnerHooks = {
  ports: Ports;
  freshStart(): Promise<void>;
  shouldStop(): string | null;
  afterEachStep(t: T): Promise<{ name: string; verdict: Verdict }[]>;
};

export type SessionDeps = {
  paths: Paths;
  proc: Proc;
  /** The object proc's guard reads; the session sets `backupHeld` and `arrangementArgs`. */
  guard: GuardState;
  clock: Clock;
  runId: string;
  git: { sha: string; dirty: boolean };
  harnessPid: number;
  selected: Scenario[];
  checks: PreflightCheck[];
  koko: KokoLife;
  owner: OwnerWatch;
  /** Defaults to `koko-state`, the raw `koko state` stdout, or null when koko is not running. */
  baselines?: BaselineSource[];
  seedTemplates: SeedTemplate[];
  /** Issue 04's `kh release-all`. */
  releaseInput?: () => Promise<void>;
  /** safety/rehome.ts `recordOwnerDesk`, read while the owner's koko still runs, before it is quit. */
  recordDesk?: () => Promise<RehomeRecord>;
  closeWindow?: ExecDeps["closeWindow"];
  quitApp?: ExecDeps["quitApp"];
  relaunchApp?: ExecDeps["relaunchApp"];
  chromeTitles?: ExecDeps["chromeTitles"];
  rehome?: ExecDeps["rehome"];
  /** Called once preflight passed, before anything is changed: the run folder can be made. */
  onStarted?: () => void;
  runScenarios(hooks: RunnerHooks): Promise<ScenarioResult[]>;
  /** A test hook awaited at each boundary; a crash test returns a promise that never settles. */
  boundary?: (name: Boundary) => Promise<void>;
};

export type SessionOutcome =
  | { kind: "refused"; refusals: { name: string; refusal: string; fix: string }[] }
  | {
      kind: "ran";
      scenarios: ScenarioResult[];
      abortReason: string | null;
      signal: SignalName | null;
      facts: string[];
      teardown: string[];
      leftovers: RunReport["leftovers"];
      banners: string[];
    };

const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));

export function createSession(d: SessionDeps): {
  run(): Promise<SessionOutcome>;
  abort(reason: string, signal?: SignalName): void;
  /** The registry's `persist` (drivers/wire.ts): refused before the run has opened its restore file. */
  putRegistry(entries: Entry[]): Promise<void>;
} {
  const { paths, proc, guard, clock, koko, owner } = d;
  const templates = d.seedTemplates;
  const baselines = d.baselines ?? [{ name: "koko-state", read: async () => ((await koko.isRunning()) ? await koko.stateJson() : null) }];
  const boundary = d.boundary ?? (async () => {});
  let signal: SignalName | null = null;
  let seed: SeedFacts | null = null;
  let settings: Record<string, unknown> | null = null;
  let restoreFile: RestoreFile | null = null;

  async function readBaselines(path: string): Promise<void> {
    const out: Record<string, unknown> = {};
    for (const b of baselines) out[b.name] = await b.read();
    writeAtomic(path, JSON.stringify(out, null, 2));
  }

  async function launch(): Promise<void> {
    await koko.launch();
    await koko.waitReady();
  }

  /** koko quit, the run's state removed, the seed written while koko is quit (it reads settings once), then koko ready unless `launch` is false. */
  async function freshStart(o: { launch: boolean } = { launch: true }): Promise<void> {
    owner.assertActive();
    if (settings === null) throw new Error("no backup is held: a fresh start needs the session's backup (a scenario that resets koko itself declares needs.backup)");
    await koko.quit();
    owner.assertActive();
    for (const name of ["state.json", "snapshot.json"]) if (existsSync(join(paths.kokoFolder, name))) removeKokoFile(paths, name, d.runId);
    writeAtomic(join(paths.kokoFolder, "settings.json"), JSON.stringify(settings, null, 2));
    if (o.launch) await launch();
  }

  function ownerSettings(): unknown {
    try {
      return JSON.parse(readFileSync(join(paths.backup, "files", "settings.json"), "utf8"));
    } catch {
      return null;
    }
  }

  async function run(): Promise<SessionOutcome> {
    const pre = await preflight(d.checks);
    if (pre.refusals.length > 0) return { kind: "refused", refusals: pre.refusals };
    d.onStarted?.();

    const lock = await takeLock({ paths, proc, runId: d.runId, pid: d.harnessPid, clock });
    const file = RestoreFile.open(paths, d.runId, clock);
    restoreFile = file;
    const caffeinate = owner.aborting === null ? proc.start(["caffeinate", "-d", "-i", "-w", String(d.harnessPid)]) : null;
    if (caffeinate !== null) await file.add({ kind: "caffeinate", pid: caffeinate.pid, lstart: (await lstartOf(proc, caffeinate.pid)) ?? "" });
    const watching = new AbortController();
    // Not awaited: the poll ends by itself at its next read after `watching` aborts.
    void owner.watch(() => {}, watching.signal);
    await boundary("locked");

    const sink: Sink = { leftovers: { ownerWindowsNotRehomed: [], appsNotRelaunched: [], settingsNotRestored: [], restoreMismatch: [], other: [] }, banners: [] };
    let failure: string | null = null;
    let scenarios: ScenarioResult[] = [];
    // The run quit the owner's running koko; until the manifest exists, only this knows to relaunch it.
    let quitOwnersKoko = false;
    try {
      if (d.selected.some((s) => s.start.kind !== "nothing" || s.needs?.backup === true) && owner.aborting === null) {
        await readBaselines(paths.baselineBefore);
        await boundary("baseline-before");
        const kokoWasRunning = await koko.isRunning();
        // Quitting unparks every window, so the record is read first; it is written with the backup.
        const record = kokoWasRunning && d.recordDesk !== undefined ? await d.recordDesk() : null;
        await koko.quit();
        quitOwnersKoko = kokoWasRunning;
        owner.assertActive();
        await readBaselines(paths.baselineAfter);
        await boundary("quit");
        const extra = record === null ? [] : [{ name: rehomeFile, data: JSON.stringify(record, null, 2) }];
        await backup({ paths, proc, runId: d.runId, git: d.git, kokoWasRunning, clock, extra });
        await file.add({ kind: "koko-files", backup: paths.backup, kokoWasRunning });
        guard.backupHeld = true;
        await boundary("backup");
        owner.assertActive();
        const seeded = seedSettings(ownerSettings(), templates);
        settings = seeded.settings;
        seed = seeded.seed;
        writeAtomic(paths.seedFile, JSON.stringify(seed, null, 2));
        if (owner.aborting === null) await freshStart();
        await boundary("fresh-start");
      }
      if (owner.aborting === null) {
        let fresh = true;
        const ports: Ports = {
          safety: {
            paths,
            seed: () => seed,
            seeded: () => settings,
            seedTemplates: templates,
            freshStart: (o) => freshStart(o),
            launch,
            ping: () => koko.pingRaw(),
            state: () => koko.stateJson(),
            persist: (e) => { owner.assertActive(); return file.add(e); },
          },
        };
        scenarios = await d.runScenarios({
          ports,
          async freshStart() {
            if (!fresh) await freshStart();
            fresh = false;
          },
          shouldStop() {
            lock.heartbeat(clock.now());
            if (owner.aborting === null && existsSync(paths.stop)) {
              // The STOP file retires with the run, so it never stops the next one.
              moveAside(paths.stop, paths.pending);
              owner.abort("STOP file");
            }
            return owner.aborting;
          },
          async afterEachStep() {
            fresh = false;
            return [];
          },
        });
        await boundary("scenarios");
      }
    } catch (e) {
      failure = message(e);
      sink.leftovers.other.push(`the run stopped: ${failure}`);
    }

    // An abort waits for the running step to return before the replay: the replay must not race a step that
    // still changes the desk. That wait is bounded by the step's own timeouts (each proc call's `timeoutMs`,
    // each poll's `capMs`); input is refused from the abort on, and the in-flight input gets 5 s below.
    watching.abort();
    const aborted = owner.aborting !== null && owner.aborting !== "STOP file";
    const mode: PlanMode = aborted ? "abort" : "teardown";
    if (aborted) await until(async () => (owner.inFlight === 0 ? true : undefined), { everyMs: 50, capMs: 5_000, what: "the input in flight to end", clock });
    guard.arrangementArgs = arrangementOf(file.doc);
    const stored = inspectBackup(paths);
    const plan = restorePlan(file.doc, stored, mode);
    // With no backup the owner's files were never touched, so the plan has no koko-files step and no relaunch.
    if (quitOwnersKoko && !plan.some((s) => s.kind === "koko-files")) plan.splice(plan.length - 1, 0, { kind: "relaunch-koko", text: "relaunch koko and wait until it is ready and trusted" });
    const execute = makeExecutor({ paths, proc, koko, guard, sink, restoreFile: file, releaseInput: d.releaseInput, caffeinate, closeWindow: d.closeWindow, quitApp: d.quitApp, relaunchApp: d.relaunchApp, chromeTitles: d.chromeTitles, rehome: d.rehome });
    const lines = await recover(() => runPlan(plan, execute), "replay");
    guard.backupHeld = false;
    return {
      kind: "ran",
      scenarios,
      abortReason: owner.aborting ?? failure,
      signal,
      facts: pre.facts,
      teardown: lines.flatMap(stepLines),
      leftovers: sink.leftovers,
      banners: sink.banners,
    };
  }

  return {
    run,
    abort(reason, sig) {
      signal ??= sig ?? null;
      owner.abort(reason);
    },
    async putRegistry(entries) {
      if (restoreFile === null) throw new Error("the registry wrote before the run opened its restore file");
      await restoreFile.putRegistry(entries);
    },
  };
}
