import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, readdirSync, readFileSync, symlinkSync, utimesSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { main, type RestoreCliDeps } from "./restore-cli";
import { FakeDesk, mainKey } from "./safety/fake-desk";
import { writeAtomic } from "./safety/fs";
import { FakeMac, harnessPid, ownerSettings, ownerState, reversedKeys } from "./safety/fake-mac";
import type { LockInfo } from "./safety/lock";
import { liveRun } from "./run";
import { setup, runDir } from "./safety/run-harness";
import { crashAt, testScenario } from "./safety/session-harness";
import { moveAside } from "./safety/fs";
import { sha256, type Manifest } from "./safety/backup";

async function cli(mac: FakeMac, argv: string[], deps: Partial<RestoreCliDeps> = {}) {
  const out: string[] = [];
  const err: string[] = [];
  const code = await main(argv, { home: mac.home, applications: mac.applications, proc: (g) => mac.proc(g), clock: mac.clock, out: (l) => void out.push(l), err: (l) => void err.push(l), ...deps });
  return { code, out, err };
}

/** koko's live files last written at `ms` after the run's last heartbeat. */
function writtenAfterHeartbeat(mac: FakeMac, ms: number): void {
  const lock = JSON.parse(readFileSync(mac.paths.lock, "utf8")) as LockInfo;
  const at = new Date(lock.heartbeat + ms);
  for (const name of ["state.json", "settings.json"]) utimesSync(join(mac.paths.kokoFolder, name), at, at);
}

const listing = (dir: string): string[] => (existsSync(dir) ? readdirSync(dir, { recursive: true }).map(String).sort() : []);

