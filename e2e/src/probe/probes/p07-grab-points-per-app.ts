// P07: where each app's window can be grabbed for a drag, and whether a drag by that point moves the window.
// Owner windows are only read (an AX hit test); only the suite's own windows are dragged.
import { catalog, type AppKey } from "../../drivers/app-catalog";
import type { OwnedWindow } from "../../drivers/registry";
import type { KhGrabKind, KhRect } from "../../drivers/kh-types";
import { displayAt, errorText, mainWindow, rectText, settledFrame, suiteLaunchable, type Probe, type ProbeContext } from "../kit";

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

async function grabOne(ctx: ProbeContext, app: AppKey, kind: KhGrabKind, made: OwnedWindow[]): Promise<unknown> {
  const w = await windowFor(ctx, app, made);
  const row = catalog[app];
  if (w === null) return "not running and not launchable";
  if ("offScreen" in w) return `off screen: the owner's ${row.name} window is at ${rectText(w.offScreen)}, on no display (koko parks a hidden workspace's windows there), so a hit test finds nothing there`;
  const g = await ctx.kh.grab(w.id, kind, row.tech === "electron");
  const out: Record<string, unknown> = { window: w.suite ? "suite" : "owner (read only)", point: g.point, role: g.role, subrole: g.subrole, manualAccessibilitySet: g.manualAccessibilitySet };
  if (w.suite && g.point !== null && kind === "titlebar") {
    const before = await settledFrame(ctx, w.id);
    const d = await ctx.kh.drag({ window: w.id, from: g.point, to: { x: g.point.x - 60, y: g.point.y + 40 }, kind: "move" });
    out.followed = d.followed;
    out.dropped = d.droppedFrame;
    if (d.followed) await ctx.kh.setFrame(w.id, before);
    if (app === "chrome") out.tabTearOff = "not exercised: the suite's Chrome window has one tab, so a tab-strip drag moves the window";
  }
  return out;
}

export const p07: Probe = {
  id: "P07",
  question: "Grab points per app (Herdr, GitHub Desktop, VS Code, Chrome's tab strip, kitty decorations, Claude, KokoBrain, WhatsApp)",
  records:
    "`kh windows grab <id> --kind titlebar` for each app's window (`--electron` for Electron apps, the AXManualAccessibility write listed), and `--kind edge:right` for kitty and Todoist. For suite-owned windows only (Chrome's is a new window in the owner's Chrome): a verify-follow drag by the found point, and a drag from Chrome's tab strip. Per app, record the point or none, the role, and whether the drag followed; an owner window off every display is recorded as off screen",
  consumers: ["08", "10", "12", "13"],
  touches: ["suite-windows", "owner-read"],
  async run(ctx) {
    const made: OwnedWindow[] = [];
    const facts: Record<string, unknown> = {};
    try {
      for (const app of titlebarApps) facts[`${app} titlebar`] = await grabOne(ctx, app, "titlebar", made).catch((e: unknown) => `no answer: ${errorText(e)}`);
      for (const app of edgeApps) facts[`${app} edge:right`] = await grabOne(ctx, app, "edge:right", made).catch((e: unknown) => `no answer: ${errorText(e)}`);
    } finally {
      for (const w of made) if (!w.cameWithLaunch) await ctx.apps.closeWindow(w).catch(() => undefined);
      for (const a of ctx.apps.owned()) if (made.some((w) => w.pid === a.pid)) await ctx.apps.quitOwned(a).catch(() => undefined);
    }
    const found = Object.entries(facts).filter(([, v]) => typeof v === "object" && v !== null && (v as { point?: unknown }).point != null).map(([k]) => k);
    return { answered: Object.keys(facts).length > 0, summary: `grab point found for ${found.length} of ${Object.keys(facts).length}: ${found.join(", ") || "none"}`, facts };
  },
};
