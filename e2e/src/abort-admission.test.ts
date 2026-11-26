import { expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { basename, join } from "node:path";
import type { Spawned } from "./core/proc";
import { withOwnerFrame } from "./probe/kit";
import { doesNotFitOnOwnerWindow } from "./probe/probes/p05-hud-text-by-ax";
import type { RunReport } from "./report/model";
import { liveRun, main } from "./run";
import { FakeDesk, mainKey } from "./safety/fake-desk";
import { answered, FakeMac, ownerSettings, ownerState } from "./safety/fake-mac";
import { runDir, setup } from "./safety/run-harness";
import { calmProbe, testScenario } from "./safety/session-harness";

const snapshot = { ok: true, data: { tree: { role: "window", name: "Panel", children: [{ name: "Apply", ref_id: "@a" }] } } };
const atDesk = (argv: string[]): Spawned | undefined => {
  if (argv[0] === "agent-desktop") return answered(JSON.stringify(argv[1] === "snapshot" ? snapshot : { ok: true }));
  if (argv[0]?.endsWith("/kh") && ["keys", "mouse"].includes(argv[1] ?? "")) return answered('{"ok":true}');
  if (argv[0]?.endsWith("/kh") && argv[1] === "windows" && ["set-frame", "grab", "press", "focus"].includes(argv[2] ?? "")) return answered('{"frame":{},"point":null,"focused":{}}');
};

for (const cause of ["owner activity", "SIGINT", "SIGTERM"] as const) {
  test(`the production runner rejects subsequent actions in the same step after ${cause}`, async () => {
    const h = setup(new FakeMac(), atDesk);
    let signal!: (s: "SIGINT" | "SIGTERM") => Promise<void>;
    h.deps.installSignals = (onAbort) => { signal = onAbort; };
    let tick!: () => void;
    let idle = 600;
    h.deps.watchClock = { now: () => h.mac.clock.now(), sleep: () => new Promise<void>((r) => { tick = r; }) };
    h.deps.sessionProbe = { read: async () => ({ ...(await calmProbe.read()), hidIdleS: idle }) };
    const rejected: string[] = [];
    const allowed: string[] = [];
    let later = 0;
    let after: string[][] = [];
    const step = testScenario({ steps: [
      { run: async (t) => {
        const { kh, koko, apps, desktop } = t.ports;
        if (!kh || !koko || !apps || !desktop) throw new Error("missing driver");
        await kh.movePointer({ x: 10, y: 20 });
        if (cause === "owner activity") {
          idle = 0.1;
          // Two successive newer HID readings from the watch while this step is still running.
          for (let i = 0; i < 2; i++) {
            h.mac.clock.advance(1_000);
            tick();
            // Let the resumed watch finish this poll before advancing its clock again.
            await new Promise<void>((done) => setImmediate(done));
          }
        } else void signal(cause);
        const start = h.requests.length;
        const prompt = { kokoPid: 501, title: "Name" };
        for (const op of [
          () => kh.postGlobalWith("ctrl+alt+cmd+1", "flags"), () => kh.type("x", prompt), () => kh.promptKey("esc", prompt),
          () => kh.clickDesktop({ x: 2, y: 3 }), () => kh.setValue("x", prompt), () => kh.focus(7),
          () => kh.setFrame(7, { x: 1, y: 2 }), () => kh.pressButton(501, "Name", "OK"), () => kh.grab(7, "titlebar", true),
          () => kh.appActivate(12), () => desktop.press("Apply", "Panel"), () => apps.reopen("chrome"), () => koko.showAll(),
        ]) {
          try { await op(); } catch (e) { rejected.push((e as Error).message); }
        }
        await kh.frame(7); allowed.push("frame");
        await kh.grab(7, "titlebar"); allowed.push("plain grab");
        await desktop.panel("Panel"); allowed.push("snapshot");
        await koko.state(); allowed.push("state");
        await kh.releaseAll(); allowed.push("release");
        after = h.requests.slice(start).map((r) => r.cmd);
      } },
      { run: async () => { later++; } },
    ] });
    h.deps.loadScenarios = async () => [{ scenario: step, file: "test.scenario.ts" }];
    const exit = await main([], { E2E_LIVE: "1" }, h.deps);
    const report: RunReport = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8"));
    const reason = report.abortReason;
    expect(reason).toContain(cause === "owner activity" ? "you used the Mac at " : "received " + cause);
    expect(rejected).toEqual(Array(13).fill("the run is stopping: " + reason));
    expect(allowed).toEqual(["frame", "plain grab", "snapshot", "state", "release"]);
    expect(after.every((a) => ["snapshot", "state", "session", "release-all"].includes(a[1] ?? "") || ["list", "frame"].includes(a[2] ?? "") || (a[2] === "grab" && !a.includes("--electron")))).toBe(true);
    expect(later).toBe(0);
    expect(exit).toBe(cause === "owner activity" ? 1 : cause === "SIGINT" ? 130 : 143);
    expect(report.teardown.every((line) => line.startsWith("✔"))).toBe(true);
    expect(h.mac.file("state.json")).toBe(ownerState);
  });
}

test("a suspended experiment still refuses while abort replay closes the suite's Chrome window", async () => {
  const mac = new FakeMac();
  let unblock!: () => void;
  const suspended = new Promise<void>((r) => { unblock = r; });
  let experiment!: Promise<string>;
  let replay = false;
  const h = setup(mac, (args) => {
    if (replay && args[1] === "release-all") {
      replay = false;
      unblock();
      // Replay cannot finish releasing until the suspended experiment has tried again.
      const child = answered('{"released":["ctrl","alt","cmd","shift","mouse"]}');
      return { ...child, exited: experiment.then(() => 0) };
    }
    return atDesk(args);
  });
  await liveRun({ deps: h.deps, selected: [testScenario()], filters: [], probeMode: true, async body(c) {
    const owner = { pid: 777, app: "chrome" as const, lstart: "Tue Nov 24 10:00:00 2026" };
    mac.processes.set(owner.pid, owner.lstart);
    mac.khWindows.push({ id: 90, pid: owner.pid }, { id: 91, pid: owner.pid });
    await c.drivers.registry.registerWindow(owner, 91, "suite", false);
    experiment = suspended.then(async () => {
      await c.proc.run(["agent-desktop", "right-click", "@s:e1"], { timeoutMs: 1000 });
      return "ran";
    }).catch((e: Error) => e.message);
    c.owner.abort("first");
    c.owner.abort("second");
    replay = true;
    return [];
  } });
  expect(await experiment).toBe("the run is stopping: first");
  expect(h.requests.some((r) => r.cmd[1] === "right-click")).toBe(false);
  expect(mac.khWindows.map((w) => w.id)).toEqual([90]);
  expect(mac.file("settings.json")).toBe(ownerSettings);
});

test("an admitted child may finish but its revision retry and new raw starts cannot spawn", async () => {
  const mac = new FakeMac();
  const h = setup(mac, atDesk);
  let retried = "";
  let raw = "";
  let completed = false;
  await liveRun({ deps: h.deps, selected: [testScenario()], filters: [], async body(c) {
    mac.koko.reply = (a) => {
      if (a[0] !== "switch") return null;
      c.owner.abort("arrived during the child");
      completed = true;
      return { exit: 5, stdout: '{"ok":false,"error":{"code":"revision_conflict","message":"conflict","choices":[]},"revision":"501:2"}' };
    };
    try { await c.koko.switchTo(1, "main", { ifRev: "501:1" }); } catch (e) { retried = (e as Error).message; }
    try { c.proc.start(["agent-desktop", "click", "@x"]); } catch (e) { raw = (e as Error).message; }
    return [];
  } });
  expect(completed).toBe(true);
  expect([retried, raw]).toEqual(Array(2).fill("the run is stopping: arrived during the child"));
  expect(h.requests.filter((r) => r.cmd.includes("--if-rev"))).toHaveLength(1);
  expect(h.requests.filter((r) => r.cmd[1] === "click")).toHaveLength(0);
});

test("an input accepted by the spawner finishes after abort without being recalled", async () => {
  let abort: (() => void) | null = null;
  let completions = 0;
  const h = setup(new FakeMac(), (args) => {
    if (args[1] !== "mouse") return;
    abort?.();
    const child = answered('{"ok":true}');
    return { ...child, exited: child.exited.then((code) => { completions++; return code; }) };
  });
  let blocked = "";
  await liveRun({ deps: h.deps, filters: [], selected: [], async body(c) {
    abort = () => c.owner.abort("input in progress");
    await c.drivers.kh.movePointer({ x: 1, y: 1 });
    try { await c.drivers.kh.movePointer({ x: 2, y: 2 }); } catch (e) { blocked = (e as Error).message; }
    return [];
  } });
  expect(completions).toBe(1);
  expect(blocked).toBe("the run is stopping: input in progress");
});

test("probe cleanup restores only the captured owner frame, workspace and zone after a fatal", async () => {
  const desk = new FakeDesk();
  desk.put(2, { key: 44, windowID: 90, pid: 777, app: "GitHub Desktop", bundleId: "com.github.GitHubClient", zoneNumber: 2 });
  const h = setup(desk.mac, (args) => {
    if (args[2] === "set-frame") return answered(JSON.stringify({ frame: { x: Number(args[4]), y: Number(args[5]), w: Number(args[6]), h: Number(args[7]) } }));
  });
  const moves: string[] = [];
  let caught = "";
  await liveRun({ deps: h.deps, selected: [testScenario()], filters: [], async body(c) {
    const ctx = { koko: c.koko, kh: c.drivers.kh, ownerMoves: moves };
    try {
      await doesNotFitOnOwnerWindow(ctx, mainKey, async () => withOwnerFrame(ctx, 90, "owner", async () => {
        await ctx.kh.setFrame(90, { x: 12, y: 13, w: 40, h: 50 });
        c.owner.abort("first fatal");
        throw new Error("first fatal");
      }));
    } catch (e) { caught = (e as Error).message; }
    return [];
  } });
  expect(caught).toBe("first fatal");
  expect(h.requests.filter((r) => r.cmd[2] === "set-frame").map((r) => r.cmd.slice(3))).toEqual([["90", "12", "13", "40", "50"], ["90", "40", "80", "800", "600"]]);
  expect(moves).toHaveLength(2);
  expect(desk.mutations().slice(0, 3)).toEqual(["send 1 --window 44", "send 2 --window 44", "zone 2 --window 44"]);
});

test("an abort during desktop safe retry admits only the first click", async () => {
  let abort!: () => void;
  const h = setup(new FakeMac(), (args) => {
    if (args[0] === "agent-desktop" && args[1] === "click") {
      abort();
      return answered('{"ok":false,"error":{"code":"BUSY","disposition":{"retry":"safe"}}}', 1);
    }
    return atDesk(args);
  });
  let reason = "";
  await liveRun({ deps: h.deps, filters: [], selected: [], async body(c) {
    abort = () => c.owner.abort("desktop paused");
    try { await c.drivers.desktop.press("Apply", "Panel"); } catch (e) { reason = (e as Error).message; }
    return [];
  } });
  expect(reason).toContain("desktop paused");
  expect(h.requests.filter((r) => r.cmd[1] === "click")).toHaveLength(1);
});

test("a fatal native refusal is latched before release, even when a probe catches it", async () => {
  let race: (() => void) | undefined;
  const h = setup(new FakeMac(), (a) => {
    if (a[1] === "mouse") return answered('{"refused":"screen_locked","detail":{"where":"drag"}}', 3);
    if (a[1] === "release-all") race?.();
    return atDesk(a);
  });
  let first = "";
  let second = "";
  await liveRun({ deps: h.deps, filters: [], selected: [], async body(c) {
    race = () => c.owner.abort("later abort during release");
    try { await c.drivers.kh.movePointer({ x: 1, y: 2 }); } catch (e) { first = (e as Error).message; }
    try { await c.drivers.kh.focus(9); } catch (e) { second = (e as Error).message; }
    return [];
  } });
  expect(first).toBe('kh refused (screen_locked): {"where":"drag"}');
  expect(second).toBe("the run is stopping: " + first);
  const report: RunReport = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8"));
  expect(report.abortReason).toBe(first);
  expect(h.requests.some((r) => r.cmd[2] === "focus")).toBe(false);
});

test("an abort during the wired pre-post session sample prevents the native input", async () => {
  const h = setup(new FakeMac(), atDesk);
  let inspect: (() => void) | undefined;
  h.deps.sessionProbe = { read: async () => {
    const calm = await calmProbe.read();
    inspect?.();
    return calm;
  } };
  let error = "";
  await liveRun({ deps: h.deps, selected: [], filters: [], async body(c) {
    inspect = () => c.owner.abort("signal during session read");
    try { await c.drivers.kh.postGlobalWith("ctrl+alt+cmd+1", "flags"); } catch (e) { error = (e as Error).message; }
    return [];
  } });
  expect(error).toBe("the run is stopping: signal during session read");
  expect(h.requests.some((r) => r.cmd[1] === "keys")).toBe(false);
});

test("a canary interrupted while waiting for its first post closes just its sink and sends no retry or requested key", async () => {
  const mac = new FakeMac();
  // The canary allocates a real temp folder named for this fake git revision.
  mac.git.head = basename(mac.home);
  let sink = false;
  let abort!: () => void;
  const bundle = "dev.diegorv.koko-e2e.window";
  const frame = { x: 80, y: 80, w: 400, h: 300 };
  const h = setup(mac, (a) => {
    if (a[1] === "displays") return answered(JSON.stringify({ displays: [{ uuid: "MB", main: true, frame: { x: 0, y: 0, w: 1470, h: 956 }, visible: { x: 0, y: 0, w: 1470, h: 956 } }] }));
    if (a[0] === "open" && a.includes("--title")) {
      sink = true; mac.processes.set(890, "Tue Nov 24 10:20:00 2026"); return answered("");
    }
    if (a[1] === "app" && a[2] === "list" && sink) return answered(JSON.stringify({ apps: [{ pid: 890, bundle }] }));
    if (a[1] === "windows" && a[2] === "list" && sink) return answered(JSON.stringify({ windows: [{ id: 70, pid: 890, bundle, layer: 0, title: "koko-e2e-sink", frame, onscreen: true }] }));
    if (a[1] === "windows" && a[2] === "close") { sink = false; mac.processes.delete(890); return answered("{}"); }
    if (a[1] === "keys") { abort(); return answered('{"ok":true}'); }
    return atDesk(a);
  });
  const state = JSON.parse(mac.koko.state());
  state.displays[0].id = "MB#0";
  state.focusedDisplay = "MB#0";
  mac.koko.state = () => JSON.stringify(state);
  let error = "";
  await liveRun({ deps: h.deps, selected: [], filters: [], async body(c) {
    abort = () => c.owner.abort("during canary");
    try { await c.drivers.kh.press("ctrl+alt+cmd+9", { global: true }); } catch (e) { error = (e as Error).message; }
    return [];
  } });
  expect(error).toBe("the run is stopping: during canary");
  expect(h.requests.filter((r) => r.cmd[1] === "keys").map((r) => r.cmd[3])).toHaveLength(1);
  expect(h.requests.some((r) => r.cmd.includes("ctrl+alt+cmd+9"))).toBe(false);
  expect(h.requests.filter((r) => r.cmd[2] === "close").map((r) => r.cmd[3])).toEqual(["70"]);
  expect(sink).toBe(false);
});

test("a refusal first seen during final replay stays a teardown failure", async () => {
  const h = setup(new FakeMac(), (argv) => argv[1] === "release-all" ? answered('{"refused":"screen_locked","detail":"release"}', 3) : undefined);
  await liveRun({ deps: h.deps, selected: [], filters: [], body: async () => [] });
  const report: RunReport = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8"));
  expect(report.teardown[0]).toContain("screen_locked");
  expect(report.abortReason).toBeNull();
});
