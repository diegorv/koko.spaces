import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import type { GuardContext } from "../core/guard";
import { backup, type Manifest } from "./backup";
import { FakeMac, ownerDefaults, ownerSettings, ownerSnapshot, ownerState } from "./fake-mac";
import { moveAside } from "./fs";
import { main as restoreCli } from "../restore-cli";
import { makeKokoLife } from "./koko-life";
import type { Boundary } from "./session";
import { crashAt } from "./session-harness";
import { makeExecutor, parseDisplayplacerLine, RestoreFile, restorePlan, runPlan, type PlanStep, type RestoreEntry, type Sink } from "./restore";

const sink = (): Sink => ({ leftovers: { ownerWindowsNotRehomed: [], appsNotRelaunched: [], settingsNotRestored: [], restoreMismatch: [], other: [] }, banners: [] });
const isRunningScript = 'application id "dev.diegorv.koko-spaces" is running';

/** A Mac whose owner files are backed up, then changed the way a run changes them. */
async function afterARun(o: { kokoWasRunning?: boolean; ownerHasSnapshot?: boolean } = {}) {
  const mac = new FakeMac();
  if (o.ownerHasSnapshot === false) moveAside(join(mac.paths.kokoFolder, "snapshot.json"), join(mac.home, "aside"));
  const guard: GuardContext = { backupHeld: true, pendingDir: mac.paths.pending, arrangementArgs: null };
  const proc = mac.proc(() => guard);
  const koko = makeKokoLife({ proc, paths: mac.paths, clock: mac.clock });
  await koko.quit();
  mkdirSync(mac.paths.pending, { recursive: true });
  const manifest = await backup({ paths: mac.paths, proc, runId: "run-1", git: { sha: "abc1234", dirty: false }, kokoWasRunning: o.kokoWasRunning ?? true, clock: mac.clock });
  // The run: a fresh state, the seed, a new snapshot, a .bad file, its own defaults, koko running.
  const f = mac.paths.kokoFolder;
  writeFileSync(join(f, "state.json"), '{"run":true}\n');
  writeFileSync(join(f, "settings.json"), '{"seed":true}\n');
  writeFileSync(join(f, "snapshot.json"), '{"run snapshot":true}\n');
  writeFileSync(join(f, "settings.json.bad"), "run bad\n");
  mac.kokoDefaults = "<plist>run defaults</plist>\n";
  await koko.launch();
  const s = sink();
  const execute = makeExecutor({ paths: mac.paths, proc, koko, guard, sink: s });
  return { mac, guard, proc, koko, manifest, sink: s, execute };
}

/** The restore has copied its first file and not renamed it yet. */
const copying = (mac: FakeMac): boolean => existsSync(join(mac.paths.kokoFolder, "old", "state.json.bad.e2e-restore.tmp"));

const step = (manifest: Manifest): PlanStep => ({ kind: "koko-files", manifest, text: "koko's files" });

describe("restore file", () => {
  test("the restore file is rewritten atomically before each entry is used, and refuses to open over an existing one", async () => {
    const mac = new FakeMac();
    mkdirSync(mac.paths.pending, { recursive: true });
    const file = RestoreFile.open(mac.paths, "run-1", mac.clock);
    const onDisk = () => JSON.parse(readFileSync(mac.paths.restoreFile, "utf8")) as { runId: string; entries: RestoreEntry[] };
    expect(onDisk()).toEqual({ runId: "run-1", schema: 1, createdAt: new Date(mac.clock.now()).toISOString(), entries: [] } as never);
    const entries: RestoreEntry[] = [
      { kind: "caffeinate", pid: 7, lstart: "x" },
      { kind: "macos-setting", domain: "com.apple.WindowManager", key: "EnableTilingByEdgeDrag", type: "bool", prior: null },
      { kind: "arrangement", args: ["id:A origin:(0,0)"] },
    ];
    for (const [i, e] of entries.entries()) {
      await file.add(e);
      expect(onDisk().entries).toEqual(entries.slice(0, i + 1));
      expect(readdirSync(mac.paths.pending)).toEqual(["restore.json"]);
    }
    expect(() => RestoreFile.open(mac.paths, "run-2", mac.clock)).toThrow("e2e:restore");
    expect(onDisk().runId).toBe("run-1");
    expect(RestoreFile.read(mac.paths)?.entries).toEqual(entries);
  });
});