describe("e2e:restore", () => {
  test("--dry-run prints the age and the plan and changes nothing", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    mac.clock.advance((2 * 60 + 14) * 60_000);
    const before = { koko: listing(mac.paths.kokoFolder), e2e: listing(mac.paths.e2eRoot), state: mac.file("state.json"), calls: mac.calls.length };
    const r = await cli(mac, ["--dry-run"]);
    expect(r.code).toBe(0);
    expect(r.out.slice(0, 3)).toEqual(["run run-1", "backup taken 2 h 14 min ago", "plan:"]);
    expect(r.out.slice(3)).toEqual([
      "  1. release modifiers and the mouse button",
      "  2. quit koko, move the run's files aside, put back the 4 backed-up files",
      "  3. restore the backed-up defaults domain",
      "  4. relaunch koko and wait until it is ready and trusted",
      expect.stringMatching(/^ {2}5\. stop caffeinate \(pid \d+\)$/) as unknown as string,
      "  6. retire pending/ to done/run-1/",
    ]);
    expect({ koko: listing(mac.paths.kokoFolder), e2e: listing(mac.paths.e2eRoot), state: mac.file("state.json") }).toEqual({ koko: before.koko, e2e: before.e2e, state: before.state });
    expect(mac.calls.slice(before.calls).map((c) => c[0])).toEqual(["ps"]);
  });

  test("it closes the Chrome windows the restore file lists, through kh, and no other Chrome window", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    const chromeLstart = "Tue Nov 24 09:00:00 2026";
    mac.processes.set(777, chromeLstart);
    // 9001 is the suite's; 9002 is the owner's own window in the same Chrome.
    mac.khWindows.push({ id: 9001, pid: 777 }, { id: 9002, pid: 777 });
    const doc = JSON.parse(readFileSync(mac.paths.restoreFile, "utf8")) as { entries: unknown[] };
    doc.entries.push({ kind: "window", cg: 9001, pid: 777, lstart: chromeLstart, app: "chrome", cameWithLaunch: false });
    writeFileSync(mac.paths.restoreFile, JSON.stringify(doc));
    const r = await cli(mac, []);
    expect(r.err).toEqual([]);
    expect(r.code).toBe(0);
    expect(r.out).toContain("  2. close the 1 Chrome windows the suite opened");
    expect(r.out).toContain("✔ the suite's Chrome windows: 1 closed, 0 already gone");
    // The guard let `kh windows close 9001` through, and nothing else was closed.
    expect(mac.calls.filter((c) => c[0]?.endsWith("/kh") === true && c[2] === "close").map((c) => c.slice(1))).toEqual([["windows", "close", "9001"]]);
    expect(mac.khWindows).toEqual([{ id: 9002, pid: 777 }]);
  });

  test("it quits the apps the crashed run launched behind the real guard: VS Code by Apple Event, the throwaway window by kill -TERM", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    const vscode = { pid: 778, lstart: "Tue Nov 24 10:00:30 2026" };
    const sink = { pid: 779, lstart: "Tue Nov 24 10:00:31 2026" };
    for (const p of [vscode, sink]) mac.processes.set(p.pid, p.lstart);
    mac.apps.push({ pid: vscode.pid, bundle: "com.microsoft.VSCode" });
    const doc = JSON.parse(readFileSync(mac.paths.restoreFile, "utf8")) as { entries: unknown[] };
    doc.entries.push(
      { kind: "pid", ...vscode, name: "Visual Studio Code", app: "vscode" },
      { kind: "pid", ...sink, name: "KokoE2EWindow", app: "koko-e2e-window" },
    );
    writeFileSync(mac.paths.restoreFile, JSON.stringify(doc));
    const r = await cli(mac, []);
    expect(r.err).toEqual([]);
    expect(r.out.filter((l) => l.startsWith("leftover"))).toEqual([]);
    expect(r.code).toBe(0);
    expect(r.out).toContain("  2. quit the 2 apps the suite launched");
    expect(r.out).toContain("✔ the apps the suite launched: 2 quit, 0 already gone");
    const quits = mac.calls.filter((c) => c[0] === "kill" || (c[0] === "osascript" && c[2]?.endsWith("to quit") === true && !c[2].includes("koko-spaces")));
    expect(quits).toEqual([
      ["osascript", "-e", 'tell application id "com.microsoft.VSCode" to quit'],
      ["kill", "-TERM", "779"],
    ]);
    expect([mac.processes.has(vscode.pid), mac.processes.has(sink.pid)]).toEqual([false, false]);
  });

  test("with nothing pending it says so and exits 0", async () => {
    const mac = new FakeMac();
    expect(await cli(mac, [])).toEqual({ code: 0, out: ["nothing to restore"], err: [] });
    expect(mac.calls).toEqual([]);
  });

  test("it refuses while the lock's run is alive", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start", { alive: true });
    const r = await cli(mac, ["--yes"]);
    expect(r.code).toBe(2);
    expect(r.err).toEqual([`koko e2e: run run-1 is still running, pid ${harnessPid}; nothing was restored`]);
    expect(existsSync(mac.paths.pending)).toBe(true);
  });

  test("it refuses when the installed koko build differs from the backup's, unless --accept-build", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    mac.install({ build: "58", binary: "binary 58" });
    const r = await cli(mac, []);
    expect(r.code).toBe(2);
    expect(r.err[0]).toContain("the installed koko is 0.4.0 (58, binary ");
    expect(r.err[0]).toContain("the backup was taken with 0.4.0 (57, binary ");
    expect(r.err[0]).toContain("--accept-build");
    expect(existsSync(mac.paths.pending)).toBe(true);
    expect((await cli(mac, ["--accept-build"])).code).toBe(0);
    expect(mac.file("state.json")).toBe(ownerState);
  });

  test("it refuses when koko's live files changed after the run's last heartbeat, unless --yes", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "scenarios");
    writtenAfterHeartbeat(mac, 10_000);
    expect((await cli(mac, ["--dry-run"])).code).toBe(0);
    // Within 10 s of the heartbeat is the run's own write.
    const ownWrite = await cli(mac, []);
    expect(ownWrite.code).toBe(0);

    const later = new FakeMac();
    await crashAt(later, "scenarios");
    writtenAfterHeartbeat(later, 60_000);
    const r = await cli(later, []);
    expect(r.code).toBe(2);
    expect(r.err[0]).toContain("koko's state.json changed at");
    expect(r.err[0]).toContain("--yes");
    expect(later.file("state.json")).not.toBe(ownerState);
    const yes = await cli(later, ["--yes"]);
    expect(yes.code).toBe(0);
    expect(later.file("state.json")).toBe(ownerState);
    expect(later.file("settings.json")).toBe(ownerSettings);
    // The owner's later desk went aside, not away.
    expect(existsSync(join(later.paths.done, "run-1", "displaced", "1", "state.json"))).toBe(true);
  });

  test("a pending folder with no finished backup is retired without touching koko's files", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "baseline-before");
    const r = await cli(mac, []);
    expect(r.code).toBe(0);
    expect(r.out).toContain("no finished backup: koko's files were never touched");
    expect(r.out.at(-1)).toBe(`✔ pending/ retired to ${join(mac.paths.done, "run-1-incomplete")}`);
    expect(existsSync(mac.paths.pending)).toBe(false);
    expect(mac.calls.some((c) => c[2]?.endsWith("to quit"))).toBe(false);
    expect(mac.file("state.json")).toBe(ownerState);
    expect(mac.koko.running).toBe(true);
  });

  test("an unknown flag prints the usage", async () => {
    const r = await cli(new FakeMac(), ["--force"]);
    expect(r.code).toBe(2);
    expect(r.err[0]).toContain("usage: bun run e2e:restore");
  });
});

