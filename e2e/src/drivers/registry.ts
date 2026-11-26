// The suite's own apps and windows, and the ownership rule (D1 §2c and §4; R3 S1-3). Every entry is
// persisted before the call that registered it returns, so nothing is used before it is on disk; the
// replay (Issue 02's restore file, wired by Issue 06) undoes only what is listed here.
import { mkdirSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { realClock, type Clock } from "../core/clock";
import type { GuardContext } from "../core/guard";
import type { Proc } from "../core/proc";
import { catalog, type AppKey } from "./app-catalog";
import type { KhApp } from "./kh-types";

export type Entry =
  /** `name` is the catalog's display name of `app`, not `ps`'s comm. */
  | { kind: "pid"; pid: number; lstart: string; name: string; app: AppKey }
  /** `cameWithLaunch`: a window a launch restored, which no teardown closes (it may be the owner's). */
  | { kind: "window"; cg: number; pid: number; lstart: string; app: AppKey; cameWithLaunch: boolean }
  | { kind: "relaunch"; app: AppKey; bundleId: string }
  | { kind: "tmpdir"; path: string };

export type StartApp = { bundleId: string; pid: number; lstart: string };
export type OwnedApp = { app: AppKey; pid: number; lstart: string; launchedBySuite: true };
export type OwnedWindow = { app: AppKey; cg: number; pid: number; lstart: string; title: string; cameWithLaunch: boolean };

const psMs = 5_000;
const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
const lstartShape = /(\w{3})\s+(\w{3})\s+(\d{1,2})\s+(\d{2}):(\d{2}):(\d{2})\s+(\d{4})/;
const startLine = new RegExp(`^\\s*(\\d+)\\s+(${lstartShape.source})\\s`);

/** ps pads the day with a space; one space between fields makes two reads of one start comparable. */
const normal = (lstart: string): string => lstart.trim().replace(/\s+/g, " ");

/** `ps`'s lstart ("Tue Nov 24 14:25:01 2026", local time) as epoch ms, or null. */
export function parseLstart(lstart: string): number | null {
  const m = lstartShape.exec(lstart);
  if (m === null) return null;
  const month = months.indexOf(m[2] as string);
  if (month === -1) return null;
  return new Date(Number(m[7]), month, Number(m[3]), Number(m[4]), Number(m[5]), Number(m[6])).getTime();
}

export type Registry = ReturnType<typeof createRegistry>;

/** `persist` gets every entry so far and must write them atomically, resolving only after the write. */
export function createRegistry(o: {
  proc: Proc;
  kh: { appList(): Promise<KhApp[]> };
  persist(entries: Entry[]): Promise<void>;
  runId: string;
  clock?: Clock;
  assertActive?: () => void;
  tmpRoot?: string;
}) {
  const clock = o.clock ?? realClock;
  const entries: Entry[] = [];
  let startSnapshot: StartApp[] = [];
  let startPids = new Set<number>();
  let runStart = Number.NaN;
  let tmp: string | null = null;
  // The lstart of each owned pid as `stillSame` last read it, which the guard's kill rule checks.
  const lastRead = new Map<number, string | null>();

  async function lstartOf(pid: number): Promise<string | null> {
    const r = await o.proc.run(["ps", "-o", "lstart=", "-p", String(pid)], { timeoutMs: psMs });
    const l = normal(r.stdout);
    return r.exit === 0 && parseLstart(l) !== null ? l : null;
  }

  async function add(e: Entry): Promise<void> {
    entries.push(e);
    await o.persist([...entries]);
  }

  /** Not running at the start, and started at or after the run's start second (ps has no finer clock). */
  const counts = (pid: number, lstart: string | null): boolean => {
    const at = lstart === null ? null : parseLstart(lstart);
    return !startPids.has(pid) && at !== null && at >= Math.floor(runStart / 1000) * 1000;
  };

  return {
    get startSnapshot(): StartApp[] {
      return startSnapshot;
    },
    get runStart(): number {
      return runStart;
    },

    /** Read once when preflight starts: the apps running then, and the run's start time. */
    async start(): Promise<StartApp[]> {
      runStart = clock.now();
      const r = await o.proc.run(["ps", "-A", "-o", "pid=,lstart=,comm="], { timeoutMs: psMs });
      const started = new Map<number, string>();
      for (const line of r.stdout.split("\n")) {
        const m = startLine.exec(line);
        if (m !== null) started.set(Number(m[1]), normal(m[2] as string));
      }
      startPids = new Set(started.keys());
      const apps = await o.kh.appList();
      startSnapshot = apps.flatMap((a) => {
        const lstart = started.get(a.pid);
        return a.bundle === null || lstart === undefined ? [] : [{ bundleId: a.bundle, pid: a.pid, lstart }];
      });
      return startSnapshot;
    },

    lstartOf,

    async isSuites(pid: number): Promise<boolean> {
      return counts(pid, await lstartOf(pid));
    },

    /** The pid's entry, on disk before this returns; null when the pid is not the suite's. */
    async registerApp(app: AppKey, pid: number): Promise<OwnedApp | null> {
      const lstart = await lstartOf(pid);
      if (lstart === null || !counts(pid, lstart)) return null;
      await add({ kind: "pid", pid, lstart, name: catalog[app].name, app });
      lastRead.set(pid, lstart);
      return { app, pid, lstart, launchedBySuite: true };
    },

    /** `owner` is the window's process: the suite's own, or an app the owner runs (a Finder window of the suite's). */
    async registerWindow(owner: { app: AppKey; pid: number; lstart: string }, cg: number, title: string, cameWithLaunch: boolean): Promise<OwnedWindow> {
      await add({ kind: "window", cg, pid: owner.pid, lstart: owner.lstart, app: owner.app, cameWithLaunch });
      return { app: owner.app, cg, pid: owner.pid, lstart: owner.lstart, title, cameWithLaunch };
    },

    /** Written before an owner app is quit, so the replay relaunches it whatever happens next. */
    async registerRelaunch(app: AppKey): Promise<void> {
      await add({ kind: "relaunch", app, bundleId: catalog[app].bundleId });
    },

    /** Before a kill, a quit or a close: the pid still runs the process the suite registered. */
    async stillSame(a: { pid: number; lstart: string }): Promise<boolean> {
      const now = await lstartOf(a.pid);
      lastRead.set(a.pid, now);
      return now === a.lstart;
    },

    /** `<os.tmpdir()>/koko-e2e-<runId>/`, registered before it is created; one per run. */
    async runTmp(): Promise<string> {
      o.assertActive?.();
      if (tmp !== null) return tmp;
      const path = `${join(o.tmpRoot ?? tmpdir(), `koko-e2e-${o.runId}`)}/`;
      await add({ kind: "tmpdir", path });
      o.assertActive?.();
      mkdirSync(path, { recursive: true });
      tmp = path;
      return path;
    },

    entries: (): Entry[] => [...entries],

    /** `e2e:restore`: a crashed run's entries, read from its restore file, so the guard knows its pids and windows. Not persisted again. */
    adopt(from: Entry[]): void {
      entries.push(...from);
    },

    /** What core/guard.ts checks the app driver's argv against. */
    guardFacts(): Required<Pick<GuardContext, "ownedPids" | "ownedWindows">> & Pick<GuardContext, "runTmp"> {
      const pids = entries.filter((e) => e.kind === "pid");
      return {
        ownedPids: pids.map((e) => ({ pid: e.pid, lstart: e.lstart, lastRead: lastRead.get(e.pid) ?? null })),
        ownedWindows: entries.flatMap((e) => (e.kind === "window" ? [e.cg] : [])),
        ...(tmp === null ? {} : { runTmp: tmp }),
      };
    },
  };
}
