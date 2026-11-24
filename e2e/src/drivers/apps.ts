// The app driver (D1 §2c with the Issue 05 corrections): it launches the owner's real apps in the background,
// opens and closes the suite's own windows, activates an app as the ⌘Tab stand-in, and quits an owner app
// only after its unsaved-work check passes. It refuses Herdr and T3 Code itself, before core/guard.ts sees
// an argv: two layers. Chrome is only ever the run's throwaway profile (owner decision 12).
import { mkdirSync } from "node:fs";
import { join, resolve } from "node:path";
import { realClock, type Clock } from "../core/clock";
import { stable, until } from "../core/poll";
import type { Proc, RunResult } from "../core/proc";
import { catalog, protectedBundles, rowOfBundle, type AppKey, type AppRow, type CheckInput } from "./app-catalog";
import type { KhRect } from "./kh-types";
import type { Kh } from "./kh";
import type { OwnedApp, OwnedWindow, Registry, StartApp } from "./registry";

/** A call the app's policy or protection forbids; nothing was sent. */
export class AppRefused extends Error {
  constructor(message: string) {
    super(message);
    this.name = "AppRefused";
  }
}
/** The step did not work (no new pid, zero or two candidate windows, an exit that did not come); nothing was closed. */
export class AppStepFailed extends Error {
  constructor(message: string) {
    super(message);
    this.name = "AppStepFailed";
  }
}

export const windowAppPath = join(resolve(import.meta.dir, "../.."), ".build", "KokoE2EWindow.app");
const chromeBundle = "com.google.Chrome";
const chromeRefusal = "Quit Google Chrome before the run: the suite uses its own throwaway Chrome profile (owner decision 12).";

const openMs = 10_000;
const quitMs = 10_000;
const psMs = 5_000;
const pidCapMs = 10_000;
const exitCapMs = 10_000;
const closeCapMs = 3_000;
const relaunchCapMs = 30_000;
const everyMs = 200;
const windowCapMs = (row: AppRow): number => (row.settle === "slow" ? 30_000 : 15_000);

export type QuitOutcome = { quit: true } | { quit: false; notRunning: true } | { skipped: string } | { check: string };

export const isProtected = (row: AppRow): boolean => row.protected === true || protectedBundles.includes(row.bundleId);

/**
 * Preflight's Chrome rule, pure: any `com.google.Chrome` process whose argv lacks the run's `--user-data-dir`
 * refuses the run. At preflight there is no throwaway Chrome yet, so any Chrome at all refuses.
 */
export function chromePreflight(processes: { pid: number; bundleId: string | null; args: string }[], userDataDir: string | null): { ok: true } | { ok: false; refusal: string } {
  const foreign = processes.filter((p) => p.bundleId === chromeBundle && (userDataDir === null || !p.args.includes(`--user-data-dir=${userDataDir}`)));
  return foreign.length === 0 ? { ok: true } : { ok: false, refusal: chromeRefusal };
}

export type PreflightLine = { app: AppKey; name: string; pid: number; reason: string };

/**
 * Owner decision 2: the running catalog apps whose quit steps will be skipped unless the owner quits them
 * first, each with its reason. Pure over the start snapshot and each pid's check input.
 */
export function preflightInfo(snapshot: StartApp[], inputs: ReadonlyMap<number, CheckInput>): PreflightLine[] {
  const empty: CheckInput = { windows: [], descendants: [], suiteWindows: new Set() };
  return snapshot.flatMap((s) => {
    const row = rowOfBundle(s.bundleId);
    if (row === undefined) return [];
    if (row.quit === "never") return [{ app: row.key, name: row.name, pid: s.pid, reason: "never quit" }];
    const v = row.check(inputs.get(s.pid) ?? empty);
    if ("clean" in v) return [];
    return [{ app: row.key, name: row.name, pid: s.pid, reason: "cannotTell" in v ? v.cannotTell : v.dirty }];
  });
}

/** The names of every process below `pid`, from one `ps -A -o pid=,ppid=,comm=`. */
function descendantsOf(pid: number, ps: string): string[] {
  const rows = ps.split("\n").flatMap((line) => {
    const m = /^\s*(\d+)\s+(\d+)\s+(.+)$/.exec(line);
    return m === null ? [] : [{ pid: Number(m[1]), ppid: Number(m[2]), comm: (m[3] as string).trim() }];
  });
  const out: string[] = [];
  const queue = [pid];
  const seen = new Set(queue);
  while (queue.length > 0) {
    const parent = queue.shift() as number;
    for (const r of rows.filter((x) => x.ppid === parent && !seen.has(x.pid))) {
      seen.add(r.pid);
      out.push(r.comm);
      queue.push(r.pid);
    }
  }
  return out;
}

