import { describe, expect, test } from "bun:test";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { FakeClock } from "../core/clock";
import type { Proc, RunResult } from "../core/proc";
import { liveArrangementA } from "../fixtures/koko-state";
import { parseState } from "../oracles/state";
import { khBin } from "./kh";
import type { KhDisplay } from "./kh-types";
import { makeDrivers } from "./wire";

/** Every argv a fake Proc in this file received. */
const received: string[][] = [];

const runStart = new Date(2026, 10, 24, 14, 0, 0).getTime();
function lstartAt(ms: number): string {
  const d = new Date(ms);
  const day = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.getDay()];
  const month = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.getMonth()];
  const p = (n: number) => String(n).padStart(2, "0");
  return `${day} ${month} ${String(d.getDate()).padStart(2, " ")} ${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())} ${d.getFullYear()}`;
}

const main: KhDisplay = { cgId: 1, uuid: "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13", main: true, name: "Built-in", frame: { x: 0, y: 0, w: 1470, h: 956 }, visible: { x: 0, y: 33, w: 1470, h: 923 } };
const aw: KhDisplay = { cgId: 2, uuid: "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21", main: false, name: "AW2724HF", frame: { x: -242, y: -1080, w: 1920, h: 1080 }, visible: { x: -242, y: -1050, w: 1920, h: 1050 } };

/** A desk where koko (pid 68444) focuses the AW, which shows workspace 2 "Web" (the fixture). */
function setup() {
  const clock = new FakeClock(runStart);
  const order: string[] = [];
  type W = { id: number; pid: number; title: string; frame: { x: number; y: number; w: number; h: number } };
  const procs: { pid: number; bundle: string; lstart: string }[] = [];
  const wins: W[] = [];
  let nextPid = 900;
  let nextWin = 7000;
  const json = (argv: string[], o: unknown): RunResult => ({ argv, exit: 0, signal: null, stdout: `${JSON.stringify(o)}\n`, stderr: "", ms: 1, timedOut: false });
  const bundleOf = (pid: number) => procs.find((p) => p.pid === pid)?.bundle ?? null;
  const proc: Proc = {
    spawned: 0,
    async run(argv) {
      received.push(argv);
      order.push(argv[0] === khBin ? `kh ${argv.slice(1).join(" ")}` : argv.join(" "));
      clock.advance(10);
      const args = argv.slice(1);
      // Nothing of the suite's ran at the start.
      if (argv[0] === "ps" && args[0] === "-A") return { argv, exit: 0, signal: null, stdout: "", stderr: "", ms: 1, timedOut: false };
      if (argv[0] === "ps") {
        const p = procs.find((x) => x.pid === Number(args.at(-1)));
        return { argv, exit: p === undefined ? 1 : 0, signal: null, stdout: p === undefined ? "" : `${p.lstart}\n`, stderr: "", ms: 1, timedOut: false };
      }
      if (argv[0] === "open") {
        const p = { pid: nextPid++, bundle: "dev.diegorv.koko-e2e.window", lstart: lstartAt(clock.now()) };
        procs.push(p);
        const [x, y, w, h] = (args[args.indexOf("--frame") + 1] as string).split(",").map(Number) as [number, number, number, number];
        wins.push({ id: nextWin++, pid: p.pid, title: args[args.indexOf("--title") + 1] as string, frame: { x, y, w, h } });
        return json(argv, {});
      }
      if (argv[0] !== khBin) throw new Error(`unexpected ${argv.join(" ")}`);
      const key = `${args[0]} ${args[1] ?? ""}`.trim();
      if (key === "app list") return json(argv, { apps: procs.map((p) => ({ pid: p.pid, bundle: p.bundle, name: "KokoE2EWindow", activationPolicy: "regular" })) });
      if (key === "windows list") {
        const at = args.indexOf("--pid");
        const pid = at === -1 ? undefined : Number(args[at + 1]);
        const list = wins.filter((w) => pid === undefined || w.pid === pid);
        return json(argv, { windows: list.map((w) => ({ id: w.id, pid: w.pid, bundle: bundleOf(w.pid), layer: 0, onscreen: true, alpha: 1, frame: w.frame, ...(args.includes("--titles") ? { title: w.title } : {}) })) });
      }
      if (key === "windows focus") return json(argv, { ok: true, focused: { app: "KokoE2EWindow", bundle: null, pid: 900, window: Number(args[2]), element: null } });
      if (key === "windows frame") {
        const w = wins.find((x) => x.id === Number(args[2]));
        return json(argv, { id: Number(args[2]), frame: w?.frame, minimized: false, axFound: true });
      }
      if (key === "displays") return json(argv, { displays: [main, aw] });
      if (key === "keys post") return json(argv, { ok: true, combo: args[2], keyCode: 19, flags: ["ctrl", "alt", "cmd"], via: "hid", postedAt: 1, focused: null });
      if (key === "windows close") {
        const w = wins.find((x) => x.id === Number(args[2]));
        if (w !== undefined) {
          wins.splice(wins.indexOf(w), 1);
          // The window was the app's only one, so the process ends with it.
          procs.splice(procs.findIndex((p) => p.pid === w.pid), 1);
        }
        return json(argv, { ok: true });
      }
      throw new Error(`unexpected kh ${key}`);
    },
    start() {
      throw new Error("the drivers start no long-lived child here");
    },
  };
  const waits: string[] = [];
  const state = parseState(liveArrangementA.text);
  const drivers = makeDrivers({
    run: { proc, clock, runsDir: mkdtempSync(join(tmpdir(), "wire-runs-")), tmpRoot: mkdtempSync(join(tmpdir(), "wire-tmp-")) },
    runId: "r1",
    persist: async () => {},
    koko: { ping: async () => ({ app: "0.4.0", ok: true, pid: 68444, protocol: 1, ready: true, revision: "68444:13", trust: "trusted" }), state: async () => state },
    events: {
      mark: () => clock.now(),
      waitFor: async (pattern) => {
        waits.push(pattern.source);
        order.push(`wait ${pattern.source}`);
        return true;
      },
    },
  });
  return { drivers, order, wins, procs, waits };
}

