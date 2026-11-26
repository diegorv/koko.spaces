import { describe, expect, test } from "bun:test";
import { existsSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { FakeClock } from "../core/clock";
import type { Proc, RunResult } from "../core/proc";
import type { KhApp } from "./kh-types";
import { createRegistry, parseLstart, type Entry } from "./registry";

/** `ps`'s lstart for epoch `ms`, in local time as ps writes it. */
function lstartAt(ms: number): string {
  const d = new Date(ms);
  const day = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.getDay()];
  const month = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.getMonth()];
  const p = (n: number) => String(n).padStart(2, "0");
  return `${day} ${month} ${String(d.getDate()).padStart(2, " ")} ${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())} ${d.getFullYear()}`;
}

const runStart = new Date(2026, 10, 24, 14, 0, 0, 400).getTime();

/** A fake `ps`: `lstarts` maps a pid to its current lstart; a missing pid has exited. */
function setup(o: { lstarts?: Map<number, string>; persist?: (entries: Entry[]) => Promise<void>; startApps?: KhApp[]; tmpRoot?: string } = {}) {
  const clock = new FakeClock(runStart);
  const lstarts = o.lstarts ?? new Map<number, string>();
  const calls: string[][] = [];
  const order: string[] = [];
  const proc: Proc = {
    spawned: 0,
    async run(argv) {
      calls.push(argv);
      order.push(argv.join(" "));
      let stdout = "";
      let exit = 0;
      if (argv[1] === "-A") stdout = [...lstarts].map(([pid, l]) => `${String(pid).padStart(5)} ${l}     /Applications/X.app/Contents/MacOS/X`).join("\n");
      else {
        const l = lstarts.get(Number(argv.at(-1)));
        if (l === undefined) exit = 1;
        else stdout = `${l}\n`;
      }
      const r: RunResult = { argv, exit, signal: null, stdout, stderr: "", ms: 1, timedOut: false };
      return r;
    },
    start() {
      throw new Error("the registry starts no child");
    },
  };
  const persisted: Entry[][] = [];
  const persist =
    o.persist ??
    (async (entries: Entry[]) => {
      order.push(`persist ${entries.at(-1)?.kind}`);
      persisted.push(entries);
    });
  const registry = createRegistry({
    proc,
    clock,
    kh: { appList: async () => o.startApps ?? [] },
    persist,
    runId: "r1",
    tmpRoot: o.tmpRoot ?? mkdtempSync(join(tmpdir(), "registry-")),
  });
  return { registry, clock, calls, order, persisted, lstarts };
}

