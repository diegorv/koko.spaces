import { describe, expect, test } from "bun:test";
import { mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, join } from "node:path";
import { morning, openTracked } from "../../scenarios/fixtures";
import { FakeRun, stateFile } from "../scenarios-test/fakes";
import { FakeClock } from "../core/clock";
import { classify } from "../core/guard";
import type { Proc, RunResult } from "../core/proc";
import { sources } from "../static/scan";
import { catalog, rowOfBundle, type AppKey, type CheckInput } from "./app-catalog";
import type { KokoLife } from "../safety/koko-life";
import type { Paths } from "../safety/paths";
import { makeExecutor, restorePlan, type PlanStep, type Sink } from "../safety/restore";
import { AppRefused, AppStepFailed, createApps, preflightInfo, type AppsKh } from "./apps";
import { KhFailed } from "./kh";
import type { KhApp, KhUnsavedWindow, KhWindow } from "./kh-types";
import { createRegistry, type Entry, type OwnedApp, type OwnedWindow } from "./registry";

/** Every argv a fake Proc in this file received, for the check at the end. */
const received: string[][] = [];

const runStart = new Date(2026, 10, 24, 14, 0, 0).getTime();
function lstartAt(ms: number): string {
  const d = new Date(ms);
  const day = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.getDay()];
  const month = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.getMonth()];
  const p = (n: number) => String(n).padStart(2, "0");
  return `${day} ${month} ${String(d.getDate()).padStart(2, " ")} ${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())} ${d.getFullYear()}`;
}

type FProc = { pid: number; bundle: string | null; lstart: string; args: string; ppid: number; comm: string };
type FWin = { id: number; pid: number; title: string; layer: number; onscreen?: boolean; ax?: boolean; sheet?: boolean; dialog?: boolean; edited?: boolean; subrole?: string };
type QuitReaction = "quit" | "dialog" | "automation" | "ignore";

