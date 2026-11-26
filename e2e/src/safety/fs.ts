// The only module that deletes a file (static/no-delete.test.ts; R3 S2-9). Everything else that would
// replace or remove something moves it aside instead, so nothing of the owner's or the run's is lost.
import { closeSync, existsSync, fchmodSync, fsyncSync, lstatSync, mkdirSync, openSync, readFileSync, renameSync, rmdirSync, statSync, unlinkSync, writeSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, dirname, join, normalize, resolve, sep } from "node:path";
import { Refused } from "../core/proc";
import type { Paths } from "./paths";

const refuse = (path: string, reason: string): never => {
  throw new Refused(["delete", path], "delete-outside-allowlist", reason);
};

function writeSynced(path: string, data: string | Uint8Array, mode?: number): void {
  const fd = openSync(path, "w", mode);
  try {
    // openSync's mode passes through the umask and is ignored when the file exists.
    if (mode !== undefined) fchmodSync(fd, mode);
    const bytes = typeof data === "string" ? Buffer.from(data) : data;
    for (let at = 0; at < bytes.length;) {
      const written = writeSync(fd, bytes, at, bytes.length - at);
      if (written === 0) throw new Error(`short write to ${path}`);
      at += written;
    }
    fsyncSync(fd);
  } finally {
    closeSync(fd);
  }
}

/** Writes `<path>.tmp`, fsyncs it and renames it over `path`, so a reader sees the old file or the new one. */
export function writeAtomic(path: string, data: string): void {
  const tmp = `${path}.tmp`;
  writeSynced(tmp, data);
  renameSync(tmp, path);
  const parent = openSync(dirname(path), "r");
  try { fsyncSync(parent); } finally { closeSync(parent); }
}

/** Copies the bytes and the mode, fsynced. */
export function copyFile(src: string, dst: string): void {
  writeSynced(dst, readFileSync(src), statSync(src).mode & 0o7777);
}

/** Renames `path` into `intoDir` as `name`, adding `-2`, `-3`… on a clash, so nothing is ever overwritten. Returns where it went. */
export function moveAside(path: string, intoDir: string, name = basename(path)): string {
  mkdirSync(intoDir, { recursive: true });
  let target = join(intoDir, name);
  for (let n = 2; existsSync(target); n++) target = join(intoDir, `${name}-${n}`);
  renameSync(path, target);
  return target;
}

/** Renames a folder; refuses when `to` exists, because a rename over a folder would replace it. */
export function renameDir(from: string, to: string): void {
  if (existsSync(to)) throw new Error(`${to} exists; a rename would replace it`);
  renameSync(from, to);
}

/** Deletes one regular file directly in koko's folder, only while `pending/backup/manifest.json` holds `runId`. */
export function removeKokoFile(paths: Paths, name: string, runId: string): void {
  const path = join(paths.kokoFolder, name);
  if (name.includes("/") || name === "socket" || name === "." || name === "..") refuse(path, "only a file directly in koko's folder, never under socket/");
  let manifestRunId: unknown = null;
  try {
    manifestRunId = (JSON.parse(readFileSync(paths.manifest, "utf8")) as { runId?: unknown }).runId;
  } catch {
    refuse(path, "no finished backup is held in pending/");
  }
  if (manifestRunId !== runId) refuse(path, `the backup in pending/ belongs to run ${String(manifestRunId)}, not ${runId}`);
  if (!lstatSync(path).isFile()) refuse(path, "only a regular file");
  unlinkSync(path);
}

/**
 * Moves a run's whole temp folder into the Trash (owner decision, 2026-11-24): its VS Code and Finder
 * folders may hold deep trees, and a recursive delete of a computed path is never made. Only a real folder named `koko-e2e-*`
 * directly in `<os.tmpdir()>`, never a symlink. Returns where it went.
 */
export function trashRunTemp(path: string, trashDir: string): string {
  const full = resolve(normalize(path));
  const root = resolve(tmpdir());
  if (dirname(full) !== root || !basename(full).startsWith("koko-e2e-")) refuse(full, `only a koko-e2e-* folder directly in ${root}`);
  if (!lstatSync(full).isDirectory()) refuse(full, "only a real folder, never a symlink");
  return moveAside(full, trashDir);
}

/** Deletes one file, or one empty folder, under `<os.tmpdir()>/koko-e2e-*`; never recursively. */
export function removeRunTemp(path: string): void {
  const full = resolve(normalize(path));
  const root = resolve(tmpdir());
  const first = full.startsWith(root + sep) ? full.slice(root.length + 1).split(sep)[0] : undefined;
  if (first === undefined || !first.startsWith("koko-e2e-")) refuse(full, `only under ${join(root, "koko-e2e-*")}`);
  if (lstatSync(full).isDirectory()) rmdirSync(full);
  else unlinkSync(full);
}