for (const failed of ["defaults.plist", "manifest.json"]) {
  test(`a completed backup with missing ${failed} is a failed pending restore`, async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    moveAside(join(mac.paths.backup, failed), join(mac.home, "aside"));
    const before = mac.file("settings.json");
    const calls = mac.calls.length;
    const result = await cli(mac, ["--yes"]);
    expect(result.code).toBe(1);
    expect(result.out.join("\n")).toContain(failed);
    expect(result.out.join("\n")).toContain("pending/ kept");
    expect(result.out.join("\n")).toContain("e2e:restore");
    expect(mac.file("settings.json")).toBe(before);
    expect(existsSync(mac.paths.pending)).toBe(true);
    expect(existsSync(mac.paths.displaced)).toBe(false);
    expect(mac.calls.slice(calls).some((c) => c[0] === "open" || (c[0] === "defaults" && c[1] === "import"))).toBe(false);
  });
}

for (const entry of ["file", "directory", "dangling link"] as const) {
  test(`restore refuses settings marked absent when the backup holds a ${entry}`, async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    const m: Manifest = JSON.parse(readFileSync(mac.paths.manifest, "utf8"));
    m.files = m.files.filter((f) => f.path !== "settings.json");
    m.absent.push("settings.json");
    writeFileSync(mac.paths.manifest, JSON.stringify(m));
    const path = join(mac.paths.backup, "files", "settings.json");
    if (entry !== "file") {
      moveAside(path, join(mac.home, "aside"));
      if (entry === "directory") mkdirSync(path);
      else symlinkSync(join(mac.home, "nonexistent"), path);
    }
    const settings = mac.file("settings.json");
    const calls = mac.calls.length;
    const result = await cli(mac, ["--yes"]);
    expect(result.code).toBe(1);
    expect(result.out.join("\n")).toContain("prevalidation");
    expect(result.out.join("\n")).toContain(path);
    expect(result.out.join("\n")).toContain("pending/ kept");
    expect(mac.file("settings.json")).toBe(settings);
    expect(existsSync(mac.paths.displaced)).toBe(false);
    expect(existsSync(mac.paths.pending)).toBe(true);
    expect(mac.calls.slice(calls).filter((a) => a[0] === "open" || a[2]?.endsWith(" to quit") || (a[0] === "defaults" && ["import", "delete"].includes(a[1] ?? "")))).toEqual([]);
  });
}