describe("restore plan", () => {
  test("the plan runs release input, arrangement, macOS settings newest first, koko's files, koko's relaunch, caffeinate and retire, in that order", () => {
    const setting = (key: string): RestoreEntry => ({ kind: "macos-setting", domain: "com.apple.WindowManager", key, type: "bool", prior: "1" });
    const doc = {
      schema: 1 as const,
      runId: "run-1",
      createdAt: "",
      entries: [{ kind: "caffeinate", pid: 7, lstart: "x" } as RestoreEntry, setting("A"), { kind: "koko-files", backup: "/b", kokoWasRunning: true } as RestoreEntry, { kind: "arrangement", args: ["a"] } as RestoreEntry, setting("B")],
    };
    const manifest = { runId: "run-1", files: [], kokoWasRunning: true } as unknown as Manifest;
    for (const mode of ["teardown", "abort", "restore-cli"] as const) {
      const plan = restorePlan(doc, { manifest }, mode);
      expect(plan.map((s) => (s.kind === "macos-setting" ? `setting ${s.entry.key}` : s.kind))).toEqual([
        "release-input",
        "arrangement",
        "setting B",
        "setting A",
        "koko-files",
        "relaunch-koko",
        "caffeinate",
        "retire",
      ]);
      expect(plan.at(-1)).toMatchObject({ kind: "retire", name: "run-1" });
    }
    // No backup: no koko step; e2e:restore retires it as incomplete.
    const bare = restorePlan({ ...doc, entries: [] }, { manifest: null }, "restore-cli");
    expect(bare.map((s) => s.kind)).toEqual(["release-input", "retire"]);
    expect(bare.at(-1)).toMatchObject({ name: "run-1-incomplete" });
    expect(restorePlan({ ...doc, entries: [] }, { manifest: null }, "teardown").at(-1)).toMatchObject({ name: "run-1" });
  });

  test("koko is relaunched only when it was running at the backup", async () => {
    const manifest = (kokoWasRunning: boolean) => ({ runId: "r", files: [], kokoWasRunning }) as unknown as Manifest;
    expect(restorePlan(null, { manifest: manifest(false) }, "teardown").map((s) => s.kind)).not.toContain("relaunch-koko");
    expect(restorePlan(null, { manifest: manifest(true) }, "teardown").map((s) => s.kind)).toContain("relaunch-koko");

    const quit = await afterARun({ kokoWasRunning: false });
    const lines = await runPlan(restorePlan(null, { manifest: quit.manifest }, "teardown"), quit.execute);
    expect(lines.every((l) => l.ok)).toBe(true);
    expect(quit.mac.koko.running).toBe(false);

    const running = await afterARun({ kokoWasRunning: true });
    const launches = running.mac.koko.launches;
    const relaunched = await runPlan(restorePlan(null, { manifest: running.manifest }, "teardown"), running.execute);
    expect(relaunched.map((l) => [l.step.kind, l.ok])).toContainEqual(["relaunch-koko", true]);
    expect(running.mac.koko.running).toBe(true);
    expect(running.mac.koko.launches).toBe(launches + 1);
  });

  test("runPlan keeps going past a failing step and reports every step", async () => {
    const steps: PlanStep[] = [
      { kind: "release-input", text: "release" },
      { kind: "koko-files", manifest: {} as Manifest, text: "files" },
      { kind: "relaunch-koko", text: "relaunch" },
      { kind: "retire", name: "r", text: "retire" },
    ];
    const ran: string[] = [];
    const lines = await runPlan(steps, async (s) => {
      ran.push(s.kind);
      if (s.kind === "koko-files") throw new Error("disk full");
      return { ok: true, line: `${s.text} done` };
    });
    expect(ran).toEqual(["release-input", "koko-files", "relaunch-koko"]);
    expect(lines.map((l) => [l.ok, l.line])).toEqual([
      [true, "release done"],
      [false, "files: disk full"],
      [true, "relaunch done"],
      [false, "pending/ kept: koko's files were not put back; run bun run e2e:restore"],
    ]);
  });
});

