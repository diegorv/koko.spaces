import { describe, expect, test } from "bun:test";
import { FakeClock } from "../core/clock";
import type { AxNode, ProbeContext } from "./kit";
import { parseMessage, type LogLine } from "../oracles/events";
import { doesNotFitOnOwnerWindow, hudAnswer, watch } from "./probes/p05-hud-text-by-ax";
import { p06, statusItems } from "./probes/p06-status-item-per-display";
import { p11 } from "./probes/p11-chrome-new-window-in-owners-chrome";
import { AppRefused, AppStepFailed } from "../drivers/apps";
import { KhRefused } from "../drivers/kh";
import { dividerDrag, p14 } from "./probes/p14-drag-pacing-near-divider";
import type { KhDragPlan, KhGrabKind, KhRect } from "../drivers/kh-types";
import { catalog, type AppKey } from "../drivers/app-catalog";
import type { OwnedApp, OwnedWindow } from "../drivers/registry";
import { displayAt, mainWindow } from "./kit";
import { p01 } from "./probes/p01-carbon-hotkeys-from-flags-only-events";
import { p07 } from "./probes/p07-grab-points-per-app";
import { p09 } from "./probes/p09-minimum-widths";
import { p10 } from "./probes/p10-where-apps-reopen";

// The shape `agent-desktop snapshot --app koko.spaces --surface menu-bar-extras -i --include-bounds` returned on
// the owner's Mac (live run 1, 2026-11-24): the item under a root menu, and every menu row with bounds too.
const menuBarExtras = (): AxNode => ({
  role: "menu",
  bounds: { x: 683, y: -1077, width: 64, height: 24 },
  children: [
    {
      role: "menuitem",
      name: "koko.spaces, 1 | 2",
      ref_id: "@s:e1",
      bounds: { x: 683, y: -1077, width: 64, height: 24 },
      children: [
        {
          role: "menu",
          name: "koko.spaces",
          bounds: { x: 0, y: 956, width: 0, height: 0 },
          children: [
            { role: "menuitem", name: "Workspace 1 · 0 windows", ref_id: "@s:e2", bounds: { x: 683, y: -1053, width: 220, height: 22 } },
            { role: "menuitem", name: "Rename “Workspace 1”…", ref_id: "@s:e9", bounds: { x: 683, y: -900, width: 220, height: 22 } },
          ],
        },
      ],
    },
  ],
});

const displays = [
  { cgId: 1, uuid: "MB", main: true, name: "Built-in Retina Display", frame: { x: 0, y: 0, w: 1470, h: 956 }, visible: { x: 0, y: 33, w: 1470, h: 923 } },
  { cgId: 2, uuid: "AW", main: false, name: "AW2724HF", frame: { x: -242, y: -1080, w: 1920, h: 1080 }, visible: { x: -242, y: -1055, w: 1920, h: 1055 } },
];

/**
 * A P06 context whose agent-desktop returns `bar` for the menu-bar-extras snapshot and `menu` for the menu
 * the press opened; every agent-desktop call and button press lands in `calls`.
 */
function p06Ctx(bar: AxNode, menu: AxNode, clickFails = false) {
  const calls: string[] = [];
  const proc = {
    run: async (argv: string[]) => {
      calls.push(argv.slice(0, 3).join(" "));
      if (clickFails && argv[1] === "click") throw new Error("agent-desktop click failed");
      const data = argv[1] !== "snapshot" ? {} : { tree: argv.includes("menu-bar-extras") ? bar : menu };
      return { argv, exit: 0, stdout: JSON.stringify({ ok: true, data }), stderr: "", timedOut: false, signal: null };
    },
  };
  const kh = {
    displays: async () => displays,
    controls: async () => [{ title: "Rename workspace", frame: null, fields: [{ value: "Workspace 1", selected: "", focused: true }], buttons: ["Rename", "Cancel"] }],
    pressButton: async (_pid: number, title: string, button: string) => void calls.push(`press ${title} ${button}`),
  };
  const koko = { ping: async () => ({ pid: 19491 }) };
  return { calls, ctx: { proc, kh, koko, clock: new FakeClock(0) } as unknown as ProbeContext };
}

type FakeWin = { id: number; pid: number; app: AppKey; title: string | null; frame: KhRect; from: number; until: number; strip?: boolean };

/**
 * The desk as probe run 1d (2026-11-25) left it for P07, P09 and P10. A launch reads the windows it sees at once
 * and registers them for 250 ms. A launched ChatGPT shows a titled 1920×30 strip at the AW's top-left, listed
 * before its window and alive as long as the app (P10 read it as ChatGPT's frame, which AX does not resize); its
 * window comes 100 ms in; an Electron app replaces its first window 200 ms in. So the id a launch read
 * is gone when a probe moves it. An app reopens its window where it last was; AX keeps ChatGPT at 480 pt and Chrome
 * at 500 pt. `owner` windows are there from the start, in apps the owner runs.
 */
