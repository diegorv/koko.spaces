import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, statSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, join } from "node:path";
import type { GuardContext } from "../core/guard";
import { backup, sha256, type Manifest } from "./backup";
import { defaultsExportFailures, FakeMac, ownerDefaults, ownerSettings, ownerSnapshot, ownerState, reversedKeys } from "./fake-mac";
import { copyFile, moveAside } from "./fs";
import { main as restoreCli } from "../restore-cli";
import { makeKokoLife } from "./koko-life";
import type { Boundary } from "./session";
import { crashAt } from "./session-harness";
import { makeExecutor, parseDisplayplacerLine, RestoreFile, restorePlan, runPlan, type PlanStep, type RestoreEntry, type Sink } from "./restore";
import { FakeDesk, mainKey } from "./fake-desk";
import { recordOwnerDesk, type RehomeRecord } from "./rehome";
import { RecoveryProgress } from "./recovery-progress";

const sink = (): Sink => ({ leftovers: { ownerWindowsNotRehomed: [], appsNotRelaunched: [], settingsNotRestored: [], restoreMismatch: [], other: [] }, banners: [] });
const isRunningScript = 'application id "dev.diegorv.koko-spaces" is running';

/** A Mac whose owner files are backed up, then changed the way a run changes them. */
async function afterARun(o: { kokoWasRunning?: boolean; ownerHasSnapshot?: boolean; extra?: { name: string; data: string }[]; ownerDomain?: string } = {}) {
  const mac = new FakeMac();
  if (o.ownerDomain !== undefined) mac.kokoDefaults = o.ownerDomain;
  if (o.ownerHasSnapshot === false) moveAside(join(mac.paths.kokoFolder, "snapshot.json"), join(mac.home, "aside"));
  const guard: GuardContext = { backupHeld: true, pendingDir: mac.paths.pending, arrangementArgs: null };
  const proc = mac.proc(() => guard);
  const koko = makeKokoLife({ proc, paths: mac.paths, clock: mac.clock });
  await koko.quit();
  mkdirSync(mac.paths.pending, { recursive: true });
  const manifest = await backup({ paths: mac.paths, proc, runId: "run-1", git: { sha: "abc1234", dirty: false }, kokoWasRunning: o.kokoWasRunning ?? true, clock: mac.clock, extra: o.extra });
  // The run: a fresh state, the seed, a new snapshot, a .bad file, its own defaults, koko running.
  const f = mac.paths.kokoFolder;
  writeFileSync(join(f, "state.json"), '{"run":true}\n');
  writeFileSync(join(f, "settings.json"), '{"seed":true}\n');
  writeFileSync(join(f, "snapshot.json"), '{"run snapshot":true}\n');
  writeFileSync(join(f, "settings.json.bad"), "run bad\n");
  // An owner domain the test gives stays as it is through the run.
  mac.kokoDefaults = o.ownerDomain ?? "<plist>run defaults</plist>\n";
  await koko.launch();
  const s = sink();
  const execute = makeExecutor({ paths: mac.paths, proc, koko, guard, sink: s });
  return { mac, guard, proc, koko, manifest, sink: s, execute };
}

/** The attempt displaced its run files and awaits the Koko check before installing a prepared file. */
const installing = (mac: FakeMac): boolean => existsSync(mac.paths.displaced) &&
  readdirSync(mac.paths.displaced).some((n) => existsSync(join(mac.paths.displaced, n, "defaults.plist")));

const step = (manifest: Manifest): PlanStep => ({ kind: "koko-files", manifest, text: "koko's files" });

