// The restore file and its replay (spec §Safety; D1 §4; R3 S1-2, S2-7, S2-8). Every change a run makes is
// recorded in `pending/restore.json` before it happens; teardown, abort and `e2e:restore` replay it with the
// same plan. Every step is input-free: no key, click or drag, so it is safe with the owner at the Mac.
import { existsSync, lstatSync, mkdirSync, readdirSync, readFileSync, renameSync } from "node:fs";
import { join } from "node:path";
import type { Clock } from "../core/clock";
import type { GuardContext } from "../core/guard";
import type { Child, Proc } from "../core/proc";
import { catalog } from "../drivers/app-catalog";
import type { Entry, OwnedApp, OwnedWindow } from "../drivers/registry";
import type { RecoveryResult, RunReport } from "../report/model";
import { newProgress, optional, RecoveryProgress, RecoveryWriteError, stageId, type Progress } from "./recovery-progress";
import { captureDefaults, domainDigest, type Manifest } from "./backup";
import { type copyFile, moveAside, trashRunTemp, writeAtomic } from "./fs";
import { installDestination, prepareRecovery, RecoveryMismatch, verifiedBytes, verifyAbsentFiles } from "./restore-payloads";
import type { KokoLife } from "./koko-life";
import { lstartOf } from "./lock";
import { kokoBundleId, type Paths } from "./paths";
import { noneRehomed, type Relaunch, type RehomeOutcome, type RehomeRecord } from "./rehome";

export type RestoreEntry =
  | { kind: "caffeinate"; pid: number; lstart: string }
  | { kind: "koko-files"; backup: string; kokoWasRunning: boolean }
  /** Owner decision 10; `prior: null` means the key was absent. */
  | { kind: "macos-setting"; domain: "com.apple.WindowManager"; key: string; type: "bool" | "int"; prior: string | null }
  /** Owner decision 9: the `displayplacer` arguments of the restore line `displayplacer list` printed. */
  | { kind: "arrangement"; args: string[] }
  /** drivers/registry.ts: the suite's pids, windows and temp folder, and the owner apps it quit. */
  | Entry;

const registryKinds = new Set<string>(["pid", "window", "relaunch", "tmpdir"]);

/** The name of the re-home record (safety/rehome.ts) in the backup, beside the manifest. */
export const rehomeFile = "rehome.json";

export type RestoreDoc = {
  schema: 1 | 2;
  progress?: Progress;
  ownerKoko?: true;
  /** Recovery can quit only this suite-launched instance and reopen only after a verified suite quit. */
  suiteKoko?: { pid: number; lstart: string } | null;
  kokoStoppedBySuite?: boolean;
  inputMayBeHeld?: boolean;
  preQuitDeskSha?: string;
  /** The domain's contents before the import, as `domainDigest` gives them. */
  beforeImportSha?: string;
  runFiles?: Record<string, string>;
  runId: string;
  createdAt: string;
  entries: RestoreEntry[];
  /** Set when the restore starts putting the owner's files back: from then on core/guard.ts allows only re-homing. */
  filesRestored?: true;
};

export class RestoreFile {
  private constructor(
    private readonly path: string,
    readonly doc: RestoreDoc,
    private readonly write: typeof writeAtomic = writeAtomic,
  ) {}

  /** Refuses when a restore file exists: an unreplayed one belongs to a run that never finished. */
  static open(paths: Paths, runId: string, clock: Clock): RestoreFile {
    if (existsSync(paths.restoreFile)) throw new Error(`${paths.restoreFile} exists: a run's changes were never put back; run bun run e2e:restore`);
    const file = new RestoreFile(paths.restoreFile, { schema: 2, progress: newProgress(runId), runId, createdAt: new Date(clock.now()).toISOString(), entries: [] });
    writeAtomic(file.path, JSON.stringify(file.doc, null, 2));
    return file;
  }

  static read(paths: Paths): RestoreDoc | null {
    return existsSync(paths.restoreFile) ? (JSON.parse(readFileSync(paths.restoreFile, "utf8")) as RestoreDoc) : null;
  }

  static resume(paths: Paths, doc: RestoreDoc, write = writeAtomic): RestoreFile { return new RestoreFile(paths.restoreFile, doc, write); }

  record(update: Partial<RestoreDoc>): void {
    this.write(this.path, JSON.stringify({ ...this.doc, ...update }, null, 2));
    Object.assign(this.doc, update);
  }

  /** Resolves only once the file on disk holds the entry, so the change it records can happen after. */
  async add(entry: RestoreEntry): Promise<void> {
    this.doc.entries.push(entry);
    writeAtomic(this.path, JSON.stringify(this.doc, null, 2));
  }

  /** The registry's `persist`: every registry entry so far replaces the ones on disk, in one atomic write. */
  async putRegistry(entries: Entry[]): Promise<void> {
    this.doc.entries = [...this.doc.entries.filter((e) => !registryKinds.has(e.kind)), ...entries];
    writeAtomic(this.path, JSON.stringify(this.doc, null, 2));
  }

  /** Sets the phase on this file's doc, so a later `add` or `putRegistry` keeps it. */
  markFilesRestored(): void {
    this.record({ filesRestored: true });
  }
}