/** Owner apps running before the run, by key, each with one window. */
/** `codeOnPath`: VS Code's `code` launcher is installed, so its windows open with `code -n`. */
function desk(o: { owner?: AppKey[]; ownerWindows?: Partial<Record<AppKey, Partial<FWin>[]>>; codeOnPath?: boolean } = {}) {
  const clock = new FakeClock(runStart - 3_600_000);
  const procs: FProc[] = [];
  const wins: FWin[] = [];
  const order: string[] = [];
  const persisted: Entry[][] = [];
  const activated: number[] = [];
  const closed: number[] = [];
  let nextPid = 1000;
  let nextWin = 5000;
  const spawnProc = (bundle: string | null, args = "", comm = "X", ppid = 1): FProc => {
    const p = { pid: nextPid++, bundle, lstart: lstartAt(clock.now()), args, ppid, comm };
    procs.push(p);
    return p;
  };
  const addWin = (pid: number, title: string, extra: Partial<FWin> = {}): FWin => {
    const w = { id: nextWin++, pid, title, layer: 0, ...extra };
    wins.push(w);
    return w;
  };
  const remove = (pid: number) => {
    for (let i = procs.length - 1; i >= 0; i--) if (procs[i]?.pid === pid) procs.splice(i, 1);
    for (let i = wins.length - 1; i >= 0; i--) if (wins[i]?.pid === pid) wins.splice(i, 1);
  };
  for (const key of o.owner ?? []) {
    const p = spawnProc(catalog[key].bundleId, "", catalog[key].name);
    for (const w of o.ownerWindows?.[key] ?? [{}]) addWin(p.pid, catalog[key].name, w);
  }
  clock.advance(3_600_000);

  const state = {
    clock,
    procs,
    wins,
    order,
    persisted,
    activated,
    closed,
    spawnProc,
    addWin,
    remove,
    /** What an `open`, `code` or Finder script does; the default starts or hands off as the real apps do. */
    onOpen: (argv: string[]): void => defaultOpen(argv),
    onQuit: (_bundle: string): QuitReaction => "quit",
    closeBlocks: new Set<number>(),
    /** Window id → how long after `kh close` it is gone; Infinity never. */
    closeLagMs: new Map<number, number>(),
    /** Windows a `kh close` orders out but leaves in the CG list. */
    closeOrdersOut: new Set<number>(),
    /** Windows a `kh close` orders out and takes out of their app's AX windows, but leaves in the CG list. */
    closeDropsAx: new Set<number>(),
    /** Windows that go while `kh unsaved` reads them, just after the close cap. */
    goneAtUnsaved: new Set<number>(),
    /** Pids that exit just as `kh unsaved` reads them, which kh then answers "not found". */
    exitAtUnsaved: new Set<number>(),
  };
  // Closes in flight: each window goes once the clock reaches `at`.
  const closing: { id: number; at: number }[] = [];
  const landClosing = () => {
    for (const c of closing.filter((x) => x.at <= clock.now())) {
      closing.splice(closing.indexOf(c), 1);
      const i = wins.findIndex((w) => w.id === c.id);
      if (i !== -1) wins.splice(i, 1);
    }
  };

  function titleOf(argv: string[], bundle: string): string {
    const text = argv.join(" ");
    const html = /<title>(.*)<\/title>/.exec(text);
    if (html !== null) return html[1] as string;
    const t = argv.indexOf("--title");
    if (t !== -1) return argv[t + 1] as string;
    if (bundle === "com.microsoft.VSCode") return `${basename(argv.at(-1) as string)} — Visual Studio Code`;
    return rowOfBundle(bundle)?.name ?? bundle;
  }

  function defaultOpen(argv: string[]): void {
    // A running Chrome makes the window AppleScript asks for.
    if (argv[0] === "osascript") {
      const chrome = procs.find((p) => p.bundle === "com.google.Chrome");
      if (chrome !== undefined) addWin(chrome.pid, titleOf(argv, "com.google.Chrome"));
      return;
    }
    let bundle: string | null = null;
    if (argv[0] === "code") bundle = "com.microsoft.VSCode";
    else if (argv.includes("-b")) bundle = argv[argv.indexOf("-b") + 1] as string;
    else if (argv.some((a) => a.endsWith("KokoE2EWindow.app"))) bundle = "dev.diegorv.koko-e2e.window";
    if (bundle === null) return;
    const args = argv.includes("--args") ? argv.slice(argv.indexOf("--args") + 1).join(" ") : "";
    const running = procs.filter((p) => p.bundle === bundle);
    if (!argv.includes("-n") && argv[0] !== "code" && running.length > 0) return;
    const p = spawnProc(bundle, args, rowOfBundle(bundle)?.name ?? "X");
    addWin(p.pid, titleOf(argv, bundle));
  }

  const answer = (argv: string[], stdout: string, exit = 0, stderr = ""): RunResult => ({ argv, exit, signal: null, stdout, stderr, ms: 1, timedOut: false });

  const proc: Proc = {
    spawned: 0,
    async run(argv) {
      received.push(argv);
      order.push(argv.join(" "));
      clock.advance(10);
      const [program, ...args] = argv;
      if (program === "ps") {
        if (args.join(" ") === "-A -o pid=,lstart=,comm=") return answer(argv, procs.map((p) => `${p.pid} ${p.lstart} ${p.comm}`).join("\n"));
        if (args.join(" ") === "-A -o pid=,ppid=,comm=") return answer(argv, procs.map((p) => `${p.pid} ${p.ppid} ${p.comm}`).join("\n"));
        const p = procs.find((x) => x.pid === Number(args.at(-1)));
        if (p === undefined) return answer(argv, "", 1);
        return answer(argv, args[1] === "lstart=" ? `${p.lstart}\n` : `/Applications/X.app/Contents/MacOS/X ${p.args}\n`);
      }
      if (program === "open" || program === "code") {
        state.onOpen(argv);
        return answer(argv, "");
      }
      if (program === "osascript") {
        const script = args[1] as string;
        const finder = /make new Finder window to POSIX file "(.*)"/.exec(script);
        if (finder !== null) {
          const pid = procs.find((p) => p.bundle === "com.apple.finder")?.pid;
          if (pid !== undefined) addWin(pid, basename(finder[1] as string));
          return answer(argv, "");
        }
        // Tabs into a suite window and the close of the link's tab change no window.
        if (args.some((a) => a.startsWith("make new tab") || a.startsWith("close (every tab"))) return answer(argv, "");
        if (args.includes("set w to make new window")) {
          state.onOpen(argv);
          return answer(argv, "");
        }
        const bundle = /application id "([^"]+)"/.exec(script)?.[1] as string;
        if (script.endsWith("set titles to title of every window") && args.includes("set text item delimiters to linefeed")) {
          const pids = new Set(procs.filter((p) => p.bundle === bundle).map((p) => p.pid));
          return answer(argv, `${wins.filter((w) => pids.has(w.pid)).map((w) => w.title).join("\n")}\n`);
        }
        if (script.endsWith("to quit")) {
          const reaction = state.onQuit(bundle);
          if (reaction === "automation") return answer(argv, "", 1, "execution error: Not authorized to send Apple events to X. (-1743)");
          const ps = procs.filter((p) => p.bundle === bundle);
          if (reaction === "quit") for (const p of ps) remove(p.pid);
          if (reaction === "dialog") for (const w of wins.filter((x) => ps.some((p) => p.pid === x.pid))) w.sheet = true;
          return answer(argv, "");
        }
      }
      if (program === "kill" && args[0] === "-TERM") {
        remove(Number(args[1]));
        return answer(argv, "");
      }
      throw new Error(`the fake desk does not answer ${argv.join(" ")}`);
    },
    start() {
      throw new Error("the app driver starts no child");
    },
  };

  const bundleOf = (pid: number) => procs.find((p) => p.pid === pid)?.bundle ?? null;
  const kh: AppsKh = {
    async appList(): Promise<KhApp[]> {
      return procs.filter((p) => p.bundle !== null).map((p) => ({ pid: p.pid, bundle: p.bundle, name: rowOfBundle(p.bundle as string)?.name ?? null, activationPolicy: "regular" }));
    },
    async windows(w: { pid?: number; titles?: boolean } = {}): Promise<KhWindow[]> {
      landClosing();
      return wins
        .filter((x) => w.pid === undefined || x.pid === w.pid)
        .map((x) => ({
          id: x.id, pid: x.pid, bundle: bundleOf(x.pid), layer: x.layer, onscreen: x.onscreen ?? true, alpha: 1, frame: { x: 0, y: 0, w: 100, h: 100 },
          ...(w.titles === true ? { title: x.title } : {}),
        }));
    },
    async close(id: number) {
      order.push(`kh close ${id}`);
      closed.push(id);
      const w = wins.find((x) => x.id === id);
      if (w === undefined) return;
      const lag = state.closeLagMs.get(id);
      if (state.closeBlocks.has(id)) w.sheet = true;
      else if (state.closeOrdersOut.has(id)) w.onscreen = false;
      else if (state.closeDropsAx.has(id)) Object.assign(w, { onscreen: false, ax: false });
      else if (lag !== undefined) closing.push({ id, at: clock.now() + lag });
      else wins.splice(wins.indexOf(w), 1);
    },
    async appActivate(pid: number) {
      order.push(`kh activate ${pid}`);
      activated.push(pid);
      return { ok: true, frontmost: { pid, bundle: bundleOf(pid) } };
    },
    async appUnsaved(pid: number) {
      order.push(`kh unsaved ${pid}`);
      if (state.exitAtUnsaved.has(pid)) {
        remove(pid);
        throw new KhFailed(`kh app unsaved --pid ${pid} failed: not found`, null);
      }
      const windows: KhUnsavedWindow[] = wins
        .filter((w) => w.pid === pid && w.ax !== false)
        .map((w) => ({
          id: w.id, subrole: w.subrole ?? "AXStandardWindow", sheet: w.sheet === true, dialog: w.dialog === true,
          edited: w.edited ?? null, editedAttr: w.edited === undefined ? null : "AXDocumentEdited",
        }));
      for (const id of state.goneAtUnsaved) {
        const i = wins.findIndex((w) => w.id === id);
        if (i !== -1) wins.splice(i, 1);
      }
      return { pid, windows };
    },
  };

  const tmpRoot = mkdtempSync(join(tmpdir(), "apps-"));
  const registry = createRegistry({
    proc,
    kh,
    clock,
    runId: "r1",
    tmpRoot,
    persist: async (entries) => {
      order.push(`persist ${entries.at(-1)?.kind}`);
      persisted.push(entries);
    },
  });
  const apps = createApps({ proc, kh, registry, clock, windowApp: "/w/e2e/.build/KokoE2EWindow.app", which: () => (o.codeOnPath === true ? "/usr/local/bin/code" : null) });
  return { ...state, state, proc, kh, registry, apps, tmpRoot, start: () => registry.start() };
}

async function thrown(p: Promise<unknown>): Promise<Error> {
  try {
    await p;
  } catch (e) {
    return e as Error;
  }
  throw new Error("did not throw");
}

const sent = (order: string[], needle: string) => order.filter((l) => l.includes(needle));