describe("restore file", () => {
  test("the restore file is rewritten atomically before each entry is used, and refuses to open over an existing one", async () => {
    const mac = new FakeMac();
    mkdirSync(mac.paths.pending, { recursive: true });
    const file = RestoreFile.open(mac.paths, "run-1", mac.clock);
    const onDisk = () => JSON.parse(readFileSync(mac.paths.restoreFile, "utf8")) as { runId: string; entries: RestoreEntry[] };
    expect(onDisk()).toEqual({ runId: "run-1", schema: 2, progress: { runId: "run-1", stages: null, history: [] }, createdAt: new Date(mac.clock.now()).toISOString(), entries: [] } as never);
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
        "koko-defaults",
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

  test("each run temp folder gets a step after caffeinate and before retire, in every mode", () => {
    const doc = { schema: 1 as const, runId: "run-1", createdAt: "", entries: [{ kind: "tmpdir", path: "/t/koko-e2e-run-1/" } as RestoreEntry, { kind: "caffeinate", pid: 7, lstart: "x" } as RestoreEntry] };
    for (const mode of ["teardown", "abort", "restore-cli"] as const) {
      expect(restorePlan(doc, { manifest: null }, mode).map((s) => s.kind)).toEqual(["release-input", "caffeinate", "run-temp", "retire"]);
    }
    expect(restorePlan(doc, { manifest: null }, "teardown")).toContainEqual(expect.objectContaining({ kind: "run-temp", path: "/t/koko-e2e-run-1/" }));
  });

  test("the run-temp step trashes the run's folder without waiting on a Chrome profile", async () => {
    const r = await afterARun();
    const folder = mkdtempSync(join(tmpdir(), "koko-e2e-run-"));
    mkdirSync(join(folder, "vscode-c1"));
    const step: PlanStep = { kind: "run-temp", path: `${folder}/`, text: "" };

    // Even a Chrome whose argv names a profile in the folder holds nothing up, and no ps is read.
    r.mac.psArgs = [`/Applications/Google Chrome.app/Contents/MacOS/Google Chrome --user-data-dir=${join(folder, "chrome-profile")}`];
    const before = r.mac.calls.length;
    const moved = await r.execute(step);
    expect(moved).toEqual({ ok: true, line: `the run's temp folder moved to the Trash: ${join(r.mac.home, ".Trash", basename(folder))}` });
    expect(r.mac.calls.slice(before)).toEqual([]);
    expect(existsSync(folder)).toBe(false);
    expect(existsSync(join(r.mac.home, ".Trash", basename(folder), "vscode-c1"))).toBe(true);

    expect(await r.execute(step)).toEqual({ ok: true, line: "the run's temp folder is already gone" });
    expect(r.sink.leftovers.other).toEqual([]);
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

  test("runPlan skips dependent steps after a failed essential step and reports every step", async () => {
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
    expect(ran).toEqual(["release-input", "koko-files"]);
    expect(lines.map((l) => [l.ok, l.line])).toEqual([
      [true, "release done"],
      [false, "files: disk full"],
      [false, "skipped: relaunch; koko's files or defaults were not restored"],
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
    expect(torn.sink.leftovers.restoreMismatch[0]).toContain("files/settings.json: sha256 ");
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

  test("legacy absent-domain records do not authorize deleting current defaults", async () => {
    for (const current of ["<plist>run</plist>", null]) {
      const r = await afterARun();
      r.manifest.defaults = { absent: true, stderr: "Domain dev.diegorv.koko-spaces does not exist" };
      r.mac.kokoDefaults = current;
      const callsBefore = r.mac.calls.length;
      const lines = await runPlan(restorePlan(null, { manifest: r.manifest }, "restore-cli"), r.execute);
      expect(lines.find((l) => l.step.kind === "koko-files")).toMatchObject({ ok: false });
      expect(lines.find((l) => l.step.kind === "koko-files")?.line).toContain("absence was not verified");
      expect(lines.find((l) => l.step.kind === "retire")).toMatchObject({ ok: false });
      expect(existsSync(r.mac.paths.pending)).toBe(true);
      expect(r.mac.kokoDefaults).toBe(current);
      expect(r.mac.calls.slice(callsBefore).filter((c) => c[0] === "defaults" && ["import", "delete"].includes(c[1] ?? ""))).toEqual([]);
    }
  });

  for (const fault of [...defaultsExportFailures, "absent"] as const) {
    test(`a ${fault} current defaults capture prevents import and deletion, retains pending and permits retry`, async () => {
      const r = await afterARun();
      const current = fault === "absent" ? null : r.mac.kokoDefaults;
      r.mac.kokoDefaults = current;
      if (fault !== "absent") r.mac.defaultsExportFailure = fault;
      const callsBefore = r.mac.calls.length;
      const plan = restorePlan(null, { manifest: r.manifest }, "restore-cli");
      const lines = await runPlan(plan, r.execute);
      expect(lines.find((l) => l.step.kind === "koko-files")).toMatchObject({ ok: false });
      expect(lines.find((l) => l.step.kind === "koko-files")?.line).toContain("cannot safely capture defaults");
      expect(lines.find((l) => l.step.kind === "retire")).toMatchObject({ ok: false });
      expect(existsSync(r.mac.paths.pending)).toBe(true);
      expect(r.mac.kokoDefaults).toBe(current);
      expect(r.mac.calls.slice(callsBefore).filter((c) => c[0] === "defaults" && ["import", "delete"].includes(c[1] ?? ""))).toEqual([]);

      r.mac.defaultsExportFailure = null;
      r.mac.kokoDefaults = "<plist>retry current</plist>";
      const retry = await runPlan(plan, r.execute);
      expect(retry.every((l) => l.ok)).toBe(true);
      expect(existsSync(r.mac.paths.pending)).toBe(false);
      expect(r.mac.kokoDefaults).toBe(ownerDefaults);
      expect(readFileSync(join(r.mac.paths.done, "run-1", "displaced", "2", "defaults.plist"), "utf8")).toBe("<plist>retry current</plist>");
    });
  }

  test("a spontaneous relaunch after displacement preserves evidence and refuses another installation", async () => {
    const r = await afterARun();
    const quitsBefore = r.mac.koko.quits;
    let relaunches = 0;
    r.mac.onArgv = (argv) => {
      // Something (a koko:// URL, a launcher) starts koko while the first copy waits for its rename.
      if (argv[2] === isRunningScript && relaunches === 0 && installing(r.mac)) {
        relaunches++;
        r.mac.koko.running = true;
      }
    };
    const result = await r.execute(step(r.manifest));
    expect(relaunches).toBe(1);
    expect(result.ok).toBe(false);
    expect(result.line).toContain("manual resolution");
    expect(r.mac.koko.quits - quitsBefore).toBe(1);
    expect(existsSync(join(r.mac.paths.displaced, "2"))).toBe(false);
    expect(existsSync(r.mac.paths.pending)).toBe(true);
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
    // The durable readiness obligation predates the first quit, even when no manifest was published.
    const runningAfter: Record<Boundary, boolean> = { locked: true, "baseline-before": true, quit: true, backup: true, "fresh-start": true, scenarios: true };
    for (const at of Object.keys(runningAfter) as Boundary[]) {
      const mac = new FakeMac();
      await crashAt(mac, at);
      expect({ at, pending: existsSync(mac.paths.pending) }).toEqual({ at, pending: true });
      const out: string[] = [];
      const code = await restoreCli(["--yes"], { home: mac.home, applications: mac.applications, proc: (g) => mac.proc(g), clock: mac.clock, out: (l) => void out.push(l), err: (l) => void out.push(l) });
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

describe("relaunching the owner's apps and re-homing", () => {
  const relaunchVscode: RestoreEntry = { kind: "relaunch", app: "vscode", bundleId: "com.microsoft.VSCode" };
  const relaunchWhatsapp: RestoreEntry = { kind: "relaunch", app: "whatsapp", bundleId: "net.whatsapp.WhatsApp" };
  const suitePid: RestoreEntry = { kind: "pid", pid: 4321, lstart: "Tue Nov 24 10:05:00 2026", name: "kitty", app: "kitty" };
  const record: RehomeRecord = { schema: 1, takenAt: "", revision: "68444:13", displays: [], windows: [] };

  /** afterARun, with a re-home record written into the backup as the session writes it. */
  async function withRecord() {
    const r = await afterARun();
    writeFileSync(join(r.mac.paths.backup, "rehome.json"), JSON.stringify(record));
    const manifest: Manifest = { ...r.manifest, extra: [{ name: "rehome.json", sha256: sha256(JSON.stringify(record)) }] };
    return { ...r, manifest };
  }

  test("the replay re-homes after the files are restored, koko is relaunched and the owner's apps are relaunched, and before the leftovers diff", async () => {
    const r = await withRecord();
    const doc = { schema: 1 as const, runId: "run-1", createdAt: "", entries: [{ kind: "caffeinate", pid: 7, lstart: "x" } as RestoreEntry, relaunchVscode] };
    const plan = restorePlan(doc, { manifest: r.manifest }, "teardown");
    expect(plan.map((s) => s.kind)).toEqual(["release-input", "koko-files", "koko-defaults", "relaunch-koko", "relaunch-app", "rehome", "caffeinate", "retire"]);
    // With no record in the backup there is nothing to re-home from.
    expect(restorePlan(doc, { manifest: { ...r.manifest, extra: [] } }, "teardown").map((s) => s.kind)).not.toContain("rehome");

    const order: string[] = [];
    const seen: { state: string | null; running: boolean; record: RehomeRecord | null; relaunch: unknown }[] = [];
    const execute = makeExecutor({
      paths: r.mac.paths,
      proc: r.proc,
      koko: r.koko,
      guard: r.guard,
      sink: r.sink,
      relaunchApp: async (e) => {
        order.push(`relaunch ${e.app}`);
        return { ok: true };
      },
      rehome: async (rec, relaunch) => {
        order.push("rehome");
        seen.push({ state: r.mac.file("state.json"), running: r.mac.koko.running, record: rec, relaunch });
        return { teardown: ['send Visual Studio Code window 41 to "Dev": done'], notRehomed: ["WhatsApp: want free in Notes, have no window (window gone)"], other: [] };
      },
    });
    const lines = await runPlan(plan.filter((s) => s.kind !== "caffeinate"), async (s) => {
      if (s.kind === "relaunch-koko") order.push("relaunch koko");
      return execute(s);
    });
    expect(order).toEqual(["relaunch koko", "relaunch vscode", "rehome"]);
    expect(seen).toEqual([{ state: ownerState, running: true, record, relaunch: [{ app: "vscode", bundleId: "com.microsoft.VSCode" }] }]);
    expect(r.sink.leftovers.ownerWindowsNotRehomed).toEqual(["WhatsApp: want free in Notes, have no window (window gone)"]);
    const rehomed = lines.find((l) => l.step.kind === "rehome");
    expect(rehomed).toMatchObject({ ok: false, details: ['send Visual Studio Code window 41 to "Dev": done'] });
  });

  test("the abort replay re-homes too and quits the apps the suite launched, through the quitApp dep, before koko's files", async () => {
    const r = await withRecord();
    const doc = { schema: 1 as const, runId: "run-1", createdAt: "", entries: [suitePid, relaunchWhatsapp] };
    const plan = restorePlan(doc, { manifest: r.manifest }, "abort");
    expect(plan.map((s) => s.kind)).toEqual(["release-input", "quit-apps", "koko-files", "koko-defaults", "relaunch-koko", "relaunch-app", "rehome", "retire"]);
    let rehomed = 0;
    const quit: unknown[] = [];
    const before = r.mac.calls.length;
    const execute = makeExecutor({
      paths: r.mac.paths,
      proc: r.proc,
      koko: r.koko,
      guard: r.guard,
      sink: r.sink,
      quitApp: async (a) => (quit.push(a), "quit"),
      relaunchApp: async () => ({ ok: true }),
      rehome: async () => (rehomed++, { teardown: [], notRehomed: [], other: [] }),
    });
    const lines = await runPlan(plan, execute);
    expect(lines.every((l) => l.ok)).toBe(true);
    expect(lines.find((l) => l.step.kind === "quit-apps")?.line).toBe("the apps the suite launched: 1 quit, 0 already gone");
    expect(quit).toEqual([{ app: "kitty", pid: 4321, lstart: "Tue Nov 24 10:05:00 2026", launchedBySuite: true }]);
    expect(rehomed).toBe(1);
    expect(r.sink.leftovers.other).toEqual([]);
    // The executor sends no quit of its own: only the app driver's, which checks the pid's lstart first.
    const sent = r.mac.calls.slice(before).map((c) => c.join(" "));
    expect(sent.filter((c) => c.includes("4321") || c.includes("kitty") || c.startsWith("kill"))).toEqual([]);

    // With no app driver wired the app is named in Leftovers, never reported gone.
    const bare = await withRecord();
    const quitStep = plan.find((s) => s.kind === "quit-apps") as PlanStep;
    const line = await makeExecutor({ paths: bare.mac.paths, proc: bare.proc, koko: bare.koko, guard: bare.guard, sink: bare.sink })(quitStep);
    expect(line).toEqual({ ok: false, line: "the apps the suite launched: 0 quit, 0 already gone, 1 still running" });
    expect(bare.sink.leftovers.other).toEqual(["kitty (pid 4321) still runs: no app driver wired"]);
  });

  test("relaunch entries go through apps.relaunch exactly once", async () => {
    const r = await withRecord();
    const doc = { schema: 1 as const, runId: "run-1", createdAt: "", entries: [relaunchWhatsapp, relaunchVscode, relaunchWhatsapp] };
    const plan = restorePlan(doc, { manifest: r.manifest }, "teardown");
    expect(plan.filter((s) => s.kind === "relaunch-app").map((s) => s.text)).toEqual([
      "relaunch WhatsApp and wait for its first window",
      "relaunch Visual Studio Code and wait for its first window",
    ]);
    const relaunched: string[] = [];
    const execute = makeExecutor({
      paths: r.mac.paths,
      proc: r.proc,
      koko: r.koko,
      guard: r.guard,
      sink: r.sink,
      relaunchApp: async (e) => (relaunched.push(e.app), e.app === "vscode" ? { check: "Visual Studio Code was relaunched but showed no window within 30 s" } : { ok: true }),
      rehome: async () => ({ teardown: [], notRehomed: [], other: [] }),
    });
    await runPlan(plan, execute);
    expect(relaunched).toEqual(["whatsapp", "vscode"]);
    expect(r.sink.leftovers.appsNotRelaunched).toEqual(["Visual Studio Code was relaunched but showed no window within 30 s"]);
  });

  test("a Chrome relaunch lists the suite's windows Chrome restored, by title, and no owner window", async () => {
    const r = await withRecord();
    const relaunchChrome: RestoreEntry = { kind: "relaunch", app: "chrome", bundleId: "com.google.Chrome" };
    const doc = { schema: 1 as const, runId: "run-1", createdAt: "", entries: [relaunchChrome, relaunchVscode] };
    const plan = restorePlan(doc, { manifest: r.manifest }, "teardown");
    let reads = 0;
    const execute = makeExecutor({
      paths: r.mac.paths,
      proc: r.proc,
      koko: r.koko,
      guard: r.guard,
      sink: r.sink,
      relaunchApp: async () => ({ ok: true }),
      chromeTitles: async () => (reads++, ["Inbox, 3 unread", "koko-e2e-c1", "Docs", "koko-e2e-c2"]),
      rehome: async () => ({ teardown: [], notRehomed: [], other: [] }),
    });
    const lines = await runPlan(plan, execute);
    // Read once, for Chrome only; VS Code's relaunch reads nothing.
    expect(reads).toBe(1);
    expect(r.sink.leftovers.other).toEqual([
      'Chrome restored a window the suite opened, "koko-e2e-c1"; it stays open',
      'Chrome restored a window the suite opened, "koko-e2e-c2"; it stays open',
    ]);
    expect(lines.filter((l) => l.step.kind === "relaunch-app").map((l) => l.ok)).toEqual([true, true]);

    // An unreadable title list is a leftover too, and a Chrome that was not relaunched is not read.
    const failing = await withRecord();
    const f = makeExecutor({
      paths: failing.mac.paths,
      proc: failing.proc,
      koko: failing.koko,
      guard: failing.guard,
      sink: failing.sink,
      relaunchApp: async () => ({ ok: true }),
      chromeTitles: async () => {
        throw new Error("Chrome's window titles: not authorized");
      },
      rehome: async () => ({ teardown: [], notRehomed: [], other: [] }),
    });
    await runPlan(restorePlan(doc, { manifest: failing.manifest }, "teardown"), f);
    expect(failing.sink.leftovers.other).toEqual(["Chrome's window titles could not be read after the relaunch, so the suite's windows it restored are not listed: Chrome's window titles: not authorized"]);
    const gone = await withRecord();
    const g = makeExecutor({
      paths: gone.mac.paths,
      proc: gone.proc,
      koko: gone.koko,
      guard: gone.guard,
      sink: gone.sink,
      relaunchApp: async () => ({ check: "Google Chrome was relaunched but showed no window within 30 s" }),
      chromeTitles: async () => (reads++, ["koko-e2e-c1"]),
      rehome: async () => ({ teardown: [], notRehomed: [], other: [] }),
    });
    await runPlan(restorePlan(doc, { manifest: gone.manifest }, "teardown"), g);
    expect(reads).toBe(1);
  });

  test("e2e:restore --dry-run prints the re-home plan and sends nothing", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    const code = (window: Partial<RehomeRecord["windows"][number]>) => ({
      windowID: 11,
      pid: 501,
      bundleId: "com.apple.Terminal",
      title: "secret-title",
      app: "Terminal",
      workspace: { id: 1, number: 1, name: "Code" },
      display: "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
      placement: "zone" as const,
      zoneNumber: 1,
      shown: true,
      freeFrame: null,
      ...window,
    });
    const fixture: RehomeRecord = { ...record, windows: [code({}), code({ windowID: 4100, pid: 700, bundleId: "com.microsoft.VSCode", app: "Visual Studio Code" })] };
    writeFileSync(join(mac.paths.backup, "rehome.json"), JSON.stringify(fixture));
    const manifest = JSON.parse(readFileSync(mac.paths.manifest, "utf8")) as Manifest;
    writeFileSync(mac.paths.manifest, JSON.stringify({ ...manifest, extra: [{ name: "rehome.json", sha256: sha256(JSON.stringify(fixture)) }] }));
    const cli = async () => {
      const out: string[] = [];
      const before = mac.calls.length;
      const code = await restoreCli(["--dry-run"], { home: mac.home, applications: mac.applications, proc: (g) => mac.proc(g), clock: mac.clock, out: (l) => void out.push(l), err: (l) => void out.push(l) });
      return { code, out, sent: mac.calls.slice(before) };
    };

    const running = await cli();
    expect(running.code).toBe(0);
    expect(running.out).toContain("  5. re-home the owner's windows from the record in the backup");
    expect(running.out.filter((l) => l.startsWith("re-home:"))).toEqual(['re-home: zone Terminal window 1 into zone 1 of "Code"', "re-home: Visual Studio Code: window gone"]);
    // The CLI link or the app binary it resolves to.
    const isKoko = (c: string[]) => c[0]?.endsWith("/koko") === true;
    expect(running.sent.filter(isKoko).map((c) => c.slice(1).join(" "))).toEqual(["state"]);
    for (const l of running.out) expect(l).not.toContain("secret-title");

    mac.koko.running = false;
    const stopped = await cli();
    expect(stopped.out.filter((l) => l.startsWith("re-home:"))).toEqual(["re-home: after koko is relaunched, 2 recorded windows will be joined"]);
    expect(stopped.sent.filter(isKoko)).toEqual([]);
    expect(existsSync(mac.paths.pending)).toBe(true);
  });
});

describe("re-homing's failures and wiring", () => {
  const recorded = (app: string): RehomeRecord["windows"][number] => ({
    windowID: 11,
    pid: 501,
    bundleId: "com.apple.Terminal",
    title: "secret-title",
    app,
    workspace: { id: 1, number: 1, name: "Code" },
    display: mainKey,
    placement: "zone",
    zoneNumber: 1,
    shown: true,
    freeFrame: null,
  });

  test("a re-homing that throws still lists every recorded window as not re-homed", async () => {
    const r = await afterARun();
    const rec: RehomeRecord = { schema: 1, takenAt: "", revision: null, displays: [], windows: [recorded("Terminal")] };
    writeFileSync(join(r.mac.paths.backup, "rehome.json"), JSON.stringify(rec));
    const execute = makeExecutor({
      paths: r.mac.paths,
      proc: r.proc,
      koko: r.koko,
      guard: r.guard,
      sink: r.sink,
      rehome: async () => {
        throw new Error("koko state printed no JSON");
      },
    });
    const line = await execute({ kind: "rehome", relaunch: [], text: "re-home" });
    expect(line).toEqual({ ok: false, line: "the owner's windows re-homed but for 1", details: ["re-homing failed: koko state printed no JSON"] });
    expect(r.sink.leftovers.ownerWindowsNotRehomed).toEqual(["Terminal: want zone 1 of Code, have unknown (re-homing failed: koko state printed no JSON)"]);
  });

  test("a re-homing that throws with only displays recorded lists each display and does not pass", async () => {
    const r = await afterARun();
    const rec: RehomeRecord = { schema: 1, takenAt: "", revision: null, displays: [{ key: "main", shownWorkspace: { id: 1, number: 1, name: "Code" } }], windows: [] };
    writeFileSync(join(r.mac.paths.backup, "rehome.json"), JSON.stringify(rec));
    const execute = makeExecutor({
      paths: r.mac.paths,
      proc: r.proc,
      koko: r.koko,
      guard: r.guard,
      sink: r.sink,
      rehome: async () => {
        throw new Error("koko state printed no JSON");
      },
    });
    const line = await execute({ kind: "rehome", relaunch: [], text: "re-home" });
    expect(line).toEqual({ ok: false, line: "the owner's windows re-homed but for 1", details: ["re-homing failed: koko state printed no JSON"] });
    expect(r.sink.leftovers.other).toEqual(['display main: want "Code" shown, have unknown (re-homing failed: koko state printed no JSON)']);
  });

  test("the files-restored phase is set on the run's restore file, so a later write keeps it", async () => {
    const r = await afterARun();
    const file = RestoreFile.open(r.mac.paths, "run-1", r.mac.clock);
    const execute = makeExecutor({ paths: r.mac.paths, proc: r.proc, koko: r.koko, guard: r.guard, sink: r.sink, restoreFile: file });
    await execute(step(r.manifest));
    await file.add({ kind: "caffeinate", pid: 7, lstart: "x" });
    await file.putRegistry([]);
    expect(RestoreFile.read(r.mac.paths)?.filesRestored).toBe(true);
  });

  test("standalone checks the owner window with the real drivers and leaves an unexplained move pending", async () => {
    const desk = new FakeDesk();
    desk.put(1, { key: 1, windowID: 11, pid: 501, bundleId: "com.apple.Terminal", app: "Terminal", title: "secret-title", zoneNumber: 1, display: mainKey });
    const rec = await recordOwnerDesk(desk.koko(), desk.kh, desk.mac.clock);
    const mac = desk.mac;
    await crashAt(mac, "scenarios");
    writeFileSync(join(mac.paths.backup, "rehome.json"), JSON.stringify(rec));
    const manifest = JSON.parse(readFileSync(mac.paths.manifest, "utf8")) as Manifest;
    writeFileSync(mac.paths.manifest, JSON.stringify({ ...manifest, extra: [{ name: "rehome.json", sha256: sha256(JSON.stringify(rec)) }] }));
    // The owner's koko comes back with Terminal out of its zone.
    const term = desk.ws(1).windows[0];
    if (term === undefined) throw new Error("Terminal");
    term.placement = "free";
    term.zone = null;
    const out: string[] = [];
    // --yes: the run's own koko files are newer than the fake's frozen heartbeat.
    const code = await restoreCli(["--yes"], { home: mac.home, applications: mac.applications, proc: (g) => mac.proc(g), clock: mac.clock, out: (l) => void out.push(l), err: (l) => void out.push(l) });
    expect(desk.mutations()).toEqual([]);
    expect(term.placement).toBe("free");
    expect(out.join("\n")).toContain("--resolve run-1 rehome");
    expect(code).toBe(1);
    expect(existsSync(mac.paths.pending)).toBe(true);
    for (const l of out) expect(l).not.toContain("secret-title");
  });

  test("e2e:restore --dry-run previews koko as not running when its state cannot be read live", async () => {
    const desk = new FakeDesk();
    const rec: RehomeRecord = { schema: 1, takenAt: "", revision: null, displays: [], windows: [recorded("Terminal")] };
    const mac = desk.mac;
    await crashAt(mac, "scenarios");
    writeFileSync(join(mac.paths.backup, "rehome.json"), JSON.stringify(rec));
    const manifest = JSON.parse(readFileSync(mac.paths.manifest, "utf8")) as Manifest;
    writeFileSync(mac.paths.manifest, JSON.stringify({ ...manifest, extra: [{ name: "rehome.json", sha256: sha256(JSON.stringify(rec)) }] }));
    desk.state.source = "file";
    const out: string[] = [];
    const code = await restoreCli(["--dry-run"], { home: mac.home, applications: mac.applications, proc: (g) => mac.proc(g), clock: mac.clock, out: (l) => void out.push(l), err: (l) => void out.push(l) });
    expect(code).toBe(0);
    expect(out.filter((l) => l.startsWith("re-home:"))).toEqual(["re-home: after koko is relaunched, 1 recorded windows will be joined"]);
  });
});

describe("verified recovery inputs", () => {
  const record = JSON.stringify({ schema: 1, takenAt: "original", revision: null, displays: [], windows: [] });
  const setup = () => afterARun({ extra: [{ name: "rehome.json", data: record }] });
  const runBytes = (mac: FakeMac) => ["settings.json", "state.json", "snapshot.json", "old/state.json.bad", "settings.json.bad"].map((name) => mac.file(name));
  const mutations = (calls: string[][]) => calls.filter((c) => c[0] === "defaults" && ["import", "delete"].includes(c[1] ?? ""));

  for (const path of ["files/settings.json", "defaults.plist", "rehome.json"]) {
    for (const fault of ["missing", "wrong hash"]) {
      test(`a ${fault} ${path} stops dependent recovery before current bytes move`, async () => {
        const r = await setup();
        const { mac } = r;
        const f = join(mac.paths.backup, path);
        if (fault === "missing") moveAside(f, join(mac.home, "aside"));
        else writeFileSync(f, Buffer.alloc(statSync(f).size, 120)); // same size, different digest
        const before = runBytes(mac);
        const domain = mac.kokoDefaults;
        const at = mac.calls.length;
        const independent: string[] = [];
        const execute = makeExecutor({
          paths: mac.paths, proc: r.proc, koko: r.koko, guard: r.guard, sink: r.sink,
          releaseInput: async () => void independent.push("release"),
          relaunchApp: async () => { independent.push("relaunch owner app"); return { ok: true }; },
          rehome: async () => { independent.push("rehome"); return { teardown: [], notRehomed: [], other: [] }; },
        });
        const doc = { schema: 1 as const, runId: "run-1", createdAt: "", entries: [{ kind: "relaunch" as const, app: "vscode" as const, bundleId: "com.microsoft.VSCode" }] };
        const lines = await runPlan(restorePlan(doc, { manifest: r.manifest }, "abort"), execute);
        expect(runBytes(mac)).toEqual(before);
        expect(mac.kokoDefaults).toBe(domain);
        expect(existsSync(mac.paths.displaced)).toBe(false);
        expect(existsSync(mac.paths.pending)).toBe(true);
        expect(mutations(mac.calls.slice(at))).toEqual([]);
        expect(mac.calls.slice(at).filter((c) => c[0] === "open" || c[2]?.endsWith(" to quit"))).toEqual([]);
        expect(independent).toEqual(["release", "relaunch owner app"]);
        const essential = lines.find((l) => l.step.kind === "koko-files");
        expect(essential?.ok).toBe(false);
        expect(essential?.line).toContain("prevalidation");
        expect(essential?.line).toContain(path);
        for (const kind of ["relaunch-koko", "rehome", "retire"]) expect(lines.find((l) => l.step.kind === kind)?.ok).toBe(false);
      });
    }
  }

  test("an invalid declared size or symlinked source directory cannot displace the current state", async () => {
    for (const fault of ["size", "symlink"]) {
      const r = await setup();
      const current = runBytes(r.mac);
      if (fault === "size") r.manifest.files[0]!.size++;
      else {
        const old = join(r.mac.paths.backup, "files", "old");
        const outside = moveAside(old, join(r.mac.home, "aside"));
        symlinkSync(outside, old);
      }
      const lines = await runPlan(restorePlan(null, { manifest: r.manifest }, "restore-cli"), r.execute);
      expect(lines.find((l) => l.step.kind === "koko-files")?.ok).toBe(false);
      expect(runBytes(r.mac)).toEqual(current);
      expect(existsSync(r.mac.paths.displaced)).toBe(false);
    }
  });

  for (const fault of ["copy error", "bad prepared bytes", "changed during quit"] as const) {
    test(`a ${fault} fails preparation before installation`, async () => {
      const r = await setup();
      const { mac } = r;
      const current = runBytes(mac);
      let staged = "";
      const execute = makeExecutor({
        paths: mac.paths, proc: r.proc, koko: r.koko, guard: r.guard, sink: r.sink,
        copy(src: string, dst: string) {
          if (basename(src) === "settings.json") {
            staged = dst;
            if (fault === "copy error") throw new Error("disk full");
          }
          copyFile(src, dst);
          if (dst === staged && fault === "bad prepared bytes") writeFileSync(dst, "bad prepared copy");
        },
      });
      mac.onArgv = (a) => {
        if (fault === "changed during quit" && staged && a[2]?.endsWith(" to quit")) writeFileSync(staged, "changed while the quit was in flight");
      };
      const at = mac.calls.length;
      const lines = await runPlan(restorePlan(null, { manifest: r.manifest }, "abort"), execute);
      expect(runBytes(mac)).toEqual(current);
      expect(existsSync(mac.paths.pending)).toBe(true);
      expect(mutations(mac.calls.slice(at))).toEqual([]);
      const line = lines.find((l) => l.step.kind === "koko-files")?.line;
      expect(line).toContain(fault === "copy error" ? "prepare copy" : "verify prepared");
      expect(line).toContain("settings.json");
    });
  }

  test("the installed files, imported plist and re-home data come from the verified copies", async () => {
    const r = await setup();
    const { mac } = r;
    const original = join(mac.paths.backup, "defaults.plist");
    const nested = join(mac.paths.backup, "files", "old", "state.json.bad");
    chmodSync(nested, 0o640);
    const capture = mac.calls.length;
    mac.onArgv = (a) => {
      if (a[0] === "defaults" && a[1] === "export") {
        writeFileSync(original, "changed defaults source");
        writeFileSync(nested, "changed file source");
        writeFileSync(join(mac.paths.backup, "rehome.json"), record.replace("original", "changed"));
      }
    };
    let actual: RehomeRecord | null = null;
    const execute = makeExecutor({ paths: mac.paths, proc: r.proc, koko: r.koko, guard: r.guard, sink: r.sink,
      rehome: async (rec) => { actual = rec; return { teardown: [], notRehomed: [], other: [] }; },
    });
    const lines = await runPlan(restorePlan(null, { manifest: r.manifest }, "restore-cli"), execute);
    expect(lines.every((l) => l.ok)).toBe(true);
    expect(mac.kokoDefaults).toBe(ownerDefaults);
    expect(mac.file("old/state.json.bad")).toBe("bad\n");
    expect(statSync(join(mac.paths.kokoFolder, "old", "state.json.bad")).mode & 0o777).toBe(0o640);
    expect(actual).toEqual(JSON.parse(record));
    const calls = mac.calls.slice(capture);
    const i = calls.findIndex((c) => c[0] === "defaults" && c[1] === "import");
    expect(i).toBeGreaterThan(calls.findIndex((c) => c[0] === "defaults" && c[1] === "export"));
    expect(calls[i]?.[3]).not.toBe(original);
  });

  test("a failed install keeps already displaced originals and never imports defaults", async () => {
    const r = await setup();
    const { mac } = r;
    const current = runBytes(mac);
    const at = mac.calls.length;
    // After the first install, an unrelated directory appears at a remaining live destination.
    mac.onArgv = (a) => {
      if (a[2] === isRunningScript && existsSync(join(mac.paths.displaced, "1", "settings.json")) && mac.file("old/state.json.bad") === "bad\n" && !existsSync(join(mac.paths.kokoFolder, "settings.json"))) {
        mkdirSync(join(mac.paths.kokoFolder, "settings.json"));
      }
    };
    const lines = await runPlan(restorePlan(null, { manifest: r.manifest }, "restore-cli"), r.execute);
    const line = lines.find((l) => l.step.kind === "koko-files");
    expect(line?.ok).toBe(false);
    expect(line?.line).toContain("install");
    expect(line?.line).toContain("settings.json");
    expect(line?.line).toContain(mac.paths.displaced);
    expect(readFileSync(join(mac.paths.displaced, "1", "settings.json"), "utf8")).toBe(current[0]!);
    expect(readFileSync(join(mac.paths.backup, "files", "settings.json"), "utf8")).toBe(ownerSettings);
    expect(mutations(mac.calls.slice(at))).toEqual([]);
    expect(mac.koko.launches).toBe(1);
    expect(existsSync(mac.paths.pending)).toBe(true);
  });

  test("a failed defaults import preserves both a support defaults.plist and the displaced domain", async () => {
    const r = await setup();
    const { mac } = r;
    const current = mac.kokoDefaults!;
    writeFileSync(join(mac.paths.kokoFolder, "defaults.plist"), "support file, not the domain");
    mac.defaultsImportFailure = true;
    const at = mac.calls.length;
    const lines = await runPlan(restorePlan(null, { manifest: r.manifest }, "restore-cli"), r.execute);
    expect(lines.find((l) => l.step.kind === "koko-files")?.ok).toBe(true);
    const line = lines.find((l) => l.step.kind === "koko-defaults");
    expect(line?.ok).toBe(false);
    expect(line?.line).toContain("defaults import");
    expect(line?.line).toContain(mac.paths.displaced);
    const displaced = join(mac.paths.displaced, "1");
    expect(readFileSync(join(displaced, "defaults.plist"), "utf8")).toBe("support file, not the domain");
    expect(readdirSync(displaced).some((name) => statSync(join(displaced, name)).isFile() && readFileSync(join(displaced, name), "utf8") === current)).toBe(true);
    expect(readFileSync(join(mac.paths.backup, "defaults.plist"), "utf8")).toBe(ownerDefaults);
    expect(mac.kokoDefaults).toBe(current);
    expect(mutations(mac.calls.slice(at)).map((c) => c[1])).toEqual(["import"]);
    expect(mac.koko.launches).toBe(1);
    expect(existsSync(mac.paths.pending)).toBe(true);
  });
});

describe("koko's defaults domain, compared by its contents", () => {
  // A fake plist holds one key per line; the real export can list the same keys in another order.
  const domain = "NSOSPLastRootDirectory = root\nNSStatusItem Preferred Position Item-0 = 120\nNSNavPanelExpandedSizeForOpenMode = 800x448\n";
  const defaultsStep: PlanStep = { kind: "koko-defaults", manifest: null, text: "restore the backed-up defaults domain" };

  test("a read-back with a value that differs from the backup fails the defaults stage", async () => {
    const r = await afterARun({ ownerDomain: domain });
    r.mac.defaultsImportReversesKeys = true;
    let imported = false;
    r.mac.onArgv = (a) => {
      if (a[0] !== "defaults") return;
      if (a[1] === "import") imported = true;
      else if (a[1] === "export" && imported) r.mac.kokoDefaults = reversedKeys(domain).replace("= 120", "= 121");
    };
    const lines = await runPlan(restorePlan(null, { manifest: r.manifest }, "restore-cli"), r.execute);
    expect(imported).toBe(true);
    const line = lines.find((l) => l.step.kind === "koko-defaults");
    expect(line?.ok).toBe(false);
    expect(line?.line).toContain("defaults import read-back differs from the verified backup");
    expect(existsSync(r.mac.paths.pending)).toBe(true);
  });

  test("a retry after the import, the domain holding the backup's values in the import's key order, is not refused", async () => {
    const r = await afterARun({ ownerDomain: domain });
    r.mac.defaultsImportReversesKeys = true;
    const file = RestoreFile.open(r.mac.paths, "run-1", r.mac.clock);
    const plan = restorePlan(null, { manifest: r.manifest }, "restore-cli");
    const deps = { paths: r.mac.paths, proc: r.proc, koko: r.koko, guard: r.guard, sink: r.sink, restoreFile: file };
    const first = makeExecutor({ ...deps, progress: RecoveryProgress.for(file, plan) });
    expect((await first({ kind: "koko-files", manifest: r.manifest, filesOnly: true, text: "koko's files" })).ok).toBe(true);
    expect(file.doc.beforeImportSha).toBeDefined();
    const imported = await first({ ...defaultsStep, manifest: r.manifest });
    expect(imported.line).toBe("the defaults domain imported and verified");
    expect(r.mac.kokoDefaults).toBe(reversedKeys(domain));
    // A fresh executor, as after a crash, checks the domain against the recorded pre-import one.
    const retry = await makeExecutor({ ...deps, progress: RecoveryProgress.for(file, plan) })({ ...defaultsStep, manifest: r.manifest });
    expect(retry.line).toBe("the defaults domain imported and verified");
    expect(retry.ok).toBe(true);
  });
});

for (const target of ["prepared settings.json", "prepared defaults.plist", "installed settings.json"] as const) {
  test(`a change to ${target} during a process check stops the install or import that would use it`, async () => {
    const r = await afterARun();
    const { mac } = r;
    let stagedFile = "";
    let stagedDomain = "";
    let changed = false;
    const execute = makeExecutor({
      paths: mac.paths, proc: r.proc, koko: r.koko, guard: r.guard, sink: r.sink,
      copy(src, dst) {
        copyFile(src, dst);
        if (basename(src) === "settings.json") stagedFile = dst;
        if (basename(src) === "defaults.plist") stagedDomain = dst;
      },
    });
    mac.onArgv = (a) => {
      if (changed || a[2] !== isRunningScript || !existsSync(join(mac.paths.displaced, "1", "settings.json"))) return;
      if (target === "prepared settings.json") {
        if (mac.file("old/state.json.bad") !== "bad\n" || !existsSync(stagedFile)) return;
        writeFileSync(stagedFile, "corrupt staged settings");
      } else {
        if (mac.file("state.json") !== ownerState) return;
        writeFileSync(target === "prepared defaults.plist" ? stagedDomain : join(mac.paths.kokoFolder, "settings.json"), "changed during process check");
      }
      changed = true;
    };
    const start = mac.calls.length;
    const domain = mac.kokoDefaults;
    const lines = await runPlan(restorePlan(null, { manifest: r.manifest }, "abort"), execute);
    expect(changed).toBe(true);
    expect(lines.find((l) => l.step.kind === "koko-files")?.line).toContain(target.startsWith("prepared") ? "verify prepared" : "verify installed");
    expect(mac.file("settings.json")).not.toBe("corrupt staged settings");
    expect(mac.kokoDefaults).toBe(domain);
    expect(mac.calls.slice(start).some((a) => a[0] === "defaults" && a[1] === "import")).toBe(false);
    expect(mac.koko.launches).toBe(1);
    expect(readFileSync(join(mac.paths.displaced, "1", "settings.json"), "utf8")).toBe('{"seed":true}\n');
    expect(existsSync(mac.paths.pending)).toBe(true);
  });
}

for (const evidence of ["neither present nor absent", "both present and absent"] as const) {
  test(`an owner settings file marked ${evidence} cannot be replaced`, async () => {
    const r = await afterARun();
    if (evidence === "neither present nor absent") r.manifest.files = r.manifest.files.filter((f) => f.path !== "settings.json");
    else r.manifest.absent.push("settings.json");
    const before = r.mac.file("settings.json");
    const at = r.mac.calls.length;
    const lines = await runPlan(restorePlan(null, { manifest: r.manifest }, "restore-cli"), r.execute);
    expect(lines.find((l) => l.step.kind === "koko-files")?.ok).toBe(false);
    expect(lines.find((l) => l.step.kind === "koko-files")?.line).toContain("settings.json");
    expect(r.mac.file("settings.json")).toBe(before);
    expect(existsSync(r.mac.paths.displaced)).toBe(false);
    expect(r.mac.calls.slice(at).some((a) => a[0] === "defaults" && a[1] === "import")).toBe(false);
  });
}