/** Writes the phase into the restore file on disk, for a replay that holds no `RestoreFile`; nothing happens when there is none. */
function markFilesRestored(paths: Paths): void {
  const doc = RestoreFile.read(paths);
  if (doc === null) return;
  writeAtomic(paths.restoreFile, JSON.stringify({ ...doc, filesRestored: true }, null, 2));
}

/** The guard's `ownerStateLive`, read from the restore file: the owner's files are coming back and `pending/` is not retired. */
export const ownerStateLive = (paths: Paths): boolean => RestoreFile.read(paths)?.filesRestored === true;

type BackupState = { manifest: Manifest | null; problem?: string };

/** A missing manifest in a published backup is different from an interrupted capture in backup.tmp/. */
export function inspectBackup(paths: Paths): BackupState {
  try {
    if (lstatSync(paths.backup, { throwIfNoEntry: false }) === undefined) return { manifest: null };
    if (!lstatSync(paths.backup).isDirectory() || !lstatSync(paths.manifest).isFile()) throw new Error("not a regular manifest in the backup folder");
    const m = JSON.parse(readFileSync(paths.manifest, "utf8")) as Manifest;
    if (m?.schema !== 1 || !Array.isArray(m.files) || m.files.some((f) => typeof f?.path !== "string") ||
        (m.extra !== undefined && (!Array.isArray(m.extra) || m.extra.some((e) => typeof e?.name !== "string"))) ||
        typeof m.koko?.version !== "string" || typeof m.koko.build !== "string" || typeof m.koko.binarySha256 !== "string" ||
        typeof m.kokoWasRunning !== "boolean" || m.defaults == null || typeof m.defaults !== "object") {
      throw new Error("invalid recovery manifest");
    }
    return { manifest: m };
  } catch (e) {
    return { manifest: null, problem: `prevalidation ${paths.manifest}: ${message(e)}` };
  }
}

/** The saved arrangement, the guard's `arrangementArgs` (core/guard.ts). */
export const arrangementOf = (doc: RestoreDoc | null): string[] | null =>
  doc?.entries.find((e): e is Extract<RestoreEntry, { kind: "arrangement" }> => e.kind === "arrangement")?.args ?? null;

export type PlanMode = "teardown" | "abort" | "restore-cli";

type WindowEntry = Extract<Entry, { kind: "window" }>;
type PidEntry = Extract<Entry, { kind: "pid" }>;

export type PlanStep = { text: string } & (
  | { kind: "release-input" }
  | { kind: "close-windows"; windows: WindowEntry[] }
  | { kind: "quit-apps"; apps: PidEntry[] }
  | { kind: "arrangement"; args: string[] }
  | { kind: "macos-setting"; entry: Extract<RestoreEntry, { kind: "macos-setting" }> }
  | { kind: "koko-files"; manifest: Manifest | null; problem?: string; filesOnly?: true }
  | { kind: "koko-defaults"; manifest: Manifest | null }
  | { kind: "relaunch-koko" }
  | { kind: "relaunch-app"; entry: Relaunch }
  | { kind: "rehome"; relaunch: Relaunch[]; preQuitSha?: string }
  | { kind: "caffeinate"; pid: number; lstart: string }
  | { kind: "run-temp"; path: string }
  | { kind: "retire"; name: string }
);

/**
 * The replay, in an order fixed by kind, not by insertion: the owner's apps are relaunched after koko, and
 * re-homing comes after them, before the leftovers are read. The only windows a step closes are the ones the
 * suite opened in Chrome, the owner's own app (owner decision 12). Every mode quits the apps the suite launched
 * (Issue 32), before the run's temp folder goes, since one may have it open. `current.manifest` covers a crash
 * between the backup's rename and its restore entry.
 */