function run1dDesk(o: { running: AppKey[]; owner?: { app: AppKey; frame: KhRect }[] }) {
  const clock = new FakeClock(0);
  const calls: string[] = [];
  const wins: FakeWin[] = [];
  const saved = new Map<AppKey, KhRect>();
  const minW: Partial<Record<AppKey, number>> = { chatgpt: 480, chrome: 500 };
  const running = new Map<number, AppKey>();
  const owned: OwnedApp[] = [];
  let nextId = 428_590;
  let nextPid = 30;
  const live = (w: FakeWin) => clock.now() >= w.from && clock.now() < w.until;
  const add = (app: AppKey, pid: number, title: string, frame: KhRect, from: number, until = Infinity) => {
    const w: FakeWin = { id: nextId++, pid, app, title, frame, from, until };
    wins.push(w);
    return w;
  };
  const startApps = o.running.map((app) => {
    const pid = nextPid++;
    running.set(pid, app);
    return { bundleId: catalog[app].bundleId, pid, lstart: "owner" };
  });
  const pidOf = (app: AppKey) => [...running].find(([, a]) => a === app)?.[0];
  for (const w of o.owner ?? []) add(w.app, pidOf(w.app) as number, catalog[w.app].name, w.frame, 0);
  const open = (app: AppKey, pid: number) => {
    const t = clock.now();
    const at = saved.get(app) ?? { x: 100, y: 100, w: 1200, h: 800 };
    const name = catalog[app].name;
    if (app === "chatgpt") {
      add(app, pid, name, { x: -242, y: -1080, w: 1920, h: 30 }, t).strip = true;
      add(app, pid, name, at, t + 100);
    } else if (catalog[app].tech === "electron") {
      add(app, pid, name, at, t, t + 200);
      add(app, pid, name, at, t + 200);
    } else add(app, pid, name, at, t);
  };
  const start = (app: AppKey): OwnedApp => {
    const a: OwnedApp = { app, pid: nextPid++, lstart: "suite", launchedBySuite: true };
    running.set(a.pid, app);
    owned.push(a);
    return a;
  };
  const find = (id: number, what: string) => {
    const w = wins.find((x) => x.id === id && live(x));
    if (w === undefined) throw new Error(`kh windows ${what} failed: not found`);
    return w;
  };
  const kh = {
    displays: async () => displays,
    appList: async () => [...running].map(([pid, app]) => ({ pid, bundle: catalog[app].bundleId, name: catalog[app].name, activationPolicy: "regular" })),
    windows: async (q: { pid?: number; titles?: boolean } = {}) =>
      wins
        .filter((w) => live(w) && (q.pid === undefined || w.pid === q.pid))
        .map((w) => ({ id: w.id, pid: w.pid, bundle: catalog[w.app].bundleId, layer: 0, onscreen: true, alpha: 1, frame: w.frame, ...(q.titles === true ? { title: w.title } : {}) })),
    frame: async (id: number) => ({ id, frame: find(id, `frame ${id}`).frame, minimized: false, axFound: true }),
    setFrame: async (id: number, r: { x: number; y: number; w?: number; h?: number }) => {
      const w = find(id, `set-frame ${id} ${r.x} ${r.y} ${r.w} ${r.h}`);
      if (w.strip === true) return w.frame;
      w.frame = { x: r.x, y: r.y, w: Math.max(r.w ?? w.frame.w, minW[w.app] ?? 0), h: r.h ?? w.frame.h };
      saved.set(w.app, w.frame);
      return w.frame;
    },
    // A hit test at a point on no display finds nothing.
    grab: async (id: number, kind: KhGrabKind, electron: boolean) => {
      const w = find(id, `grab ${id} --kind ${kind}${electron ? " --electron" : ""}`);
      const on = displayAt(displays, w.frame) !== undefined;
      return { point: on ? { x: w.frame.x + w.frame.w / 2, y: w.frame.y + 12 } : null, role: on ? "AXWindow" : null, subrole: null, tried: [], manualAccessibilitySet: electron };
    },
    drag: async (plan: KhDragPlan) => ({ ok: true, followed: true, timeline: [], droppedFrame: find(plan.window, "drag").frame, shiftPhases: [] }),
  };
  const end = (pid: number) => {
    for (const w of wins) if (w.pid === pid && live(w)) w.until = clock.now();
  };
  const apps = {
    launch: async (app: AppKey) => {
      calls.push(`launch ${app}`);
      const a = start(app);
      open(app, a.pid);
      const seen = wins.filter((w) => w.pid === a.pid && live(w));
      clock.advance(250);
      return { app: a, windows: seen.map((w) => ({ app, cg: w.id, pid: a.pid, lstart: a.lstart, title: w.title ?? "", cameWithLaunch: true })) };
    },
    newWindow: async (app: AppKey, name: string): Promise<OwnedWindow> => {
      calls.push(`newWindow ${app}`);
      const pid = pidOf(app) ?? start(app).pid;
      const w = add(app, pid, `koko-e2e-${name}`, { x: -182, y: -995, w: 900, h: 700 }, clock.now());
      return { app, cg: w.id, pid, lstart: "x", title: w.title ?? "", cameWithLaunch: false };
    },
    closeWindow: async (w: OwnedWindow) => {
      calls.push(`close ${w.app} ${w.cg}`);
      find(w.cg, "close").until = clock.now();
      return "closed";
    },
    quitOwned: async (a: OwnedApp) => {
      calls.push(`quit ${a.app}`);
      end(a.pid);
      running.delete(a.pid);
      return "quit";
    },
    reopen: async (app: AppKey) => {
      calls.push(`reopen ${app}`);
      const reopened = start(app);
      open(app, reopened.pid);
      return "reopened";
    },
    owned: () => owned.filter((a) => running.has(a.pid)),
  };
  // koko tracks a launched app's window 300 ms after the launch.
  const koko = { waitState: async () => (clock.advance(300), { ok: true, value: { workspaces: [] } }) };
  const ctx = { kh, apps, koko, clock, startApps, ownerMoves: [] as string[], shared: new Map(), answers: new Map() } as unknown as ProbeContext;
  return { ctx, calls };
}

