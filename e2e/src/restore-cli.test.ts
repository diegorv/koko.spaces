import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, readdirSync, readFileSync, symlinkSync, utimesSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { main } from "./restore-cli";
import { FakeMac, harnessPid, ownerSettings, ownerState } from "./safety/fake-mac";
import type { LockInfo } from "./safety/lock";
import { crashAt } from "./safety/session-harness";
import { moveAside } from "./safety/fs";
import { sha256, type Manifest } from "./safety/backup";

async function cli(mac: FakeMac, argv: string[]) {
  const out: string[] = [];
  const err: string[] = [];
  const code = await main(argv, { home: mac.home, proc: (g) => mac.proc(g), clock: mac.clock, out: (l) => void out.push(l), err: (l) => void err.push(l) });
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
      "  2. quit koko, move the run's files aside, put back the 4 files and the defaults domain of the backup",
      "  3. relaunch koko and wait until it is ready and trusted",
      expect.stringMatching(/^ {2}4\. stop caffeinate \(pid \d+\)$/) as unknown as string,
      "  5. retire pending/ to done/run-1/",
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
