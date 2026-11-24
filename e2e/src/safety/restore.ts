// The restore file and its replay (spec §Safety; D1 §4; R3 S1-2, S2-7, S2-8). Every change a run makes is
// recorded in `pending/restore.json` before it happens; teardown, abort and `e2e:restore` replay it with the
// same plan. Every step is input-free: no key, click or drag, so it is safe with the owner at the Mac.
import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync } from "node:fs";
import { dirname, join } from "node:path";
import type { Clock } from "../core/clock";
import type { GuardContext } from "../core/guard";
import type { Child, Proc } from "../core/proc";
import type { RunReport } from "../report/model";
import { sha256OfFile, type Manifest } from "./backup";
import { copyFile, moveAside, writeAtomic } from "./fs";
import type { KokoLife } from "./koko-life";
import { lstartOf } from "./lock";
import { kokoBundleId, type Paths } from "./paths";

export type RestoreEntry =
  | { kind: "caffeinate"; pid: number; lstart: string }
  | { kind: "koko-files"; backup: string; kokoWasRunning: boolean }
  /** Owner decision 10; `prior: null` means the key was absent. */
  | { kind: "macos-setting"; domain: "com.apple.WindowManager"; key: string; type: "bool" | "int"; prior: string | null }
  /** Owner decision 9: the `displayplacer` arguments of the restore line `displayplacer list` printed. */
  | { kind: "arrangement"; args: string[] };

export type RestoreDoc = { schema: 1; runId: string; createdAt: string; entries: RestoreEntry[] };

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
}

export function readManifest(paths: Paths): Manifest | null {
  return existsSync(paths.manifest) ? (JSON.parse(readFileSync(paths.manifest, "utf8")) as Manifest) : null;
}

/** The saved arrangement, the guard's `arrangementArgs` (core/guard.ts). */
export const arrangementOf = (doc: RestoreDoc | null): string[] | null =>
  doc?.entries.find((e): e is Extract<RestoreEntry, { kind: "arrangement" }> => e.kind === "arrangement")?.args ?? null;

export type PlanMode = "teardown" | "abort" | "restore-cli";

export type PlanStep = { text: string } & (
  | { kind: "release-input" }
  | { kind: "arrangement"; args: string[] }
  | { kind: "macos-setting"; entry: Extract<RestoreEntry, { kind: "macos-setting" }> }
  | { kind: "koko-files"; manifest: Manifest }
  | { kind: "relaunch-koko" }
  | { kind: "caffeinate"; pid: number; lstart: string }
  | { kind: "retire"; name: string }
);

/**
 * The replay, in an order fixed by kind, not by insertion. Issue 05 adds closing owned windows and quitting
 * suite-launched apps (teardown only) after the release, and relaunching owner apps after koko; Issue 06
 * adds re-homing. `current.manifest` covers a crash between the backup's rename and its restore entry.
 */
export function restorePlan(file: RestoreDoc | null, current: { manifest: Manifest | null }, mode: PlanMode): PlanStep[] {
  const entries = file?.entries ?? [];
  const runId = file?.runId ?? current.manifest?.runId ?? "unknown-run";
  const steps: PlanStep[] = [{ kind: "release-input", text: "release modifiers and the mouse button" }];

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

  for (const e of entries) {
    if (e.kind === "caffeinate") steps.push({ kind: "caffeinate", pid: e.pid, lstart: e.lstart, text: `stop caffeinate (pid ${e.pid})` });
  }

  const name = manifest === null && mode === "restore-cli" ? `${runId}-incomplete` : runId;
  steps.push({ kind: "retire", name, text: `retire pending/ to done/${name}/` });
  return steps;
}

export type StepLine = { step: PlanStep; ok: boolean; line: string };
export type Execute = (step: PlanStep) => Promise<{ ok: boolean; line: string }>;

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
  /** Issue 04's `kh release-all`. */
  releaseInput?: () => Promise<void>;
  /** The run's own caffeinate child; after a crash there is none. */
  caffeinate?: Child | null;
};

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

  return async (step) => {
    switch (step.kind) {
      case "release-input":
        if (d.releaseInput === undefined) return { ok: true, line: "no input driver wired" };
        await d.releaseInput();
        return { ok: true, line: "modifiers and the mouse button released" };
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
      case "caffeinate":
        return caffeinate(step.pid, step.lstart);
      case "retire":
        return { ok: true, line: `pending/ retired to ${moveAside(paths.pending, paths.done, step.name)}` };
    }
  };
}
