// The restore file and its replay (spec §Safety; D1 §4; R3 S1-2, S2-7, S2-8). Every change a run makes is
// recorded in `pending/restore.json` before it happens; teardown, abort and `e2e:restore` replay it with the
// same plan. Every step is input-free: no key, click or drag, so it is safe with the owner at the Mac.
import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync } from "node:fs";
import { dirname, join } from "node:path";
import type { Clock } from "../core/clock";
import type { GuardContext } from "../core/guard";
import type { Child, Proc } from "../core/proc";
import { catalog } from "../drivers/app-catalog";
import type { Entry, OwnedApp, OwnedWindow } from "../drivers/registry";
import type { RunReport } from "../report/model";
import { sha256OfFile, type Manifest } from "./backup";
import { copyFile, moveAside, trashRunTemp, writeAtomic } from "./fs";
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
  schema: 1;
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
  ) {}

  /** Refuses when a restore file exists: an unreplayed one belongs to a run that never finished. */
  static open(paths: Paths, runId: string, clock: Clock): RestoreFile {
    if (existsSync(paths.restoreFile)) throw new Error(`${paths.restoreFile} exists: a run's changes were never put back; run bun run e2e:restore`);
    const file = new RestoreFile(paths.restoreFile, { schema: 1, runId, createdAt: new Date(clock.now()).toISOString(), entries: [] });
    writeAtomic(file.path, JSON.stringify(file.doc, null, 2));
    return file;
  }

  static read(paths: Paths): RestoreDoc | null {
    return existsSync(paths.restoreFile) ? (JSON.parse(readFileSync(paths.restoreFile, "utf8")) as RestoreDoc) : null;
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
    this.doc.filesRestored = true;
    writeAtomic(this.path, JSON.stringify(this.doc, null, 2));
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

export function readManifest(paths: Paths): Manifest | null {
  return existsSync(paths.manifest) ? (JSON.parse(readFileSync(paths.manifest, "utf8")) as Manifest) : null;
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
  | { kind: "koko-files"; manifest: Manifest }
  | { kind: "relaunch-koko" }
  | { kind: "relaunch-app"; entry: Relaunch }
  | { kind: "rehome"; relaunch: Relaunch[] }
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
export function restorePlan(file: RestoreDoc | null, current: { manifest: Manifest | null }, mode: PlanMode): PlanStep[] {
  const entries = file?.entries ?? [];
  const runId = file?.runId ?? current.manifest?.runId ?? "unknown-run";
  const steps: PlanStep[] = [{ kind: "release-input", text: "release modifiers and the mouse button" }];

  const chrome = entries.filter((e): e is WindowEntry => e.kind === "window" && e.app === "chrome" && e.cameWithLaunch !== true);
  if (chrome.length > 0) steps.push({ kind: "close-windows", windows: chrome, text: `close the ${chrome.length} Chrome windows the suite opened` });

  const launched = entries.filter((e): e is PidEntry => e.kind === "pid");
  if (launched.length > 0) steps.push({ kind: "quit-apps", apps: launched, text: `quit the ${launched.length} apps the suite launched` });

  const arrangement = arrangementOf(file);
  if (arrangement !== null) steps.push({ kind: "arrangement", args: arrangement, text: `put the display arrangement back: displayplacer ${arrangement.map((a) => `"${a}"`).join(" ")}` });

  for (const e of entries.filter((x) => x.kind === "macos-setting").reverse()) {
    steps.push({ kind: "macos-setting", entry: e, text: `put ${e.domain} ${e.key} back to ${e.prior ?? "absent"}` });
  }

  const manifest = current.manifest;
  if (manifest !== null) {
    steps.push({ kind: "koko-files", manifest, text: `quit koko, move the run's files aside, put back the ${manifest.files.length} files and the defaults domain of the backup` });
    if (manifest.kokoWasRunning) steps.push({ kind: "relaunch-koko", text: "relaunch koko and wait until it is ready and trusted" });
  }

  // One relaunch per app, however many times the run quit it.
  const relaunch: Relaunch[] = [];
  for (const e of entries) if (e.kind === "relaunch" && !relaunch.some((r) => r.app === e.app)) relaunch.push({ app: e.app, bundleId: e.bundleId });
  for (const r of relaunch) steps.push({ kind: "relaunch-app", entry: r, text: `relaunch ${catalog[r.app].name} and wait for its first window` });
  // `extra` is read from disk: a hand-made manifest may lack it.
  if (manifest?.kokoWasRunning === true && (manifest.extra ?? []).some((x) => x.name === rehomeFile)) {
    steps.push({ kind: "rehome", relaunch, text: "re-home the owner's windows from the record in the backup" });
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
export type StepLine = { step: PlanStep; ok: boolean; line: string; details?: string[] };
export type Execute = (step: PlanStep) => Promise<{ ok: boolean; line: string; details?: string[] }>;

/** A step's lines as the teardown list and `e2e:restore` print them. */
export const stepLines = (l: StepLine): string[] => [`${l.ok ? "✔" : "✘"} ${l.line}`, ...(l.details ?? []).map((x) => `  ${x}`)];

const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));

/** Runs every step, past any that fails; `pending/` is retired only when koko's files came back. */
export async function runPlan(steps: PlanStep[], execute: Execute): Promise<StepLine[]> {
  const lines: StepLine[] = [];
  for (const step of steps) {
    if (step.kind === "retire" && lines.some((l) => l.step.kind === "koko-files" && !l.ok)) {
      lines.push({ step, ok: false, line: "pending/ kept: koko's files were not put back; run bun run e2e:restore" });
      continue;
    }
    try {
      lines.push({ step, ...(await execute(step)) });
    } catch (e) {
      lines.push({ step, ok: false, line: `${step.text}: ${message(e)}` });
    }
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
  /** The run's open restore file; without one (`e2e:restore`) the phase is written to the file on disk. */
  restoreFile?: Pick<RestoreFile, "markFilesRestored">;
  /** Issue 04's `kh release-all`. */
  releaseInput?: () => Promise<void>;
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
    const r = JSON.parse(readFileSync(join(paths.backup, rehomeFile), "utf8")) as RehomeRecord;
    return r.schema === 1 && Array.isArray(r.windows) && Array.isArray(r.displays) ? r : null;
  } catch {
    return null;
  }
}

/** The restore line `displayplacer list` prints, split into its double-quoted arguments. */
export function parseDisplayplacerLine(line: string): string[] {
  const rest = line.trim().replace(/^displayplacer\s+/, "");
  return [...rest.matchAll(/"([^"]*)"/g)].map((m) => m[1] as string);
}

const sameArgs = (a: string[], b: string[]): boolean => a.length === b.length && a.every((x, i) => x === b[i]);

export function makeExecutor(d: ExecDeps): Execute {
  const { paths, proc } = d;

  async function displayplacerLine(): Promise<string> {
    const r = await proc.run(["displayplacer", "list"], { timeoutMs: 10_000 });
    if (r.exit !== 0) throw new Error(`displayplacer list failed: ${r.stderr.trim()}`);
    const line = r.stdout.split("\n").filter((l) => l.startsWith('displayplacer "')).at(-1);
    if (line === undefined) throw new Error("displayplacer list printed no restore line");
    return line;
  }

  async function arrangement(args: string[]): Promise<{ ok: boolean; line: string }> {
    if (sameArgs(parseDisplayplacerLine(await displayplacerLine()), args)) return { ok: true, line: "display arrangement already as it was" };
    d.guard.arrangementArgs = args;
    const r = await proc.run(["displayplacer", ...args], { timeoutMs: 20_000 });
    const now = await displayplacerLine();
    if (r.exit === 0 && sameArgs(parseDisplayplacerLine(now), args)) return { ok: true, line: "display arrangement put back" };
    d.sink.banners.push(`Arrangement A did not come back: ${now}`);
    return { ok: false, line: `the display arrangement did not come back: ${now}` };
  }

  async function macosSetting(e: Extract<RestoreEntry, { kind: "macos-setting" }>): Promise<{ ok: boolean; line: string }> {
    const read = await proc.run(["defaults", "read", e.domain, e.key], { timeoutMs: 5_000 });
    const now = read.exit === 0 ? read.stdout.trim() : null;
    if (now === e.prior) return { ok: true, line: `${e.key} already as it was` };
    const argv =
      e.prior === null
        ? ["defaults", "delete", e.domain, e.key]
        : ["defaults", "write", e.domain, e.key, e.type === "bool" ? "-bool" : "-int", e.type === "bool" ? (e.prior === "1" ? "true" : "false") : e.prior];
    const r = await proc.run(argv, { timeoutMs: 5_000 });
    if (r.exit === 0) return { ok: true, line: `${e.key} put back to ${e.prior ?? "absent"}` };
    d.sink.leftovers.settingsNotRestored.push(`${e.domain} ${e.key}: ${r.stderr.trim()}`);
    return { ok: false, line: `${e.key} not put back: ${r.stderr.trim()}` };
  }

  /** Moves every current entry of koko's folder except `socket/` into `displaced/<n>/`; nothing is deleted. */
  function moveRunFilesAside(): string {
    const into = join(paths.displaced, String(existsSync(paths.displaced) ? readdirSync(paths.displaced).length + 1 : 1));
    mkdirSync(into, { recursive: true });
    mkdirSync(paths.kokoFolder, { recursive: true });
    for (const name of readdirSync(paths.kokoFolder)) if (name !== "socket") moveAside(join(paths.kokoFolder, name), into);
    return into;
  }

  /** One attempt; "came back" when koko was found running before a rename or after the sha check. */
  async function putFilesBack(m: Manifest): Promise<{ cameBack: boolean; displaced: string; mismatches: string[] }> {
    const displaced = moveRunFilesAside();
    for (const f of m.files) {
      const dst = join(paths.kokoFolder, f.path);
      const tmp = `${dst}.e2e-restore.tmp`;
      mkdirSync(dirname(dst), { recursive: true });
      copyFile(join(paths.backup, "files", f.path), tmp);
      if (await d.koko.isRunning()) return { cameBack: true, displaced, mismatches: [] };
      renameSync(tmp, dst);
    }
    const mismatches = m.files.flatMap((f) => {
      const actual = sha256OfFile(join(paths.kokoFolder, f.path));
      return actual === f.sha256 ? [] : [`${f.path}: sha256 ${actual}, the backup has ${f.sha256}`];
    });
    return { cameBack: await d.koko.isRunning(), displaced, mismatches };
  }

  async function kokoFiles(m: Manifest): Promise<{ ok: boolean; line: string }> {
    // Before the first file moves: from here the owner's real state is what koko will run on.
    if (d.restoreFile === undefined) markFilesRestored(paths);
    else d.restoreFile.markFilesRestored();
    await d.koko.quit();
    let attempt = await putFilesBack(m);
    if (attempt.cameBack) {
      await d.koko.quit();
      attempt = await putFilesBack(m);
      if (attempt.cameBack) {
        d.sink.leftovers.other.push("koko relaunched during the restore");
        return { ok: false, line: "koko relaunched during the restore, twice; its files may not be the owner's" };
      }
    }
    d.sink.leftovers.restoreMismatch.push(...attempt.mismatches);

    // The run's defaults go aside with its files; then the owner's domain comes back.
    await proc.run(["defaults", "export", kokoBundleId, join(attempt.displaced, "defaults.plist")], { timeoutMs: 10_000 });
    let defaultsLine: string;
    let defaultsOk = true;
    if ("sha256" in m.defaults) {
      const r = await proc.run(["defaults", "import", kokoBundleId, join(paths.backup, "defaults.plist")], { timeoutMs: 10_000 });
      defaultsOk = r.exit === 0;
      defaultsLine = defaultsOk ? "the defaults domain imported" : `the defaults domain not imported: ${r.stderr.trim()}`;
    } else {
      const now = await proc.run(["defaults", "export", kokoBundleId, "-"], { timeoutMs: 10_000 });
      if (now.exit !== 0) defaultsLine = "the defaults domain still absent";
      else {
        const r = await proc.run(["defaults", "delete", kokoBundleId], { timeoutMs: 10_000 });
        defaultsOk = r.exit === 0;
        defaultsLine = defaultsOk ? "the run's defaults domain removed (it was absent)" : `the run's defaults domain not removed: ${r.stderr.trim()}`;
      }
    }
    if (!defaultsOk) d.sink.leftovers.other.push(defaultsLine);

    const ok = attempt.mismatches.length === 0 && defaultsOk;
    const files = attempt.mismatches.length === 0 ? `${m.files.length} files put back, every sha256 matches` : `${attempt.mismatches.length} files do not match the backup`;
    return { ok, line: `koko's files: ${files}; ${defaultsLine}; the run's files are in ${attempt.displaced}` };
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
    const record = readRehomeRecord(paths);
    let out: RehomeOutcome;
    try {
      out = await d.rehome(record, relaunch);
    } catch (e) {
      // runRehome lists what koko stopping leaves; anything else it throws still lists every window and display.
      const reason = `re-homing failed: ${message(e)}`;
      const displays = (record?.displays ?? []).flatMap((r) => (r.shownWorkspace === null ? [] : [`display ${r.key}: want "${r.shownWorkspace.name}" shown, have unknown (${reason})`]));
      out = { teardown: [reason], notRehomed: noneRehomed(record, reason), other: displays };
    }
    d.sink.leftovers.ownerWindowsNotRehomed.push(...out.notRehomed);
    d.sink.leftovers.other.push(...out.other);
    const n = out.notRehomed.length + out.other.length;
    return { ok: n === 0, line: n === 0 ? "the owner's windows re-homed" : `the owner's windows re-homed but for ${n}`, details: out.teardown };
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

  return async (step) => {
    switch (step.kind) {
      case "release-input":
        if (d.releaseInput === undefined) return { ok: true, line: "no input driver wired" };
        await d.releaseInput();
        return { ok: true, line: "modifiers and the mouse button released" };
      case "close-windows":
        return closeWindows(step.windows);
      case "quit-apps":
        return quitApps(step.apps);
      case "arrangement":
        return arrangement(step.args);
      case "macos-setting":
        return macosSetting(step.entry);
      case "koko-files":
        return kokoFiles(step.manifest);
      case "relaunch-koko":
        await d.koko.launch();
        await d.koko.waitReady();
        return { ok: true, line: "koko relaunched, ready and trusted" };
      case "relaunch-app":
        return relaunchApp(step.entry);
      case "rehome":
        return rehome(step.relaunch);
      case "caffeinate":
        return caffeinate(step.pid, step.lstart);
      case "run-temp":
        return runTemp(step.path);
      case "retire":
        return { ok: true, line: `pending/ retired to ${moveAside(paths.pending, paths.done, step.name)}` };
    }
  };
}