test("restore preserves a live snapshot that reappears at the last process check and skips dependent recovery", async () => {
  const mac = new FakeMac();
  const snapshot = join(mac.paths.kokoFolder, "snapshot.json");
  moveAside(snapshot, join(mac.home, "aside"));
  await crashAt(mac, "fresh-start");
  const m: Manifest = JSON.parse(readFileSync(mac.paths.manifest, "utf8"));
  expect(m.absent).toContain("snapshot.json");
  // Include a genuine re-home step, so the failure must skip it.
  const record = JSON.stringify({ schema: 1, revision: null, takenAt: "", windows: [], displays: [] });
  writeFileSync(join(mac.paths.backup, "rehome.json"), record);
  m.extra = [{ name: "rehome.json", sha256: sha256(record) }];
  writeFileSync(mac.paths.manifest, JSON.stringify(m));
  writeFileSync(snapshot, "run snapshot to preserve");
  mac.kokoDefaults = "current defaults";
  const displaced = join(mac.paths.displaced, "1", "snapshot.json");
  let wrote = false;
  mac.onArgv = (a) => {
    if (!wrote && a[2] === 'application id "dev.diegorv.koko-spaces" is running' && existsSync(displaced) && mac.file("state.json") === ownerState) {
      writeFileSync(snapshot, "snapshot written during recovery");
      wrote = true;
    }
  };
  const calls = mac.calls.length;
  const result = await cli(mac, ["--yes"]);
  expect(wrote).toBe(true);
  expect(result.code).toBe(1);
  expect(result.out.join("\n")).toContain("verify installed");
  expect(result.out.join("\n")).toContain(snapshot);
  expect(result.out.join("\n")).toContain("skipped: re-home");
  expect(result.out.join("\n")).toContain("pending/ kept");
  expect(mac.file("snapshot.json")).toBe("snapshot written during recovery");
  expect(readFileSync(displaced, "utf8")).toBe("run snapshot to preserve");
  expect(mac.kokoDefaults).toBe("current defaults");
  expect(existsSync(mac.paths.pending)).toBe(true);
  expect(mac.calls.slice(calls).filter((a) => a[0] === "open" || (a[0] === "defaults" && ["import", "delete"].includes(a[1] ?? "")))).toEqual([]);
});

test("a backup folder that cannot be inspected is not proof its recorded files were absent", async () => {
  const mac = new FakeMac();
  await crashAt(mac, "fresh-start");
  const m: Manifest = JSON.parse(readFileSync(mac.paths.manifest, "utf8"));
  m.files = [];
  m.absent = ["state.json", "settings.json", "snapshot.json"];
  writeFileSync(mac.paths.manifest, JSON.stringify(m));
  const folder = join(mac.paths.backup, "files");
  moveAside(folder, join(mac.home, "aside"));
  writeFileSync(folder, "not a directory");
  const before = mac.file("settings.json");
  const result = await cli(mac, ["--yes"]);
  expect(result.code).toBe(1);
  expect(result.out.join("\n")).toContain("prevalidation");
  expect(result.out.join("\n")).toContain(folder);
  expect(mac.file("settings.json")).toBe(before);
  expect(existsSync(mac.paths.displaced)).toBe(false);
  expect(existsSync(mac.paths.pending)).toBe(true);
});
describe("resuming the same pending recovery", () => {
  test("retirement alone follows a failed move and preserves subsequent owner edits", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    writeFileSync(mac.paths.done, "blocked");
    expect((await cli(mac, [])).code).toBe(1);
    expect(mac.file("state.json")).toBe(ownerState);
    moveAside(mac.paths.done, join(mac.home, "aside"));
    writeFileSync(join(mac.paths.kokoFolder, "snapshot.json"), "owner's new snapshot");
    mac.kokoDefaults = "owner's new defaults";
    mac.install({ build: "later" });
    const before = mac.calls.length;
    const r = await cli(mac, []);
    expect(r.code).toBe(0);
    expect(mac.calls.slice(before).filter((a) => a[0] !== "ps")).toEqual([]);
    expect(mac.file("snapshot.json")).toBe("owner's new snapshot");
    expect(mac.kokoDefaults).toBe("owner's new defaults");
    expect(existsSync(join(mac.paths.done, "run-1"))).toBe(true);
  });

  test("an interrupted import keeps completed files and requires a specific manual resolution", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    mac.defaultsImportFailure = true;
    expect((await cli(mac, [])).code).toBe(1);
    writeFileSync(join(mac.paths.kokoFolder, "settings.json"), "later settings");
    mac.defaultsImportFailure = false;
    mac.kokoDefaults = "later defaults";
    const before = mac.calls.length;
    const retry = await cli(mac, ["--yes"]);
    expect(retry.code).toBe(1);
    expect(retry.out.join("\n")).toContain("--resolve run-1 koko-defaults");
    expect(mac.file("settings.json")).toBe("later settings");
    expect(mac.kokoDefaults).toBe("later defaults");
    expect(mac.calls.slice(before).filter((a) => a[0] === "open" || a[1] === "import")).toEqual([]);
    expect((await cli(mac, ["--resolve", "wrong-run", "koko-defaults", "accept", "keeping edits"])).code).toBe(2);
    expect((await cli(mac, ["--resolve", "run-1", "koko-defaults", "accept", "keeping edits"])).code).toBe(1);
    expect(existsSync(mac.paths.pending)).toBe(true);
    expect((await cli(mac, ["--resolve", "run-1", "relaunch-koko", "repair", "checked Koko readiness myself"])).code).toBe(0);
    const archived = readFileSync(join(mac.paths.done, "run-1", "restore.json"), "utf8");
    expect(archived).toContain("keeping edits");
    expect(archived).toContain("checked Koko readiness myself");
    expect(mac.file("settings.json")).toBe("later settings");
  });
});