const reopenableBut = (...launched: AppKey[]): AppKey[] =>
  (["github-desktop", "whatsapp", "kokobrain", "todoist", "kitty", "claude", "chatgpt", "chrome"] as AppKey[]).filter((a) => !launched.includes(a));

describe("probe bodies", () => {
  test("P06 presses the item the snapshot lists even off every display, and records its bounds and display as read", async () => {
    // Probe run 1c (2026-11-25): the one item read at x -4190, on no display.
    const bar = menuBarExtras();
    const item = bar.children?.[0] as AxNode;
    item.bounds = { x: -4190, y: 4.5, width: 64, height: 24 };
    const opened = { role: "menu", children: [{ role: "menuitem", name: "Rename “Workspace 1”…", ref_id: "@m:e9" }] };
    const { calls, ctx } = p06Ctx(bar, opened);
    const a = await p06.run(ctx);
    expect(a.facts.items).toEqual([{ item: 'menuitem "koko.spaces, 1 | 2" @s:e1', bounds: { x: -4190, y: 4.5, width: 64, height: 24 }, display: "none" }]);
    expect(a.facts.renameReached).toBe(true);
    expect(a.facts.hidden).toBeUndefined();
    expect(calls).toContain("agent-desktop click @s:e1");
    expect(calls).toContain("press Rename workspace Cancel");
    expect(a.summary).toBe("1 koko status item(s): none; Rename… reached");

    // The press opens no menu: the item is hidden, and the answer names Issue 08's way to "Rename…".
    const hidden = p06Ctx(bar, { role: "menu", children: [] });
    const h = await p06.run(hidden.ctx);
    expect(h.facts.renameReached).toBe(false);
    expect(h.facts.hidden).toBe('the item is off every display, likely hidden in the menu bar: Issue 08 reaches "Rename…" by `koko rename`');
    expect(h.summary).toBe("1 koko status item(s): none; Rename… not reached; the item is off every display");

    // The press itself fails: that is no answer, not a hidden item.
    const broken = p06Ctx(bar, opened, true);
    const b = await p06.run(broken.ctx);
    expect(b.facts.rename).toBe("no answer: agent-desktop click failed");
    expect(b.facts.hidden).toBeUndefined();
    expect(b.summary).toBe("1 koko status item(s): none; Rename… not reached");
  });

  test("P06 finds Rename… by its prefix and its ellipsis, whatever workspace its title names", async () => {
    const opened = {
      role: "menu",
      children: [
        { role: "menuitem", name: "Renamed · 0 windows", ref_id: "@m:e2" },
        { role: "menuitem", name: "Rename “Code”…", ref_id: "@m:e9" },
      ],
    };
    const { calls, ctx } = p06Ctx(menuBarExtras(), opened);
    const a = await p06.run(ctx);
    expect(a.facts.renameReached).toBe(true);
    expect(calls).toContain("agent-desktop click @m:e9");
    expect(calls).not.toContain("agent-desktop click @m:e2");
  });

  test("P06 counts the root's own status items, not the rows of the menu under them", () => {
    expect(statusItems(menuBarExtras()).map((n) => n.name)).toEqual(["koko.spaces, 1 | 2"]);
    const two = menuBarExtras();
    two.children?.push({ role: "menuitem", name: "koko.spaces, 1 | 2", bounds: { x: 477, y: 4.5, width: 64, height: 24 } });
    expect(statusItems(two)).toHaveLength(2);
    // An item without a size on screen is not one the owner can see.
    expect(statusItems({ role: "menu", children: [{ role: "menuitem", name: "x", bounds: { x: 0, y: 0, width: 0, height: 0 } }] })).toEqual([]);
  });

  test("P05's watch tells an act that never reached koko from one koko took and did not announce", async () => {
    const clock = new FakeClock(1_000);
    let lines: LogLine[] = [];
    const ctx = {
      clock,
      kh: { texts: async () => (clock.advance(3_000), { windows: [], seen: [] }) },
      events: { mark: () => clock.now(), slice: (from: number, to: number) => lines.filter((l) => l.at >= from && l.at < to) },
    } as unknown as ProbeContext;
    const press = async () => undefined;

    // Probe run 1c: no HUD text and no events-log line at all after the press.
    const none = await watch(ctx, 19491, /zone 5/i, press, /putFrontWindowInZone 5\b/);
    expect(none).toEqual({ seenByAx: false, seen: [], toldFromOverlay: false, reachedKoko: false, logged: [], announced: [] });
    expect(hudAnswer(none)).toBe("not read by AX: koko logged no line for it, so it never reached koko");

    // `dt` ms after the mark the next watch takes, which is the clock's now.
    const line = (dt: number, message: string): LogLine => ({ at: clock.now() + dt, message, raw: message, event: parseMessage(message) });
    lines = [line(400, "hotkey putFrontWindowInZone 5"), line(401, "#14 putFrontWindowInZone 5 queued 1 effects 1"), line(402, "#15 observed queued 1 displays same effects 0")];
    const quiet = await watch(ctx, 19491, /zone 5/i, press, /putFrontWindowInZone 5\b/);
    expect(quiet).toMatchObject({ reachedKoko: true, logged: ["hotkey putFrontWindowInZone 5", "#14 putFrontWindowInZone 5 queued 1 effects 1"], announced: [] });
    expect(hudAnswer(quiet)).toBe("not read by AX: koko took it and announced nothing");

    lines = [line(400, "hotkey putFrontWindowInZone 5"), line(2_900, "announce on AW2724HF: <private>")];
    const announced = await watch(ctx, 19491, /zone 5/i, press, /putFrontWindowInZone 5\b/);
    expect(announced).toMatchObject({ reachedKoko: true, announced: ["announce on AW2724HF: <private>"] });
    expect(hudAnswer(announced)).toBe("not read by AX; announced on AW2724HF (the screenshot fallback applies)");

    // An announce line with no hotkey or processed line matching `kind`: koko announced, so it reached koko.
    lines = [line(2_900, "announce on AW2724HF: <private>")];
    const unmatched = await watch(ctx, 19491, /zone 5/i, press, /putFrontWindowInZone 5\b/);
    expect(unmatched).toMatchObject({ reachedKoko: false, announced: ["announce on AW2724HF: <private>"] });
    expect(hudAnswer(unmatched)).toBe("not read by AX; announced on AW2724HF (the screenshot fallback applies)");
    expect(hudAnswer({ seenByAx: true })).toBe("read by AX");
    expect(hudAnswer("not exercised: koko tracks no GitHub Desktop window")).toBe("not exercised: koko tracks no GitHub Desktop window");
  });

  test("P05's Doesn't fit moves the owner's GitHub Desktop by key only, watches the zone, and sends it back to its workspace and zone", async () => {
    const calls: string[] = [];
    // The owner's GitHub Desktop sits in zone 26 (number 2) of workspace 2 on the AW; the MacBook shows workspace 5.
    const state = {
      displays: [
        { id: "MB#0", isMain: true, activeWorkspace: 20 },
        { id: "AW#0", isMain: false, activeWorkspace: 2 },
      ],
      workspaces: [
        { id: 2, number: 2, zones: [{ id: 25, number: 1 }, { id: 26, number: 2 }], windows: [{ key: 308, bundleId: "com.github.GitHubClient", zone: 26 }] },
        { id: 20, number: 5, zones: [{ id: 80, number: 1 }, { id: 81, number: 2 }], windows: [] },
      ],
    };
    const koko = {
      state: async () => state,
      send: async (n: number, key: number) => void calls.push(`send ${n} --window ${key}`),
      zone: async (n: number, key: number) => void calls.push(`zone ${n} --window ${key}`),
    };
    const apps = { launch: async () => void calls.push("launch"), quitOwned: async () => void calls.push("quit") };
    const ctx = { koko, apps, ownerMoves: [] as string[], clock: new FakeClock(0) } as unknown as ProbeContext;
    const facts = await doesNotFitOnOwnerWindow(ctx, "MB#0", async (act) => {
      calls.push("watch start");
      await act();
      calls.push("watch end");
      return { seenByAx: false };
    });
    expect(facts).toEqual({ seenByAx: false });
    expect(calls).toEqual(["send 5 --window 308", "watch start", "zone 2 --window 308", "watch end", "send 2 --window 308", "zone 2 --window 308"]);
    expect(ctx.ownerMoves).toEqual(['GitHub Desktop (key 308): sent to workspace 5 for "Doesn\'t fit", then back to workspace 2, zone 2']);

    // Not running: nothing is moved.
    const none = { ...ctx, koko: { ...koko, state: async () => ({ ...state, workspaces: [{ ...state.workspaces[1] }] }) }, ownerMoves: [] } as unknown as ProbeContext;
    calls.length = 0;
    expect(await doesNotFitOnOwnerWindow(none, "MB#0", async () => ({}))).toBe("not exercised: koko tracks no GitHub Desktop window");
    expect(calls).toEqual([]);
  });

  test("P14 focuses window 1 before each divider drag, so window 2's resize area past its left edge is behind it", async () => {
    const calls: string[] = [];
    const kh = {
      focus: async (id: number) => void calls.push(`focus ${id}`),
      drag: async (plan: KhDragPlan) => {
        calls.push(`drag ${plan.window} ${plan.kind} from ${plan.from.x} step-ms ${plan.stepMs ?? "default"}`);
        return { ok: true, followed: true, timeline: [], droppedFrame: null, shiftPhases: [] };
      },
    };
    const ctx = { kh } as unknown as ProbeContext;
    await dividerDrag(ctx, 41, { from: { x: 716, y: -531.5 }, to: { x: 526, y: -531.5 }, watchPid: 900, stepMs: 8 });
    expect(calls).toEqual(["focus 41", "drag 41 edge from 716 step-ms 8"]);
  });

  test("P14 reads koko's fraction from zone 1's width, which koko gives as a fraction of the display", async () => {
    // Probe run 1d (2026-11-25): the 0.40 drag left zone 1 at width 0.4010 and AX at 0.401, yet the answer said 0.
    const widths: Record<number, number> = { 0.4: 0.401, 0.49: 0.5, 0.345: 0.3333 };
    let zone1 = 0.5;
    const vis = displays[1]?.visible as KhRect;
    const state = () => ({
      displays: [
        { id: "MB#1", isMain: true, name: "Built-in Retina Display", activeWorkspace: 1, visibleFrame: { x: 0, y: 33, width: 1470, height: 923 } },
        { id: "AW#1", isMain: false, name: "AW2724HF", activeWorkspace: 9, visibleFrame: { x: -242, y: -1055, width: 1920, height: 1055 } },
      ],
      workspaces: [
        {
          id: 9,
          number: 3,
          windows: [{ key: 71, windowID: 501, placement: "zone" }, { key: 72, windowID: 502, placement: "zone" }],
          zones: [{ number: 1, display: "AW#1", x: 0, width: zone1 }, { number: 2, display: "AW#1", x: zone1, width: 1 - zone1 }],
        },
      ],
    });
    const frameOf = (id: number): KhRect => (id === 501 ? { x: vis.x, y: -996, w: zone1 * vis.w, h: 929 } : { x: vis.x + zone1 * vis.w, y: -996, w: (1 - zone1) * vis.w, h: 929 });
    const koko = {
      state: async () => state(),
      newWorkspace: async () => undefined,
      ping: async () => ({ pid: 900 }),
      waitState: async () => ({ ok: true, value: state() }),
      template: async () => (zone1 = 0.5),
      zone: async () => undefined,
    };
    const kh = {
      displays: async () => displays,
      frame: async (id: number) => ({ id, frame: frameOf(id), minimized: false, axFound: true }),
      focus: async () => undefined,
      drag: async (plan: KhDragPlan) => {
        const target = Object.keys(widths).map(Number).find((t) => Math.abs(vis.x + t * vis.w - plan.to.x) < 1) as number;
        zone1 = widths[target] as number;
        return { ok: true, followed: true, timeline: [], droppedFrame: frameOf(501), shiftPhases: [] };
      },
      grab: async () => ({ point: null, role: null, subrole: null, tried: [], manualAccessibilitySet: false }),
    };
    let cg = 500;
    const apps = { newWindow: async (app: string) => ({ app, cg: ++cg, pid: 77, lstart: "x", title: "", cameWithLaunch: false }), closeWindow: async () => "closed" };
    const events = { mark: () => 0, slice: () => [] };
    const ctx = { koko, kh, apps, events, clock: new FakeClock(0), shared: new Map() } as unknown as ProbeContext;
    const a = await p14.run(ctx);
    const drags = a.facts.drags as { pacing: string; target: number; kokoFraction: number; axFraction: number }[];
    expect(drags[0]).toMatchObject({ pacing: "default", target: 0.4, kokoFraction: 0.401, axFraction: 0.401 });
    expect(drags.map((d) => d.kokoFraction)).toEqual([0.401, 0.5, 0.333, 0.401, 0.5, 0.333]);
    expect(a.summary.startsWith("default 0.4 → 0.401; default 0.49 → 0.5; default 0.345 → 0.333; step-ms 8 0.4 → 0.401")).toBe(true);
  });

  test("P11 opens one window in the owner's Chrome, records its id, display and whether AppleScript sees it, and closes only it", async () => {
    const clock = new FakeClock(1_000);
    const calls: string[] = [];
    const w = { app: "chrome" as const, cg: 7001, pid: 92, lstart: "x", title: "koko-e2e-probe-c1 - Google Chrome", cameWithLaunch: false };
    const apps = {
      newWindow: async (app: string, name: string) => (calls.push(`newWindow ${app} ${name}`), clock.advance(1_200), w),
      chromeTitles: async () => ["Inbox", "koko-e2e-probe-c1"],
      closeWindow: async (x: { cg: number }) => (calls.push(`close ${x.cg}`), "closed"),
      quitOwned: async () => (calls.push("quit"), "quit"),
      owned: () => [],
    };
    const kh = {
      appList: async () => [{ pid: 92, bundle: "com.google.Chrome", name: "Google Chrome", activationPolicy: "regular" }],
      windows: async () => [{ id: 7001, pid: 92, bundle: "com.google.Chrome", layer: 0, onscreen: true, alpha: 1, frame: { x: -100, y: -900, w: 800, h: 600 } }],
      displays: async () => displays,
    };
    const ctx = { apps, kh, clock, startApps: [{ bundleId: "com.google.Chrome", pid: 92, lstart: "x" }], shared: new Map() } as unknown as ProbeContext;
    const a = await p11.run(ctx);
    expect(a.answered).toBe(true);
    expect(a.catalog).toEqual({ chrome: { newWindowWithin10s: true, appleScriptSees: true } });
    expect(a.facts).toMatchObject({ chromeWasRunning: true, ms: 1_200, windowId: 7001, display: "AW2724HF", appleScript: { windows: 2, seesIt: true } });
    // The owner's Chrome is never quit; only the probe's own window is closed.
    expect(calls).toEqual(["newWindow chrome probe-c1", "close 7001"]);

    // Two candidate windows (or none) is an answer: the call did not give one new window.
    apps.newWindow = async () => Promise.reject(new AppStepFailed("2 new Google Chrome windows titled koko-e2e-probe-c1, not one"));
    const two = await p11.run(ctx);
    expect(two.answered).toBe(true);
    expect(two.catalog).toEqual({ chrome: { newWindowWithin10s: false } });

    // A refusal or a missing grant is no answer, whatever Chrome's state.
    apps.newWindow = async () => Promise.reject(new AppRefused("refused"));
    const refused = await p11.run(ctx);
    expect(refused.answered).toBe(false);
    expect(refused.catalog).toBeUndefined();
  });

  test("P11 starts Chrome when none runs, closes its window first, then quits the Chrome it started and records its launch", async () => {
    const clock = new FakeClock(1_000);
    const calls: string[] = [];
    const w = { app: "chrome" as const, cg: 7002, pid: 93, lstart: "y", title: "koko-e2e-probe-c1", cameWithLaunch: false };
    const started = { app: "chrome" as const, pid: 93, lstart: "y" };
    const apps = {
      newWindow: async () => (calls.push("newWindow"), clock.advance(2_000), w),
      chromeTitles: async () => ["koko-e2e-probe-c1"],
      closeWindow: async (x: { cg: number }) => (calls.push(`close ${x.cg}`), "closed"),
      quitOwned: async (a: { pid: number }) => (calls.push(`quit ${a.pid}`), "quit"),
      owned: () => [started],
    };
    const kh = {
      appList: async () => [],
      windows: async () => [{ id: 7002, pid: 93, bundle: "com.google.Chrome", layer: 0, onscreen: true, alpha: 1, frame: { x: -100, y: -900, w: 800, h: 600 } }],
      displays: async () => displays,
    };
    const koko = { waitState: async () => ({ ok: true }) };
    const shared = new Map<string, unknown>();
    const ctx = { apps, kh, koko, clock, startApps: [], shared } as unknown as ProbeContext;
    const a = await p11.run(ctx);
    expect(a.answered).toBe(true);
    expect(a.facts).toMatchObject({ chromeWasRunning: false, ms: 2_000 });
    expect(calls).toEqual(["newWindow", "close 7002", "quit 93"]);
    expect(shared.get("launchToStateMs")).toEqual({ chrome: [2_000] });
  });

  test("P10 moves and reads each app's main window, not the first window the launch or the reopen showed", async () => {
    // Run 1d: ChatGPT "reopened at AW2724HF -242,-1080 1920×30" (its strip); Claude's set-frame "failed: not found".
    const { ctx, calls } = run1dDesk({ running: reopenableBut("claude", "chatgpt") });
    const a = await p10.run(ctx);
    const there = { movedTo: "-182,-995 800×600", reopenedAt: "AW2724HF -182,-995 800×600", sameFrame: true };
    expect(a.facts).toEqual({ claude: there, chatgpt: there });
    expect(a.summary).toBe("Claude at AW2724HF -182,-995 800×600; ChatGPT at AW2724HF -182,-995 800×600");
    expect(calls).toEqual(["launch claude", "quit claude", "reopen claude", "quit claude", "launch chatgpt", "quit chatgpt", "reopen chatgpt", "quit chatgpt"]);
  });

  test("mainWindow picks the largest titled window of a pid, whatever the order, and follows a replaced id", async () => {
    const clock = new FakeClock(0);
    const win = (id: number, title: string | null, w: number, h: number) => ({ id, pid: 5, bundle: "x", layer: 0, onscreen: true, alpha: 1, frame: { x: 0, y: 0, w, h }, ...(title === null ? {} : { title }) });
    const strip = win(1, "ChatGPT", 1920, 30);
    const untitledBig = win(2, null, 2000, 1200);
    // The main window has id 3 on the first read, then the app replaces it with id 4.
    let reads = 0;
    const kh = { windows: async () => [strip, untitledBig, win(reads++ === 0 ? 3 : 4, "ChatGPT", 1200, 800)] };
    // The strip is listed first and stays; an untitled window is larger than the main one; neither is picked.
    expect((await mainWindow({ kh, clock } as never, 5))?.id).toBe(4);
    // An untitled window alone is no main window.
    const only = { windows: async () => [untitledBig] };
    expect(await mainWindow({ kh: only, clock } as never, 5, 1_000)).toBeNull();
  });

  test("P09 measures ChatGPT's main window and a window it opens in the owner's Chrome, then closes only that window", async () => {
    // Run 1d: Chrome "not measured: the owner's Google Chrome was running at the start"; ChatGPT's set-frame on its
    // 30 pt strip "failed: not found". Run 1c read ChatGPT 480 and Chrome 500.
    const { ctx, calls } = run1dDesk({ running: reopenableBut("chatgpt") });
    const a = await p09.run(ctx);
    expect(a.facts).toMatchObject({ chatgpt: 480, chrome: 500 });
    expect(a.catalog).toEqual({ apps: { chatgpt: { minWidth: 480 }, chrome: { minWidth: 500 } } });
    // The owner's Chrome is never quit.
    expect(calls).toEqual(["launch chatgpt", "quit chatgpt", "newWindow chrome", "close chrome 428592"]);
  });

  test("P09 quits the Chrome its new window started", async () => {
    const { ctx, calls } = run1dDesk({ running: reopenableBut("chrome") });
    const a = await p09.run(ctx);
    expect(a.facts).toMatchObject({ chrome: 500 });
    expect(calls).toEqual(["newWindow chrome", "close chrome 428590", "quit chrome"]);
  });

  test("P07 grabs a window it opens in the owner's Chrome, the replaced VS Code window, and records an owner window off every display as off screen", async () => {
    // Run 1d: Chrome, WhatsApp and KokoBrain answered `point: null`; VS Code's grab "failed: not found".
    const { ctx, calls } = run1dDesk({
      running: ["herdr", "github-desktop", "chrome", "kokobrain", "whatsapp", "todoist", "claude"],
      owner: [
        { app: "herdr", frame: { x: -242, y: -996, w: 960, h: 929 } },
        { app: "chrome", frame: { x: 1677, y: -900, w: 1200, h: 800 } },
        { app: "whatsapp", frame: { x: 1677, y: -900, w: 900, h: 700 } },
        { app: "whatsapp", frame: { x: 100, y: 120, w: 900, h: 700 } },
        { app: "kokobrain", frame: { x: 1677, y: -900, w: 800, h: 600 } },
      ],
    });
    const a = await p07.run(ctx);
    expect(a.facts["chrome titlebar"]).toMatchObject({ window: "suite", role: "AXWindow", followed: true });
    expect(a.facts["vscode titlebar"]).toMatchObject({ window: "suite", role: "AXWindow", followed: true });
    expect(a.facts["herdr titlebar"]).toMatchObject({ window: "owner (read only)", role: "AXWindow" });
    // An owner window on a display is read before one off screen.
    expect(a.facts["whatsapp titlebar"]).toMatchObject({ window: "owner (read only)", role: "AXWindow" });
    expect(a.facts["kokobrain titlebar"]).toBe("off screen: the owner's KokoBrain window is at 1677,-900 800×600, on no display (koko parks a hidden workspace's windows there), so a hit test finds nothing there");
    // Only the suite's Chrome window is closed; the VS Code and kitty the probe started are quit.
    expect(calls.filter((c) => c.startsWith("close") || c.startsWith("quit"))).toEqual([expect.stringMatching(/^close chrome /), expect.stringMatching(/^close kitty /), "quit vscode", "quit kitty"]);
  });

  /**
   * Probe run 1e for P07: GitHub Desktop's owner window sits on the MacBook, yet its grab found no point; the drag of
   * the suite's Chrome window refused `window_not_following` with the window still at step 2 and −7,+1 at step 3
   * (the cursor at −17.2,+11.5). Like kh's giveUp, a refusal puts the window back where it started before it throws.
   * With `followAfter` set, the fake drag follows; `tearOff` opens a new Chrome window and refuses `tear_off`, as kh does.
   */
  async function p07Run1e(o: { tearOff: boolean }) {
    const { ctx, calls } = run1dDesk({
      running: ["herdr", "github-desktop", "chrome", "kokobrain", "whatsapp", "todoist", "claude"],
      owner: [{ app: "github-desktop", frame: { x: 600, y: 87, w: 870, h: 700 } }],
    });
    const kh = ctx.kh as unknown as Record<string, unknown>;
    const grab = kh.grab as typeof ctx.kh.grab;
    const ghd = (await ctx.kh.windows({})).find((w) => w.bundle === catalog["github-desktop"].bundleId)?.id;
    kh.grab = async (id: number, kind: KhGrabKind, electron: boolean) =>
      id === ghd
        ? {
            point: null,
            role: null,
            subrole: null,
            tried: [
              { x: 1035, y: 103, role: "AXWindow", subrole: "AXStandardWindow", topWindow: 415135, verdict: "window 415135 on top" },
              { x: 904.5, y: 93, role: null, subrole: null, topWindow: null, verdict: "no window on top" },
            ],
            manualAccessibilitySet: true,
          }
        : grab(id, kind, electron);
    const plans: KhDragPlan[] = [];
    const drag = kh.drag as typeof ctx.kh.drag;
    kh.drag = async (plan: KhDragPlan) => {
      const chrome = (await ctx.kh.windows({ titles: true })).find((w) => w.bundle === catalog.chrome.bundleId && w.title === "koko-e2e-probe-p07");
      if (plan.window !== chrome?.id) return drag(plan);
      plans.push(plan);
      const start = chrome.frame;
      if (plan.followAfter !== undefined) return { ok: true, followed: true, timeline: [], droppedFrame: { ...start, x: start.x - 60, y: start.y + 40 }, shiftPhases: [] };
      const moved = { ...start, x: start.x - 7, y: start.y + 1 };
      await ctx.kh.setFrame(chrome.id, moved);
      const at = (t: number, dx: number, dy: number, frame: KhRect) => ({ t, x: plan.from.x + dx, y: plan.from.y + dy, frame, shift: false, koko: null });
      const timeline = [at(193, -4.992301766027, 3.32820117735137, start), at(195, -11.1042682364684, 7.402845490979, start), at(223, -17.21623470691, 11.47748980460662, moved)];
      if (o.tearOff) {
        const torn = await ctx.apps.newWindow("chrome", "torn-off tab");
        await ctx.kh.setFrame(chrome.id, start);
        throw new KhRefused("tear_off", { window: torn.cg, timeline: timeline.slice(0, 1) });
      }
      await ctx.kh.setFrame(chrome.id, start);
      throw new KhRefused("window_not_following", { cursorDelta: { dx: -17.216234706909972, dy: 11.47748980460662 }, start, timeline });
    };
    const k = ctx.koko as unknown as Record<string, unknown>;
    k.state = async () => ({
      displays: [{ id: "MB#1", isMain: true, activeWorkspace: 11, name: "Built-in Retina Display" }],
      workspaces: [
        { id: 11, number: 1, windows: [] },
        { id: 12, number: 2, windows: [{ windowID: ghd, display: "MB#1", key: 4 }] },
      ],
    });
    return { a: await p07.run(ctx), calls, plans };
  }

  test("P07 keeps the grab of a drag that did not follow, records how the window trailed, what moved, and whether it followed by the drag's last step", async () => {
    const { a, plans } = await p07Run1e({ tearOff: false });
    expect(a.facts["chrome titlebar"]).toMatchObject({
      window: "suite",
      role: "AXWindow",
      followed: false,
      refused: "window_not_following",
      lag: ["t 193 ms: window 0,0, cursor -5,3.3", "t 195 ms: window 0,0, cursor -11.1,7.4", "t 223 ms: window -7,1, cursor -17.2,11.5"],
      moved: "the window, behind the cursor",
      late: { followAfter: 10, followed: true },
      tabTearOff: "no: the drag did not tear a tab off",
    });
    // The second drag starts from the frame the first one found, at the same point.
    expect(plans.map((p) => p.followAfter)).toEqual([undefined, 10]);
    expect(plans[1]?.from).toEqual(plans[0]?.from);
  });

  test("P07 keeps the grab of a drag kh refused as tear_off, records the torn-off window, closes it, and does not drag again", async () => {
    const { a, calls, plans } = await p07Run1e({ tearOff: true });
    expect(a.facts["chrome titlebar"]).toMatchObject({
      window: "suite",
      role: "AXWindow",
      followed: false,
      refused: "tear_off",
      moved: expect.stringMatching(/^a new window \d+ \(a torn-off tab\)$/),
      tabTearOff: expect.stringMatching(/^yes: window \d+$/),
    });
    expect(a.facts["chrome titlebar"]).toHaveProperty("point");
    expect(plans).toHaveLength(1);
    expect(calls.filter((c) => c.startsWith("close chrome"))).toHaveLength(2);
  });

  test("P07 records, for a grab that found no point, the window's frame, every candidate kh tried, and koko's workspace for it", async () => {
    const { a } = await p07Run1e({ tearOff: false });
    expect(a.facts["github-desktop titlebar"]).toEqual({
      window: "owner (read only)",
      point: null,
      role: null,
      subrole: null,
      manualAccessibilitySet: true,
      frame: "600,87 870×700",
      tried: ["1035,103 AXWindow, top window 415135: window 415135 on top", "905,93 no role, top window none: no window on top"],
      koko: { workspace: 2, shown: false },
    });
  });

  test("P07 keeps the facts of a grab that found no point when koko gives no state", async () => {
    const { ctx } = run1dDesk({ running: ["github-desktop"], owner: [{ app: "github-desktop", frame: { x: 600, y: 87, w: 870, h: 700 } }] });
    const kh = ctx.kh as unknown as Record<string, unknown>;
    kh.grab = async () => ({ point: null, role: null, subrole: null, tried: [{ x: 1035, y: 103, role: null, subrole: null, topWindow: null, verdict: "no window on top" }], manualAccessibilitySet: true });
    (ctx.koko as unknown as Record<string, unknown>).state = async () => {
      throw new Error("koko did not answer");
    };
    const a = await p07.run(ctx);
    expect(a.facts["github-desktop titlebar"]).toMatchObject({ point: null, frame: "600,87 870×700", tried: ["1035,103 no role, top window none: no window on top"], koko: "no answer: koko did not answer" });
  });

  test("P01 records, for each press, whether its hotkey line came in time, came late or never came, and the events-log lines around it", async () => {
    // Probe run 1e: flags [74, 101, null], flags-changed [null, 52, 49]. Per press: when koko logged the line and
    // when the log stream gave it to the harness, ms after the press, or null for no line.
    const script: ({ logged: number; read: number } | null)[] = [
      { logged: 74, read: 74 },
      { logged: 101, read: 101 },
      { logged: 60, read: 2_500 },
      null,
      { logged: 52, read: 52 },
      { logged: 49, read: 49 },
    ];
    const clock = new FakeClock(10_000);
    const log: { at: number; read: number; message: string }[] = [{ at: 9_500, read: 9_500, message: "#40 observed queued 1 displays same effects 0" }];
    const posted: string[] = [];
    const kh = {
      displays: async () => displays,
      // `kh windows focus` took about 100 ms in run 1e.
      focus: async () => (clock.advance(100), {}),
      postGlobalWith: async (combo: string, mode: string) => {
        posted.push(`${combo} ${mode}`);
        const s = script[posted.length - 1];
        if (s !== null && s !== undefined) log.push({ at: clock.now() + s.logged, read: clock.now() + s.read, message: "hotkey switchToNumber 1" });
        return {};
      },
      useModifierEvents: () => undefined,
    };
    const readable = () => log.filter((l) => l.read <= clock.now());
    const events = {
      mark: () => clock.now(),
      slice: (from: number, to: number) => readable().filter((l) => l.at >= from && l.at < to),
      waitFor: async (p: RegExp, w: { after: number; capMs: number }) => {
        const end = clock.now() + w.capMs;
        const hit = log.filter((l) => l.at >= w.after && l.read <= end && p.test(l.message)).sort((a, b) => a.read - b.read)[0];
        clock.advance((hit === undefined ? end : Math.max(clock.now(), hit.read)) - clock.now());
        return hit !== undefined;
      },
    };
    const state = { displays: [{ id: "MB#1", isMain: true, activeWorkspace: 11, name: "Built-in Retina Display" }], focusedDisplay: "MB#1", workspaces: [{ id: 11, number: 1, windows: [] }] };
    const apps = { newWindow: async () => ({ cg: 7 }), closeWindow: async () => "closed" };
    const ctx = { kh, events, apps, clock, koko: { state: async () => state } } as unknown as ProbeContext;
    const a = await p01.run(ctx);
    expect(posted).toEqual([...Array(3).fill("ctrl+alt+cmd+1 flags"), ...Array(3).fill("ctrl+alt+cmd+1 flags-changed")]);
    expect(a.facts).toMatchObject({ workspace: 1, flags: [74, 101, null], "flags-changed": [null, 52, 49], keyModifierEvents: null });
    const presses = a.facts.presses as Record<string, { came: string; lines: string[] }[]>;
    expect(presses.flags?.map((p) => p.came)).toEqual(["in time", "in time", "logged at 60 ms, read after 2 s"]);
    expect(presses["flags-changed"]?.map((p) => p.came)).toEqual(["never within 3 s", "in time", "in time"]);
    // The lines from 1 s before the press: the first press sees the observed line 600 ms before it.
    expect(presses.flags?.[0]?.lines).toEqual(["-600 ms #40 observed queued 1 displays same effects 0", "74 ms hotkey switchToNumber 1"]);
    expect(presses.flags?.[2]?.lines.at(-1)).toBe("60 ms hotkey switchToNumber 1");
    expect(presses["flags-changed"]?.[0]?.lines).toEqual([]);
  });
});
