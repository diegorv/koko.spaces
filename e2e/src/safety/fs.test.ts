import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, statSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, join } from "node:path";
import { Refused } from "../core/proc";
import { moveAside, removeKokoFile, removeRunTemp, renameDir, trashRunTemp, writeAtomic, copyFile } from "./fs";
import { pathsOf } from "./paths";

const tempHome = () => mkdtempSync(join(tmpdir(), "koko-e2e-fs-"));

function withManifest(runId: string) {
  const paths = pathsOf(tempHome());
  mkdirSync(join(paths.kokoFolder, "socket"), { recursive: true });
  mkdirSync(paths.backup, { recursive: true });
  writeFileSync(paths.manifest, JSON.stringify({ schema: 1, runId }));
  return paths;
}

describe("fs", () => {
  test("writeAtomic leaves either the old or the new file, never a partial one", () => {
    const dir = tempHome();
    const file = join(dir, "restore.json");
    writeAtomic(file, "old");
    expect(readFileSync(file, "utf8")).toBe("old");
    writeAtomic(file, "new");
    expect(readFileSync(file, "utf8")).toBe("new");
    // The write goes to <path>.tmp first, and the rename leaves no temp file behind.
    expect(readdirSync(dir)).toEqual(["restore.json"]);
    // A stale temp file from a crash mid-write is overwritten, and the real file never holds its bytes.
    writeFileSync(`${file}.tmp`, "partial");
    expect(readFileSync(file, "utf8")).toBe("new");
    writeAtomic(file, "newer");
    expect(readFileSync(file, "utf8")).toBe("newer");
  });

  test("copyFile keeps the bytes and the mode", () => {
    const dir = tempHome();
    writeFileSync(join(dir, "a"), "bytes", { mode: 0o600 });
    copyFile(join(dir, "a"), join(dir, "b"));
    expect(readFileSync(join(dir, "b"), "utf8")).toBe("bytes");
    expect(Bun.file(join(dir, "b")).size).toBe(5);
    expect(statSync(join(dir, "b")).mode & 0o777).toBe(0o600);
    // An existing destination takes the source's mode too.
    writeFileSync(join(dir, "c"), "old", { mode: 0o644 });
    copyFile(join(dir, "a"), join(dir, "c"));
    expect(statSync(join(dir, "c")).mode & 0o777).toBe(0o600);
  });

  test("moveAside keeps every byte and never overwrites an earlier displaced file", () => {
    const dir = tempHome();
    const into = join(dir, "displaced");
    for (const content of ["first", "second", "third"]) {
      writeFileSync(join(dir, "state.json"), content);
      moveAside(join(dir, "state.json"), into);
    }
    expect(readdirSync(into).sort()).toEqual(["state.json", "state.json-2", "state.json-3"]);
    expect(readFileSync(join(into, "state.json"), "utf8")).toBe("first");
    expect(readFileSync(join(into, "state.json-2"), "utf8")).toBe("second");
    expect(readFileSync(join(into, "state.json-3"), "utf8")).toBe("third");
    expect(existsSync(join(dir, "state.json"))).toBe(false);
    // A folder moves too, under the name given.
    mkdirSync(join(dir, "pending"));
    writeFileSync(join(dir, "pending", "lock"), "x");
    expect(moveAside(join(dir, "pending"), join(dir, "done"), "run-1")).toBe(join(dir, "done", "run-1"));
    expect(readFileSync(join(dir, "done", "run-1", "lock"), "utf8")).toBe("x");
  });

  test("renameDir refuses to replace an existing folder", () => {
    const dir = tempHome();
    mkdirSync(join(dir, "a"));
    mkdirSync(join(dir, "b"));
    writeFileSync(join(dir, "b", "keep"), "k");
    expect(() => renameDir(join(dir, "a"), join(dir, "b"))).toThrow();
    expect(readFileSync(join(dir, "b", "keep"), "utf8")).toBe("k");
    renameDir(join(dir, "a"), join(dir, "c"));
    expect(existsSync(join(dir, "c"))).toBe(true);
  });

  test("a koko folder file can be removed only while pending holds this run's manifest, and never under socket", () => {
    const paths = withManifest("run-1");
    writeFileSync(join(paths.kokoFolder, "state.json"), "{}");
    writeFileSync(join(paths.kokoFolder, "socket", "koko.sock"), "");
    expect(() => removeKokoFile(paths, "state.json", "run-2")).toThrow(Refused);
    expect(existsSync(join(paths.kokoFolder, "state.json"))).toBe(true);
    expect(() => removeKokoFile(paths, "socket/koko.sock", "run-1")).toThrow(Refused);
    expect(() => removeKokoFile(paths, "socket", "run-1")).toThrow(Refused);
    expect(() => removeKokoFile(paths, "../koko-spaces-e2e/pending/lock", "run-1")).toThrow(Refused);
    expect(existsSync(join(paths.kokoFolder, "socket", "koko.sock"))).toBe(true);
    removeKokoFile(paths, "state.json", "run-1");
    expect(existsSync(join(paths.kokoFolder, "state.json"))).toBe(false);

    const unbacked = pathsOf(tempHome());
    mkdirSync(unbacked.kokoFolder, { recursive: true });
    writeFileSync(join(unbacked.kokoFolder, "state.json"), "{}");
    expect(() => removeKokoFile(unbacked, "state.json", "run-1")).toThrow(Refused);
    expect(existsSync(join(unbacked.kokoFolder, "state.json"))).toBe(true);
  });

  test("any other delete is refused", () => {
    const paths = withManifest("run-1");
    mkdirSync(join(paths.kokoFolder, "sub"));
    expect(() => removeKokoFile(paths, "sub", "run-1")).toThrow(Refused);
    expect(existsSync(join(paths.kokoFolder, "sub"))).toBe(true);

    const outside = join(mkdtempSync(join(tmpdir(), "other-")), "file");
    writeFileSync(outside, "x");
    expect(() => removeRunTemp(outside)).toThrow(Refused);
    expect(() => removeRunTemp(join(tmpdir(), "koko-e2e-x", "..", "other"))).toThrow(Refused);
    expect(() => removeRunTemp(tmpdir())).toThrow(Refused);
    expect(existsSync(outside)).toBe(true);

    const runTemp = mkdtempSync(join(tmpdir(), "koko-e2e-run-"));
    writeFileSync(join(runTemp, "chrome.log"), "x");
    removeRunTemp(join(runTemp, "chrome.log"));
    expect(existsSync(join(runTemp, "chrome.log"))).toBe(false);
  });

  test("trashRunTemp moves a run's whole temp folder into the Trash, and only a koko-e2e-* folder directly in the temp dir", () => {
    const trash = join(tempHome(), ".Trash");
    const runTemp = mkdtempSync(join(tmpdir(), "koko-e2e-run-"));
    mkdirSync(join(runTemp, "chrome-profile", "Default"), { recursive: true });
    writeFileSync(join(runTemp, "chrome-profile", "Default", "Preferences"), "{}");
    const moved = trashRunTemp(`${runTemp}/`, trash);
    expect(moved).toBe(join(trash, basename(runTemp)));
    expect(existsSync(runTemp)).toBe(false);
    expect(readFileSync(join(moved, "chrome-profile", "Default", "Preferences"), "utf8")).toBe("{}");

    const nested = join(mkdtempSync(join(tmpdir(), "koko-e2e-run-")), "chrome-profile");
    mkdirSync(nested);
    const other = mkdtempSync(join(tmpdir(), "other-"));
    const link = join(tmpdir(), `koko-e2e-link-${basename(other)}`);
    symlinkSync(other, link);
    for (const p of [nested, other, tmpdir(), link, join(tmpdir(), "koko-e2e-x", "..", basename(other))]) expect(() => trashRunTemp(p, trash)).toThrow(Refused);
    expect(existsSync(nested) && existsSync(other)).toBe(true);
    expect(readdirSync(trash)).toEqual([basename(runTemp)]);
  });
});
