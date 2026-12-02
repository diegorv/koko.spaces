// The owner's koko files and defaults domain, copied with sha256s into `pending/backup.tmp/` and renamed to
// `pending/backup/` only once every copy reads back right (spec §Safety; R3 S1-2). koko is quit first, so
// state.json is the one koko itself wrote on quit and the defaults domain is final.
import { createHash } from "node:crypto";
import { existsSync, lstatSync, mkdirSync, readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import type { Clock } from "../core/clock";
import type { Proc } from "../core/proc";
import { copyFile as fsCopyFile, renameDir, writeAtomic } from "./fs";
import { kokoBundleId, type Paths } from "./paths";

export type BackedUpFile = { path: string; size: number; sha256: string };
export type KokoBuild = { version: string; build: string; binarySha256: string; appPath: string };

export type Manifest = {
  schema: 1;
  runId: string;
  createdAt: string;
  git: { sha: string; dirty: boolean };
  koko: KokoBuild;
  kokoWasRunning: boolean;
  files: BackedUpFile[];
  extra: { name: string; sha256: string }[];
  /** Paths that are neither a regular file nor a folder (a link, a socket), left out of the copy. */
  skipped: string[];
  absent: string[];
  /** Legacy absence records are readable, but contain no trustworthy evidence authorizing deletion. */
  defaults: { sha256: string } | { absent: true; stderr: string };
};

export const sha256 = (data: Uint8Array | string): string => createHash("sha256").update(data).digest("hex");
export const sha256OfFile = (path: string): string => sha256(readFileSync(path));

/**
 * Preserve a domain only after a clean export and a readable regular output. Neither a generic nonzero exit
 * nor "does not exist" on stderr discriminates absence from failure. Until absence evidence is verified,
 * absence is unsupported: refuse rather than publishing an absent record or replacing current defaults.
 */
export async function captureDefaults(proc: Proc, plist: string): Promise<{ sha256: string }> {
  try {
    const result = await proc.run(["defaults", "export", kokoBundleId, plist], { timeoutMs: 10_000 });
    if (result.exit !== 0 || result.signal !== null || result.timedOut) {
      throw new Error(`export exit=${result.exit}, signal=${result.signal ?? "none"}, timedOut=${result.timedOut}: ${result.stderr.trim()}`);
    }
    if (!lstatSync(plist).isFile()) throw new Error("export output is not a regular file");
    return { sha256: sha256OfFile(plist) };
  } catch (e) {
    const reason = e instanceof Error ? e.message : String(e);
    throw new Error(`cannot safely capture defaults for ${kokoBundleId} at ${plist}: ${reason}; domain absence is unverified. Check the export error and destination access, then retry; no defaults replacement or deletion is authorized`);
  }
}

/**
 * The sha256 of an exported domain's contents, for comparing one export with another or with the backup.
 * `defaults export` writes a binary plist whose dictionary key order is not stable, so equal domains can
 * differ in bytes; plutil's XML form sorts the keys. A file's own integrity is still the sha256 of its bytes.
 */
export async function domainDigest(proc: Proc, plist: string): Promise<string> {
  const r = await proc.run(["plutil", "-convert", "xml1", "-o", "-", plist], { timeoutMs: 5_000 });
  if (r.exit !== 0 || r.signal !== null || r.timedOut) {
    throw new Error(`cannot read the defaults export ${plist}: plutil exit=${r.exit}, signal=${r.signal ?? "none"}, timedOut=${r.timedOut}: ${r.stderr.trim()}`);
  }
  return sha256(r.stdout);
}

export const knownKokoFiles = ["state.json", "settings.json", "snapshot.json"] as const;

/** The installed app's version, build and binary sha256 (R3 S1-2: a newer build can set a restored state.json aside). */
export async function installedBuild(proc: Proc, paths: Paths): Promise<KokoBuild> {
  const plist = join(paths.kokoApp, "Contents", "Info.plist");
  const read = async (key: string): Promise<string> => {
    const r = await proc.run(["plutil", "-extract", key, "raw", "-o", "-", plist], { timeoutMs: 5_000 });
    if (r.exit !== 0) throw new Error(`cannot read ${key} of ${plist}: ${r.stderr.trim()}`);
    return r.stdout.trim();
  };
  return { version: await read("CFBundleShortVersionString"), build: await read("CFBundleVersion"), binarySha256: sha256OfFile(paths.kokoBinary), appPath: paths.kokoApp };
}

/** Every regular file under koko's folder except `socket/`, by relative path, and what was not a file. */
export function kokoFolderFiles(paths: Paths): { files: string[]; skipped: string[] } {
  const files: string[] = [];
  const skipped: string[] = [];
  const walk = (rel: string): void => {
    for (const name of readdirSync(join(paths.kokoFolder, rel)).sort()) {
      const path = rel === "" ? name : `${rel}/${name}`;
      if (path === "socket") continue;
      const st = lstatSync(join(paths.kokoFolder, path));
      if (st.isDirectory()) walk(path);
      else if (st.isFile()) files.push(path);
      else skipped.push(path);
    }
  };
  if (existsSync(paths.kokoFolder)) walk("");
  return { files: files.sort(), skipped };
}

/** Preserve the run's last known file inventory so a missing or new entry also counts as drift. */
export function currentFiles(paths: Paths): Record<string, string> {
  const folder = lstatSync(paths.kokoFolder, { throwIfNoEntry: false });
  if (folder && !folder.isDirectory()) throw new Error(`${paths.kokoFolder} is not a directory`);
  const { files, skipped } = kokoFolderFiles(paths);
  return Object.fromEntries([
    ...files.map((name) => [name, sha256OfFile(join(paths.kokoFolder, name))]),
    ...skipped.map((name) => [name, "non-regular"]),
  ]);
}

export async function backup(o: {
  paths: Paths;
  proc: Proc;
  runId: string;
  git: { sha: string; dirty: boolean };
  kokoWasRunning: boolean;
  clock: Clock;
  /** Written into the backup beside the files; Issue 06 passes its re-home record. */
  extra?: { name: string; data: string }[];
  copy?: (src: string, dst: string) => void;
}): Promise<Manifest> {
  const { paths, proc } = o;
  const copy = o.copy ?? fsCopyFile;
  const tmp = paths.backupTmp;
  const filesDir = join(tmp, "files");
  mkdirSync(tmp);
  mkdirSync(filesDir);

  const found = kokoFolderFiles(paths);
  const files: BackedUpFile[] = found.files.map((path) => {
    const src = join(paths.kokoFolder, path);
    const dst = join(filesDir, path);
    mkdirSync(dirname(dst), { recursive: true });
    copy(src, dst);
    const bytes = readFileSync(src);
    return { path, size: bytes.length, sha256: sha256(bytes) };
  });

  const plist = join(tmp, "defaults.plist");
  const defaults = await captureDefaults(proc, plist);

  const extra = (o.extra ?? []).map((x) => {
    writeAtomic(join(tmp, x.name), x.data);
    return { name: x.name, sha256: sha256(x.data) };
  });

  const manifest: Manifest = {
    schema: 1,
    runId: o.runId,
    createdAt: new Date(o.clock.now()).toISOString(),
    git: o.git,
    koko: await installedBuild(proc, paths),
    kokoWasRunning: o.kokoWasRunning,
    files,
    extra,
    skipped: found.skipped,
    absent: knownKokoFiles.filter((name) => !found.files.includes(name)),
    defaults,
  };
  writeAtomic(join(tmp, "manifest.json"), JSON.stringify(manifest, null, 2));

  const wrong = files.filter((f) => sha256OfFile(join(filesDir, f.path)) !== f.sha256).map((f) => f.path);
  if (wrong.length > 0) throw new Error(`the backup copy of ${wrong.join(", ")} does not match the owner's file; nothing was changed`);
  renameDir(tmp, paths.backup);
  return manifest;
}