for (const side of ["before", "after"] as const) {
  test(`interruption ${side} recording verified files preserves owner edits on a fresh CLI`, async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    let cut = false;
    const first = await cli(mac, [], { writeRecord(path, bytes) {
      const event = JSON.parse(bytes).progress?.history.at(-1);
      if (event?.stage === "koko-files" && event.state === "verified") {
        cut = true;
        if (side === "after") writeAtomic(path, bytes);
        throw new Error("power interrupted");
      }
      writeAtomic(path, bytes);
    } });
    expect(cut).toBe(true);
    expect(first.code).toBe(1);
    expect(mac.file("settings.json")).toBe(ownerSettings);
    writeFileSync(join(mac.paths.kokoFolder, "settings.json"), "owner edit between attempts");
    const prior = mac.calls.length;
    const retry = await cli(mac, ["--yes"]);
    expect(retry.code).toBe(side === "before" ? 1 : 0);
    expect(mac.file("settings.json")).toBe("owner edit between attempts");
    expect(mac.calls.slice(prior).filter(a => a[2]?.endsWith(" to quit"))).toEqual([]);
    expect(mac.calls.slice(prior).filter(a => a[1] === "import")).toHaveLength(side === "before" ? 0 : 1);
  });
}

test("an effect-free validation failure retries once after the original payload is repaired", async () => {
  const mac = new FakeMac();
  await crashAt(mac, "fresh-start");
  writtenAfterHeartbeat(mac, 0);
  const path = join(mac.paths.backup, "files", "settings.json");
  const correct = readFileSync(path);
  writeFileSync(path, "invalid source");
  const before = mac.calls.length;
  expect((await cli(mac, [])).code).toBe(1);
  expect(mac.calls.slice(before).some(a => a[2]?.endsWith(" to quit") || a[1] === "import")).toBe(false);
  writeFileSync(path, correct);
  expect((await cli(mac, [])).code).toBe(0);
  expect(mac.file("settings.json")).toBe(ownerSettings);
  expect(mac.calls.slice(before).filter(a => a[1] === "import")).toHaveLength(1);
});