describe("restoring koko's files", () => {
  test("restoring koko's files quits koko, moves the run's files aside, copies the owner's back and checks every sha256", async () => {
    const r = await afterARun();
    expect(r.mac.koko.running).toBe(true);
    const result = await r.execute(step(r.manifest));
    expect(result.ok).toBe(true);
    expect(result.line).toContain("4 files put back, every sha256 matches");
    expect(r.mac.koko.running).toBe(false);
    expect(r.mac.file("state.json")).toBe(ownerState);
    expect(r.mac.file("settings.json")).toBe(ownerSettings);
    expect(r.mac.file("snapshot.json")).toBe(ownerSnapshot);
    expect(r.mac.file("old/state.json.bad")).toBe("bad\n");
    expect(r.mac.kokoDefaults).toBe(ownerDefaults);
    const displaced = join(r.mac.paths.displaced, "1");
    expect(readFileSync(join(displaced, "state.json"), "utf8")).toBe('{"run":true}\n');
    expect(readFileSync(join(displaced, "settings.json.bad"), "utf8")).toBe("run bad\n");
    expect(readFileSync(join(displaced, "defaults.plist"), "utf8")).toBe("<plist>run defaults</plist>\n");
    expect(readdirSync(r.mac.paths.kokoFolder).sort()).toEqual(["old", "settings.json", "snapshot.json", "socket", "state.json"]);
    expect(r.sink.leftovers.restoreMismatch).toEqual([]);

    // A backup copy that no longer matches its manifest is a mismatch, and the step fails.
    const torn = await afterARun();
    writeFileSync(join(torn.mac.paths.backup, "files", "settings.json"), "torn");
    const bad = await torn.execute(step(torn.manifest));
    expect(bad.ok).toBe(false);
    expect(torn.sink.leftovers.restoreMismatch).toHaveLength(1);
    expect(torn.sink.leftovers.restoreMismatch[0]).toStartWith("settings.json: sha256 ");
  });

  test("a file absent at the backup stays absent and a file that appeared during the run is moved aside, never deleted", async () => {
    const r = await afterARun({ ownerHasSnapshot: false });
    expect(r.manifest.absent).toEqual(["snapshot.json"]);
    expect((await r.execute(step(r.manifest))).ok).toBe(true);
    expect(r.mac.file("snapshot.json")).toBeNull();
    expect(r.mac.file("settings.json.bad")).toBeNull();
    const displaced = join(r.mac.paths.displaced, "1");
    expect(readFileSync(join(displaced, "snapshot.json"), "utf8")).toBe('{"run snapshot":true}\n');
    expect(readFileSync(join(displaced, "settings.json.bad"), "utf8")).toBe("run bad\n");
    // A second restore attempt displaces into its own folder.
    expect((await r.execute(step(r.manifest))).ok).toBe(true);
    expect(readFileSync(join(r.mac.paths.displaced, "2", "state.json"), "utf8")).toBe(ownerState);
  });

  test("an owner domain that was absent is removed again, and an import that fails is a leftover", async () => {
    const mac = new FakeMac();
    mac.kokoDefaults = null;
    const guard: GuardContext = { backupHeld: true, pendingDir: mac.paths.pending };
    const proc = mac.proc(() => guard);
    const koko = makeKokoLife({ proc, paths: mac.paths, clock: mac.clock });
    await koko.quit();
    mkdirSync(mac.paths.pending, { recursive: true });
    const manifest = await backup({ paths: mac.paths, proc, runId: "run-1", git: { sha: "x", dirty: false }, kokoWasRunning: false, clock: mac.clock });
    mac.kokoDefaults = "<plist>run</plist>";
    const s = sink();
    const result = await makeExecutor({ paths: mac.paths, proc, koko, guard, sink: s })(step(manifest));
    expect(result.line).toContain("removed (it was absent)");
    expect(mac.kokoDefaults).toBeNull();
    expect(mac.calls).toContainEqual(["defaults", "delete", "dev.diegorv.koko-spaces"]);
  });

  test("koko found running again before a rename is quit and the files are copied once more", async () => {
    const r = await afterARun();
    const quitsBefore = r.mac.koko.quits;
    let relaunches = 0;
    r.mac.onArgv = (argv) => {
      // Something (a koko:// URL, a launcher) starts koko while the first copy waits for its rename.
      if (argv[2] === isRunningScript && relaunches === 0 && copying(r.mac)) {
        relaunches++;
        r.mac.koko.running = true;
      }
    };
    const result = await r.execute(step(r.manifest));
    expect(relaunches).toBe(1);
    expect(result.ok).toBe(true);
    expect(r.mac.koko.quits - quitsBefore).toBe(2);
    expect(r.mac.file("state.json")).toBe(ownerState);
    expect(existsSync(join(r.mac.paths.displaced, "2"))).toBe(true);
    expect(r.sink.leftovers.other).toEqual([]);

    // When it comes back on the second attempt too, the restore says so.
    const twice = await afterARun();
    // Once per attempt: each attempt displaces into a new folder.
    let triggeredFor = 0;
    twice.mac.onArgv = (argv) => {
      const attempt = existsSync(twice.mac.paths.displaced) ? readdirSync(twice.mac.paths.displaced).length : 0;
      if (argv[2] === isRunningScript && copying(twice.mac) && attempt > triggeredFor) {
        triggeredFor = attempt;
        twice.mac.koko.running = true;
      }
    };
    const failed = await twice.execute(step(twice.manifest));
    expect(failed.ok).toBe(false);
    expect(twice.sink.leftovers.other).toEqual(["koko relaunched during the restore"]);
  });
});

