import { describe, expect, test } from "bun:test";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { defaultsExportFailures, FakeMac, ownerDefaults, ownerSettings, ownerSnapshot, ownerState } from "./fake-mac";
import { moveAside } from "./fs";
import { SEED_TEMPLATES } from "../../scenarios/fixtures";
import { sessionOn, testScenario } from "./session-harness";
import type { SessionOutcome } from "./session";
import type { OwnedApp, OwnedWindow } from "../drivers/registry";

const ran = (o: SessionOutcome) => {
  if (o.kind !== "ran") throw new Error(`refused: ${JSON.stringify(o.refusals)}`);
  return o;
};

const expectOwnerFilesBack = (mac: FakeMac) => {
  expect(mac.file("state.json")).toBe(ownerState);
  expect(mac.file("settings.json")).toBe(ownerSettings);
  expect(mac.file("snapshot.json")).toBe(ownerSnapshot);
  expect(mac.file("old/state.json.bad")).toBe("bad\n");
  expect(mac.kokoDefaults).toBe(ownerDefaults);
};

const done = (mac: FakeMac, name: string) => join(mac.paths.done, "run-1", name);

describe("session", () => {
  test("the baselines are read before koko is quit and again after it is gone, before any file is copied", async () => {
    const mac = new FakeMac();
    const seen: { running: boolean; backup: boolean }[] = [];
    const s = sessionOn(mac, {
      baselines: [{ name: "probe", read: async () => (seen.push({ running: mac.koko.running, backup: existsSync(mac.paths.backupTmp) || existsSync(mac.paths.backup) }), seen.length) }],
    });
    ran(await s.session.run());
    expect(seen).toEqual([
      { running: true, backup: false },
      { running: false, backup: false },
    ]);
    expect(JSON.parse(readFileSync(done(mac, "baseline-before-quit.json"), "utf8"))).toEqual({ probe: 1 });
    expect(JSON.parse(readFileSync(done(mac, "baseline-after-quit.json"), "utf8"))).toEqual({ probe: 2 });

    // The default source is the raw koko state, null once koko is quit.
    const plain = new FakeMac();
    ran(await sessionOn(plain).session.run());
    expect(JSON.parse(readFileSync(join(plain.paths.done, "run-1", "baseline-before-quit.json"), "utf8"))).toEqual({ "koko-state": plain.koko.state() });
    expect(JSON.parse(readFileSync(join(plain.paths.done, "run-1", "baseline-after-quit.json"), "utf8"))).toEqual({ "koko-state": null });
  });

  test("no backup is taken and no koko file is touched when every selected scenario starts with nothing", async () => {
    const mac = new FakeMac();
    const s = sessionOn(mac, { selected: [testScenario({ id: "test-00", start: "nothing" })] });
    const outcome = ran(await s.session.run());
    expect(outcome.scenarios.map((r) => r.status)).toEqual(["PASS"]);
    expect(mac.calls.some((c) => c[2]?.endsWith("to quit"))).toBe(false);
    expect(mac.calls.some((c) => c[0] === "defaults")).toBe(false);
    expect(mac.koko.launches).toBe(0);
    expectOwnerFilesBack(mac);
    expect(existsSync(mac.paths.pending)).toBe(false);
    expect(existsSync(done(mac, "restore.json"))).toBe(true);
    expect(existsSync(done(mac, "backup"))).toBe(false);
    expect(mac.caffeinates.map((c) => c.stopped)).toEqual([true]);
  });

  test("a fresh start quits koko, removes the run's state.json and snapshot.json, writes the seed and waits until ping says ready and trusted", async () => {
    const mac = new FakeMac();
    const during: Record<string, unknown>[] = [];
    let s!: ReturnType<typeof sessionOn>;
    const capture = async () =>
      void during.push({ state: mac.file("state.json"), snapshot: mac.file("snapshot.json"), settings: JSON.parse(mac.file("settings.json") ?? "null"), running: mac.koko.running, held: s.guard.backupHeld });
    // Two fresh scenarios: the second gets its own fresh start, because the first ran a step.
    s = sessionOn(mac, { selected: [testScenario({ steps: [{ run: capture }] }), testScenario({ id: "test-02", steps: [{ run: capture }] })] });
    const outcome = ran(await s.session.run());
    expect(outcome.scenarios.map((r) => r.status)).toEqual(["PASS", "PASS"]);
    const seed = { schemaVersion: 1, barTopInset: 54, focusBorderColor: "#FF8800", templates: SEED_TEMPLATES };
    const fresh = { state: '{"fresh":true}\n', snapshot: null, settings: seed, running: true, held: true };
    expect(during).toEqual([fresh, fresh]);
    // The session's own start and the second scenario's: two quits after the backup's, two launches and a relaunch.
    expect(mac.koko.launches).toBe(3);
    expect(JSON.parse(readFileSync(done(mac, "seed.json"), "utf8"))).toEqual({ barTopInset: 54, focusBorderColor: "#FF8800" });
    const pings = mac.calls.filter((c) => c[1] === "ping").length;
    expect(pings).toBeGreaterThanOrEqual(3);
    // The teardown put everything back and relaunched koko, and the guard no longer holds the backup.
    expectOwnerFilesBack(mac);
    expect(mac.koko.running).toBe(true);
    expect(s.guard.backupHeld).toBe(false);
    expect(outcome.abortReason).toBeNull();
    expect(outcome.teardown.every((l) => l.startsWith("✔"))).toBe(true);
    // The run's files went aside, not away.
    expect(readFileSync(done(mac, "displaced/1/settings.json"), "utf8")).toBe(JSON.stringify(seed, null, 2));
  });

  test("a fresh start without the launch leaves koko quit on an empty state with the seed written, and launch starts it ready", async () => {
    const mac = new FakeMac();
    const seen: Record<string, unknown>[] = [];
    const s = sessionOn(mac, {
      runScenarios: async (h) => {
        const safety = h.ports.safety;
        if (safety === undefined) throw new Error("no safety port");
        const launches = mac.koko.launches;
        await safety.freshStart({ launch: false });
        seen.push({ running: mac.koko.running, state: mac.file("state.json"), launched: mac.koko.launches - launches, settings: mac.file("settings.json") === JSON.stringify(safety.seeded(), null, 2) });
        await safety.launch();
        seen.push({ running: mac.koko.running, ping: JSON.parse(await safety.ping()).ready });
        return [];
      },
    });
    ran(await s.session.run());
    expect(seen).toEqual([
      { running: false, state: null, launched: 0, settings: true },
      { running: true, ping: true },
    ]);
  });

  test("a scenario that starts from nothing but needs the backup gets the backup and the seed, and a fresh start before the backup refuses without quitting koko", async () => {
    const mac = new FakeMac();
    const own = { ...testScenario({ id: "test-00", start: "nothing" }), needs: { backup: true as const } };
    let seeded: unknown = null;
    const s = sessionOn(mac, { selected: [own], runScenarios: async (h) => ((seeded = h.ports.safety?.seeded() ?? null), []) });
    ran(await s.session.run());
    expect(existsSync(done(mac, "backup"))).toBe(true);
    expect(seeded).toMatchObject({ barTopInset: 54, templates: SEED_TEMPLATES });

    // Nothing selected needs the backup: the port's fresh start refuses before it quits anything.
    const bare = new FakeMac();
    let refused = "";
    const quitsBefore = bare.koko.quits;
    const b = sessionOn(bare, {
      selected: [testScenario({ id: "test-00", start: "nothing" })],
      runScenarios: async (h) => {
        refused = await h.ports.safety?.freshStart({ launch: false }).then(() => "ran", (e: unknown) => (e as Error).message) ?? "no port";
        return [];
      },
    });
    ran(await b.session.run());
    expect(refused).toBe("no backup is held: a fresh start needs the session's backup (a scenario that resets koko itself declares needs.backup)");
    expect(bare.koko.quits).toBe(quitsBefore);
    expect(bare.koko.running).toBe(true);
  });

  test("the abort sequence stops input, releases modifiers, restores the files and macOS settings, relaunches koko and leaves suite-launched apps running", async () => {
    const mac = new FakeMac();
    const order: string[] = [];
    mac.wm.set("EnableTilingByEdgeDrag", "1");
    let s!: ReturnType<typeof sessionOn>;
    s = sessionOn(mac, {
      releaseInput: async () => void order.push(`release, ${s.owner.inFlight} in flight`),
      runScenarios: async (h) => {
        await h.freshStart();
        await h.ports.safety?.persist({ kind: "macos-setting", domain: "com.apple.WindowManager", key: "EnableTilingByEdgeDrag", type: "bool", prior: "1" });
        mac.wm.set("EnableTilingByEdgeDrag", "0");
        const end = s.owner.beginInput();
        s.session.abort("received SIGINT", "SIGINT");
        // Nothing more may be posted.
        order.push(String(await s.owner.assertMayPost().catch((e: unknown) => (e as Error).name)));
        // The input in flight ends a little later; the replay waits for it.
        void Promise.resolve().then(end);
        return [];
      },
    });
    const outcome = ran(await s.session.run());
    expect(outcome.abortReason).toBe("received SIGINT");
    expect(outcome.signal).toBe("SIGINT");
    expect(order).toEqual(["Aborted", "release, 0 in flight"]);
    expect(mac.wm.get("EnableTilingByEdgeDrag")).toBe("1");
    expectOwnerFilesBack(mac);
    expect(mac.koko.running).toBe(true);
    expect(existsSync(mac.paths.pending)).toBe(false);
    // The suite launched no app here, so the abort plan quits only koko, to restore its files.
    const quits = mac.calls.filter((c) => c[0] === "osascript" && c[2]?.includes("to quit"));
    expect(quits.every((c) => c[2] === 'tell application id "dev.diegorv.koko-spaces" to quit')).toBe(true);
  });

  test("the abort replay closes the Chrome windows the restore file lists, through the closeWindow dep", async () => {
    const mac = new FakeMac();
    const closed: OwnedWindow[] = [];
    let s!: ReturnType<typeof sessionOn>;
    s = sessionOn(mac, {
      closeWindow: async (w) => (closed.push(w), "closed"),
      runScenarios: async (h) => {
        await h.freshStart();
        await s.session.putRegistry([
          { kind: "window", cg: 9001, pid: 777, lstart: "Wed Nov 25 10:00:00 2026", app: "chrome", cameWithLaunch: false },
          { kind: "window", cg: 9002, pid: 777, lstart: "Wed Nov 25 10:00:00 2026", app: "chrome", cameWithLaunch: true },
        ]);
        s.session.abort("received SIGINT", "SIGINT");
        return [];
      },
    });
    const outcome = ran(await s.session.run());
    expect(outcome.abortReason).toBe("received SIGINT");
    expect(closed.map((w) => [w.app, w.cg, w.pid])).toEqual([["chrome", 9001, 777]]);
    expectOwnerFilesBack(mac);
  });

  test("a VS Code a failed step opened is quit by the end-of-run replay, and named in Leftovers when the quit fails", async () => {
    const vscode = { kind: "pid" as const, pid: 94779, lstart: "Wed Nov 25 23:48:35 2026", name: "Visual Studio Code", app: "vscode" as const };
    for (const quits of [true, false]) {
      const mac = new FakeMac();
      const asked: OwnedApp[] = [];
      let s!: ReturnType<typeof sessionOn>;
      const steps = [
        {
          run: async () => {
            await s.session.putRegistry([vscode]);
            throw new Error("focus did not move to the AW after focusing window 430145");
          },
        },
      ];
      s = sessionOn(mac, {
        selected: [testScenario({ steps })],
        quitApp: async (a) => {
          asked.push(a);
          if (!quits) throw new Error("Visual Studio Code pid 94779 did not exit within 10 s");
          return "quit";
        },
      });
      const outcome = ran(await s.session.run());
      expect(outcome.abortReason).toBeNull();
      expect(outcome.scenarios[0]?.status).toBe("FAIL");
      expect(asked).toEqual([{ app: "vscode", pid: 94779, lstart: "Wed Nov 25 23:48:35 2026", launchedBySuite: true }]);
      expect(outcome.leftovers.other).toEqual(quits ? [] : ["Visual Studio Code (pid 94779) still runs: Visual Studio Code pid 94779 did not exit within 10 s"]);
      expect(outcome.teardown).toContain(quits ? "✔ the apps the suite launched: 1 quit, 0 already gone" : "✘ the apps the suite launched: 0 quit, 0 already gone, 1 still running");
      expectOwnerFilesBack(mac);
    }
  });

  test("a STOP file stops the run at the next step boundary with verdict ABORTED", async () => {
    const mac = new FakeMac();
    const steps = [{ run: async () => writeFileSync(mac.paths.stop, "") }, { run: async () => {} }];
    const s = sessionOn(mac, { selected: [testScenario({ steps })] });
    const outcome = ran(await s.session.run());
    expect(outcome.abortReason).toBe("STOP file");
    expect(outcome.signal).toBeNull();
    const [r] = outcome.scenarios;
    expect(r?.steps.map((st) => st.status)).toEqual(["PASS", "SKIP"]);
    expect(r?.steps[1]?.reason).toBe("run stopped: STOP file");
    expect(existsSync(mac.paths.stop)).toBe(false);
    expect(existsSync(done(mac, "STOP"))).toBe(true);
    expectOwnerFilesBack(mac);
  });

  test("a refused koko quit ends the run before any file is touched", async () => {
    const mac = new FakeMac();
    mac.koko.quitStderr = "execution error: Not authorized to send Apple events to koko.spaces. (-1743)\n";
    const s = sessionOn(mac);
    const outcome = ran(await s.session.run());
    expect(outcome.abortReason).toContain("Automation");
    expect(outcome.scenarios).toEqual([]);
    expect(mac.koko.launches).toBe(0);
    expect(mac.calls.some((c) => c[0] === "defaults")).toBe(false);
    expect(existsSync(done(mac, "backup"))).toBe(false);
    expect(existsSync(mac.paths.pending)).toBe(false);
    expect(mac.file("state.json")).toBe(ownerState);
    expect(mac.file("settings.json")).toBe(ownerSettings);
    expect(mac.caffeinates.map((c) => c.stopped)).toEqual([true]);
  });

  test("a failure after koko's quit and before the backup leaves the owner's files and relaunches koko", async () => {
    const mac = new FakeMac();
    let reads = 0;
    const s = sessionOn(mac, {
      baselines: [{ name: "probe", read: async () => (++reads === 2 ? Promise.reject(new Error("baseline after quit failed")) : reads) }],
    });
    const outcome = ran(await s.session.run());
    expect(outcome.abortReason).toBe("baseline after quit failed");
    expect(existsSync(done(mac, "backup"))).toBe(false);
    expect(existsSync(mac.paths.pending)).toBe(false);
    expectOwnerFilesBack(mac);
    expect(mac.koko.running).toBe(true);
    expect(outcome.teardown.some((l) => l.startsWith("✔ koko relaunched"))).toBe(true);
  });

  for (const fault of [...defaultsExportFailures, "absent"] as const) {
    test(`a ${fault} defaults capture prevents fresh removal, seed and scenarios, then permits a successful retry`, async () => {
      const mac = new FakeMac();
      if (fault === "absent") mac.kokoDefaults = null;
      else mac.defaultsExportFailure = fault;
      let bodies = 0;
      let seeds = 0;
      const boundaries: string[] = [];
      mac.onArgv = () => { if (existsSync(join(mac.paths.pending, "seed.json"))) seeds++; };
      const rejected = sessionOn(mac, {
        selected: [testScenario({ steps: [{ run: async () => { bodies++; } }] })],
        boundary: async (b) => { boundaries.push(b); },
      });
      const result = ran(await rejected.session.run());
      expect(result.abortReason).toContain("cannot safely capture defaults");
      expect(result.scenarios).toEqual([]);
      expect(bodies).toBe(0);
      expect(seeds).toBe(0);
      expect(boundaries).not.toContain("fresh-start");
      expect(rejected.guard.backupHeld).toBe(false);
      expect(mac.file("state.json")).toBe(ownerState);
      expect(mac.file("settings.json")).toBe(ownerSettings);
      expect(mac.file("snapshot.json")).toBe(ownerSnapshot);
      expect(mac.koko.running).toBe(true);
      expect(mac.koko.launches).toBe(1);
      expect(existsSync(done(mac, "backup"))).toBe(false);
      expect(existsSync(done(mac, "seed.json"))).toBe(false);
      expect(mac.calls.filter((c) => c[0] === "defaults").map((c) => c[1])).toEqual(["export"]);
      expect(mac.caffeinates.every((c) => c.stopped)).toBe(true);

      mac.defaultsExportFailure = null;
      mac.kokoDefaults = ownerDefaults;
      const retry = ran(await sessionOn(mac, { selected: [testScenario({ steps: [{ run: async () => { bodies++; } }] })] }).session.run());
      expect(retry.abortReason).toBeNull();
      expect(retry.scenarios.map((r) => r.status)).toEqual(["PASS"]);
      expect(bodies).toBe(1);
      expectOwnerFilesBack(mac);
    });
  }

  test("a refused preflight changes nothing", async () => {
    const mac = new FakeMac();
    // The owner's running Chrome is a test app, not a refusal; a koko CLI that does not exist is one.
    mac.chromeRunning = true;
    moveAside(mac.paths.kokoCli, join(mac.home, "aside"));
    const outcome = await sessionOn(mac).session.run();
    expect(outcome).toEqual({ kind: "refused", refusals: [{ name: "koko-cli", refusal: `${mac.paths.kokoCli} does not exist`, fix: "run scripts/install.sh, which links it to the installed app" }] });
    expect(existsSync(mac.paths.e2eRoot)).toBe(false);
  });
});