test("legacy ambiguity refuses forced recovery and preserves evidence for named resolutions", async () => {
  const mac = new FakeMac();
  await crashAt(mac, "fresh-start");
  const doc = JSON.parse(readFileSync(mac.paths.restoreFile, "utf8"));
  delete doc.progress;
  doc.schema = 1;
  doc.filesRestored = true;
  writeFileSync(mac.paths.restoreFile, JSON.stringify(doc));
  const before = mac.calls.length;
  const retry = await cli(mac, ["--yes"]);
  expect(retry.code).toBe(1);
  expect(retry.out.join("\n")).toContain("--resolve run-1 koko-files");
  expect(mac.calls.slice(before).filter(a => a[0] !== "ps")).toEqual([]);
  expect(existsSync(mac.paths.pending)).toBe(true);
});

test("a partly re-homed desk keeps its unresolved target and never repeats completed effects", async () => {
  const desk = new FakeDesk();
  const mac = desk.mac;
  const first = desk.put(1, { key: 1, windowID: 11, pid: 501, app: "Terminal", bundleId: "com.apple.Terminal", zoneNumber: 1, display: mainKey });
  desk.put(1, { key: 2, windowID: 12, pid: 502, app: "Lost App", bundleId: "test.lost", zoneNumber: 2, display: mainKey });
  const args = [...mac.displayplacer.current];
  const setting = { kind: "macos-setting", domain: "com.apple.WindowManager", key: "EnableTilingByEdgeDrag", type: "bool", prior: "1" } as const;
  const h = setup(mac);
  const code = await liveRun({ deps: h.deps, selected: [testScenario()], filters: [], body: async (c) => {
    const port = c.hooks.ports.safety!;
    await port.persist({ kind: "arrangement", args });
    await port.persist(setting);
    await port.persist({ ...setting, prior: "0" });
    await port.persist({ kind: "relaunch", app: "chrome", bundleId: "com.google.Chrome" });
    await port.persist({ kind: "tmpdir", path: mac.paths.kokoFolder });
    mac.khWindows.push({ id: 888, pid: 777 });
    mac.displayplacer.current = ["suite layout"];
    mac.wm.set(setting.key, "0");
    first.placement = "free";
    first.zone = null;
    desk.ws(1).windows.pop();
    return [];
  } });
  expect(code).toBe(1);
  const report = JSON.parse(readFileSync(join(runDir(mac), "report.json"), "utf8"));
  expect(report.leftovers.ownerWindowsNotRehomed.join("\n")).toContain("Lost App");
  mac.processes.delete(harnessPid);
  expect(desk.mutations()).toEqual(["zone 1 --window 1"]);
  expect(mac.displayplacer.current).toEqual(args);
  expect(mac.wm.get(setting.key)).toBe("1");
  first.placement = "free";
  first.zone = null;
  mac.displayplacer.current = ["new owner layout"];
  mac.wm.set(setting.key, "0");
  const before = mac.calls.length;
  expect((await cli(mac, ["--yes"])).code).toBe(1);
  const resolved = await cli(mac, ["--resolve", report.runId, "rehome", "accept", "kept my new desk and closed Lost App"]);
  expect(resolved.code).toBe(0);
  expect(resolved.out.join("\n")).toContain(mac.paths.kokoFolder);
  expect(mac.calls.slice(before).filter(a => a[0] !== "ps")).toEqual([]);
  expect(desk.mutations()).toEqual(["zone 1 --window 1"]);
  expect(mac.displayplacer.current).toEqual(["new owner layout"]);
  expect(mac.wm.get(setting.key)).toBe("0");
});

test("two standalone attempts cannot apply the same pending recovery concurrently", async () => {
  const mac = new FakeMac();
  await crashAt(mac, "fresh-start");
  writtenAfterHeartbeat(mac, 0);
  let second: Promise<{ code: number; out: string[]; err: string[] }> | undefined;
  const first = await cli(mac, [], { writeRecord(path, bytes) {
    writeAtomic(path, bytes);
    if (!second) second = cli(mac, ["--yes"]);
  } });
  expect(first.code).toBe(0);
  expect((await second)?.code).toBe(2);
  expect(mac.calls.filter(a => a[1] === "import")).toHaveLength(1);
});