export function restorePlan(file: RestoreDoc | null, current: BackupState, mode: PlanMode): PlanStep[] {
  const entries = file?.entries ?? [];
  const runId = file?.runId ?? current.manifest?.runId ?? "unknown-run";
  const steps: PlanStep[] = [{ kind: "release-input", text: "release modifiers and the mouse button" }];

  const chrome = entries.filter((e): e is WindowEntry => e.kind === "window" && e.app === "chrome" && e.cameWithLaunch !== true);
  if (chrome.length > 0) steps.push({ kind: "close-windows", windows: chrome, text: `close the ${chrome.length} Chrome windows the suite opened` });

  const launched = entries.filter((e): e is PidEntry => e.kind === "pid");
  if (launched.length > 0) steps.push({ kind: "quit-apps", apps: launched, text: `quit the ${launched.length} apps the suite launched` });

  const arrangement = arrangementOf(file);
  if (arrangement !== null) steps.push({ kind: "arrangement", args: arrangement, text: `put the display arrangement back: displayplacer ${arrangement.map((a) => `"${a}"`).join(" ")}` });

  const settingKeys = new Set<string>();
  for (const e of entries.filter((x) => x.kind === "macos-setting").filter((e) => {
    if (settingKeys.has(e.key)) return false;
    settingKeys.add(e.key);
    return true;
  }).reverse()) {
    steps.push({ kind: "macos-setting", entry: e, text: `put ${e.domain} ${e.key} back to ${e.prior ?? "absent"}` });
  }

  const manifest = current.manifest;
  const rehomeHash = manifest?.extra?.find((e) => e.name === rehomeFile)?.sha256;
  if (file?.preQuitDeskSha && rehomeHash && rehomeHash !== file.preQuitDeskSha) throw new Error("the backup re-home record differs from the pre-quit desk");
  if (manifest && file && manifest.runId !== file.runId) throw new Error("backup and restore record belong to different runs");
  const recordedBackup = entries.find((e) => e.kind === "koko-files");
  if (manifest === null && (recordedBackup || current.problem)) {
    const problem = current.problem ?? "prevalidation: the recorded backup's manifest.json is missing";
    steps.push({ kind: "koko-files", manifest: null, problem, text: "verify the completed backup" });
    steps.push({ kind: "koko-defaults", manifest: null, text: "restore the backed-up defaults domain" });
    if (recordedBackup?.kokoWasRunning || file?.ownerKoko) steps.push({ kind: "relaunch-koko", text: "relaunch koko and wait until it is ready and trusted" });
  }
  if (manifest !== null) {
    steps.push({ kind: "koko-files", manifest, filesOnly: true, text: `quit koko, move the run's files aside, put back the ${manifest.files.length} backed-up files` });
    steps.push({ kind: "koko-defaults", manifest, text: "restore the backed-up defaults domain" });
    if (manifest.kokoWasRunning) steps.push({ kind: "relaunch-koko", text: "relaunch koko and wait until it is ready and trusted" });
  }

  if (!manifest && file?.ownerKoko && !steps.some((s) => s.kind === "relaunch-koko")) {
    steps.push({ kind: "relaunch-koko", text: "relaunch koko and wait until it is ready and trusted" });
  }
  // One relaunch per app, however many times the run quit it.
  const relaunch: Relaunch[] = [];
  for (const e of entries) if (e.kind === "relaunch" && !relaunch.some((r) => r.app === e.app)) relaunch.push({ app: e.app, bundleId: e.bundleId });
  for (const r of relaunch) steps.push({ kind: "relaunch-app", entry: r, text: `relaunch ${catalog[r.app].name} and wait for its first window` });
  // `extra` is read from disk: a hand-made manifest may lack it.
  if (manifest?.kokoWasRunning === true && (manifest.extra ?? []).some((x) => x.name === rehomeFile)) {
    steps.push({ kind: "rehome", relaunch, text: "re-home the owner's windows from the record in the backup" });
  }

  if (file?.preQuitDeskSha && !steps.some((s) => s.kind === "rehome")) {
    steps.push({ kind: "rehome", relaunch, preQuitSha: file.preQuitDeskSha, text: "re-home the owner's windows from the verified pre-quit record" });
  }

  for (const e of entries) {
    if (e.kind === "caffeinate") steps.push({ kind: "caffeinate", pid: e.pid, lstart: e.lstart, text: `stop caffeinate (pid ${e.pid})` });
  }
  for (const e of entries) {
    if (e.kind === "tmpdir") steps.push({ kind: "run-temp", path: e.path, text: `move the run's temp folder ${e.path} to the Trash` });
  }

  const name = manifest === null && mode === "restore-cli" ? `${runId}-incomplete` : runId;
  steps.push({ kind: "retire", name, text: `retire pending/ to done/${name}/` });
  return steps;
}

/** `details` are the lines of a step that does several things (re-homing's commands), for the teardown list. */
export type StepLine = { step: PlanStep; ok: boolean; manual?: boolean; skipped?: boolean; line: string; details?: string[] };
export type Execute = (step: PlanStep) => Promise<{ ok: boolean; line: string; details?: string[] }>;

export function recoveryCategory(kind: PlanStep["kind"]): RecoveryResult["category"] {
  if (kind === "retire") return "retirement";
  return ["close-windows", "quit-apps", "caffeinate", "run-temp"].includes(kind) ? "optional" : "essential";
}

/** Keep report targets printable: never serialize a backup manifest or the window record. */
export function recoveryResult(l: StepLine): RecoveryResult {
  const category = recoveryCategory(l.step.kind);
  return {
    stage: l.step.kind, target: l.step.text, category,
    status: l.manual ? "manual" : l.skipped ? "skipped" : l.ok ? "complete" : "failed", message: l.line,
    action: l.ok ? null : category === "optional" ? "Inspect the listed suite resource and clean it up if needed"
      : "Inspect pending/ and run bun run e2e:restore --dry-run",
  };
}

/** A step's lines as the teardown list and `e2e:restore` print them. */
export const stepLines = (l: StepLine): string[] => [`${l.ok ? "✔" : "✘"} ${l.line}`, ...(l.details ?? []).map((x) => `  ${x}`)];

const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));

