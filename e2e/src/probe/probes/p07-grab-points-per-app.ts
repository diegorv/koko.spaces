// P07: where each app's window can be grabbed for a drag, and whether a drag by that point moves the window.
// Owner windows are only read (an AX hit test); only the suite's own windows are dragged.
import { catalog, type AppKey } from "../../drivers/app-catalog";
import type { OwnedWindow } from "../../drivers/registry";
import { KhRefused } from "../../drivers/kh";
import type { KhDrag, KhGrabKind, KhPoint, KhRect } from "../../drivers/kh-types";
import { shownWorkspace } from "../../oracles/state";
import { quitProbeApp, closeProbeWindow, displayAt, errorText, mainWindow, rectText, sameRect, settledFrame, suiteLaunchable, type Probe, type ProbeContext } from "../kit";

const titlebarApps: AppKey[] = ["herdr", "github-desktop", "vscode", "chrome", "kitty", "claude", "kokobrain", "whatsapp"];
const edgeApps: AppKey[] = ["kitty", "todoist"];

/**
 * A window of the suite's for the app (a new window in kitty or Chrome, the owner's Chrome included, or the main
 * window of a launch when the owner's app was not running), else the owner's to read: one on a display, or the
 * frame of one off every display, where a hit test finds nothing.
 */
async function windowFor(ctx: ProbeContext, app: AppKey, made: OwnedWindow[]): Promise<{ id: number; suite: boolean } | { offScreen: KhRect } | null> {
  const row = catalog[app];
  const own = made.find((w) => w.app === app);
  if (own !== undefined) return { id: own.cg, suite: true };
  if (app === "kitty" || app === "chrome") {
    const w = await ctx.apps.newWindow(app, "probe-p07");
    made.push(w);
    return { id: w.cg, suite: true };
  }
  if (suiteLaunchable(ctx, [app]).length > 0) {
    const l = await ctx.apps.launch(app, "probe-p07");
    made.push(...l.windows);
    const w = await mainWindow(ctx, l.app.pid);
    if (w === null) throw new Error(`${row.name} showed no main window`);
    return { id: w.id, suite: true };
  }
  const displays = await ctx.kh.displays();
  const owners = (await ctx.kh.windows({})).filter((w) => w.bundle === row.bundleId && w.layer === 0 && w.onscreen);
  const shown = owners.find((w) => displayAt(displays, w.frame) !== undefined);
  if (shown !== undefined) return { id: shown.id, suite: false };
  return owners[0] === undefined ? null : { offScreen: owners[0].frame };
}

const tenth = (n: number): number => Math.round(n * 10) / 10;

/** koko's workspace for a CG window and whether its display shows it, or "not tracked". */
async function kokoPlace(ctx: ProbeContext, id: number): Promise<unknown> {
  const state = await ctx.koko.state();
  const ws = state.workspaces.find((x) => x.windows.some((w) => w.windowID === id));
  const win = ws?.windows.find((w) => w.windowID === id);
  if (ws === undefined || win === undefined) return "not tracked";
  return { workspace: ws.number, shown: shownWorkspace(state, win.display)?.id === ws.id };
}

/**
 * How a window trailed the cursor in a refused drag: per timeline entry, the window's and the cursor's move from
 * the start, to read against Issue 22's one-step-behind rule.
 */
function lagOf(timeline: KhDrag["timeline"], from: KhPoint, start: KhRect): string[] {
  return timeline.map((e) => {
    const win = e.frame === null ? "none" : `${tenth(e.frame.x - start.x)},${tenth(e.frame.y - start.y)}`;
    return `t ${e.t} ms: window ${win}, cursor ${tenth(e.x - from.x)},${tenth(e.y - from.y)}`;
  });
}

/**
 * A drag of a suite window by its grab point. One that kh refuses keeps the grab facts and adds how the window
 * trailed and what moved, read from the refusal's timeline (kh has dragged the window back by the time it refuses).
 * `tear_off` is a new window of the app, a torn-off tab: it is recorded and closed at cleanup. A drag that did not
 * follow runs once more with the follow checked at the drag's last step (probe run 1e: Chrome and VS Code had
 * started to move by step 3). Returns the torn-off window's id, or null.
 */