test("an owner change before an unstarted defaults import after file completion requires manual resolution", async () => {
  const mac = new FakeMac();
  await crashAt(mac, "fresh-start");
  writtenAfterHeartbeat(mac, 0);
  const interrupted = await cli(mac, [], { writeRecord(path, bytes) {
    writeAtomic(path, bytes);
    const e = JSON.parse(bytes).progress?.history.at(-1);
    if (e?.stage === "koko-files" && e.state === "verified") throw new Error("interrupted after file verification");
  } });
  expect(interrupted.code).toBe(1);
  mac.kokoDefaults = "owner edit";
  const at = mac.calls.length;
  expect((await cli(mac, ["--yes"])).code).toBe(1);
  expect(mac.kokoDefaults).toBe("owner edit");
  expect(mac.calls.slice(at).filter(a => a[1] === "import")).toEqual([]);
});

test("snapshot additions and defaults changes require first-attempt drift approval", async () => {
  const mac = new FakeMac();
  await crashAt(mac, "fresh-start");
  writtenAfterHeartbeat(mac, 0);
  writeFileSync(join(mac.paths.kokoFolder, "snapshot.json"), "owner snapshot");
  mac.kokoDefaults = "owner defaults after crash";
  const at = mac.calls.length;
  const r = await cli(mac, []);
  expect(r.code).toBe(2);
  expect(r.err.join("\n")).toContain("snapshot.json changed");
  expect(r.err.join("\n")).toContain("defaults domain changed");
  expect(mac.calls.slice(at).some(a => a[1] === "import" || a[2]?.endsWith(" to quit"))).toBe(false);
  expect(mac.kokoDefaults).toBe("owner defaults after crash");
});

describe("koko's defaults domain, compared by its contents", () => {
  // A fake plist holds one key per line; the real export can list the same keys in another order.
  const domain = "NSOSPLastRootDirectory = root\nNSStatusItem Preferred Position Item-0 = 120\nNSNavPanelExpandedSizeForOpenMode = 800x448\n";

  test("an import whose read-back lists the backup's keys in another order passes, and koko relaunches and re-homes", async () => {
    const mac = new FakeMac();
    mac.kokoDefaults = domain;
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    const m: Manifest = JSON.parse(readFileSync(mac.paths.manifest, "utf8"));
    const record = JSON.stringify({ schema: 1, revision: null, takenAt: "", windows: [], displays: [] });
    writeFileSync(join(mac.paths.backup, "rehome.json"), record);
    m.extra = [{ name: "rehome.json", sha256: sha256(record) }];
    writeFileSync(mac.paths.manifest, JSON.stringify(m));
    mac.defaultsImportReversesKeys = true;
    const launches = mac.koko.launches;
    const r = await cli(mac, []);
    const out = r.out.join("\n");
    expect(out).not.toContain("read-back differs");
    expect(out).toContain("the defaults domain imported and verified");
    expect(out).toContain("koko relaunched, ready and trusted");
    expect(out).toContain("the owner's windows re-homed");
    expect(out).not.toContain("skipped");
    expect(r.code).toBe(0);
    expect(mac.kokoDefaults).toBe(reversedKeys(domain));
    expect(mac.koko.launches).toBe(launches + 1);
    expect(mac.calls.some((a) => a[0] === "plutil" && a[1] === "-convert" && a[2] === "xml1")).toBe(true);
    expect(existsSync(mac.paths.pending)).toBe(false);
  });

  test("the drift check refuses a backup defaults export whose bytes differ from the manifest", async () => {
    const mac = new FakeMac();
    mac.kokoDefaults = domain;
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    writeFileSync(join(mac.paths.backup, "defaults.plist"), "corrupted");
    mac.kokoDefaults = "corrupted";
    const at = mac.calls.length;
    const r = await cli(mac, []);
    const err = r.err.join("\n");
    expect(err).toContain("prevalidation");
    expect(err).toContain("defaults.plist: sha256");
    expect(err).not.toContain("defaults domain changed");
    expect(mac.calls.slice(at).some((a) => a[1] === "import")).toBe(false);
  });

  test("a domain holding the backup's values in another key order is not a defaults change", async () => {
    const mac = new FakeMac();
    mac.kokoDefaults = domain;
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    mac.kokoDefaults = reversedKeys(domain);
    const r = await cli(mac, []);
    expect(r.err.join("\n")).not.toContain("defaults domain changed");
    expect(r.code).toBe(0);
  });
});