/** Report every step, including independent cleanup and the steps skipped after an essential restore failure. */
export async function runPlan(steps: PlanStep[], execute: Execute, progress?: RecoveryProgress, bookkeepingOnly = false): Promise<StepLine[]> {
  const lines: StepLine[] = [];
  progress?.note("recovery", "attempt", bookkeepingOnly ? "manual resolution" : "replay");
  for (const step of steps) {
    const state = progress?.state(step);
    const id = stageId(step);
    if (state === "verified" || state === "repair" || state === "accept" || state === "warning") {
      const manual = state === "repair" || state === "accept";
      const evidence = progress?.lastDetail(id);
      lines.push({ step, ok: true, manual, line: `${id}: ${state} in a previous attempt; left untouched`, details: evidence ? [evidence] : [] });
      continue;
    }
    if (state === "started") {
      const why = progress!.manual(step);
      if (optional(step)) {
        progress!.note(id, "warning", `possible optional leftover: ${step.text}`);
        lines.push({ step, ok: false, line: `optional cleanup may already have run: ${step.text}; inspect it manually` });
      } else {
        const detail = progress!.lastDetail(id);
        lines.push({ step, ok: false, skipped: true, line: `pending: effects uncertain. ${why}`, details: detail ? [detail] : [] });
      }
      continue;
    }
    const unresolved = lines.filter((l) => !l.ok || l.manual);
    const dependsOn = (kinds: string[]) => unresolved.some((l) => kinds.includes(l.step.kind));
    const filesUnsafe = dependsOn(["koko-files", "koko-defaults"]);
    const blocked = (step.kind === "koko-defaults" && dependsOn(["koko-files"])) ||
      (step.kind === "relaunch-koko" && filesUnsafe) ||
      (step.kind === "rehome" && (filesUnsafe || dependsOn(["relaunch-koko", "relaunch-app", "arrangement"])));
    const keep = step.kind === "retire" && lines.some((l) => !l.ok && recoveryCategory(l.step.kind) === "essential");
    if (bookkeepingOnly && optional(step)) {
      const line = `optional leftover: inspect ${step.text}; manual resolution performs no cleanup`;
      progress?.note(id, "warning", line);
      lines.push({ step, ok: true, line });
      continue;
    }
    if (blocked || keep || (bookkeepingOnly && step.kind !== "retire")) {
      const reason = filesUnsafe ? "koko's files or defaults were not restored" : "prerequisite recovery is unresolved or was settled manually";
      const line = keep ? (filesUnsafe ? "pending/ kept: koko's files were not put back; run bun run e2e:restore" : "pending/ kept: essential work is unresolved")
        : `skipped: ${step.text}; ${bookkeepingOnly ? "bookkeeping only" : reason}`;
      lines.push({ step, ok: false, skipped: true, line: blocked && progress ? `${line}. ${progress.manual(step)}` : line });
      continue;
    }
    try {
      // Files and defaults record intent inside the executor, after preparation and before effects.
      const observationOnly = progress?.standalone && ["arrangement", "macos-setting", "relaunch-app", "rehome"].includes(step.kind);
      const recordsOwnIntent = ["koko-files", "koko-defaults", "relaunch-koko", "retire"].includes(step.kind);
      if (!observationOnly && !recordsOwnIntent) progress?.note(id, "started", step.text);
      if (step.kind === "retire") progress?.note("recovery", "attempt", "Every essential obligation is verified or explicitly resolved. Retiring pending/.");
      const result = await execute(step);
      if (step.kind !== "retire" || !result.ok) {
        progress?.note(id, result.ok ? "verified" : optional(step) ? "warning" : "failed", [result.line, ...(result.details ?? [])].join("\n"));
      }
      const needsHelp = !result.ok && progress && recoveryCategory(step.kind) === "essential";
      lines.push({ step, ...result, line: needsHelp ? `${result.line}. ${progress.manual(step)}` : result.line });
    } catch (e) {
      if (e instanceof RecoveryWriteError) throw e;
      const line = `${step.text}: ${message(e)}`;
      progress?.note(id, optional(step) ? "warning" : "failed", line);
      const action = progress && recoveryCategory(step.kind) === "essential" ? `. ${progress.manual(step)}` : "";
      lines.push({ step, ok: false, line: line + action });
    }
  }
  if (!lines.some((l) => l.step.kind === "retire" && l.ok)) {
    const pending = lines.filter((l) => !l.ok).map((l) => stageId(l.step)).join(", ");
    progress?.note("recovery", "failed", `pending stages: ${pending}`);
  }
  return lines;
}

export type Sink = { leftovers: RunReport["leftovers"]; banners: string[] };

export type ExecDeps = {
  paths: Paths;
  proc: Proc;
  koko: KokoLife;
  guard: GuardContext;
  sink: Sink;
  progress?: RecoveryProgress;
  /** Filesystem boundary for preparing a copy, before its independent read-back check. */
  copy?: typeof copyFile;
  /** The run's open restore file; without one (`e2e:restore`) the phase is written to the file on disk. */
  restoreFile?: Pick<RestoreFile, "markFilesRestored"> & Partial<Pick<RestoreFile, "record">>;
  /** Issue 04's `kh release-all`. */
  releaseInput?: () => Promise<void | string>;
  /** The run's own caffeinate child; after a crash there is none. */
  caffeinate?: Child | null;
  /** Issue 05's `apps.closeWindow`: closes a window only while its CG id is there with the same pid and lstart. */
  closeWindow?: (w: OwnedWindow) => Promise<"closed" | "already gone" | "blocked">;
  /** Issue 05's `apps.quitOwned`: quits an app the suite launched only while its pid still has the registered lstart. */
  quitApp?: (a: OwnedApp) => Promise<"quit" | "already gone">;
  /** Issue 05's `apps.relaunch`. */
  relaunchApp?: (entry: Relaunch) => Promise<{ ok: true } | { check: string }>;
  /** Issue 27's `apps.chromeTitles`: the titles of every Chrome window, read after Chrome is relaunched. */
  chromeTitles?: () => Promise<string[]>;
  /** safety/rehome.ts `runRehome` with its drivers; `record` is null when the backup's is missing or unreadable. */
  rehome?: (record: RehomeRecord | null, relaunch: Relaunch[]) => Promise<RehomeOutcome>;
};