async function verifyDrag(ctx: ProbeContext, app: AppKey, id: number, from: KhPoint, made: OwnedWindow[], out: Record<string, unknown>): Promise<number | null> {
  const own = made.find((m) => m.cg === id) ?? made.find((m) => m.app === app);
  const before = await settledFrame(ctx, id);
  const plan = { window: id, from, to: { x: from.x - 60, y: from.y + 40 }, kind: "move" as const };
  let torn: number | null = null;
  try {
    const d = await ctx.kh.drag(plan);
    out.followed = d.followed;
    out.dropped = d.droppedFrame;
    if (d.followed) await ctx.kh.setFrame(id, before);
    return null;
  } catch (e) {
    if (!(e instanceof KhRefused) || (e.code !== "window_not_following" && e.code !== "tear_off")) throw e;
    const d = (e.detail ?? {}) as { start?: KhRect; window?: number; timeline?: KhDrag["timeline"] };
    const timeline = Array.isArray(d.timeline) ? d.timeline : [];
    const start = d.start ?? before;
    out.followed = false;
    out.refused = e.code;
    out.lag = lagOf(timeline, from, start);
    if (e.code === "tear_off" && d.window !== undefined) {
      torn = d.window;
      out.moved = `a new window ${torn} (a torn-off tab)`;
      // The torn-off window is the suite's: the probe's cleanup closes it.
      if (own !== undefined) made.push({ ...own, cg: torn, title: "", cameWithLaunch: false });
    } else {
      out.moved = timeline.some((t) => t.frame !== null && !sameRect(t.frame, start)) ? "the window, behind the cursor" : "nothing";
    }
  }
  if (!sameRect((await ctx.kh.frame(id)).frame, before)) await ctx.kh.setFrame(id, before);
  if (torn !== null) return torn;
  const followAfter = 10;
  try {
    const d = await ctx.kh.drag({ ...plan, followAfter });
    out.late = { followAfter, followed: d.followed, dropped: d.droppedFrame };
    if (d.followed) await ctx.kh.setFrame(id, before);
  } catch (e) {
    out.late = { followAfter, followed: false, refused: errorText(e) };
  }
  return null;
}

async function grabOne(ctx: ProbeContext, app: AppKey, kind: KhGrabKind, made: OwnedWindow[]): Promise<unknown> {
  const w = await windowFor(ctx, app, made);
  const row = catalog[app];
  if (w === null) return "not running and not launchable";
  if ("offScreen" in w) return `off screen: the owner's ${row.name} window is at ${rectText(w.offScreen)}, on no display (koko parks a hidden workspace's windows there), so a hit test finds nothing there`;
  const g = await ctx.kh.grab(w.id, kind, row.tech === "electron");
  const out: Record<string, unknown> = { window: w.suite ? "suite" : "owner (read only)", point: g.point, role: g.role, subrole: g.subrole, manualAccessibilitySet: g.manualAccessibilitySet };
  if (g.point === null) {
    // Why the hit test found nothing (run 1e: GitHub Desktop on the MacBook, KokoBrain, WhatsApp).
    out.frame = rectText((await ctx.kh.frame(w.id)).frame);
    out.tried = g.tried.map((t) => `${Math.round(t.x)},${Math.round(t.y)} ${t.role ?? "no role"}, top window ${t.topWindow ?? "none"}: ${t.verdict}`);
    out.koko = await kokoPlace(ctx, w.id).catch((e: unknown) => `no answer: ${errorText(e)}`);
  }
  if (w.suite && g.point !== null && kind === "titlebar") {
    const torn = await verifyDrag(ctx, app, w.id, g.point, made, out);
    if (app === "chrome") out.tabTearOff = torn === null ? "no: the drag did not tear a tab off" : `yes: window ${torn}`;
  }
  return out;
}

const hasPoint = (fact: unknown): boolean => typeof fact === "object" && fact !== null && (fact as { point?: unknown }).point != null;

function summary(facts: Record<string, unknown>): string {
  const found = Object.entries(facts).filter(([, v]) => hasPoint(v)).map(([k]) => k);
  return `grab point found for ${found.length} of ${Object.keys(facts).length}: ${found.join(", ") || "none"}`;
}

export const p07: Probe = {
  id: "P07",
  question: "Grab points per app (Herdr, GitHub Desktop, VS Code, Chrome's tab strip, kitty decorations, Claude, KokoBrain, WhatsApp)",
  records:
    "`kh windows grab <id> --kind titlebar` for each app's window (`--electron` for Electron apps, the AXManualAccessibility write listed), and `--kind edge:right` for kitty and Todoist. For suite-owned windows only (Chrome's is a new window in the owner's Chrome): a verify-follow drag by the found point, and a drag from Chrome's tab strip. Per app, record the point or none, the role, and whether the drag followed; an owner window off every display is recorded as off screen. No point: the frame, every candidate kh tried with its verdict, and koko's workspace for the window. A drag that does not follow: how the window trailed the cursor, what moved (the window or a torn-off tab), and the same drag with the follow checked at its last step",
  consumers: ["08", "10", "12", "13"],
  touches: ["suite-windows", "owner-read"],
  async run(ctx) {
    const made: OwnedWindow[] = [];
    const facts: Record<string, unknown> = {};
    try {
      for (const app of titlebarApps) facts[`${app} titlebar`] = await grabOne(ctx, app, "titlebar", made).catch((e: unknown) => `no answer: ${errorText(e)}`);
      for (const app of edgeApps) facts[`${app} edge:right`] = await grabOne(ctx, app, "edge:right", made).catch((e: unknown) => `no answer: ${errorText(e)}`);
    } finally {
      for (const w of made) if (!w.cameWithLaunch) await closeProbeWindow(ctx, w).catch(() => undefined);
      for (const a of ctx.apps.owned()) if (made.some((w) => w.pid === a.pid)) await quitProbeApp(ctx, a).catch(() => undefined);
    }
    return { answered: Object.keys(facts).length > 0, summary: summary(facts), facts };
  },
  mergeFacts: { answered: hasPoint, summary },
};
