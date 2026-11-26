// Recovery prepares a private copy of every declared payload under pending/. Only verified copies reach
// an install or defaults import. The original backup is retained, including on a retry.
import { lstatSync, mkdirSync, mkdtempSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { knownKokoFiles, sha256, type Manifest } from "./backup";
import { copyFile } from "./fs";
import type { Paths } from "./paths";

type Payload = { path: string; sha256: string; size?: number };
type Check = "prevalidation" | "verify prepared" | "verify installed" | "verify preserved defaults";

export class RecoveryMismatch extends Error {
  constructor(phase: Check, path: string, reason: string) {
    super(`${phase} ${path}: ${reason}`);
  }
}

const parts = (path: string): string[] => {
  const names = path.split("/");
  if (names.some((s) => s === "" || s === "." || s === "..")) throw new RecoveryMismatch("prevalidation", path, "unsafe relative payload path");
  return names;
};

/** Check each directory too: a regular file below a symlink could be outside the backup or staging area. */
export function verifiedBytes(root: string, p: Payload, phase: Check): Buffer {
  try {
    const names = parts(p.path);
    let dir = root;
    for (const name of names) {
      if (!lstatSync(dir).isDirectory()) throw new Error(`${dir} is not a directory`);
      dir = join(dir, name);
    }
    if (!lstatSync(dir).isFile()) throw new Error("not a regular file");
    const bytes = readFileSync(dir);
    const actual = sha256(bytes);
    if (actual !== p.sha256) throw new Error(`sha256 ${actual}, manifest has ${p.sha256}`);
    if (p.size !== undefined && bytes.length !== p.size) throw new Error(`size ${bytes.length}, manifest has ${p.size}`);
    return bytes;
  } catch (e) {
    throw new RecoveryMismatch(phase, join(root, p.path), e instanceof Error ? e.message : String(e));
  }
}

/** An absent support file has no directory entry, including a dangling symlink. Only ENOENT on
 * the named file in an inspectable directory establishes that fact. */
export function verifyAbsentFiles(root: string, names: readonly string[], phase: "prevalidation" | "verify installed"): void {
  if (names.length === 0) return;
  try {
    if (!lstatSync(root).isDirectory()) throw new Error("not a directory");
  } catch (e) {
    throw new RecoveryMismatch(phase, root, `cannot verify file absence: ${e instanceof Error ? e.message : String(e)}`);
  }
  for (const name of names) {
    const path = join(root, name);
    try {
      lstatSync(path);
    } catch (e) {
      if ((e as NodeJS.ErrnoException).code === "ENOENT") continue;
      throw new RecoveryMismatch(phase, path, `cannot verify file absence: ${e instanceof Error ? e.message : String(e)}`);
    }
    throw new RecoveryMismatch(phase, path, "entry exists but the manifest records this file as absent");
  }
}

export function prepareRecovery(paths: Paths, manifest: Manifest, copy = copyFile) {
  if (!("sha256" in manifest.defaults)) {
    throw new Error("prevalidation: the backup's defaults absence was not verified; legacy absence records cannot authorize deletion. Keep pending/ and inspect the original defaults before recovering manually");
  }
  const files = manifest.files.map((f) => {
    if (parts(f.path)[0]?.toLowerCase() === "socket" || !Number.isSafeInteger(f.size) || f.size < 0) throw new RecoveryMismatch("prevalidation", f.path, "invalid file entry");
    return { ...f, relative: f.path, path: `files/${f.path}` };
  });
  const present = new Set(files.map((f) => f.relative));
  const absent = new Set(manifest.absent ?? []);
  for (const name of knownKokoFiles) {
    if (present.has(name) === absent.has(name)) {
      throw new RecoveryMismatch("prevalidation", name, "the manifest must record this file as either backed up or absent");
    }
  }
  const absentFiles = knownKokoFiles.filter((name) => absent.has(name));
  verifyAbsentFiles(join(paths.backup, "files"), absentFiles, "prevalidation");
  const defaults = { path: "defaults.plist", sha256: manifest.defaults.sha256 };
  const extras = (manifest.extra ?? []).map((e) => {
    const first = parts(e.name)[0]!.toLowerCase();
    if (["files", "defaults.plist", "manifest.json"].includes(first)) throw new RecoveryMismatch("prevalidation", e.name, "reserved extra name");
    return { path: e.name, sha256: e.sha256 };
  });
  const payloads = [...files, defaults, ...extras];
  if (new Set(payloads.map((p) => p.path)).size !== payloads.length) throw new Error("prevalidation: duplicate payload paths in the manifest");
  for (const p of payloads) verifiedBytes(paths.backup, p, "prevalidation");

  const stage = mkdtempSync(join(paths.pending, "prepared-"));
  const root = join(stage, "backup");
  for (const p of payloads) {
    const dest = join(root, p.path);
    try {
      mkdirSync(dirname(dest), { recursive: true });
      copy(join(paths.backup, p.path), dest);
    } catch (e) {
      throw new Error(`prepare copy of ${p.path} into ${stage}: ${e instanceof Error ? e.message : String(e)}`);
    }
  }
  const verify = (p: Payload) => verifiedBytes(root, p, "verify prepared");
  const verifyAll = () => { for (const p of payloads) verify(p); };
  verifyAll();
  return { stage, root, files, absentFiles, defaults, extras, verify, verifyAll };
}

/** The live folder no longer has the old entries when called. Refuse a link or an unexpected destination
 * that appeared during an await. A rename must never replace another current file. */
export function installDestination(root: string, relative: string): string {
  const names = parts(relative);
  let dir = root;
  for (const name of names.slice(0, -1)) {
    if (!lstatSync(dir).isDirectory()) throw new Error(`${dir} is not a directory`);
    dir = join(dir, name);
    if (lstatSync(dir, { throwIfNoEntry: false }) === undefined) mkdirSync(dir);
  }
  if (!lstatSync(dir).isDirectory()) throw new Error(`${dir} is not a directory`);
  const dst = join(dir, names.at(-1)!);
  if (lstatSync(dst, { throwIfNoEntry: false }) !== undefined) throw new Error(`${dst} appeared during installation`);
  return dst;
}