/** The backup's re-home record, or null when it is missing or unreadable. */
export function readRehomeRecord(paths: Paths): RehomeRecord | null {
  try {
    return parseRehomeRecord(readFileSync(join(paths.backup, rehomeFile)));
  } catch {
    return null;
  }
}

function parseRehomeRecord(bytes: Buffer): RehomeRecord | null {
  const r = JSON.parse(bytes.toString("utf8")) as RehomeRecord;
  return r?.schema === 1 && Array.isArray(r.windows) && Array.isArray(r.displays) ? r : null;
}

/** The restore line `displayplacer list` prints, split into its double-quoted arguments. */
export function parseDisplayplacerLine(line: string): string[] {
  const rest = line.trim().replace(/^displayplacer\s+/, "");
  return [...rest.matchAll(/"([^"]*)"/g)].map((m) => m[1] as string);
}

const clean = (r: { exit: number | null; signal: string | null; timedOut: boolean }) => r.exit === 0 && r.signal === null && !r.timedOut;
const sameArgs = (a: string[], b: string[]): boolean => a.length === b.length && a.every((x, i) => x === b[i]);

export function makeExecutor(d: ExecDeps): Execute {
  const { paths, proc } = d;

  async function displayplacerLine(): Promise<string> {
    const r = await proc.run(["displayplacer", "list"], { timeoutMs: 10_000 });
    if (!clean(r)) throw new Error(`displayplacer list failed: ${r.stderr.trim()}`);
    const line = r.stdout.split("\n").filter((l) => l.startsWith('displayplacer "')).at(-1);
    if (line === undefined) throw new Error("displayplacer list printed no restore line");
    return line;
  }

  async function arrangement(args: string[]): Promise<{ ok: boolean; line: string }> {
    if (sameArgs(parseDisplayplacerLine(await displayplacerLine()), args)) return { ok: true, line: "display arrangement already as it was" };
    if (d.progress?.standalone) return { ok: false, line: "the current display arrangement differs from the saved one and its ownership is unknown" };
    d.guard.arrangementArgs = args;
    const r = await proc.run(["displayplacer", ...args], { timeoutMs: 20_000 });
    const now = await displayplacerLine();
    if (clean(r) && sameArgs(parseDisplayplacerLine(now), args)) return { ok: true, line: "display arrangement put back" };
    d.sink.banners.push(`Arrangement A did not come back: ${now}`);
    return { ok: false, line: `the display arrangement did not come back: ${now}` };
  }

  async function macosSetting(e: Extract<RestoreEntry, { kind: "macos-setting" }>): Promise<{ ok: boolean; line: string }> {
    async function value(): Promise<string | null> {
      const read = await proc.run(["defaults", "read", e.domain, e.key], { timeoutMs: 5_000 });
      if (clean(read)) return read.stdout.trim();
      // A failed key read cannot prove absence. Inspect a successfully exported dictionary.
      const domain = await proc.run(["defaults", "export", e.domain, "-"], { timeoutMs: 5_000 });
      if (!clean(domain)) throw new Error(`cannot verify ${e.domain} ${e.key}: ${domain.stderr.trim()}`);
      const json = await proc.run(["plutil", "-convert", "json", "-o", "-", "-"], { stdin: domain.stdout, timeoutMs: 5_000 });
      if (!clean(json)) throw new Error(`cannot read the exported ${e.domain} dictionary: ${json.stderr.trim()}`);
      const values: unknown = JSON.parse(json.stdout);
      if (!values || typeof values !== "object" || Array.isArray(values) || Object.hasOwn(values, e.key)) throw new Error(`cannot verify ${e.key} by reading the key`);
      return null;
    }
    const now = await value();
    if (now === e.prior) return { ok: true, line: `${e.key} already as it was` };
    if (d.progress?.standalone) return { ok: false, line: `${e.domain} ${e.key} is now ${now ?? "absent"}; ownership of this change is unknown` };
    const argv =
      e.prior === null
        ? ["defaults", "delete", e.domain, e.key]
        : ["defaults", "write", e.domain, e.key, e.type === "bool" ? "-bool" : "-int", e.type === "bool" ? (e.prior === "1" ? "true" : "false") : e.prior];
    const r = await proc.run(argv, { timeoutMs: 5_000 });
    if (clean(r) && (await value()) === e.prior) return { ok: true, line: `${e.key} put back to ${e.prior ?? "absent"}` };
    d.sink.leftovers.settingsNotRestored.push(`${e.domain} ${e.key}: ${r.stderr.trim()}`);
    return { ok: false, line: `${e.key} not put back: ${r.stderr.trim()}` };
  }

  // The planner puts re-homing after the essential step. Keep its verified record across the relaunch.
  let verifiedRecord: RehomeRecord | null | undefined;

  function newDisplaced(): string {
    mkdirSync(paths.displaced, { recursive: true });
    if (!lstatSync(paths.displaced).isDirectory()) throw new Error(`${paths.displaced} is not a directory`);
    for (let n = 1; ; n++) {
      const dir = join(paths.displaced, String(n));
      if (lstatSync(dir, { throwIfNoEntry: false }) !== undefined) continue;
      mkdirSync(dir);
      return dir;
    }
  }

  /** Move support-folder entries under their own names. A support file called defaults.plist and the
   * domain export are different evidence; the export gets a suffix if its usual name is taken. */
  function displaceCurrent(into: string, captured: string): string {
    mkdirSync(paths.kokoFolder, { recursive: true });
    if (!lstatSync(paths.kokoFolder).isDirectory()) throw new Error(`${paths.kokoFolder} is not a directory`);
    for (const name of readdirSync(paths.kokoFolder)) {
      if (name !== "socket") moveAside(join(paths.kokoFolder, name), into);
    }
    let name = "defaults.plist";
    for (let n = 2; lstatSync(join(into, name), { throwIfNoEntry: false }) !== undefined; n++) name = `defaults.plist-${n}`;
    renameSync(captured, join(into, name));
    return name;
  }

  /** False asks the caller to quit a spontaneously relaunched Koko and retry once. */
  async function installPrepared(prepared: ReturnType<typeof prepareRecovery>): Promise<boolean> {
    for (const p of prepared.files) {
      if (await d.koko.isRunning()) return false;
      prepared.verify(p);
      try {
        renameSync(join(prepared.root, p.path), installDestination(paths.kokoFolder, p.relative));
      } catch (e) {
        throw new Error(`install ${p.relative}: ${message(e)}`);
      }
    }
    if (await d.koko.isRunning()) return false;
    for (const p of prepared.files) verifiedBytes(paths.kokoFolder, { ...p, path: p.relative }, "verify installed");
    return true;
  }

  let preparedDefaults: { root: string; path: string; sha256: string; currentDigest: string; stage: string } | undefined;

  async function kokoDefaults(m: Manifest): Promise<{ ok: boolean; line: string }> {
    let prepared = preparedDefaults;
    if (!prepared) {
      // A fresh executor must check the original backup again. Completed live files stay untouched.
      const p = prepareRecovery(paths, m, d.copy);
      const saved = join(newDisplaced(), "defaults.plist");
      await captureDefaults(proc, saved);
      prepared = { root: p.root, ...p.defaults, stage: p.stage, currentDigest: await domainDigest(proc, saved) };
    }
    if (await d.koko.isRunning()) throw new Error("Koko is running after file recovery; inspect the pending defaults before importing");
    verifiedBytes(prepared.root, prepared, "verify prepared");
    // Preserve any change since the pre-install export: never overwrite unrecorded defaults.
    const beforePath = join(prepared.stage, "before-import.plist");
    await captureDefaults(proc, beforePath);
    const before = await domainDigest(proc, beforePath);
    if (before !== prepared.currentDigest || (d.progress?.doc.beforeImportSha && before !== d.progress.doc.beforeImportSha)) throw new Error("defaults changed during recovery; inspect the preserved domain before importing");
    const backupDigest = await domainDigest(proc, join(prepared.root, prepared.path));
    verifiedBytes(prepared.root, prepared, "verify prepared");
    d.progress?.note("koko-defaults", "started", "defaults import may have effects");
    const r = await proc.run(["defaults", "import", kokoBundleId, join(prepared.root, prepared.path)], { timeoutMs: 10_000 });
    if (!clean(r)) throw new Error(`defaults import: exit=${r.exit}, signal=${r.signal ?? "none"}, timedOut=${r.timedOut}: ${r.stderr.trim()}`);
    const afterPath = join(prepared.stage, "installed-defaults.plist");
    await captureDefaults(proc, afterPath);
    if ((await domainDigest(proc, afterPath)) !== backupDigest) throw new Error("defaults import read-back differs from the verified backup");
    return { ok: true, line: "the defaults domain imported and verified" };
  }

  async function kokoFiles(m: Manifest, filesOnly = false): Promise<{ ok: boolean; line: string }> {
    let displaced: string | undefined;
    let phase = "prepare recovery";
    try {
      for (let attempt = 0; attempt < 2; attempt++) {
        phase = "prepare recovery";
        const prepared = prepareRecovery(paths, m, d.copy);
        const extra = prepared.extras.find((p) => p.path === rehomeFile);
        let record: RehomeRecord | null = null;
        if (extra) {
          const bytes = prepared.verify(extra);
          try {
            record = parseRehomeRecord(bytes);
            if (!record) throw new Error("invalid re-home record");
          } catch (e) {
            throw new RecoveryMismatch("verify prepared", extra.path, message(e));
          }
        }

        phase = "quit koko";
        if (await d.koko.isRunning()) {
          if (d.progress?.standalone) {
            const expected = d.progress?.doc.suiteKoko;
            const current = await d.koko.pid();
            if (!expected || !current || !current.lstart || expected.pid !== current.pid || expected.lstart !== current.lstart) {
              throw new Error("the running Koko is not the verified suite-launched instance; leave it running");
            }
          }
          d.progress?.note("koko-files", "started", "Koko may write its files while quitting");
          await d.koko.quit();
          d.restoreFile?.record?.({ kokoStoppedBySuite: true });
        }
        // Reserve a separate attempt even if the export fails. A retry never overwrites its evidence.
        phase = "preserve current defaults";
        displaced = newDisplaced();
        const captured = join(prepared.stage, "current-defaults.plist");
        const current = await captureDefaults(proc, captured);
        const currentDigest = await domainDigest(proc, captured);
        if (await d.koko.isRunning()) continue;
        prepared.verifyAll();
        // A later defaults-only attempt must compare against the domain actually preserved here.
        d.restoreFile?.record?.({ beforeImportSha: currentDigest });
        phase = "displace current files";
        if (d.restoreFile === undefined) markFilesRestored(paths);
        else d.restoreFile.markFilesRestored();
        d.progress?.note("koko-files", "started", `displacing files to ${displaced}`);
        const savedDomain = displaceCurrent(displaced, captured);

        phase = "install owner state";
        if (!(await installPrepared(prepared))) throw new Error("Koko restarted after file displacement; manual resolution required");
        verifiedBytes(displaced, { path: savedDomain, sha256: current.sha256 }, "verify preserved defaults");
        prepared.verify(prepared.defaults);
        verifyAbsentFiles(paths.kokoFolder, prepared.absentFiles, "verify installed");
        verifiedRecord = record;
        preparedDefaults = { root: prepared.root, ...prepared.defaults, stage: prepared.stage, currentDigest };
        if (!filesOnly) {
          phase = "defaults import";
          await kokoDefaults(m);
        }
        return { ok: true, line: `koko's files: ${prepared.files.length} files put back, every sha256 matches; the run's files are in ${displaced}` };
      }
      d.sink.leftovers.other.push("koko relaunched during the restore");
      return { ok: false, line: `koko relaunched during the restore, twice; inspect ${paths.pending} and retry e2e:restore` };
    } catch (e) {
      if (e instanceof RecoveryWriteError) throw e;
      const why = e instanceof RecoveryMismatch ? e.message : `${phase}: ${message(e)}`;
      if (e instanceof RecoveryMismatch) d.sink.leftovers.restoreMismatch.push(why);
      else d.sink.leftovers.other.push(why);
      return { ok: false, line: `${why}; inspect ${paths.pending}${displaced ? ` (displaced evidence: ${displaced})` : ""}, correct the failure and retry bun run e2e:restore` };
    }
  }

  async function caffeinate(pid: number, lstart: string): Promise<{ ok: boolean; line: string }> {
    if (d.caffeinate != null && d.caffeinate.pid === pid) {
      await d.caffeinate.stop();
      return { ok: true, line: "caffeinate stopped" };
    }
    if ((await lstartOf(proc, pid)) !== lstart) return { ok: true, line: "caffeinate already gone" };
    d.sink.leftovers.other.push(`caffeinate (pid ${pid}) is still running; the harness never kills it`);
    return { ok: true, line: `caffeinate (pid ${pid}) still running, left alone` };
  }

  /**
   * Chrome restores its windows when it is quit and reopened, and a restored window has a new CG id, so
   * `close-windows` cannot find it. The suite's windows carry the `koko-e2e-` title; they are listed, not closed.
   */
  async function listRestoredSuiteWindows(): Promise<void> {
    if (d.chromeTitles === undefined) return;
    try {
      for (const title of (await d.chromeTitles()).filter((t) => t.startsWith("koko-e2e-"))) {
        d.sink.leftovers.other.push(`Chrome restored a window the suite opened, "${title}"; it stays open`);
      }
    } catch (x) {
      d.sink.leftovers.other.push(`Chrome's window titles could not be read after the relaunch, so the suite's windows it restored are not listed: ${message(x)}`);
    }
  }

  async function relaunchApp(e: Relaunch): Promise<{ ok: boolean; line: string }> {
    const name = catalog[e.app].name;
    let r: { ok: true } | { check: string };
    try {
      r = d.relaunchApp === undefined ? { check: `${name} not relaunched: no app driver wired` } : await d.relaunchApp(e);
    } catch (x) {
      r = { check: `${name} not relaunched: ${message(x)}` };
    }
    if ("ok" in r) {
      if (e.app === "chrome") await listRestoredSuiteWindows();
      return { ok: true, line: `${name} relaunched` };
    }
    d.sink.leftovers.appsNotRelaunched.push(r.check);
    return { ok: false, line: r.check };
  }

  async function rehome(relaunch: Relaunch[]): Promise<{ ok: boolean; line: string; details?: string[] }> {
    if (d.rehome === undefined) {
      d.sink.leftovers.ownerWindowsNotRehomed.push("no re-home driver wired");
      return { ok: false, line: "the owner's windows not re-homed: no re-home driver wired" };
    }
    let record = verifiedRecord;
    if (record === undefined) {
      const manifest = inspectBackup(paths).manifest;
      const extra = manifest?.extra?.find((e) => e.name === rehomeFile);
      record = extra ? parseRehomeRecord(verifiedBytes(paths.backup, { path: extra.name, sha256: extra.sha256 }, "prevalidation")) : readRehomeRecord(paths);
    }
    let out: RehomeOutcome;
    let failed = false;
    try {
      out = await d.rehome(record, relaunch);
    } catch (e) {
      // runRehome lists what koko stopping leaves; anything else it throws still lists every window and display.
      failed = true;
      const reason = `re-homing failed: ${message(e)}`;
      const displays = (record?.displays ?? []).flatMap((r) => (r.shownWorkspace === null ? [] : [`display ${r.key}: want "${r.shownWorkspace.name}" shown, have unknown (${reason})`]));
      out = { teardown: [reason], notRehomed: noneRehomed(record, reason), other: displays };
    }
    d.sink.leftovers.ownerWindowsNotRehomed.push(...out.notRehomed);
    d.sink.leftovers.other.push(...out.other);
    const n = out.notRehomed.length + out.other.length;
    return { ok: !failed && n === 0, line: failed && n === 0 ? "re-homing failed" : n === 0 ? "the owner's windows re-homed" : `the owner's windows re-homed but for ${n}`, details: out.teardown };
  }

  async function closeWindows(windows: WindowEntry[]): Promise<{ ok: boolean; line: string }> {
    const counts = { closed: 0, "already gone": 0 };
    const left: string[] = [];
    for (const w of windows) {
      let r: string;
      try {
        r = d.closeWindow === undefined ? "no app driver wired" : await d.closeWindow({ app: w.app, cg: w.cg, pid: w.pid, lstart: w.lstart, title: "", cameWithLaunch: false });
      } catch (x) {
        r = message(x);
      }
      if (r === "closed" || r === "already gone") counts[r]++;
      else left.push(`Chrome window ${w.cg} the suite opened stays open: ${r === "blocked" ? "a sheet blocks its close" : r}`);
    }
    d.sink.leftovers.other.push(...left);
    const line = `the suite's Chrome windows: ${counts.closed} closed, ${counts["already gone"]} already gone${left.length === 0 ? "" : `, ${left.length} left open`}`;
    return { ok: left.length === 0, line };
  }

  async function quitApps(launched: PidEntry[]): Promise<{ ok: boolean; line: string }> {
    const counts = { quit: 0, "already gone": 0 };
    const left: string[] = [];
    for (const a of launched) {
      let r: string;
      try {
        r = d.quitApp === undefined ? "no app driver wired" : await d.quitApp({ app: a.app, pid: a.pid, lstart: a.lstart, launchedBySuite: true });
      } catch (x) {
        r = message(x);
      }
      if (r === "quit" || r === "already gone") counts[r]++;
      else left.push(`${a.name} (pid ${a.pid}) still runs: ${r}`);
    }
    d.sink.leftovers.other.push(...left);
    const line = `the apps the suite launched: ${counts.quit} quit, ${counts["already gone"]} already gone${left.length === 0 ? "" : `, ${left.length} still running`}`;
    return { ok: left.length === 0, line };
  }

  async function runTemp(path: string): Promise<{ ok: boolean; line: string }> {
    if (!existsSync(path)) return { ok: true, line: "the run's temp folder is already gone" };
    return { ok: true, line: `the run's temp folder moved to the Trash: ${trashRunTemp(path, join(paths.home, ".Trash"))}` };
  }

  const execute: Execute = async (step) => {
    switch (step.kind) {
      case "release-input":
        if (d.releaseInput === undefined) {
          if (d.progress?.doc.inputMayBeHeld) throw new Error("input may still be held and no release driver is available");
          return { ok: true, line: "no input driver wired" };
        }
        return { ok: true, line: (await d.releaseInput()) ?? "modifiers and the mouse button released" };
      case "close-windows":
        return closeWindows(step.windows);
      case "quit-apps":
        return quitApps(step.apps);
      case "arrangement":
        return arrangement(step.args);
      case "macos-setting":
        return macosSetting(step.entry);
      case "koko-files":
        return step.manifest === null ? { ok: false, line: `${step.problem}; inspect ${paths.pending} and retry bun run e2e:restore` } : kokoFiles(step.manifest, step.filesOnly);
      case "koko-defaults":
        if (!step.manifest) throw new Error("no verified manifest for defaults");
        try { return await kokoDefaults(step.manifest); }
        catch (e) { if (e instanceof RecoveryWriteError) throw e; return { ok: false, line: `${message(e)}; inspect ${paths.displaced} and ${paths.pending} before resolving defaults` }; }
      case "relaunch-koko":
        if (!(await d.koko.isRunning())) {
          if (d.progress?.standalone && !d.progress?.doc.kokoStoppedBySuite) throw new Error("Koko is closed and there is no verified suite quit authorizing a relaunch");
          d.progress?.note("relaunch-koko", "started", "opening the previously running Koko");
          await d.koko.launch();
        }
        await d.koko.waitReady(undefined, false);
        return { ok: true, line: "koko relaunched, ready and trusted" };
      case "relaunch-app":
        return relaunchApp(step.entry);
      case "rehome":
        if (step.preQuitSha) {
          verifiedRecord = parseRehomeRecord(verifiedBytes(paths.pending, { path: "pre-quit-desk.json", sha256: step.preQuitSha }, "prevalidation"));
          if (!verifiedRecord) throw new Error("invalid pre-quit desk record");
        }
        return rehome(step.relaunch);
      case "caffeinate":
        return caffeinate(step.pid, step.lstart);
      case "run-temp":
        return runTemp(step.path);
      case "retire":
        return { ok: true, line: `pending/ retired to ${moveAside(paths.pending, paths.done, step.name)}` };
    }
  };
  return async (step) => {
    const lengths = Object.entries(d.sink.leftovers).map(([k, items]) => [k as keyof Sink["leftovers"], items.length] as const);
    const result = await execute(step);
    if (!d.progress) return result;
    const leftovers = lengths.flatMap(([key, length]) => d.sink.leftovers[key].slice(length).map((item) => `leftover (${key}): ${item}`));
    return leftovers.length ? { ...result, details: [...(result.details ?? []), ...leftovers] } : result;
  };
}