describe("macOS settings and the arrangement", () => {
  test("a macOS setting entry writes the prior value back, deletes a key that had none, and skips one already as it was", async () => {
    const r = await afterARun();
    const wm = "com.apple.WindowManager" as const;
    const setting = (key: string, type: "bool" | "int", prior: string | null): PlanStep => ({
      kind: "macos-setting",
      entry: { kind: "macos-setting", domain: wm, key, type, prior },
      text: key,
    });
    r.mac.wm.set("EnableTilingByEdgeDrag", "0");
    r.mac.wm.set("EnableTopTilingByEdgeDrag", "0");
    r.mac.wm.set("EnableStandardClickToShowDesktop", "0");
    r.mac.wm.set("EnableTilingOptionAccelerator", "0");
    const lines = await runPlan(
      [
        setting("EnableTilingByEdgeDrag", "bool", "1"),
        setting("EnableTopTilingByEdgeDrag", "bool", null),
        setting("EnableStandardClickToShowDesktop", "int", "1"),
        setting("EnableTilingOptionAccelerator", "bool", "0"),
      ],
      r.execute,
    );
    expect(lines.map((l) => [l.ok, l.line])).toEqual([
      [true, "EnableTilingByEdgeDrag put back to 1"],
      [true, "EnableTopTilingByEdgeDrag put back to absent"],
      [true, "EnableStandardClickToShowDesktop put back to 1"],
      [true, "EnableTilingOptionAccelerator already as it was"],
    ]);
    expect(r.mac.calls).toContainEqual(["defaults", "write", wm, "EnableTilingByEdgeDrag", "-bool", "true"]);
    expect(r.mac.calls).toContainEqual(["defaults", "delete", wm, "EnableTopTilingByEdgeDrag"]);
    expect(r.mac.calls).toContainEqual(["defaults", "write", wm, "EnableStandardClickToShowDesktop", "-int", "1"]);
    expect(Object.fromEntries(r.mac.wm)).toEqual({ EnableTilingByEdgeDrag: "1", EnableStandardClickToShowDesktop: "1", EnableTilingOptionAccelerator: "0" });
  });

  test("an arrangement entry runs displayplacer with the saved arguments, and a line that does not come back adds the banner", async () => {
    const r = await afterARun();
    const saved = [...r.mac.displayplacer.current];
    const arrangement: PlanStep = { kind: "arrangement", args: saved, text: "arrangement" };
    expect(await r.execute(arrangement)).toEqual({ ok: true, line: "display arrangement already as it was" });

    r.mac.displayplacer.current = ["id:A res:1470x956 origin:(0,0) degree:0", "id:B res:1920x1080 origin:(0,-1080) degree:0"];
    expect(await r.execute(arrangement)).toEqual({ ok: true, line: "display arrangement put back" });
    expect(r.mac.calls).toContainEqual(["displayplacer", ...saved]);
    expect(r.mac.displayplacer.current).toEqual(saved);

    r.mac.displayplacer.current = ["id:B res:1920x1080 origin:(0,0) degree:0"];
    r.mac.displayplacer.applies = false;
    const stuck = await r.execute(arrangement);
    expect(stuck.ok).toBe(false);
    expect(r.sink.banners).toEqual(['Arrangement A did not come back: displayplacer "id:B res:1920x1080 origin:(0,0) degree:0"']);
  });

  test("parseDisplayplacerLine splits a restore line into its quoted arguments", () => {
    expect(parseDisplayplacerLine('displayplacer "id:37D8832A-2D66-02CA-B9F7-8F30A301B230 res:1470x956 hz:60 color_depth:8 enabled:true scaling:on origin:(0,0) degree:0" "id:B res:1920x1080 origin:(-242,-1080) degree:0"')).toEqual([
      "id:37D8832A-2D66-02CA-B9F7-8F30A301B230 res:1470x956 hz:60 color_depth:8 enabled:true scaling:on origin:(0,0) degree:0",
      "id:B res:1920x1080 origin:(-242,-1080) degree:0",
    ]);
    expect(parseDisplayplacerLine("displayplacer")).toEqual([]);
  });
});

