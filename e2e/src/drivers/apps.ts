// The app driver (D1 §2c with the Issue 05 corrections): it launches the owner's real apps in the background,
// opens and closes the suite's own windows, activates an app as the ⌘Tab stand-in, and quits an owner app
// only after its unsaved-work check passes. It refuses Herdr and T3 Code itself, before core/guard.ts sees
// an argv: two layers. Chrome is the owner's own (owner decision 12): the suite's windows open in it and
// only they are closed.
import { mkdirSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { realClock, type Clock } from "../core/clock";
import { stable, until } from "../core/poll";
import type { Proc, RunResult } from "../core/proc";
import { catalog, protectedBundles, rowOfBundle, type AppKey, type AppRow, type CheckInput } from "./app-catalog";
import type { KhRect } from "./kh-types";
import { KhFailed, type Kh } from "./kh";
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
/** The title of the suite's link page, and so of the tab Chrome opens it in. */
const linkTitle = "koko-e2e-link";
const chromeTell = `tell application id "${chromeBundle}"`;

const openMs = 10_000;
const quitMs = 10_000;
const psMs = 5_000;
const pidCapMs = 10_000;
const exitCapMs = 10_000;
// Live run 2, run 6: a suite Chrome window was still there 3 s after its close and gone a few minutes later.
const closeCapMs = (row: AppRow): number => (row.key === "chrome" ? 10_000 : 3_000);
const relaunchCapMs = 30_000;
const everyMs = 200;
const windowCapMs = (row: AppRow): number => (row.settle === "slow" ? 30_000 : 15_000);

export type QuitOutcome = { quit: true } | { quit: false; notRunning: true } | { skipped: string } | { check: string };

export const isProtected = (row: AppRow): boolean => row.protected === true || protectedBundles.includes(row.bundleId);
/** The suite's windows of these apps may open in an owner process: Finder, and the owner's Chrome (owner decision 12). */
const inOwnerApp = (row: AppRow): boolean => row.quit === "never" || row.key === "chrome";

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

/**
 * Supported VS Code titles are [editor — ]folder, with or without a trailing " — Visual Studio Code":
 * VS Code 1.148 titles a new folder's window "Welcome — <folder>", with no app name.
 */
function showsProject(title: string | null | undefined, folder: string): boolean {
  const appName = " — Visual Studio Code";
  const shown = title?.endsWith(appName) ? title.slice(0, -appName.length) : title;
  if (shown === folder) return true;
  const suffix = ` — ${folder}`;
  if (!shown?.endsWith(suffix)) return false;
  const editor = shown.slice(0, -suffix.length);
  return editor.trim().length > 0 && !editor.includes(" — ");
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

export function createApps(d: { proc: Proc; kh: AppsKh; registry: Registry; clock?: Clock; assertActive?: () => void; windowApp?: string; which?: (cmd: string) => string | null }) {
  const { proc, kh, registry } = d;
  const clock = d.clock ?? realClock;
  const which = d.which ?? ((cmd: string) => Bun.which(cmd));
  // The apps the suite launched, newest last.
  const owned: OwnedApp[] = [];
  // Only explicit window creations in this driver instance bind a project to a run.
  const projects: { name: string; window: OwnedWindow }[] = [];
  // The apps of which the suite quit an instance it launched.
  const quitBySuite = new Set<AppKey>();

  const refuseProtected = (row: AppRow, what: string): void => {
    if (isProtected(row)) throw new AppRefused(`${row.name} is never ${what} (owner decision 1)`);
  };
  const wait = <T>(probe: () => Promise<T | undefined>, capMs: number, what: string) => until(probe, { everyMs, capMs, what, clock });
  const run = (argv: string[], timeoutMs: number): Promise<RunResult> => proc.run(argv, { timeoutMs });

  const pidsOf = async (bundleId: string): Promise<number[]> => (await kh.appList()).filter((a) => a.bundle === bundleId).map((a) => a.pid);
  const ownedOf = (app: AppKey): OwnedApp | undefined => owned.filter((a) => a.app === app).at(-1);

  async function recipeArgs(row: AppRow, name: string, frame?: KhRect) {
    const runTmp = await registry.runTmp();
    const running = (await pidsOf(row.bundleId)).length > 0;
    return { runTmp, name, codeOnPath: which("code") !== null, windowApp: d.windowApp ?? windowAppPath, running, frame };
  }

  /** The folders a VS Code or Finder window opens exist before the window is asked for. */
  function makeFolder(row: AppRow, runTmp: string, name: string): void {
    d.assertActive?.();
    if (row.key === "vscode") mkdirSync(join(runTmp, `vscode-${name}`), { recursive: true });
    if (row.key === "finder") mkdirSync(join(runTmp, `finder-${name}`), { recursive: true });
  }

  async function runRecipe(row: AppRow, argv: string[]): Promise<void> {
    const r = await run(argv, openMs);
    if (r.exit !== 0) throw new AppStepFailed(`${argv[0]} for ${row.name} exited ${r.exit}: ${r.stderr.trim()}`);
  }

  /** The new pid of `row` after a launch. */
  async function newPid(row: AppRow, before: Set<number>): Promise<number> {
    const seen = await wait(
      async () => {
        const fresh = (await pidsOf(row.bundleId)).filter((p) => !before.has(p));
        return fresh.length === 1 ? fresh[0] : undefined;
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
      const args = await recipeArgs(row, name);
      // A running Chrome gets its window from AppleScript, which starts no process to register: use newWindow.
      if (row.key === "chrome" && args.running) throw new AppRefused("the owner's Chrome runs; a launch would only add a window to it, use newWindow");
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
      const pidsBefore = new Set(await pidsOf(row.bundleId));
      // A single-instance app hands the window to the running process, so an owner instance would get it.
      if (!inOwnerApp(row) && row.quitVia !== "term") {
        for (const pid of pidsBefore) {
          const process = owned.find(a => a.app === app && a.pid === pid);
          if (!process || !(await registry.stillSame(process))) {
            throw new AppRefused(`the owner's ${row.name} runs; a new window would open in it`);
          }
        }
      }
      const args = await recipeArgs(row, name, o.frame);
      makeFolder(row, args.runTmp, name);
      const before = new Set((await kh.windows({})).filter((w) => w.bundle === row.bundleId).map((w) => w.id));
      const title = row.title(name);
      await runRecipe(row, row.newWindow(args));
      const freshWindows = async () =>
        (await kh.windows({ titles: true })).filter((w) => w.bundle === row.bundleId && !before.has(w.id) && (app === "vscode" ? w.layer === 0 && showsProject(w.title, title) : (w.title ?? "").includes(title)));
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
      if (app === "vscode" && settled && !settled.ok) throw new AppStepFailed("the new VS Code project window identity did not settle");
      if (candidates.length !== 1) {
        throw new AppStepFailed(`${candidates.length} new ${row.name} windows titled ${title}, not one: the suite does not guess, and closes nothing`);
      }
      const w = candidates[0] as (typeof candidates)[number];
      let holder: { app: AppKey; pid: number; lstart: string } | undefined = owned.find((a) => a.pid === w.pid);
      if (holder === undefined && !pidsBefore.has(w.pid)) holder = await own(row, w.pid);
      if (holder === undefined) {
        // An app the owner runs (Finder, Chrome): the window is the suite's, the process is not.
        if (!inOwnerApp(row)) throw new AppStepFailed(`the new ${row.name} window belongs to pid ${w.pid}, which the suite did not start`);
        const lstart = await registry.lstartOf(w.pid);
        if (lstart === null) throw new AppStepFailed(`${row.name} pid ${w.pid} exited`);
        holder = { app, pid: w.pid, lstart };
      }
      if (app === "vscode" && !(await registry.stillSame(holder))) throw new AppRefused("the VS Code process identity changed during acquisition");
      const window = await registry.registerWindow(holder, w.id, w.title ?? title, false);
      if (app === "vscode") projects.push({ name, window: { ...window } });
      return window;
    },

    /** A fixture rebuild can reuse the exact VS Code project window that an earlier step of this run opened. */
    async ensureVSCodeProject(name: string): Promise<OwnedWindow> {
      const row = catalog.vscode;
      const prior = projects.filter(p => p.name === name);
      const folder = row.title(name);
      const candidates = async () => (await kh.windows({ titles: true })).filter(w =>
        w.layer === 0 && w.bundle === row.bundleId && showsProject(w.title, folder));
      if (prior.length === 0 && (await candidates()).length === 0) return this.newWindow("vscode", name);
      const window = prior[0]?.window;
      if (!window || prior.length !== 1) throw new AppRefused("cannot uniquely identify this run's VS Code project window");
      const entries = registry.entries();
      const registrations = entries.filter(e => e.kind === "window" && e.cg === window.cg);
      const registration = registrations[0];
      const process = entries.some(e => e.kind === "pid" && e.app === "vscode" && e.pid === window.pid && e.lstart === window.lstart);
      if (!process || registrations.length !== 1 || registration?.kind !== "window" || registration.cameWithLaunch ||
          registration.app !== "vscode" || registration.pid !== window.pid || registration.lstart !== window.lstart || !(await registry.stillSame(window))) {
        throw new AppRefused("the registered VS Code project window or its process changed");
      }
      const matching = await candidates();
      if (matching.length !== 1 || matching[0]?.id !== window.cg || matching[0].pid !== window.pid) {
        throw new AppRefused("the current VS Code project window no longer matches the run's registered identity");
      }
      return { ...window };
    },

    /** Closes one of the suite's own windows, only while its CG id is there with the same pid and lstart. */
    async closeWindow(w: OwnedWindow): Promise<"closed" | "already gone" | "blocked"> {
      const row = catalog[w.app];
      refuseProtected(row, "closed");
      if (w.cameWithLaunch) throw new AppRefused(`window ${w.cg} came with the launch of ${row.name}; it goes only when the suite quits the app`);
      const registered = registry.entries().some((e) => e.kind === "window" && !e.cameWithLaunch && e.app === w.app && e.pid === w.pid && e.lstart === w.lstart && e.cg === w.cg);
      if (!registered) throw new AppRefused(`window ${w.cg} is not registered as a window the suite created`);
      const listed = async () => (await kh.windows({ pid: w.pid })).find((x) => x.id === w.cg);
      // Live run 2, run 8: Chrome orders a closed window out and drops it from AX at once, but keeps it in the CG
      // list for minutes. A minimized window is off screen too, and stays in AX.
      const isClosed = async (): Promise<boolean> => {
        const cg = await listed();
        if (cg === undefined) return true;
        if (cg.onscreen) return false;
        try {
          return !(await kh.appUnsaved(w.pid)).windows.some((x) => x.id === w.cg);
        } catch (e) {
          // kh answers "not found" once the pid has exited (KokoE2EWindow quits with its last window).
          if (e instanceof KhFailed && ((await listed()) === undefined || (await registry.lstartOf(w.pid)) !== w.lstart)) return true;
          throw e;
        }
      };
      if ((await isClosed()) || !(await registry.stillSame(w))) return "already gone";
      await kh.close(w.cg);
      const gone = await wait(async () => ((await isClosed()) ? true : undefined), closeCapMs(row), `window ${w.cg} to close`);
      if (gone.ok) return "closed";
      const sheet = (await kh.appUnsaved(w.pid)).windows.some((x) => x.id === w.cg && (x.sheet || x.dialog));
      if (sheet) return "blocked";
      // A window still on screen, and one off screen that its app's AX windows still hold, both count as open;
      // the leftover line says which.
      const last = await listed();
      const where =
        last === undefined
          ? "it closed just after the cap"
          : last.onscreen === false
            ? `it is off screen but still among ${row.name}'s AX windows (minimized or ordered out)`
            : "it is still on screen";
      throw new AppStepFailed(`window ${w.cg} of ${row.name} did not close within ${closeCapMs(row) / 1000} s; ${where}`);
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
      const before = new Set(await pidsOf(row.bundleId));
      await runRecipe(row, ["open", "-b", row.bundleId]);
      // With none running after the suite quit its own instance, `open -b` starts a process that is the suite's.
      if (before.size === 0 && quitBySuite.has(app)) await own(row, await newPid(row, before));
      return `opened ${row.name} as a Dock click does (open -b)`;
    },

    /** Window titles of every Chrome window, the owner's and the suite's, by AppleScript. */
    async chromeTitles(): Promise<string[]> {
      // One title per line: AppleScript's own list output joins with ", ", which a title may hold.
      const r = await run(
        ["osascript", "-e", `tell application id "${chromeBundle}" to set titles to title of every window`, "-e", "set text item delimiters to linefeed", "-e", "titles as text"],
        psMs,
      );
      if (r.exit !== 0) throw new AppStepFailed(`Chrome's window titles: ${r.stderr.trim()}`);
      const text = r.stdout.replace(/\n$/, "");
      return text === "" ? [] : text.split("\n");
    },

    /**
     * `count` tabs of the suite's page at the end of the suite's Chrome window `koko-e2e-<name>`, found by its
     * title. Each new tab is active, and its title keeps the window's name in front (`koko-e2e-<name>.tab`).
     */
    async chromeTabs(name: string, count: number): Promise<void> {
      const page = `data:text/html,<title>koko-e2e-${name}.tab</title>`;
      const lines = [chromeTell, `set w to first window whose title is "koko-e2e-${name}"`, `repeat ${count} times`, `make new tab at end of tabs of w with properties {URL:"${page}"}`, "end repeat", "end tell"];
      const r = await run(["osascript", ...lines.flatMap((l) => ["-e", l])], openMs);
      if (r.exit !== 0) throw new AppStepFailed(`tabs into koko-e2e-${name}: ${r.stderr.trim()}`);
    },

    /** The suite's link page, a file in the run's temp folder, opened in Chrome through LaunchServices as a clicked link is. */
    async openLink(): Promise<string> {
      const file = join(await registry.runTmp(), `${linkTitle}.html`);
      d.assertActive?.();
      writeFileSync(file, `<!doctype html><title>${linkTitle}</title>\n`);
      const url = `file://${file}`;
      await runRecipe(catalog.chrome, ["open", "-b", chromeBundle, url]);
      return url;
    },

    /** Closes the link page's tab, in whichever window Chrome opened it, by its title. */
    async closeLink(): Promise<void> {
      const lines = [chromeTell, "repeat with w in windows", `close (every tab of w whose title is "${linkTitle}")`, "end repeat", "end tell"];
      const r = await run(["osascript", ...lines.flatMap((l) => ["-e", l])], openMs);
      if (r.exit !== 0) throw new AppStepFailed(`closing the ${linkTitle} tab: ${r.stderr.trim()}`);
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
      d.assertActive?.();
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
      if (!registry.entries().some((e) => e.kind === "pid" && e.app === a.app && e.pid === a.pid && e.lstart === a.lstart)) {
        throw new AppRefused(`pid ${a.pid} is not registered as an instance of ${row.name} the suite launched`);
      }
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
        if (pids.length === 1 && pids[0] === a.pid) {
          const r = await quitByAppleEvent(row);
          if (r.exit !== 0 && /-1743\b/.test(r.stderr)) throw new AppStepFailed(`Automation not granted for ${row.name}`);
        } else if (pids.includes(a.pid) && pids.every((p) => registry.entries().some((e) => e.kind === "pid" && e.pid === p))) {
          // Every instance is the suite's (`open -n` starts one per window): the Apple Event could reach any of them.
          // The registry, not `owned`, so `e2e:restore` knows the crashed run's instances too.
          await run(["kill", "-TERM", String(a.pid)], psMs);
        } else {
          throw new AppRefused(`another ${row.name} runs beside the suite's; no quit is sent`);
        }
      }
      if (!(await exits(a, exitCapMs))) throw new AppStepFailed(`${row.name} pid ${a.pid} did not exit within ${exitCapMs / 1000} s`);
      forget();
      quitBySuite.add(a.app);
      return "quit";
    },

    /** Puts back an owner app the suite quit: `open -g -b`, then a first window. */
    async relaunch(entry: { app: AppKey; bundleId: string }, verifyOnly = false): Promise<{ ok: true } | { check: string }> {
      const row = catalog[entry.app];
      refuseProtected(row, "relaunched");
      if (row.quit === "never") throw new AppRefused(`${row.name} is never relaunched`);
      if (row.bundleId !== entry.bundleId) throw new AppRefused(`wrong bundle for ${row.name}`);
      if ((await kh.windows({})).some((w) => w.bundle === entry.bundleId && w.layer === 0)) return { ok: true };
      if (verifyOnly) return { check: `${row.name} has no verified ready window; leave its current state untouched` };
      if ((await pidsOf(entry.bundleId)).length === 0) await runRecipe(row, ["open", "-g", "-b", entry.bundleId]);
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
