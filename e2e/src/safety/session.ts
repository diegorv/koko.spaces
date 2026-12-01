// What `bun run e2e` runs with E2E_LIVE=1 (spec §Safety): preflight, the lock, the backup, a fresh koko,
// the scenarios, then the replay that puts the owner's state back. Owner input, a STOP file and signals all
// end in the same replay; a crash leaves `pending/` for `bun run e2e:restore`.
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import type { Clock } from "../core/clock";
import type { GuardContext } from "../core/guard";
import { until } from "../core/poll";
import type { Proc } from "../core/proc";
import { unsure, type Ports, type Scenario, type T, type Verdict } from "../dsl/scenario";
import { createDesk, deskCheckNames, type DeskInputs } from "../oracles/desk";
import type { RunReport, ScenarioResult } from "../report/model";
import { recover } from "./recovery-scope";
import { RecoveryProgress } from "./recovery-progress";
import { backup, currentFiles, sha256 } from "./backup";
import { moveAside, removeKokoFile, writeAtomic } from "./fs";
import type { KokoLife } from "./koko-life";
import { lstartOf, takeLock } from "./lock";
import type { OwnerWatch } from "./owner";
import type { Paths } from "./paths";
import { preflight, type PreflightCheck } from "./preflight";
import type { Entry } from "../drivers/registry";
import type { RehomeRecord } from "./rehome";
import { arrangementOf, makeExecutor, inspectBackup, rehomeFile, RestoreFile, restorePlan, runPlan, stepLines, recoveryResult, type ExecDeps, type PlanMode, type RestoreEntry, type Sink } from "./restore";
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
  afterEachStep(t: T, s: Scenario): Promise<{ name: string; verdict: Verdict }[]>;
};

/** What the desk checks read after each completed step (oracles/desk.ts). */
export type DeskReaders = {
  /** `koko state`. */
  state(): Promise<DeskInputs["state"]>;
  /** `kh displays`. */
  displays(): Promise<DeskInputs["displays"]>;
  /** `kh windows list`, without titles. */
  windows(): Promise<DeskInputs["windows"]>;
  owned(): Set<number>;
  /** Herdr and T3 Code as preflight read them, never re-read. */
  protectedApps(): DeskInputs["protectedApps"];
  /** `ps -o lstart`. */
  alive: DeskInputs["alive"];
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
  /** Without it, a step gets no desk checks. */
  desk?: DeskReaders;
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
      recovery: RunReport["recovery"];
      leftovers: RunReport["leftovers"];
      banners: string[];
    };

const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));

/** A desk reader's failure, named by the reader, so the desk rows say which one could not answer. */
class DeskReadFailed extends Error {
  constructor(readonly reader: string, e: unknown) {
    super(`${reader} failed: ${message(e)}`);
  }
}
const named = <X>(reader: string, p: Promise<X>): Promise<X> => p.catch((e: unknown) => { throw new DeskReadFailed(reader, e); });