export type AppsKh = Pick<Kh, "appList" | "windows" | "close" | "appActivate" | "appUnsaved">;
export type Apps = ReturnType<typeof createApps>;

export function createApps(d: { proc: Proc; kh: AppsKh; registry: Registry; clock?: Clock; windowApp?: string; which?: (cmd: string) => string | null }) {
  const { proc, kh, registry } = d;
  const clock = d.clock ?? realClock;
  const which = d.which ?? ((cmd: string) => Bun.which(cmd));
  // The apps the suite launched, newest last.
  const owned: OwnedApp[] = [];

  const refuseProtected = (row: AppRow, what: string): void => {
    if (isProtected(row)) throw new AppRefused(`${row.name} is never ${what} (owner decision 1)`);
  };
  const wait = <T>(probe: () => Promise<T | undefined>, capMs: number, what: string) => until(probe, { everyMs, capMs, what, clock });
  const run = (argv: string[], timeoutMs: number): Promise<RunResult> => proc.run(argv, { timeoutMs });

  const pidsOf = async (bundleId: string): Promise<number[]> => (await kh.appList()).filter((a) => a.bundle === bundleId).map((a) => a.pid);
  const argsOf = async (pid: number): Promise<string> => (await run(["ps", "-o", "args=", "-p", String(pid)], psMs)).stdout.trim();
  const ownedOf = (app: AppKey): OwnedApp | undefined => owned.filter((a) => a.app === app).at(-1);

  async function chromeProfile(): Promise<string> {
    return join(await registry.runTmp(), "chrome-profile");
  }

  /** The suite's Chrome is running and no other Chrome is: the only time an Apple Event may go to Chrome. */
  async function chromeAlone(): Promise<OwnedApp | null> {
    const suite = ownedOf("chrome");
    if (suite === undefined) return null;
    const pids = await pidsOf(chromeBundle);
    if (pids.length !== 1 || pids[0] !== suite.pid) return null;
    return (await registry.stillSame(suite)) && (await argsOf(suite.pid)).includes(`--user-data-dir=${await chromeProfile()}`) ? suite : null;
  }

  async function recipeArgs(name: string, frame?: KhRect) {
    const runTmp = await registry.runTmp();
    return { runTmp, name, codeOnPath: which("code") !== null, windowApp: d.windowApp ?? windowAppPath, frame };
  }

  /** The folders a VS Code or Finder window opens exist before the window is asked for. */
  function makeFolder(row: AppRow, runTmp: string, name: string): void {
    if (row.key === "vscode") mkdirSync(join(runTmp, `vscode-${name}`), { recursive: true });
    if (row.key === "finder") mkdirSync(join(runTmp, `finder-${name}`), { recursive: true });
  }

  async function runRecipe(row: AppRow, argv: string[]): Promise<void> {
    const r = await run(argv, openMs);
    if (r.exit !== 0) throw new AppStepFailed(`${argv[0]} for ${row.name} exited ${r.exit}: ${r.stderr.trim()}`);
  }

  /** The new pid of `row` after a launch: for Chrome, the one whose argv holds the run's profile. */
  async function newPid(row: AppRow, before: Set<number>): Promise<number> {
    const profile = row.key === "chrome" ? await chromeProfile() : null;
    const seen = await wait(
      async () => {
        const fresh = (await pidsOf(row.bundleId)).filter((p) => !before.has(p));
        if (profile === null) return fresh.length === 1 ? fresh[0] : undefined;
        for (const p of fresh) if ((await argsOf(p)).includes(`--user-data-dir=${profile}`)) return p;
        return undefined;
      },
      pidCapMs,
      `a new ${row.name} process`,
    );
    if (!seen.ok) throw new AppStepFailed(`no new ${row.name} process appeared within ${pidCapMs / 1000} s`);
    return seen.value;
  }

  /** Registers the pid; a pid that is not the suite's (running at the start, or started before the run) fails the step. */
  async function own(row: AppRow, pid: number): Promise<OwnedApp> {
    const a = await registry.registerApp(row.key, pid);
    if (a === null) throw new AppStepFailed(`${row.name} pid ${pid} is not the suite's; nothing is touched`);
    owned.push(a);
    return a;
  }

  async function quitByAppleEvent(row: AppRow): Promise<RunResult> {
    return run(["osascript", "-e", `tell application id "${row.bundleId}" to quit`], quitMs);
  }

  /** The process is gone: its pid has no lstart, or another process's. */
  async function exits(a: { pid: number; lstart: string }, capMs: number): Promise<boolean> {
    return (await wait(async () => ((await registry.lstartOf(a.pid)) === a.lstart ? undefined : true), capMs, `pid ${a.pid} to exit`)).ok;
  }

  return {
    /** Starts the app with `open -g` (no focus steal) and registers its pid and every window it came with. */
    async launch(app: AppKey, name = "launch"): Promise<{ app: OwnedApp; windows: OwnedWindow[] }> {
      const row = catalog[app];
      refuseProtected(row, "launched");
      if (row.quit === "never" || row.launch === null) throw new AppRefused(`${row.name} is never launched by the suite`);
      const args = await recipeArgs(name);
      makeFolder(row, args.runTmp, name);
      const before = new Set(await pidsOf(row.bundleId));
      await runRecipe(row, row.launch(args));
      const a = await own(row, await newPid(row, before));
      const first = await wait(
        async () => {
          const ws = (await kh.windows({ pid: a.pid, titles: true })).filter((w) => w.layer === 0);
          return ws.length > 0 ? ws : undefined;
        },
        windowCapMs(row),
        `a first ${row.name} window`,
      );
      if (!first.ok) throw new AppStepFailed(`${row.name} showed no window within ${windowCapMs(row) / 1000} s`);
      // The iTerm lesson (D1 §2c): a launch may restore old windows. They are the suite's only to quit with the app.
      const windows: OwnedWindow[] = [];
      for (const w of first.value) windows.push(await registry.registerWindow(a, w.id, w.title ?? "", true));
      return { app: a, windows };
    },

    /** The one CG id that appeared for the app with the expected AX title; zero or two candidates fail and close nothing. */
    async newWindow(app: AppKey, name: string, o: { frame?: KhRect } = {}): Promise<OwnedWindow> {
      const row = catalog[app];
      refuseProtected(row, "given a window");
      if (row.newWindow === undefined) throw new AppRefused(`${row.name} has no new-window recipe`);
      if (row.key === "chrome" && ownedOf("chrome") !== undefined && (await chromeAlone()) === null) {
        throw new AppRefused("another Chrome runs beside the suite's throwaway one");
      }
      const pidsBefore = new Set(await pidsOf(row.bundleId));
      // A single-instance app hands the window to the running process, so an owner instance would get it.
      if (row.quit !== "never" && row.quitVia !== "term" && [...pidsBefore].some((p) => !owned.some((a) => a.pid === p))) {
        throw new AppRefused(`the owner's ${row.name} runs; a new window would open in it`);
      }
      const args = await recipeArgs(name, o.frame);
      makeFolder(row, args.runTmp, name);
      const before = new Set((await kh.windows({})).filter((w) => w.bundle === row.bundleId).map((w) => w.id));
      const title = row.title(name);
      await runRecipe(row, row.newWindow(args));
      const freshWindows = async () =>
        (await kh.windows({ titles: true })).filter((w) => w.bundle === row.bundleId && !before.has(w.id) && (w.title ?? "").includes(title));
      const seen = await wait(
        async () => {
          const fresh = await freshWindows();
          return fresh.length > 0 ? fresh : undefined;
        },
        windowCapMs(row),
        `a new ${row.name} window titled ${title}`,
      );
      // A second candidate may arrive a poll later (a restored window with the same title): the set must hold still.
      const ids = (ws: { id: number }[]) => ws.map((w) => w.id).sort((a, b) => a - b).join(",");
      const settled = seen.ok
        ? await stable(freshWindows, { reads: row.tech === "electron" ? 4 : 2, everyMs, capMs: windowCapMs(row), same: (a, b) => ids(a) === ids(b), what: `the new ${row.name} windows to settle`, clock })
        : null;
      const candidates = settled === null ? [] : (settled.ok ? settled.value : (settled.last ?? []));
      if (candidates.length !== 1) {
        throw new AppStepFailed(`${candidates.length} new ${row.name} windows titled ${title}, not one: the suite does not guess, and closes nothing`);
      }
      const w = candidates[0] as (typeof candidates)[number];
      let holder: { app: AppKey; pid: number; lstart: string } | undefined = owned.find((a) => a.pid === w.pid);
      if (holder === undefined && !pidsBefore.has(w.pid)) holder = await own(row, w.pid);
      if (holder === undefined) {
        // An app the owner runs (Finder): the window is the suite's, the process is not.
        if (row.quit !== "never") throw new AppStepFailed(`the new ${row.name} window belongs to pid ${w.pid}, which the suite did not start`);
        const lstart = await registry.lstartOf(w.pid);
        if (lstart === null) throw new AppStepFailed(`${row.name} pid ${w.pid} exited`);
        holder = { app, pid: w.pid, lstart };
      }
      return registry.registerWindow(holder, w.id, w.title ?? title, false);
    },

    /** Closes one of the suite's own windows, only while its CG id is there with the same pid and lstart. */
    async closeWindow(w: OwnedWindow): Promise<"closed" | "already gone" | "blocked"> {
      const row = catalog[w.app];
      refuseProtected(row, "closed");
      if (w.cameWithLaunch) throw new AppRefused(`window ${w.cg} came with the launch of ${row.name}; it goes only when the suite quits the app`);
      const there = async () => (await kh.windows({ pid: w.pid })).some((x) => x.id === w.cg);
      if (!(await there()) || !(await registry.stillSame(w))) return "already gone";
      await kh.close(w.cg);
      const gone = await wait(async () => ((await there()) ? undefined : true), closeCapMs, `window ${w.cg} to close`);
      if (gone.ok) return "closed";
      const sheet = (await kh.appUnsaved(w.pid)).windows.some((x) => x.id === w.cg && (x.sheet || x.dialog));
      if (sheet) return "blocked";
      throw new AppStepFailed(`window ${w.cg} of ${row.name} did not close within ${closeCapMs / 1000} s`);
    },

    /** `NSRunningApplication.activate`: the suite's only "⌘Tab to an app" (no synthesized ⌘Tab, R2 F2). */
    async activate(app: AppKey): Promise<string> {
      const row = catalog[app];
      refuseProtected(row, "activated");
      if (row.quit === "never") throw new AppRefused(`${row.name} is never activated`);
      let pid = ownedOf(app)?.pid;
      if (pid === undefined && row.quit === "after-check") pid = (await pidsOf(row.bundleId))[0];
      if (pid === undefined) throw new AppStepFailed(`no ${row.name} the suite may activate is running`);
      await kh.appActivate(pid);
      return `activated ${row.name} (⌘Tab stand-in)`;
    },

    /** `open -b`: the reopen Apple Event a Dock click sends (R2 F2), which `activate` does not. */
    async reopen(app: AppKey): Promise<string> {
      const row = catalog[app];
      refuseProtected(row, "reopened");
      if (row.quit === "never") throw new AppRefused(`${row.name} is never reopened`);
      // With no Chrome of the suite's running, `open -b` would start the owner's profile.
      if (row.key === "chrome" && (await chromeAlone()) === null) throw new AppRefused("Chrome is reopened only while the suite's throwaway Chrome is the only one");
      await runRecipe(row, ["open", "-b", row.bundleId]);
      return `opened ${row.name} as a Dock click does (open -b)`;
    },

    /** Window titles of the suite's Chrome, by AppleScript, only while it is the only Chrome. */
    async chromeTitles(): Promise<string[]> {
      if ((await chromeAlone()) === null) throw new AppRefused("AppleScript goes to Chrome only while the suite's throwaway Chrome is the only one");
      // One title per line: AppleScript's own list output joins with ", ", which a title may hold.
      const r = await run(
        ["osascript", "-e", `tell application id "${chromeBundle}" to set titles to title of every window`, "-e", "set text item delimiters to linefeed", "-e", "titles as text"],
        psMs,
      );
      if (r.exit !== 0) throw new AppStepFailed(`Chrome's window titles: ${r.stderr.trim()}`);
      const text = r.stdout.replace(/\n$/, "");
      return text === "" ? [] : text.split("\n");
    },

    /** An app the owner had running is quit only after its check says clean (owner decision 2). */
    async ensureNotRunning(app: AppKey): Promise<QuitOutcome> {
      const row = catalog[app];
      if (row.quit === "never") return { skipped: "never quit" };
      let pids = await pidsOf(row.bundleId);
      for (const a of owned.filter((x) => x.app === app && pids.includes(x.pid))) await this.quitOwned(a);
      pids = (await pidsOf(row.bundleId)).filter((p) => !owned.some((a) => a.pid === p));
      if (pids.length === 0) return { quit: false, notRunning: true };
      if (row.quit === "suite-only") return { skipped: `the owner's ${row.name} runs; the suite never touches it` };
      const ps = (await run(["ps", "-A", "-o", "pid=,ppid=,comm="], psMs)).stdout;
      const suiteWindows = new Set(registry.entries().flatMap((e) => (e.kind === "window" && e.app === app ? [e.cg] : [])));
      for (const pid of pids) {
        const v = row.check({ windows: (await kh.appUnsaved(pid)).windows, descendants: descendantsOf(pid, ps), suiteWindows });
        if ("cannotTell" in v) return { check: `left ${row.name} running: ${v.cannotTell}` };
        if ("dirty" in v) return { check: `left ${row.name} running: ${v.dirty}` };
      }
      await registry.registerRelaunch(app);
      const r = await quitByAppleEvent(row);
      if (r.exit !== 0 && /-1743\b/.test(r.stderr)) return { check: `Automation not granted for ${row.name}` };
      // A save dialog keeps the app up; the suite presses nothing and never force-kills an owner app.
      const end = await wait(
        async () => {
          const left = (await pidsOf(row.bundleId)).filter((p) => pids.includes(p));
          if (left.length === 0) return "gone" as const;
          for (const p of left) if ((await kh.appUnsaved(p)).windows.some((w) => w.sheet || w.dialog)) return "dialog" as const;
          return undefined;
        },
        exitCapMs,
        `${row.name} to quit`,
      );
      if (end.ok && end.value === "gone") return { quit: true };
      if (end.ok) return { check: "save dialog appeared; left running" };
      return { check: `${row.name} did not quit within ${exitCapMs / 1000} s; left running` };
    },

    /** Quits an app the suite launched, only while its pid still has the registered lstart. */
    async quitOwned(a: OwnedApp): Promise<"quit" | "already gone"> {
      const row = catalog[a.app];
      refuseProtected(row, "quit");
      const forget = (): void => {
        const i = owned.findIndex((x) => x.pid === a.pid && x.lstart === a.lstart);
        if (i !== -1) owned.splice(i, 1);
      };
      if (!(await registry.stillSame(a))) {
        forget();
        return "already gone";
      }
      if (row.quitVia === "term") {
        await run(["kill", "-TERM", String(a.pid)], psMs);
      } else {
        // Another instance of the bundle would also get the Apple Event.
        const pids = await pidsOf(row.bundleId);
        if (pids.length !== 1 || pids[0] !== a.pid) throw new AppRefused(`another ${row.name} runs beside the suite's; no quit is sent`);
        if (row.key === "chrome" && (await chromeAlone()) === null) throw new AppRefused("Chrome is quit only while the suite's throwaway Chrome is the only one");
        const r = await quitByAppleEvent(row);
        if (r.exit !== 0 && /-1743\b/.test(r.stderr)) throw new AppStepFailed(`Automation not granted for ${row.name}`);
      }
      if (!(await exits(a, exitCapMs))) throw new AppStepFailed(`${row.name} pid ${a.pid} did not exit within ${exitCapMs / 1000} s`);
      forget();
      return "quit";
    },

    /** Puts back an owner app the suite quit: `open -g -b`, then a first window. */
    async relaunch(entry: { app: AppKey; bundleId: string }): Promise<{ ok: true } | { check: string }> {
      const row = catalog[entry.app];
      refuseProtected(row, "relaunched");
      if (row.quit === "never") throw new AppRefused(`${row.name} is never relaunched`);
      await runRecipe(row, ["open", "-g", "-b", entry.bundleId]);
      const seen = await wait(
        async () => ((await kh.windows({})).some((w) => w.bundle === entry.bundleId && w.layer === 0) ? true : undefined),
        relaunchCapMs,
        `a first ${row.name} window`,
      );
      return seen.ok ? { ok: true } : { check: `${row.name} was relaunched but showed no window within ${relaunchCapMs / 1000} s` };
    },

    /** Owner decision 2's preflight list, read now for the apps in the start snapshot. */
    async preflightInfo(snapshot: StartApp[]): Promise<PreflightLine[]> {
      const ps = (await run(["ps", "-A", "-o", "pid=,ppid=,comm="], psMs)).stdout;
      const inputs = new Map<number, CheckInput>();
      for (const s of snapshot) {
        const row = rowOfBundle(s.bundleId);
        if (row === undefined || row.quit !== "after-check") continue;
        inputs.set(s.pid, { windows: (await kh.appUnsaved(s.pid)).windows, descendants: descendantsOf(s.pid, ps), suiteWindows: new Set() });
      }
      return preflightInfo(snapshot, inputs);
    },

    owned: (): OwnedApp[] => [...owned],
  };
}