test("standalone optional cleanup failure exits one and archives the warning", async () => {
  const mac = new FakeMac();
  await crashAt(mac, "baseline-before");
  const record = JSON.parse(readFileSync(mac.paths.restoreFile, "utf8"));
  record.entries.push({ kind: "tmpdir", path: mac.paths.kokoFolder });
  writeFileSync(mac.paths.restoreFile, JSON.stringify(record));
  const r = await cli(mac, []);
  expect(r.code).toBe(1);
  expect(existsSync(mac.paths.pending)).toBe(false);
  const done = JSON.parse(readFileSync(join(mac.paths.done, "run-1-incomplete", "restore.json"), "utf8"));
  expect(done.progress.history).toContainEqual(expect.objectContaining({ stage: `run-temp:${mac.paths.kokoFolder}`, state: "warning" }));
});

for (const aligned of [false, true]) {
  test(`an unstarted external stage on retry ${aligned ? "verifies the existing desk" : "preserves later owner edits"}`, async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    const saved = [...mac.displayplacer.current];
    const setting = { kind: "macos-setting", domain: "com.apple.WindowManager", key: "EnableTilingByEdgeDrag", type: "bool", prior: "1" };
    const doc = JSON.parse(readFileSync(mac.paths.restoreFile, "utf8"));
    doc.entries.push({ kind: "arrangement", args: saved }, setting);
    writeFileSync(mac.paths.restoreFile, JSON.stringify(doc));
    mac.displayplacer.current = ["suite layout"];
    mac.wm.set(setting.key, "0");
    const first = await cli(mac, [], { writeRecord(path, bytes) {
      writeAtomic(path, bytes);
      const e = JSON.parse(bytes).progress.history.at(-1);
      if (e.stage === "release-input" && e.state === "verified") throw new Error("cut before display recovery");
    } });
    expect(first.code).toBe(1);
    const current = aligned ? saved : ["later owner layout"];
    mac.displayplacer.current = current;
    mac.wm.set(setting.key, aligned ? "1" : "2");
    const at = mac.calls.length;
    const retry = await cli(mac, []);
    expect(retry.code).toBe(aligned ? 0 : 1);
    expect(mac.displayplacer.current).toEqual(current);
    expect(mac.wm.get(setting.key)).toBe(aligned ? "1" : "2");
    expect(mac.calls.slice(at).filter(a => (a[0] === "displayplacer" && a[1] !== "list") || (a[0] === "defaults" && a[1] === "write"))).toEqual([]);
    if (!aligned) expect(retry.out.join("\n")).toContain("--resolve run-1 arrangement");
  });
}

test("standalone recognizes an owner-launched Koko and leaves a closed owner app alone", async () => {
  const mac = new FakeMac();
  await crashAt(mac, "fresh-start");
  writtenAfterHeartbeat(mac, 0);
  const doc = JSON.parse(readFileSync(mac.paths.restoreFile, "utf8"));
  doc.entries.push({ kind: "relaunch", app: "chrome", bundleId: "com.google.Chrome" });
  writeFileSync(mac.paths.restoreFile, JSON.stringify(doc));
  // A different start time at the same PID is a different instance.
  mac.processes.set(mac.koko.pid, "owner's later Koko start");
  const at = mac.calls.length;
  const r = await cli(mac, ["--yes"]);
  expect(r.code).toBe(1);
  expect(r.out.join("\n")).toContain("--resolve run-1 koko-files");
  expect(r.out.join("\n")).toContain("--resolve run-1 relaunch-app:com.google.Chrome");
  expect(mac.calls.slice(at).filter(a => a[0] === "open" || a[1] === "import" || a[2]?.endsWith(" to quit"))).toEqual([]);
  expect(mac.koko.running).toBe(true);
  expect(existsSync(mac.paths.pending)).toBe(true);
});