export function createSession(d: SessionDeps): {
  run(): Promise<SessionOutcome>;
  abort(reason: string, signal?: SignalName): void;
  inputMayBeHeld(held: boolean): void;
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

  function assertExperimental(): void {
    owner.assertActive();
    if (guard.abortReason != null) throw new Error(guard.abortReason);
  }

  async function launch(): Promise<void> {
    assertExperimental();
    restoreFile?.record({ suiteKoko: null, kokoStoppedBySuite: false });
    await koko.launch();
    assertExperimental();
    await koko.waitReady();
    assertExperimental();
    const identity = await koko.pid();
    assertExperimental();
    restoreFile?.record({ suiteKoko: identity, kokoStoppedBySuite: false });
  }

  /** koko quit, the run's state removed, the seed written while koko is quit (it reads settings once), then koko ready unless `launch` is false. */
  async function freshStart(o: { launch: boolean } = { launch: true }): Promise<void> {
    assertExperimental();
    if (settings === null) throw new Error("no backup is held: a fresh start needs the session's backup (a scenario that resets koko itself declares needs.backup)");
    await koko.quit();
    assertExperimental();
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
    try {
      if (d.selected.some((s) => s.start.kind !== "nothing" || s.needs?.backup === true) && owner.aborting === null) {
        await readBaselines(paths.baselineBefore);
        await boundary("baseline-before");
        const kokoWasRunning = await koko.isRunning();
        // Quitting unparks every window, so the record is read first; it is written with the backup.
        const record = kokoWasRunning && d.recordDesk !== undefined ? await d.recordDesk() : null;
        if (kokoWasRunning) {
          if (record) {
            const bytes = JSON.stringify(record, null, 2);
            writeAtomic(join(paths.pending, "pre-quit-desk.json"), bytes);
            file.record({ ownerKoko: true, preQuitDeskSha: sha256(bytes) });
          } else file.record({ ownerKoko: true });
        }
        await koko.quit();
        if (kokoWasRunning) file.record({ kokoStoppedBySuite: true });
        assertExperimental();
        await readBaselines(paths.baselineAfter);
        await boundary("quit");
        const extra = record === null ? [] : [{ name: rehomeFile, data: JSON.stringify(record, null, 2) }];
        await backup({ paths, proc, runId: d.runId, git: d.git, kokoWasRunning, clock, extra });
        await file.add({ kind: "koko-files", backup: paths.backup, kokoWasRunning });
        guard.backupHeld = true;
        await boundary("backup");
        assertExperimental();
        const seeded = seedSettings(ownerSettings(), templates);
        settings = seeded.settings;
        seed = seeded.seed;
        writeAtomic(paths.seedFile, JSON.stringify(seed, null, 2));
        if (owner.aborting === null) await freshStart();
        file.record({ runFiles: currentFiles(paths) });
        await boundary("fresh-start");
      }
      if (owner.aborting === null) {
        let fresh = true;
        let desk: { scenario: string } & ReturnType<typeof createDesk> | null = null;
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
            persist: (e) => { assertExperimental(); return file.add(e); },
          },
        };
        scenarios = await d.runScenarios({
          ports,
          async freshStart() {
            if (!fresh) await freshStart();
            fresh = false;
          },
          shouldStop() {
            if (guard.abortReason != null) return owner.aborting ?? guard.abortReason;
            lock.heartbeat(clock.now());
            if (owner.aborting === null && existsSync(paths.stop)) {
              // The STOP file retires with the run, so it never stops the next one.
              moveAside(paths.stop, paths.pending);
              owner.abort("STOP file");
            }
            return owner.aborting;
          },
          async afterEachStep(t, s) {
            fresh = false;
            // A latched stop wins: the replay must not wait on desk reads.
            if (guard.abortReason != null || owner.aborting !== null) return [];
            const r = d.desk;
            if (r === undefined) return [];
            // One desk per scenario: an owner window's last frame never carries into the next scenario.
            if (desk?.scenario !== s.id) {
              desk = { scenario: s.id, ...createDesk() };
              if (s.deskOff !== undefined) t.note(`desk checks off: ${s.deskOff}`);
            }
            if (s.deskOff !== undefined) return [];
            try {
              const [state, displays, windows] = await Promise.all([named("koko state", r.state()), named("kh displays", r.displays()), named("kh windows list", r.windows())]);
              const alive = (pid: number, lstart: string) => named("ps -o lstart", r.alive(pid, lstart));
              return await desk.check({ state, displays, windows, owned: r.owned(), mayMove: s.mayMove, protectedApps: r.protectedApps(), alive });
            } catch (e) {
              const seenBy = e instanceof DeskReadFailed ? e.reader : "the desk checks";
              return deskCheckNames.map((name) => ({ name, verdict: unsure({ expected: "the desk readers answer", actual: message(e), seenBy }) }));
            }
          },
        });
        await boundary("scenarios");
      }
    } catch (e) {
      failure = message(e);
      owner.abort(failure);
      sink.leftovers.other.push(`the run stopped: ${failure}`);
    }

    // An abort waits for the running step to return before the replay: the replay must not race a step that
    // still changes the desk. That wait is bounded by the step's own timeouts (each proc call's `timeoutMs`,
    // each poll's `capMs`); input is refused from the abort on, and the in-flight input gets 5 s below.
    watching.abort();
    guard.abortReason = owner.aborting ?? "the experimental run has finished";
    const aborted = owner.aborting !== null && owner.aborting !== "STOP file";
    const mode: PlanMode = aborted ? "abort" : "teardown";
    let recovery: RunReport["recovery"];
    let teardown: string[];
    let attemptedRelease = false;
    const release = d.releaseInput && (async () => { attemptedRelease = true; await d.releaseInput!(); if (file.doc.inputMayBeHeld) file.record({ inputMayBeHeld: false }); });
    try {
      if (aborted) await until(async () => (owner.inFlight === 0 ? true : undefined), { everyMs: 50, capMs: 5_000, what: "the input in flight to end", clock });
      guard.arrangementArgs = arrangementOf(file.doc);
      const stored = inspectBackup(paths);
      const plan = restorePlan(file.doc, stored, mode);
      const progress = RecoveryProgress.for(file, plan);
      const execute = makeExecutor({ paths, proc, koko, guard, sink, restoreFile: file, progress, releaseInput: release, caffeinate, closeWindow: d.closeWindow, quitApp: d.quitApp, relaunchApp: d.relaunchApp, chromeTitles: d.chromeTitles, rehome: d.rehome });
      const lines = await recover(() => runPlan(plan, execute, progress), "replay");
      recovery = lines.map(recoveryResult);
      teardown = lines.flatMap(stepLines);
    } catch (e) {
      let why = message(e);
      if (release && !attemptedRelease) {
        try { await recover(release, "replay"); } catch (releaseError) { why += `; input release failed: ${message(releaseError)}`; }
      }
      const action = "Inspect pending/ and run bun run e2e:restore --dry-run";
      recovery = [{ stage: "replay", target: "owner-state recovery", category: "essential", status: "failed", message: why, action }];
      teardown = [`✘ owner-state recovery: ${why}. ${action}`];
    } finally {
      guard.backupHeld = false;
    }
    return {
      kind: "ran",
      scenarios,
      abortReason: owner.aborting ?? failure,
      signal,
      facts: pre.facts,
      teardown,
      recovery,
      leftovers: sink.leftovers,
      banners: sink.banners,
    };
  }

  return {
    run,
    inputMayBeHeld(held) {
      if (guard.abortReason != null) return;
      if (!restoreFile) throw new Error("input needs a durable run record");
      restoreFile.record({ inputMayBeHeld: held });
    },
    abort(reason, sig) {
      signal ??= sig ?? null;
      owner.abort(reason);
    },
    async putRegistry(entries) {
      if (guard.abortReason != null) throw new Error("the recovery record is closed to new registry entries");
      if (restoreFile === null) throw new Error("the registry wrote before the run opened its restore file");
      await restoreFile.putRegistry(entries);
    },
  };
}