for (const at of ["entry", "awaited quit"]) {
  test(`freshStart leaves the current state and seed alone on abort at ${at}`, async () => {
    const mac = new FakeMac();
    let during: unknown;
    const s = sessionOn(mac, { runScenarios: async (h) => {
      mac.writeOwnerFiles();
      const quits = mac.koko.quits;
      if (at === "entry") s.session.abort("first");
      else mac.onArgv = (argv) => {
        if (argv[2]?.endsWith(" to quit")) s.session.abort("first");
      };
      const result = await h.ports.safety!.freshStart({ launch: false }).then(() => "ran", (e: Error) => e.message);
      during = [result, mac.koko.quits - quits, mac.file("state.json"), mac.file("settings.json"), mac.file("snapshot.json")];
      return [];
    } });
    const outcome = ran(await s.session.run());
    expect(during).toEqual(["the run is stopping: first", at === "entry" ? 0 : 1, ownerState, ownerSettings, ownerSnapshot]);
    expect(outcome.abortReason).toBe("first");
    expectOwnerFilesBack(mac);
  });
}

test("a torn backup discovered during session teardown preserves the run files and skips dependent recovery", async () => {
  const mac = new FakeMac();
  let seed = "";
  const session = sessionOn(mac, {
    boundary: async (b) => {
      if (b === "scenarios") {
        seed = mac.file("settings.json")!;
        writeFileSync(join(mac.paths.backup, "files", "settings.json"), "invalid backup");
      }
    },
  });
  const result = ran(await session.session.run());
  expect(mac.file("settings.json")).toBe(seed);
  expect(mac.koko.launches).toBe(1);
  expect(result.teardown.join("\n")).toContain("prevalidation");
  expect(result.teardown.join("\n")).toContain("pending/ kept");
  expect(mac.caffeinates.every((c) => c.stopped)).toBe(true);
});