describe("drivers/registry", () => {
  test("ps lstart parses in local time, to the second", () => {
    expect(parseLstart("Tue Nov 24 14:00:00 2026")).toBe(new Date(2026, 10, 24, 14, 0, 0).getTime());
    expect(parseLstart("Wed Dec  2 09:05:07 2026")).toBe(new Date(2026, 11, 2, 9, 5, 7).getTime());
    expect(parseLstart("not a date")).toBeNull();
  });

  test("the start snapshot is every running app with its bundle id and lstart, read once", async () => {
    const lstarts = new Map([
      [100, lstartAt(runStart - 60_000)],
      [200, lstartAt(runStart - 5_000)],
      [300, lstartAt(runStart - 1_000)],
    ]);
    const apps: KhApp[] = [
      { pid: 100, bundle: "com.google.Chrome", name: "Google Chrome", activationPolicy: "regular" },
      { pid: 200, bundle: null, name: null, activationPolicy: "prohibited" },
    ];
    const h = setup({ lstarts, startApps: apps });
    const snap = await h.registry.start();
    expect(snap).toEqual([{ bundleId: "com.google.Chrome", pid: 100, lstart: lstartAt(runStart - 60_000) }]);
    expect(h.calls).toEqual([["ps", "-A", "-o", "pid=,lstart=,comm="]]);
    expect(h.registry.runStart).toBe(runStart);
    expect(h.registry.startSnapshot).toEqual(snap);
  });

  test("a pid is the suite's only when it was not running at the start and its lstart is at or after the run start, and a changed lstart is never touched", async () => {
    const lstarts = new Map([[100, lstartAt(runStart - 60_000)]]);
    const h = setup({ lstarts, startApps: [{ pid: 100, bundle: "com.google.Chrome", name: "Google Chrome", activationPolicy: "regular" }] });
    await h.registry.start();
    lstarts.set(101, lstartAt(runStart + 30_000));
    // Running at the start: never the suite's, even if its lstart were later.
    lstarts.set(100, lstartAt(runStart + 10_000));
    expect(await h.registry.isSuites(100)).toBe(false);
    expect(await h.registry.isSuites(101)).toBe(true);
    // Same second as the run start (ps has no sub-second): the suite's.
    lstarts.set(102, lstartAt(runStart - 400));
    expect(await h.registry.isSuites(102)).toBe(true);
    // A second before: not.
    lstarts.set(103, lstartAt(runStart - 1_400));
    expect(await h.registry.isSuites(103)).toBe(false);
    // Gone: not.
    expect(await h.registry.isSuites(104)).toBe(false);

    const owned = await h.registry.registerApp("kitty", 101);
    expect(owned).toEqual({ app: "kitty", pid: 101, lstart: lstartAt(runStart + 30_000), launchedBySuite: true });
    expect(await h.registry.registerApp("chrome", 100)).toBeNull();
    if (owned === null) throw new Error("unreachable");
    expect(await h.registry.stillSame(owned)).toBe(true);
    expect(h.registry.guardFacts().ownedPids).toEqual([{ pid: 101, lstart: owned.lstart, lastRead: owned.lstart }]);
    // The pid was reused by another process.
    lstarts.set(101, lstartAt(runStart + 90_000));
    expect(await h.registry.stillSame(owned)).toBe(false);
    expect(h.registry.guardFacts().ownedPids).toEqual([{ pid: 101, lstart: owned.lstart, lastRead: lstartAt(runStart + 90_000) }]);
    lstarts.delete(101);
    expect(await h.registry.stillSame(owned)).toBe(false);
    expect(h.registry.guardFacts().ownedPids[0]?.lastRead).toBeNull();
  });

  test("each owned pid and window is persisted before the call that registered it returns", async () => {
    const lstarts = new Map<number, string>();
    const log: string[] = [];
    let release: (() => void) | null = null;
    const persist = (entries: Entry[]) =>
      new Promise<void>((resolve) => {
        log.push(`persist start ${entries.at(-1)?.kind}`);
        release = () => {
          log.push(`persist done ${entries.at(-1)?.kind}`);
          resolve();
        };
      });
    const h = setup({ lstarts, persist });
    await h.registry.start();
    lstarts.set(500, lstartAt(runStart + 2_000));

    const pending = h.registry.registerApp("chrome", 500).then((a) => {
      log.push("registerApp returned");
      return a;
    });
    // Microtask turns only (no timer): the ps read and the persist call start, then the write stays
    // unfinished for many more turns, in which the registering call must not return.
    const turns = async () => {
      for (let i = 0; i < 50; i++) await Promise.resolve();
    };
    await turns();
    expect(log).toEqual(["persist start pid"]);
    (release as unknown as () => void)();
    const app = await pending;
    expect(log).toEqual(["persist start pid", "persist done pid", "registerApp returned"]);
    if (app === null) throw new Error("unreachable");

    release = null;
    const w = h.registry.registerWindow(app, 77, "koko-e2e-c1", true).then((x) => {
      log.push("registerWindow returned");
      return x;
    });
    await turns();
    expect(log.at(-1)).toBe("persist start window");
    (release as unknown as () => void)();
    expect(await w).toEqual({ app: "chrome", cg: 77, pid: 500, lstart: app.lstart, title: "koko-e2e-c1", cameWithLaunch: true });
    expect(log.slice(-2)).toEqual(["persist done window", "registerWindow returned"]);
    expect(h.registry.guardFacts().ownedWindows).toEqual([77]);
  });

  test("every persist gets the whole list, and relaunch and tmpdir entries are written before their use", async () => {
    const root = mkdtempSync(join(tmpdir(), "registry-root-"));
    const h = setup({ tmpRoot: root });
    await h.registry.start();
    await h.registry.registerRelaunch("whatsapp");
    const dir = join(root, "koko-e2e-r1");
    let existedAtPersist: boolean | null = null;
    const h2 = setup({
      tmpRoot: root,
      persist: async (entries) => {
        if (entries.at(-1)?.kind === "tmpdir") existedAtPersist = existsSync(dir);
      },
    });
    expect(await h2.registry.runTmp()).toBe(`${dir}/`);
    expect(existedAtPersist as boolean | null).toBe(false);
    expect(existsSync(dir)).toBe(true);
    expect(h.persisted.at(-1)).toEqual([{ kind: "relaunch", app: "whatsapp", bundleId: "net.whatsapp.WhatsApp" }]);
    expect(await h.registry.runTmp()).toBe(`${dir}/`);
    expect(await h.registry.runTmp()).toBe(`${dir}/`);
    expect(h.persisted.at(-1)).toEqual([
      { kind: "relaunch", app: "whatsapp", bundleId: "net.whatsapp.WhatsApp" },
      { kind: "tmpdir", path: `${dir}/` },
    ]);
    expect(h.registry.guardFacts().runTmp).toBe(`${dir}/`);
  });

  test("adopted entries reach the guard facts, a pid's kill only after stillSame read its lstart, and nothing is persisted", async () => {
    const lstart = lstartAt(runStart + 5_000);
    const h = setup({ lstarts: new Map([[700, lstart]]) });
    h.registry.adopt([
      { kind: "pid", pid: 700, lstart, name: "KokoE2EWindow", app: "koko-e2e-window" },
      { kind: "window", cg: 9001, pid: 700, lstart, app: "koko-e2e-window", cameWithLaunch: false },
    ]);
    expect(h.registry.guardFacts()).toEqual({ ownedPids: [{ pid: 700, lstart, lastRead: null }], ownedWindows: [9001] });
    expect(await h.registry.stillSame({ pid: 700, lstart })).toBe(true);
    expect(h.registry.guardFacts().ownedPids).toEqual([{ pid: 700, lstart, lastRead: lstart }]);
    expect(h.persisted).toEqual([]);
  });
});
