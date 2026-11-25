import { describe, expect, test } from "bun:test";
import { FakeClock } from "../core/clock";
import type { AxNode, ProbeContext } from "./kit";
import { parseMessage, type LogLine } from "../oracles/events";
import { doesNotFitOnOwnerWindow, hudAnswer, watch } from "./probes/p05-hud-text-by-ax";
import { p06, statusItems } from "./probes/p06-status-item-per-display";
import { p11 } from "./probes/p11-chrome-new-window-in-owners-chrome";
import { AppRefused, AppStepFailed } from "../drivers/apps";
import { dividerDrag } from "./probes/p14-drag-pacing-near-divider";
import type { KhDragPlan } from "../drivers/kh-types";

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
            { role: "menuitem", name: "Rename…", ref_id: "@s:e9", bounds: { x: 683, y: -900, width: 220, height: 22 } },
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

describe("probe bodies", () => {
  test("P06 presses the item the snapshot lists even off every display, and records its bounds and display as read", async () => {
    // Probe run 1c (2026-11-25): the one item read at x -4190, on no display.
    const bar = menuBarExtras();
    const item = bar.children?.[0] as AxNode;
    item.bounds = { x: -4190, y: 4.5, width: 64, height: 24 };
    const opened = { role: "menu", children: [{ role: "menuitem", name: "Rename…", ref_id: "@m:e9" }] };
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
});