describe("drivers/wire", () => {
  test("the armed gate's sink is a KokoE2EWindow on the focused display, its re-assert is the digit that display shows, and the sink is closed after the canary", async () => {
    const h = setup();
    await h.drivers.registry.start();
    await h.drivers.kh.press("ctrl+alt+cmd+1", { global: true, expectLine: /^hotkey switchToNumber 1\b/ });

    const open = h.order.find((l) => l.startsWith("open ")) as string;
    expect(open).toMatch(/^open -n -g \S+\/\.build\/KokoE2EWindow\.app --args --title koko-e2e-sink --frame /);
    const [x, y, w, hgt] = (open.split("--frame ")[1] as string).split(",").map(Number) as [number, number, number, number];
    // Inside the AW's visible frame (the focused display), not the MacBook's.
    expect(x).toBeGreaterThanOrEqual(aw.visible.x);
    expect(y).toBeGreaterThanOrEqual(aw.visible.y);
    expect(x + w).toBeLessThanOrEqual(aw.visible.x + aw.visible.w);
    expect(y + hgt).toBeLessThanOrEqual(aw.visible.y + aw.visible.h);

    const posts = h.order.filter((l) => l.startsWith("kh keys post"));
    // The AW shows workspace 2: the canary re-asserts it, then the press itself goes out.
    expect(posts).toEqual(["kh keys post ctrl+alt+cmd+2 --global --mod-events flags", "kh keys post ctrl+alt+cmd+1 --global --mod-events flags"]);
    expect(h.waits).toEqual(["^hotkey switchToNumber 2\\b", "^hotkey switchToNumber 1\\b"]);
    const canary = h.order.indexOf("wait ^hotkey switchToNumber 2\\b");
    const close = h.order.findIndex((l) => l.startsWith("kh windows close"));
    expect(close).toBeGreaterThan(canary);
    expect(close).toBeLessThan(h.order.indexOf(posts[1] as string));
    expect(h.wins).toEqual([]);
    expect(h.procs).toEqual([]);
    // The sink was registered before the window was used.
    expect(h.drivers.registry.entries().map((e) => e.kind)).toEqual(["tmpdir", "pid", "window"]);
    expect(h.drivers.kh.armedFor).toBe(68444);
  });

  test("bun test never spawns open or kh for real here", () => {
    expect(received.some((a) => a[0] === "open")).toBe(true);
    for (const argv of received) expect(["open", "ps", khBin]).toContain(argv[0] as string);
  });
});