describe("drivers/apps", () => {
  test("a new window is the one new window of that pid with the expected title, and zero or two candidates fail the step and close nothing", async () => {
    const h = desk();
    await h.start();
    const launched = await h.apps.launch("chrome", "c0");
    h.addWin(launched.app.pid, "Some other page");
    const w = await h.apps.newWindow("chrome", "c1");
    expect(w).toMatchObject({ app: "chrome", pid: launched.app.pid, lstart: launched.app.lstart, title: "koko-e2e-c1", cameWithLaunch: false });
    expect(h.registry.entries().filter((e) => e.kind === "window").map((e) => (e as { cg: number }).cg)).toContain(w.cg);

    // Zero: the open did nothing.
    h.state.onOpen = () => {};
    const zero = await thrown(h.apps.newWindow("chrome", "c2"));
    expect(zero).toBeInstanceOf(AppStepFailed);
    expect(zero.message).toContain("0 new Google Chrome windows");
    // Two: both carry the title, so the suite does not guess.
    h.state.onOpen = () => {
      h.addWin(launched.app.pid, "koko-e2e-c3");
      h.addWin(launched.app.pid, "koko-e2e-c3 - Google Chrome");
    };
    const two = await thrown(h.apps.newWindow("chrome", "c3"));
    expect(two.message).toContain("2 new Google Chrome windows");
    // Two, the second a poll later: the candidate set must settle before the one-window rule applies.
    let polls = 0;
    const windows = h.kh.windows;
    h.state.onOpen = () => {
      polls = 0;
      h.addWin(launched.app.pid, "koko-e2e-c5");
    };
    h.kh.windows = async (o) => {
      if (o?.titles === true && ++polls === 2) h.addWin(launched.app.pid, "koko-e2e-c5 (restored)");
      return windows(o);
    };
    const late = await thrown(h.apps.newWindow("chrome", "c5"));
    h.kh.windows = windows;
    expect(late.message).toContain("2 new Google Chrome windows");
    expect(h.closed).toEqual([]);
    expect(sent(h.order, "to quit")).toEqual([]);
    expect(sent(h.order, "kill")).toEqual([]);
    // Nothing of the failed steps was registered.
    expect(h.registry.entries().filter((e) => e.kind === "window")).toHaveLength(2);
  });

  test("windows that came with a launch are recorded as such and closed only by quitting the app the suite launched", async () => {
    const h = desk();
    await h.start();
    // The iTerm lesson: a launch restores an old window beside the new one.
    h.state.onOpen = (argv) => {
      const p = h.spawnProc("net.kovidgoyal.kitty", argv.slice(argv.indexOf("--args") + 1).join(" "), "kitty");
      h.addWin(p.pid, "koko-e2e-k1");
      h.addWin(p.pid, "restored old tab");
    };
    const { app, windows } = await h.apps.launch("kitty", "k1");
    expect(windows.map((w) => [w.title, w.cameWithLaunch])).toEqual([
      ["koko-e2e-k1", true],
      ["restored old tab", true],
    ]);
    for (const w of windows) expect(await thrown(h.apps.closeWindow(w))).toBeInstanceOf(AppRefused);
    expect(h.closed).toEqual([]);
    expect(await h.apps.quitOwned(app)).toBe("quit");
    expect(h.wins).toEqual([]);
    expect(sent(h.order, "kh close")).toEqual([]);
  });

  test("a second open of the same VS Code folder can yield zero new candidates while the original window remains registered", async () => {
    const h = desk({ codeOnPath: true });
    await h.start();
    const first = await h.apps.newWindow("vscode", "koko-e2e-dev");
    const entries = h.registry.entries();
    h.state.onOpen = () => {}; // VS Code brings the already-open folder forward, keeping its existing window.
    const retry = await thrown(h.apps.newWindow("vscode", "koko-e2e-dev"));
    expect(retry.message).toContain("0 new Visual Studio Code windows");
    expect(h.wins.filter(w => w.pid === first.pid).map(w => w.id)).toEqual([first.cg]);
    expect(h.registry.entries()).toEqual(entries);
    expect(h.closed).toEqual([]);
    expect(h.order.filter(cmd => cmd.startsWith("code -n "))).toEqual(Array(2).fill(`code -n ${join(h.tmpRoot, "koko-e2e-r1", "vscode-koko-e2e-dev")}`));

    h.state.onOpen = () => { h.addWin(first.pid, "vscode-koko-e2e-dev — Visual Studio Code"); };
    const fresh = await h.apps.newWindow("vscode", "koko-e2e-dev");
    expect(fresh.cg).not.toBe(first.cg);
    expect(fresh.pid).toBe(first.pid);
    expect(h.closed).toEqual([]);
  });

  test("project matching preserves the exact folder name across editor title decorations", async () => {
    const h = desk({ codeOnPath: true });
    await h.start();
    const name = "Dev [notes]+";
    const w = await h.apps.newWindow("vscode", name);
    const open = h.wins.find(win => win.id === w.cg)!;
    const folder = `vscode-${name}`;
    for (const title of [
      folder, `${folder} — Visual Studio Code`, `file.ts — ${folder} — Visual Studio Code`,
      `Welcome — ${folder}`, `file.ts — ${folder}`,
    ]) {
      open.title = title;
      expect((await h.apps.ensureVSCodeProject(name)).cg).toBe(w.cg);
    }
    for (const title of [
      `${folder} copy — Visual Studio Code`, `Copy ${folder} — Visual Studio Code`, `${folder}.bak — Visual Studio Code`,
      `${folder}2 — Visual Studio Code`, `${folder} — other-project — Visual Studio Code`, `file.ts — ${folder} — other editor`,
      `file.ts — other-project — ${folder} — Visual Studio Code`, `${folder} `,
      `${folder} — other-project`, `file.ts — other-project — ${folder}`, ` — ${folder}`, `Welcome — ${folder}2`,
    ]) {
      open.title = title;
      expect(await thrown(h.apps.ensureVSCodeProject(name))).toBeInstanceOf(AppRefused);
    }
    expect(sent(h.order, "code -n ")).toHaveLength(1);
  });

  test("a new VS Code window titled without the app name, as VS Code 1.148 titles its Welcome tab, is the project window", async () => {
    const h = desk({ codeOnPath: true });
    await h.start();
    h.state.onOpen = () => {
      const code = h.spawnProc(catalog.vscode.bundleId);
      h.addWin(code.pid, "Welcome — vscode-koko-e2e-dev");
    };
    const w = await h.apps.newWindow("vscode", "koko-e2e-dev");
    expect(h.wins.find(win => win.id === w.cg)?.title).toBe("Welcome — vscode-koko-e2e-dev");
    expect(h.closed).toEqual([]);
  });

  test("an initial VS Code acquisition refuses a new window whose editor filename only resembles the requested project", async () => {
    const h = desk({ codeOnPath: true });
    await h.start();
    h.state.onOpen = () => {
      const owner = h.spawnProc(catalog.vscode.bundleId);
      h.addWin(owner.pid, "vscode-koko-e2e-dev — My Project — Visual Studio Code");
    };
    expect((await thrown(h.apps.newWindow("vscode", "koko-e2e-dev"))).message).toContain("0 new Visual Studio Code windows");
    expect(h.registry.entries().filter(e => e.kind === "window")).toEqual([]);
    expect(h.closed).toEqual([]);
  });

  test("a fresh scenario rebuild acquires the registered VS Code project after a failed first step", async () => {
    const h = desk({ codeOnPath: true });
    await h.start();
    const window = await h.apps.newWindow("vscode", "koko-e2e-dev");
    const entries = h.registry.entries();
    // The earlier focus failed. Its registered process and project window survive the scenario reset.
    const state = stateFile("fresh");
    const ws = state.workspaces[0]!;
    const modelWindow = {
      ...ws.windows[0]!, key: 777, app: catalog.vscode.name, bundleId: catalog.vscode.bundleId,
      windowID: window.cg, pid: window.pid, title: window.title, placement: "free" as const, zone: null,
    };
    ws.windows.push(modelWindow);
    const run = new FakeRun(state);
    const t = run.t();
    t.ports.apps = {
      ...run.apps,
      ensureVSCodeProject: name => h.apps.ensureVSCodeProject(name),
      newWindow: (app, name, o) => app === "vscode" ? h.apps.newWindow(app, name, o) : run.apps.newWindow(app, name, o),
    };
    h.state.onOpen = () => {}; // Opening the same folder again would keep the same CG ID.
    await morning.build(t);
    expect((await morning.holds(t)).status).toBe("PASS");
    expect(run.mutations()).toContain("send 3 --window 777");
    expect(run.mutations()).toContain("zone 2 --window 777 --seat");
    const rebound = run.windows().find(w => w.windowID === window.cg)!;
    rebound.pid += 1;
    await expect(openTracked(t, "morning", "vscode", "koko-e2e-dev")).rejects.toThrow("no longer matches the registered process");
    expect(h.order.filter(cmd => cmd.startsWith("code -n "))).toHaveLength(1);
    expect(h.registry.entries()).toEqual(entries);
    expect(h.closed).toEqual([]);
  });

  test("a rebuild refuses stale, ambiguous and differently owned VS Code bindings before opening or closing another window", async () => {
    const name = "koko-e2e-dev";
    for (const fault of ["recycled process", "replacement window", "renamed project", "wrong bundle", "another matching window", "wrong role", "previous run", "owner window"] as const) {
      const h = desk({ codeOnPath: true, ...(fault === "owner window" ? { owner: ["vscode"], ownerWindows: { vscode: [{ title: `vscode-${name}` }] } } : {}) });
      await h.start();
      let apps = h.apps;
      if (fault !== "owner window") {
        const first = await h.apps.newWindow("vscode", fault === "wrong role" ? name + "2" : name);
        const current = h.wins.find(w => w.id === first.cg)!;
        const holder = h.procs.find(p => p.pid === first.pid)!;
        if (fault === "recycled process") holder.lstart = lstartAt(runStart + 60_000);
        if (fault === "replacement window") current.id += 77;
        if (fault === "renamed project") current.title = `vscode-${name}2 — Visual Studio Code`;
        if (fault === "wrong bundle") holder.bundle = "com.example.owner";
        if (fault === "another matching window") h.addWin(holder.pid, current.title);
        if (fault === "wrong role") current.title = `vscode-${name}`;
        if (fault === "previous run") {
          const registry = createRegistry({ proc: h.proc, kh: h.kh, clock: h.clock, runId: "r2", persist: async () => {} });
          await registry.start();
          apps = createApps({ proc: h.proc, kh: h.kh, clock: h.clock, registry });
        }
      }
      const before = h.registry.entries();
      const opens = sent(h.order, "code -n ").length;
      expect(await thrown(apps.ensureVSCodeProject(name))).toBeInstanceOf(AppRefused);
      expect(h.registry.entries()).toEqual(before);
      expect(sent(h.order, "code -n ")).toHaveLength(opens);
      expect(h.closed).toEqual([]);
    }
  });

  test("a second project candidate arriving during process verification refuses reuse", async () => {
    const h = desk({ codeOnPath: true });
    await h.start();
    const window = await h.apps.newWindow("vscode", "dev");
    const stillSame = h.registry.stillSame;
    h.registry.stillSame = async owner => {
      h.addWin(owner.pid, window.title);
      return stillSame(owner);
    };
    expect(await thrown(h.apps.ensureVSCodeProject("dev"))).toBeInstanceOf(AppRefused);
    expect(h.closed).toEqual([]);
    expect(sent(h.order, "code -n ")).toHaveLength(1);
  });

  test("a recycled VS Code PID cannot receive an open for a different suite project", async () => {
    const h = desk({ codeOnPath: true });
    await h.start();
    const first = await h.apps.newWindow("vscode", "dev");
    h.procs.find(p => p.pid === first.pid)!.lstart = lstartAt(runStart + 60_000);
    const call = await thrown(h.apps.ensureVSCodeProject("other"));
    expect(call).toBeInstanceOf(AppRefused);
    expect(sent(h.order, "code -n ")).toHaveLength(1);
  });

  test("a window the suite opened is closed by its CG id while pid and lstart still match, and a sheet blocks the close", async () => {
    const h = desk({ owner: ["finder"] });
    await h.start();
    const w = await h.apps.newWindow("finder", "f1");
    expect(w.title).toBe("finder-f1");
    expect(await h.apps.closeWindow(w)).toBe("closed");
    expect(await h.apps.closeWindow(w)).toBe("already gone");
    const w2 = await h.apps.newWindow("finder", "f2");
    h.state.closeBlocks.add(w2.cg);
    expect(await h.apps.closeWindow(w2)).toBe("blocked");
    // A Finder the owner relaunched has the window's pid no more: never touched.
    const w3 = await h.apps.newWindow("finder", "f3");
    const finder = h.procs.find((p) => p.bundle === "com.apple.finder") as FProc;
    finder.lstart = lstartAt(runStart + 999_000);
    const before = h.closed.length;
    expect(await h.apps.closeWindow(w3)).toBe("already gone");
    expect(h.closed).toHaveLength(before);
  });

  test("an owner app is quit only after its check says clean, and the relaunch entry is on disk before the quit is sent", async () => {
    const h = desk({ owner: ["whatsapp"] });
    await h.start();
    const pid = h.procs[0]?.pid as number;
    expect(await h.apps.ensureNotRunning("whatsapp")).toEqual({ quit: true });
    const check = h.order.indexOf(`kh unsaved ${pid}`);
    const persist = h.order.indexOf("persist relaunch");
    const quit = h.order.findIndex((l) => l.includes('tell application id "net.whatsapp.WhatsApp" to quit'));
    expect(check).toBeGreaterThan(-1);
    expect(persist).toBeGreaterThan(check);
    expect(quit).toBeGreaterThan(persist);
    expect(h.persisted.at(-1)?.at(-1)).toEqual({ kind: "relaunch", app: "whatsapp", bundleId: "net.whatsapp.WhatsApp" });
    expect(await h.apps.ensureNotRunning("whatsapp")).toEqual({ quit: false, notRunning: true });

    expect(await h.apps.relaunch({ app: "whatsapp", bundleId: "net.whatsapp.WhatsApp" })).toEqual({ ok: true });
    expect(h.order).toContain("open -g -b net.whatsapp.WhatsApp");
  });

  test("a check that cannot tell, or a dirty one, makes the quit a CHECK and sends no quit", async () => {
    const h = desk({ owner: ["claude", "whatsapp", "vscode"], ownerWindows: { whatsapp: [{ edited: true }] } });
    await h.start();
    expect(await h.apps.ensureNotRunning("claude")).toEqual({ check: "left Claude running: may be answering or running a task" });
    expect(await h.apps.ensureNotRunning("whatsapp")).toEqual({ check: "left WhatsApp running: a window has unsaved edits (AXDocumentEdited)" });
    const vscode = await h.apps.ensureNotRunning("vscode");
    expect("check" in vscode && vscode.check).toContain("windows the suite did not open");
    expect(sent(h.order, "to quit")).toEqual([]);
    expect(sent(h.order, "persist relaunch")).toEqual([]);

    // An Automation refusal is a CHECK too.
    const a = desk({ owner: ["whatsapp"] });
    await a.start();
    a.state.onQuit = () => "automation";
    expect(await a.apps.ensureNotRunning("whatsapp")).toEqual({ check: "Automation not granted for WhatsApp" });
  });

  test("a save dialog during the quit wait stops the step as a CHECK and nothing is pressed or killed", async () => {
    const h = desk({ owner: ["github-desktop"] });
    await h.start();
    h.state.onQuit = () => "dialog";
    expect(await h.apps.ensureNotRunning("github-desktop")).toEqual({ check: "save dialog appeared; left running" });
    expect(h.procs).toHaveLength(1);
    expect(sent(h.order, "kill")).toEqual([]);
    expect(h.closed).toEqual([]);
    expect(h.activated).toEqual([]);
    // An app that ignores the quit is left running, never force-killed.
    const i = desk({ owner: ["github-desktop"] });
    await i.start();
    i.state.onQuit = () => "ignore";
    const r = await i.apps.ensureNotRunning("github-desktop");
    expect("check" in r && r.check).toContain("did not quit");
    expect(sent(i.order, "kill")).toEqual([]);
  });

  test("herdr and t3 code are never quit, closed, activated or reopened, whatever the call", async () => {
    const h = desk({ owner: ["herdr", "t3"] });
    await h.start();
    for (const key of ["herdr", "t3"] as const) {
      const p = h.procs.find((x) => x.bundle === catalog[key].bundleId) as FProc;
      const w = h.wins.find((x) => x.pid === p.pid) as FWin;
      const a: OwnedApp = { app: key, pid: p.pid, lstart: p.lstart, launchedBySuite: true };
      const ow: OwnedWindow = { app: key, cg: w.id, pid: p.pid, lstart: p.lstart, title: "x", cameWithLaunch: false };
      for (const call of [
        () => h.apps.launch(key),
        () => h.apps.newWindow(key, "x"),
        () => h.apps.closeWindow(ow),
        () => h.apps.activate(key),
        () => h.apps.reopen(key),
        () => h.apps.quitOwned(a),
        () => h.apps.relaunch({ app: key, bundleId: catalog[key].bundleId }),
      ]) {
        expect(await thrown(call())).toBeInstanceOf(AppRefused);
      }
      expect(await h.apps.ensureNotRunning(key)).toEqual({ skipped: "never quit" });
    }
    for (const line of h.order.filter((l) => !l.startsWith("ps") && !l.startsWith("persist"))) {
      expect(line).not.toMatch(/dev\.herdr|com\.t3tools/);
    }
    expect(h.activated).toEqual([]);
    expect(h.closed).toEqual([]);
    expect(h.procs).toHaveLength(2);
  });

  test("activate returns 'activated Google Chrome (⌘Tab stand-in)' and reopen returns the Dock-click label", async () => {
    const h = desk();
    await h.start();
    const { app } = await h.apps.launch("chrome", "c1");
    expect(await h.apps.activate("chrome")).toBe("activated Google Chrome (⌘Tab stand-in)");
    expect(h.activated).toEqual([app.pid]);
    expect(await h.apps.reopen("chrome")).toBe("opened Google Chrome as a Dock click does (open -b)");
    expect(h.order).toContain("open -b com.google.Chrome");
    // Finder is never activated; an owner WhatsApp may be.
    expect(await thrown(h.apps.activate("finder"))).toBeInstanceOf(AppRefused);
  });

  test("a reopen after the suite quit its own instance registers the new process, so the teardown quits it", async () => {
    const h = desk();
    await h.start();
    const { app } = await h.apps.launch("claude", "c1");
    expect(await h.apps.quitOwned(app)).toBe("quit");
    expect(h.apps.owned()).toEqual([]);
    expect(await h.apps.reopen("claude")).toBe("opened Claude as a Dock click does (open -b)");
    const back = h.procs.find((p) => p.bundle === catalog.claude.bundleId) as FProc;
    expect(h.apps.owned().map((a) => [a.app, a.pid])).toEqual([["claude", back.pid]]);
    expect(h.registry.entries()).toContainEqual({ kind: "pid", pid: back.pid, lstart: back.lstart, name: "Claude", app: "claude" });
    expect(await h.apps.quitOwned(h.apps.owned()[0] as OwnedApp)).toBe("quit");
    expect(h.procs.filter((p) => p.bundle === catalog.claude.bundleId)).toEqual([]);
  });

  test("finder and iterm2 are never reopened or relaunched, since open -b would activate them", async () => {
    const h = desk({ owner: ["finder"] });
    await h.start();
    for (const key of ["finder", "iterm2"] as const) {
      expect(await thrown(h.apps.reopen(key))).toBeInstanceOf(AppRefused);
      expect(await thrown(h.apps.relaunch({ app: key, bundleId: catalog[key].bundleId }))).toBeInstanceOf(AppRefused);
    }
    expect(sent(h.order, "open")).toEqual([]);
  });

  test("a new window of an app the owner runs is refused before anything opens", async () => {
    const h = desk({ owner: ["vscode"] });
    await h.start();
    const winsBefore = h.wins.length;
    expect(await thrown(h.apps.newWindow("vscode", "v1"))).toBeInstanceOf(AppRefused);
    expect(sent(h.order, "open")).toEqual([]);
    expect(sent(h.order, "code")).toEqual([]);
    expect(h.wins).toHaveLength(winsBefore);
  });

  test("a Chrome window opened by the suite while Chrome runs comes from Chrome itself, without a throwaway profile", async () => {
    const h = desk({ owner: ["chrome"] });
    await h.start();
    const owner = h.procs[0] as FProc;
    const w = await h.apps.newWindow("chrome", "c1");
    expect(sent(h.order, "osascript")).toEqual([
      'osascript -e tell application id "com.google.Chrome" -e set w to make new window -e set URL of active tab of w to "data:text/html,<title>koko-e2e-c1</title>" -e end tell',
    ]);
    expect(sent(h.order, "open ")).toEqual([]);
    // The window is the suite's; the process stays the owner's and is never registered as the suite's.
    expect(w).toMatchObject({ app: "chrome", pid: owner.pid, lstart: owner.lstart, title: "koko-e2e-c1", cameWithLaunch: false });
    expect(h.registry.entries().filter((e) => e.kind === "pid")).toEqual([]);
    expect(h.registry.entries().filter((e) => e.kind === "window")).toEqual([{ kind: "window", cg: w.cg, pid: owner.pid, lstart: owner.lstart, app: "chrome", cameWithLaunch: false }]);
    expect(h.apps.owned()).toEqual([]);
    // AppleScript, a reopen and an activate go to the owner's Chrome.
    expect(await h.apps.chromeTitles()).toEqual(["Google Chrome", "koko-e2e-c1"]);
    expect(await h.apps.reopen("chrome")).toBe("opened Google Chrome as a Dock click does (open -b)");
    expect(await h.apps.activate("chrome")).toBe("activated Google Chrome (⌘Tab stand-in)");
    expect(h.activated).toEqual([owner.pid]);
    expect(await h.apps.closeWindow(w)).toBe("closed");
    expect(h.wins.map((x) => x.title)).toEqual(["Google Chrome"]);

    // With no Chrome running, the window starts Chrome in the owner's profile, and the process is the suite's.
    const n = desk();
    await n.start();
    const fresh = await n.apps.newWindow("chrome", "c2");
    expect(sent(n.order, "open ")).toEqual(["open -g -b com.google.Chrome --args --new-window data:text/html,<title>koko-e2e-c2</title>"]);
    for (const gone of ["--user-data-dir", "--no-first-run", "--no-default-browser-check", "chrome-profile", "-n "]) expect(n.order.join("\n")).not.toContain(gone);
    expect(n.apps.owned().map((a) => a.pid)).toEqual([fresh.pid]);
  });

  test("day-02's Chrome calls: data: tabs into the suite's window, a link in the run's folder opened as a click does, and the link's tab closed, each in the guard's shape", async () => {
    const h = desk({ owner: ["chrome"] });
    await h.start();
    await h.apps.chromeTabs("B", 24);
    const url = await h.apps.openLink();
    await h.apps.closeLink();
    const runTmp = await h.registry.runTmp();
    expect(url).toBe(`file://${join(runTmp, "koko-e2e-link.html")}`);
    expect(readFileSync(join(runTmp, "koko-e2e-link.html"), "utf8")).toContain("<title>koko-e2e-link</title>");
    const chrome = 'tell application id "com.google.Chrome"';
    const calls = received.slice(-3);
    expect(calls).toEqual([
      ["osascript", "-e", chrome, "-e", 'set w to first window whose title is "koko-e2e-B"', "-e", "repeat 24 times", "-e", 'make new tab at end of tabs of w with properties {URL:"data:text/html,<title>koko-e2e-B.tab</title>"}', "-e", "end repeat", "-e", "end tell"],
      ["open", "-b", "com.google.Chrome", url],
      ["osascript", "-e", chrome, "-e", "repeat with w in windows", "-e", 'close (every tab of w whose title is "koko-e2e-link")', "-e", "end repeat", "-e", "end tell"],
    ]);
    for (const argv of calls) expect(classify(argv, { backupHeld: true, runTmp })).toEqual({ allow: true });
    // No window opened or closed.
    expect(h.wins.map((w) => w.title)).toEqual(["Google Chrome"]);
  });

  test("launching Chrome while the owner's Chrome runs is refused before any recipe runs", async () => {
    const h = desk({ owner: ["chrome"] });
    await h.start();
    const sentBefore = h.order.length;
    expect(await thrown(h.apps.launch("chrome", "c0"))).toBeInstanceOf(AppRefused);
    expect(h.order.slice(sentBefore).filter((c) => c.startsWith("osascript") || c.startsWith("open "))).toEqual([]);
    expect(h.registry.entries().filter((e) => e.kind === "window")).toEqual([]);
  });

  test("the teardown closes only the Chrome windows the suite opened", async () => {
    const h = desk({ owner: ["chrome"], ownerWindows: { chrome: [{ title: "Inbox, 3 unread" }, { title: "Docs" }] } });
    await h.start();
    const owner = h.wins.map((w) => w.id);
    const c1 = await h.apps.newWindow("chrome", "c1");
    const c2 = await h.apps.newWindow("chrome", "c2");
    // The suite closed c2 itself; a kitty window of the suite's is no Chrome window.
    expect(await h.apps.closeWindow(c2)).toBe("closed");
    await h.apps.newWindow("kitty", "k1");
    const closedBefore = h.closed.length;

    for (const mode of ["teardown", "abort", "restore-cli"] as const) {
      const plan = restorePlan({ schema: 1, runId: "r1", createdAt: "", entries: h.registry.entries() }, { manifest: null }, mode);
      expect(plan.map((s) => s.kind).slice(0, 2)).toEqual(["release-input", "close-windows"]);
    }
    const step = restorePlan({ schema: 1, runId: "r1", createdAt: "", entries: h.registry.entries() }, { manifest: null }, "abort").find((s) => s.kind === "close-windows") as PlanStep;
    const sink: Sink = { leftovers: { ownerWindowsNotRehomed: [], appsNotRelaunched: [], settingsNotRestored: [], restoreMismatch: [], other: [] }, banners: [] };
    const execute = makeExecutor({ paths: {} as Paths, proc: h.proc, koko: {} as KokoLife, guard: { backupHeld: true }, sink, closeWindow: (w) => h.apps.closeWindow(w) });
    expect(await execute(step)).toEqual({ ok: true, line: "the suite's Chrome windows: 1 closed, 1 already gone" });
    expect(h.closed.slice(closedBefore)).toEqual([c1.cg]);
    for (const id of owner) expect(h.wins.some((w) => w.id === id)).toBe(true);
    expect(h.wins.some((w) => w.title === "koko-e2e-k1")).toBe(true);
    expect(sent(h.order, "to quit")).toEqual([]);

    // Windows a Chrome launch restored are never closed by the teardown, even when the suite started Chrome.
    const n = desk();
    await n.start();
    n.state.onOpen = (argv) => {
      const p = n.spawnProc("com.google.Chrome", "", "Google Chrome");
      n.addWin(p.pid, "koko-e2e-c0");
      n.addWin(p.pid, "restored owner session");
      void argv;
    };
    const launched = await n.apps.launch("chrome", "c0");
    expect(launched.windows.every((w) => w.cameWithLaunch)).toBe(true);
    expect(restorePlan({ schema: 1, runId: "r1", createdAt: "", entries: n.registry.entries() }, { manifest: null }, "teardown").map((s) => s.kind)).not.toContain("close-windows");
  });

  test("a Chrome window the suite opened gets 10 s to close and is named when it stays; other apps keep 3 s", async () => {
    // Live run 2, run 6: a suite Chrome window was still there 3 s after its close, and gone a few minutes later.
    const h = desk({ owner: ["chrome", "finder"] });
    await h.start();
    const slow = await h.apps.newWindow("chrome", "c1");
    h.state.closeLagMs.set(slow.cg, 5_000);
    expect(await h.apps.closeWindow(slow)).toBe("closed");

    const stuck = await h.apps.newWindow("chrome", "c2");
    h.state.closeLagMs.set(stuck.cg, Number.POSITIVE_INFINITY);
    const from = h.clock.now();
    expect((await thrown(h.apps.closeWindow(stuck))).message).toBe(`window ${stuck.cg} of Google Chrome did not close within 10 s; it is still on screen`);
    expect(h.clock.now() - from).toBeGreaterThanOrEqual(10_000);

    // Live run 2, runs 6 and 7: the logs cannot tell a window still open from one ordered out and still listed.
    const listed = await h.apps.newWindow("chrome", "c3");
    h.state.closeOrdersOut.add(listed.cg);
    expect((await thrown(h.apps.closeWindow(listed))).message).toBe(`window ${listed.cg} of Google Chrome did not close within 10 s; it is off screen but still among Google Chrome's AX windows (minimized or ordered out)`);

    // A window that goes between the last poll and the leftover line is not called on screen.
    const late = await h.apps.newWindow("chrome", "c4");
    h.state.closeLagMs.set(late.cg, Number.POSITIVE_INFINITY);
    h.state.goneAtUnsaved.add(late.cg);
    expect((await thrown(h.apps.closeWindow(late))).message).toBe(`window ${late.cg} of Google Chrome did not close within 10 s; it closed just after the cap`);

    const finder = await h.apps.newWindow("finder", "f1");
    h.state.closeLagMs.set(finder.cg, 5_000);
    expect((await thrown(h.apps.closeWindow(finder))).message).toBe(`window ${finder.cg} of Finder did not close within 3 s; it is still on screen`);
  });

  test("a Chrome window that is ordered out and gone from AX counts as closed while still in the CG list", async () => {
    // Live run 2, run 8: Chrome kept a closed window in the CG list, off screen, for minutes.
    const h = desk({ owner: ["chrome"] });
    await h.start();
    const w = await h.apps.newWindow("chrome", "c1");
    h.state.closeDropsAx.add(w.cg);
    const from = h.clock.now();
    expect(await h.apps.closeWindow(w)).toBe("closed");
    expect(h.clock.now() - from).toBeLessThan(1_000);
    expect(h.wins.some((x) => x.id === w.cg)).toBe(true);
    // The teardown's close of the same window sends no second `kh close`, which kh would answer "not found".
    expect(await h.apps.closeWindow(w)).toBe("already gone");
    expect(sent(h.order, `kh close ${w.cg}`)).toHaveLength(1);
  });

  test("a minimized window (off screen, still in AX) does not count as closed", async () => {
    const h = desk({ owner: ["chrome"] });
    await h.start();
    const w = await h.apps.newWindow("chrome", "c1");
    (h.wins.find((x) => x.id === w.cg) as FWin).onscreen = false;
    h.state.closeLagMs.set(w.cg, Number.POSITIVE_INFINITY);
    expect((await thrown(h.apps.closeWindow(w))).message).toBe(`window ${w.cg} of Google Chrome did not close within 10 s; it is off screen but still among Google Chrome's AX windows (minimized or ordered out)`);
    expect(sent(h.order, `kh close ${w.cg}`)).toHaveLength(1);
  });

  test("a VS Code opened with `code -n` in a step that then fails is quit by the teardown, and Leftovers names it if the quit fails", async () => {
    /** Live run 2's day-01 step 5: `code -n` opens the window, then the step fails before it quits anything. */
    async function failedStep(h: ReturnType<typeof desk>): Promise<FProc> {
      await h.start();
      const step = async () => {
        await h.apps.newWindow("vscode", "koko-e2e-dev");
        throw new Error("focus did not move to the AW after focusing window 430145");
      };
      expect((await thrown(step())).message).toContain("focus did not move");
      return h.procs.find((p) => p.bundle === "com.microsoft.VSCode") as FProc;
    }
    const doc = (h: ReturnType<typeof desk>) => ({ schema: 1 as const, runId: "r1", createdAt: "", entries: h.registry.entries() });
    const sinkOf = (): Sink => ({ leftovers: { ownerWindowsNotRehomed: [], appsNotRelaunched: [], settingsNotRestored: [], restoreMismatch: [], other: [] }, banners: [] });
    const executorOf = (h: ReturnType<typeof desk>, sink: Sink) =>
      makeExecutor({ paths: {} as Paths, proc: h.proc, koko: {} as KokoLife, guard: { backupHeld: true }, sink, quitApp: (a) => h.apps.quitOwned(a) });

    const h = desk({ codeOnPath: true });
    const code = await failedStep(h);
    expect(h.order).toContain(`code -n ${join(h.tmpRoot, "koko-e2e-r1", "vscode-koko-e2e-dev")}`);
    // The pid on disk is the process that owns the new window, not the launcher's.
    const win = h.wins.find((w) => w.title.includes("vscode-koko-e2e-dev")) as FWin;
    expect(win.pid).toBe(code.pid);
    expect(h.registry.entries().filter((e) => e.kind === "pid")).toEqual([{ kind: "pid", pid: code.pid, lstart: code.lstart, name: "Visual Studio Code", app: "vscode" }]);
    // Every path quits it, and before the run's temp folder, which it has open, goes to the Trash.
    for (const mode of ["teardown", "abort", "restore-cli"] as const) {
      expect(restorePlan(doc(h), { manifest: null }, mode).map((s) => s.kind)).toEqual(["release-input", "quit-apps", "run-temp", "retire"]);
    }
    const step = restorePlan(doc(h), { manifest: null }, "teardown").find((s) => s.kind === "quit-apps") as PlanStep;
    expect(step.text).toBe("quit the 1 apps the suite launched");
    const sink = sinkOf();
    expect(await executorOf(h, sink)(step)).toEqual({ ok: true, line: "the apps the suite launched: 1 quit, 0 already gone" });
    expect(h.order).toContain('osascript -e tell application id "com.microsoft.VSCode" to quit');
    expect(h.procs.some((p) => p.pid === code.pid)).toBe(false);
    expect(sink.leftovers.other).toEqual([]);
    // A second replay finds it gone and sends nothing.
    const quits = sent(h.order, "to quit").length;
    expect(await executorOf(h, sinkOf())(step)).toEqual({ ok: true, line: "the apps the suite launched: 0 quit, 1 already gone" });
    expect(sent(h.order, "to quit")).toHaveLength(quits);

    // A VS Code that does not quit is named in Leftovers, and nothing kills it.
    const s = desk({ codeOnPath: true });
    s.state.onQuit = () => "ignore";
    const stuck = await failedStep(s);
    const stuckStep = restorePlan(doc(s), { manifest: null }, "abort").find((x) => x.kind === "quit-apps") as PlanStep;
    const left = sinkOf();
    expect(await executorOf(s, left)(stuckStep)).toEqual({ ok: false, line: "the apps the suite launched: 0 quit, 0 already gone, 1 still running" });
    expect(left.leftovers.other).toEqual([`Visual Studio Code (pid ${stuck.pid}) still runs: Visual Studio Code pid ${stuck.pid} did not exit within 10 s`]);
    expect(sent(s.order, "kill")).toEqual([]);
  });

  test("without `code` on the PATH each VS Code window is its own instance, and each suite instance is quit by its pid; one the suite did not start stops the quit", async () => {
    const h = desk();
    await h.start();
    await h.apps.newWindow("vscode", "a");
    await h.apps.newWindow("vscode", "b");
    const [first, second] = h.apps.owned() as [OwnedApp, OwnedApp];
    expect(first.pid).not.toBe(second.pid);
    expect(await h.apps.quitOwned(first)).toBe("quit");
    expect(await h.apps.quitOwned(second)).toBe("quit");
    expect(sent(h.order, "kill -TERM")).toEqual([`kill -TERM ${first.pid}`]);
    expect(sent(h.order, 'tell application id "com.microsoft.VSCode" to quit')).toHaveLength(1);
    expect(h.procs.some((p) => p.bundle === "com.microsoft.VSCode")).toBe(false);

    const o = desk();
    await o.start();
    await o.apps.newWindow("vscode", "a");
    const [suite] = o.apps.owned() as [OwnedApp];
    o.spawnProc("com.microsoft.VSCode", "", "Visual Studio Code");
    expect((await thrown(o.apps.quitOwned(suite))).message).toBe("another Visual Studio Code runs beside the suite's; no quit is sent");
    expect(sent(o.order, "kill")).toEqual([]);
    expect(sent(o.order, "to quit")).toEqual([]);
  });

  test("Chrome is quit by Apple Event in a reopen test and relaunched by the teardown when it ran at the start", async () => {
    const h = desk({ owner: ["chrome"], ownerWindows: { chrome: [{}, {}, {}] } });
    await h.start();
    expect(await h.apps.ensureNotRunning("chrome")).toEqual({ quit: true });
    const persist = h.order.indexOf("persist relaunch");
    const quit = h.order.indexOf('osascript -e tell application id "com.google.Chrome" to quit');
    expect(persist).toBeGreaterThan(-1);
    expect(quit).toBeGreaterThan(persist);
    expect(sent(h.order, "kill")).toEqual([]);
    expect(h.registry.entries()).toContainEqual({ kind: "relaunch", app: "chrome", bundleId: "com.google.Chrome" });
    // The reopen of the test is a bare open -b.
    expect(await h.apps.reopen("chrome")).toBe("opened Google Chrome as a Dock click does (open -b)");
    h.remove((h.procs.find((p) => p.bundle === "com.google.Chrome") as FProc).pid);

    const plan = restorePlan({ schema: 1, runId: "r1", createdAt: "", entries: h.registry.entries() }, { manifest: null }, "abort");
    expect(plan.filter((s) => s.kind === "relaunch-app").map((s) => s.text)).toEqual(["relaunch Google Chrome and wait for its first window"]);
    expect(await h.apps.relaunch({ app: "chrome", bundleId: "com.google.Chrome" })).toEqual({ ok: true });
    expect(h.order).toContain("open -g -b com.google.Chrome");

    // A sheet or dialog in the owner's Chrome makes the quit a CHECK.
    const d = desk({ owner: ["chrome"], ownerWindows: { chrome: [{}, { sheet: true }] } });
    await d.start();
    expect(await d.apps.ensureNotRunning("chrome")).toEqual({ check: "left Google Chrome running: a sheet or dialog is open" });
    expect(sent(d.order, "to quit")).toEqual([]);
  });

  test("preflightInfo lists the running owner apps whose quit steps will be skipped, each with its reason", async () => {
    const snap = [
      { bundleId: "dev.herdr.app", pid: 1, lstart: "x" },
      { bundleId: "com.apple.finder", pid: 2, lstart: "x" },
      { bundleId: "net.whatsapp.WhatsApp", pid: 3, lstart: "x" },
      { bundleId: "com.anthropic.claudefordesktop", pid: 4, lstart: "x" },
      { bundleId: "com.microsoft.VSCode", pid: 5, lstart: "x" },
      { bundleId: "com.example.unknown", pid: 6, lstart: "x" },
    ];
    const one: KhUnsavedWindow = { id: 9, subrole: "AXStandardWindow", sheet: false, dialog: false, edited: null, editedAttr: null };
    const inputs = new Map<number, CheckInput>([
      [3, { windows: [one], descendants: [], suiteWindows: new Set() }],
      [5, { windows: [], descendants: ["-zsh"], suiteWindows: new Set() }],
    ]);
    expect(preflightInfo(snap, inputs)).toEqual([
      { app: "herdr", name: "Herdr", pid: 1, reason: "never quit" },
      { app: "finder", name: "Finder", pid: 2, reason: "never quit" },
      { app: "claude", name: "Claude", pid: 4, reason: "may be answering or running a task" },
      { app: "vscode", name: "Visual Studio Code", pid: 5, reason: "a zsh runs in its terminal" },
    ]);

    // Through the driver, the inputs come from kh app unsaved and one ps.
    const h = desk({ owner: ["herdr", "whatsapp", "kitty"] });
    const s = await h.start();
    expect((await h.apps.preflightInfo(s)).map((l) => [l.app, l.reason])).toEqual([
      ["herdr", "never quit"],
      ["kitty", "shells and jobs"],
    ]);
  });

  test("a suite kitty is quit with kill -TERM on its registered pid, and never when its lstart changed", async () => {
    const h = desk();
    await h.start();
    const { app } = await h.apps.launch("kitty", "k1");
    expect(await h.apps.quitOwned(app)).toBe("quit");
    expect(h.order).toContain(`kill -TERM ${app.pid}`);

    const second = (await h.apps.launch("kitty", "k2")).app;
    // The pid now belongs to another process.
    const p = h.procs.find((x) => x.pid === second.pid) as FProc;
    p.lstart = lstartAt(runStart + 7_200_000);
    expect(await h.apps.quitOwned(second)).toBe("already gone");
    expect(sent(h.order, `kill -TERM ${second.pid}`)).toEqual([]);
    expect(h.procs).toHaveLength(1);
  });

  test("the throwaway window opens with its title and frame, as a new process the suite owns", async () => {
    const h = desk();
    await h.start();
    const w = await h.apps.newWindow("koko-e2e-window", "koko-e2e-sink", { frame: { x: -242, y: -1050, w: 400, h: 300 } });
    expect(h.order).toContain("open -n -g /w/e2e/.build/KokoE2EWindow.app --args --title koko-e2e-sink --frame -242,-1050,400,300");
    expect(h.registry.entries().map((e) => e.kind)).toEqual(["tmpdir", "pid", "window"]);
    expect(await h.apps.closeWindow(w)).toBe("closed");
  });

  test("a window whose process exits between the CG read and the AX read of the close wait counts as closed", async () => {
    // KokoE2EWindow quits with its last window, so the hotkey sink's pid can be gone by the AX read.
    const h = desk();
    await h.start();
    const w = await h.apps.newWindow("koko-e2e-window", "koko-e2e-sink");
    h.state.closeOrdersOut.add(w.cg);
    h.state.exitAtUnsaved.add(w.pid);
    expect(await h.apps.closeWindow(w)).toBe("closed");
    expect(sent(h.order, `kh unsaved ${w.pid}`)).toHaveLength(1);
  });

  test("no driver source names an app by name, kills by name or runs agent-desktop headed", () => {
    const drivers = sources().filter((f) => f.path.startsWith("src/drivers/") && !f.path.endsWith(".test.ts"));
    expect(drivers.length).toBeGreaterThan(5);
    for (const f of drivers) {
      for (const needle of ["open -a", '"-a"', "pkill", "killall", "--headed", 'tell application "']) {
        expect(`${f.path}: ${f.text.includes(needle) ? needle : ""}`).toBe(`${f.path}: `);
      }
    }
  });

  test("bun test never spawns open, osascript, agent-desktop or kill for real", () => {
    // Every argv above went to this file's fake Proc, which spawns nothing; it saw each kind.
    for (const program of ["open", "osascript", "kill", "ps"]) expect(received.some((a) => a[0] === program)).toBe(true);
    // No driver test makes a real Proc but kh.test.ts, whose one real call is kh selftest.
    for (const f of sources().filter((x) => x.path.startsWith("src/drivers/") && x.path.endsWith(".test.ts"))) {
      const reals = f.text.match(/\bmakeProc\(/g)?.length ?? 0;
      expect(`${f.path}: ${reals}`).toBe(`${f.path}: ${f.path === "src/drivers/kh.test.ts" ? 1 : 0}`);
    }
  });
});

test("cleanup rejects a forged owner process and a launch-restored window labelled suite-created by the caller", async () => {
  const h = desk({ owner: ["chrome"] });
  await h.start();
  const w = await h.apps.newWindow("chrome", "proof");
  const owner = { app: w.app, pid: w.pid, lstart: w.lstart, launchedBySuite: true as const };
  const restored = await h.registry.registerWindow(owner, w.cg + 1, "from launch", true);
  expect(await thrown(h.apps.quitOwned(owner))).toBeInstanceOf(AppRefused);
  expect(await thrown(h.apps.closeWindow({ ...restored, cameWithLaunch: false }))).toBeInstanceOf(AppRefused);
  expect(h.closed).toEqual([]);
  expect(sent(h.order, "to quit")).toEqual([]);
  expect(await h.apps.closeWindow(w)).toBe("closed");
});
