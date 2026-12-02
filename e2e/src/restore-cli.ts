// `bun run e2e:restore [--dry-run] [--yes] [--accept-build]`: puts the owner's state back after a run that
// crashed (owner decision 4). Input-free and not gated by E2E_LIVE: the owner runs it at the Mac.
import { Database } from "bun:sqlite";
import { existsSync, lstatSync, mkdtempSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { realClock, type Clock } from "./core/clock";
import type { GuardContext } from "./core/guard";
import { makeProc, type Proc } from "./core/proc";
import { createApps } from "./drivers/apps";
import { createKh } from "./drivers/kh";
import { createKoko } from "./drivers/koko";
import { createRegistry, type Entry, type Registry } from "./drivers/registry";
import { captureDefaults, currentFiles, domainDigest, installedBuild, type KokoBuild } from "./safety/backup";
import { RecoveryProgress, stageId, type Resolution } from "./safety/recovery-progress";
import { makeKokoLife } from "./safety/koko-life";
import { inspectLock } from "./safety/lock";
import { pathsOf } from "./safety/paths";
import { previewRehome, runRehome } from "./safety/rehome";
import { arrangementOf, makeExecutor, ownerStateLive, inspectBackup, readRehomeRecord, RestoreFile, restorePlan, runPlan, stepLines, type Sink } from "./safety/restore";
import { verifiedBytes } from "./safety/restore-payloads";
import type { GuardState } from "./safety/session";

export type RestoreCliDeps = {
  home?: string;
  /** Where koko is installed; /Applications unless a self-test passes its temp one. */
  applications?: string;
  proc?: (guard: () => GuardContext) => Proc;
  clock?: Clock;
  writeRecord?: typeof import("./safety/fs").writeAtomic;
  out?: (line: string) => void;
  err?: (line: string) => void;
};

const usage = "usage: bun run e2e:restore [--dry-run] [--yes] [--accept-build] | --resolve RUN STAGE repair|accept \"reason or evidence\"";
// koko writes titles 3 s late and scans windows every 2 s (research 10 §6): a write within 10 s of the
// run's last heartbeat is still the run's own.
const ownWriteSlackMs = 10_000;

function age(ms: number): string {
  const min = Math.max(0, Math.floor(ms / 60_000));
  return min < 60 ? `${min} min ago` : `${Math.floor(min / 60)} h ${min % 60} min ago`;
}

const buildText = (b: KokoBuild): string => `${b.version} (${b.build}, binary ${b.binarySha256.slice(0, 12)})`;

export async function main(argv: string[], deps: RestoreCliDeps = {}): Promise<number> {
  const out = deps.out ?? ((l: string) => console.log(l));
  const err = deps.err ?? ((l: string) => console.error(l));
  let resolution: Resolution | undefined;
  if (argv[0] === "--resolve") {
    const [, runId, stage, choice, reason] = argv;
    if (argv.length !== 5 || !runId || !stage || !(choice === "repair" || choice === "accept") || !reason?.trim()) { err(usage); return 2; }
    resolution = { runId, stage, choice, reason };
  }
  const flags = new Set(resolution ? [] : argv);
  if ([...flags].some((f) => !["--dry-run", "--yes", "--accept-build"].includes(f))) {
    err(usage);
    return 2;
  }
  const clock = deps.clock ?? realClock;
  const paths = pathsOf(deps.home ?? homedir(), deps.applications);
  const guard: GuardState = { backupHeld: false, pendingDir: paths.pending, arrangementArgs: null };
  // Holds the restore file's pids and windows once the plan runs; read lazily per spawn, as run.ts does.
  let registry: Registry | null = null;
  // The phase comes from the restore file, so a restore that crashed after the files came back stays in it.
  const guardContext = (): GuardContext => ({ ...guard, ...registry?.guardFacts(), ownerStateLive: ownerStateLive(paths) });
  const proc = deps.proc?.(guardContext) ?? makeProc({ guardContext, clock });

  if (!existsSync(paths.pending)) {
    if (resolution) { err("no pending run to resolve"); return 2; }
    out("nothing to restore");
    return 0;
  }
  const lock = await inspectLock(paths, proc);
  if (lock.state === "alive") {
    err(`koko e2e: run ${lock.info.runId} is still running, pid ${lock.info.pid}; nothing was restored`);
    return 2;
  }

  // Bun's SQLite handle holds an OS file lock across awaits and releases it on process death.
  // No application data is stored here. The owner record can be retired while its handle is open.
  let claim: Database | undefined;
  try {
    if (!flags.has("--dry-run")) {
      const claimPath = join(paths.pending, "recovery-lock.sqlite");
      const existing = lstatSync(claimPath, { throwIfNoEntry: false });
      if (!lstatSync(paths.pending).isDirectory() || (existing && !existing.isFile())) {
        throw new Error("unsafe pending recovery lock path");
      }
      claim = new Database(claimPath);
      try { claim.exec("PRAGMA busy_timeout=0; BEGIN EXCLUSIVE"); } catch (e) {
        if ((e as { code?: string }).code !== "SQLITE_BUSY") throw e;
        err("another standalone recovery holds pending/; wait for it to finish");
        return 2;
      }
    }
    const read = RestoreFile.read(paths);
    if (!read) throw new Error("restore.json is missing: recovery obligations cannot be established");
    const stored = inspectBackup(paths);
    const { manifest } = stored;
    const doc = read;
    const runId = doc.runId;
    if (lock.state === "crashed" && lock.info.runId !== runId) throw new Error("lock and recovery record belong to different runs");
    if (!/^[a-zA-Z0-9][a-zA-Z0-9._-]*$/.test(runId)) throw new Error("invalid recovery run identifier");
    const plan = restorePlan(doc, stored, "restore-cli");
    const file = RestoreFile.resume(paths, doc, deps.writeRecord);
    const progress = RecoveryProgress.for(file, plan, true);
    const eligible = (kind: string) => plan.some((s) => s.kind === kind && progress.state(s) === "ready");
    const unsafe = (kind: string) => plan.some((s) => s.kind === kind && ["started", "repair", "accept"].includes(progress.state(s)));
    const readyFiles = eligible("koko-files");
    const readyDefaults = eligible("koko-defaults") && !unsafe("koko-files");
    const readyKoko = eligible("relaunch-koko") && !unsafe("koko-files") && !unsafe("koko-defaults");

    out(`run ${runId}`);
    const taken = manifest?.createdAt ?? (doc.createdAt || (lock.state === "crashed" ? lock.info.startedAt : ""));
    if (manifest === null) out(plan.some((s) => s.kind === "koko-files") ? "the recorded backup has no usable manifest.json" : "no finished backup: koko's files were never touched");
    else out(`backup taken ${age(clock.now() - Date.parse(taken))}`);
    out("plan:");
    plan.forEach((s, i) => {
      const state = progress.state(s);
      out(`  ${i + 1}. ${s.text}${state === "ready" ? "" : ` [${state}] ${stageId(s)}`}`);
      if (state === "started") out(progress.manual(s));
    });
    const koko = makeKokoLife({ proc, paths, clock });
    const kokoCli = createKoko({ proc, clock, paths });
    if (flags.has("--dry-run")) {
      const step = plan.find((s) => s.kind === "rehome");
      if (step !== undefined && progress.state(step) === "ready") {
        const record = readRehomeRecord(paths);
        // A koko that answers no live state is previewed as one that is not running.
        const live = record !== null && (await koko.isRunning()) ? await kokoCli.state().catch(() => null) : null;
        for (const l of previewRehome(record, live, step.relaunch)) out(`re-home: ${l}`);
      }
      return 0;
    }

    if (resolution) {
      try { progress.resolve(resolution); } catch (e) { err(String(e)); return 2; }
    }
    if (!resolution && manifest !== null && (readyFiles || readyDefaults || readyKoko)) {
      const now = await installedBuild(proc, paths);
      const was = manifest.koko;
      if (!flags.has("--accept-build") && (now.version !== was.version || now.build !== was.build || now.binarySha256 !== was.binarySha256)) {
        err(`koko e2e: the installed koko is ${buildText(now)}, the backup was taken with ${buildText(was)}; a newer build can set the restored state aside. Reinstall the backed-up build, or pass --accept-build`);
        return 2;
      }
      const stoppedAt = lock.state === "crashed" ? lock.info.heartbeat : Date.parse(manifest.createdAt);
      const expectedFiles = doc.runFiles ?? Object.fromEntries(manifest.files.map((f) => [f.path, f.sha256]));
      const inventory = readyFiles ? currentFiles(paths) : {};
      const names = readyFiles ? new Set(["state.json", "settings.json", ...Object.keys(expectedFiles), ...Object.keys(inventory)]) : [];
      const changed = [...names].flatMap((name) => {
        const p = join(paths.kokoFolder, name);
        if (!Object.hasOwn(inventory, name)) return Object.hasOwn(expectedFiles, name) ? [`${name} removed`] : [];
        if (!["state.json", "settings.json"].includes(name) && expectedFiles[name] !== inventory[name]) return [`${name} changed`];
        if (inventory[name] === "non-regular") return [`${name} is not a regular file`];
        const at = statSync(p).mtimeMs;
        return ["state.json", "settings.json"].includes(name) && at > stoppedAt + ownWriteSlackMs ? [`${name} changed at ${new Date(at).toLocaleString()}`] : [];
      });
      if (readyDefaults && "sha256" in manifest.defaults && !flags.has("--yes")) {
        const dir = mkdtempSync(join(paths.pending, "drift-"));
        const current = join(dir, "current-defaults.plist");
        await captureDefaults(proc, current);
        if (doc.beforeImportSha === undefined) verifiedBytes(paths.backup, { path: "defaults.plist", sha256: manifest.defaults.sha256 }, "prevalidation");
        const expected = doc.beforeImportSha ?? (await domainDigest(proc, join(paths.backup, "defaults.plist")));
        if ((await domainDigest(proc, current)) !== expected) changed.push("defaults domain changed");
      }
      if (changed.length > 0 && !flags.has("--yes")) {
        err(`koko e2e: koko's ${changed.join(" and ")}, after the run stopped at ${new Date(stoppedAt).toLocaleString()}; the restore moves them aside into ${paths.displaced}. Pass --yes to restore`);
        return 2;
      }
    }

    guard.backupHeld = manifest !== null;
    guard.arrangementArgs = arrangementOf(doc);
    const sink: Sink = { leftovers: { ownerWindowsNotRehomed: [], appsNotRelaunched: [], settingsNotRestored: [], restoreMismatch: [], other: [] }, banners: [] };
    const kh = createKh({ proc, clock, arming: null });
    // The replay registers nothing. The registry holds the restore file's pids and windows, so the guard lets
    // `kh windows close` and `kill -TERM` reach only what the file lists as the suite's.
    registry = createRegistry({ proc, kh, persist: async () => {}, runId, clock });
    registry.adopt(doc.entries.filter((e): e is Entry => e.kind === "pid" || e.kind === "window"));
    const apps = createApps({ proc, kh, registry, clock });
    const lines = await runPlan(
      plan,
      makeExecutor({ paths, proc, koko, guard, sink, progress, restoreFile: file, releaseInput: async () => {
        if (doc.inputMayBeHeld) throw new Error("input may still be held: release it manually and resolve release-input for this run");
        return "the run record shows no input in flight; no release input was posted";
      }, closeWindow: (w) => apps.closeWindow(w), quitApp: (a) => apps.quitOwned(a), relaunchApp: (e) => apps.relaunch(e, true), chromeTitles: () => apps.chromeTitles(), rehome: (record, relaunch) => runRehome({ koko: kokoCli, kh, clock }, record, relaunch, true) }),
      progress,
      resolution !== undefined,
    );
    guard.backupHeld = false;
    for (const l of lines) for (const line of stepLines(l)) out(line);
    for (const b of sink.banners) out(`! ${b}`);
    for (const [what, items] of Object.entries(sink.leftovers)) for (const item of items) out(`leftover (${what}): ${item}`);
    return lines.every((l) => l.ok) ? 0 : 1;
  } catch (e) {
    err(`Recovery refused: ${String(e)}. Preserve ${paths.pending}, inspect restore.json, backup/ and displaced/ before manual recovery.`);
    return 1;
  } finally { claim?.close(); }
}

if (import.meta.main) process.exit(await main(process.argv.slice(2)));