describe("a crash", () => {
  test("a crash at each step boundary of a session leaves a pending folder that the restore puts back byte for byte", async () => {
    // Before the backup koko is still running; after koko's quit and before the backup finished, nothing
    // records that it ran, so the restore leaves it quit (the owner relaunches it).
    const runningAfter: Record<Boundary, boolean> = { locked: true, "baseline-before": true, quit: false, backup: true, "fresh-start": true, scenarios: true };
    for (const at of Object.keys(runningAfter) as Boundary[]) {
      const mac = new FakeMac();
      await crashAt(mac, at);
      expect({ at, pending: existsSync(mac.paths.pending) }).toEqual({ at, pending: true });
      const out: string[] = [];
      const code = await restoreCli(["--yes"], { home: mac.home, proc: (g) => mac.proc(g), clock: mac.clock, out: (l) => void out.push(l), err: (l) => void out.push(l) });
      expect({ at, code, out }).toEqual({ at, code: 0, out });
      expect({ at, files: [mac.file("state.json"), mac.file("settings.json"), mac.file("snapshot.json"), mac.file("old/state.json.bad")] }).toEqual({
        at,
        files: [ownerState, ownerSettings, ownerSnapshot, "bad\n"],
      });
      expect({ at, defaults: mac.kokoDefaults }).toEqual({ at, defaults: ownerDefaults });
      expect({ at, pending: existsSync(mac.paths.pending), running: mac.koko.running }).toEqual({ at, pending: false, running: runningAfter[at] });
    }
  });
});
