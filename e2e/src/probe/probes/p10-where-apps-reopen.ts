// P10: where an app the suite launched reopens after it was moved to the AW and quit. Only apps not running at
// the start are launched, so no owner app is ever quit; P12 reads the launch-to-state times this probe takes.
import { until } from "../../core/poll";
import { catalog, type AppKey } from "../../drivers/app-catalog";
import type { OwnedApp } from "../../drivers/registry";
import { quitProbeApp, displayAt, errorText, frameOn, mainWindow, noAnswer, rectText, settledFrame, suiteLaunchable, type CatalogAnswer, type Probe, type ProbeContext } from "../kit";

// Not VS Code: a bare `open -b` runs it on the owner's profile and could restore the owner's recent windows (R3 S4).
const reopenable: AppKey[] = ["github-desktop", "whatsapp", "claude", "chatgpt", "kokobrain", "todoist", "kitty"];

/** ms from now until koko's live state lists a window of `pid`, or null at 15 s. */
export async function msToState(ctx: ProbeContext, pid: number, since: number): Promise<number | null> {
  const r = await ctx.koko.waitState((s) => s.workspaces.some((w) => w.windows.some((x) => x.pid === pid)), `koko to track pid ${pid}`, 15_000);
  return r.ok ? ctx.clock.now() - since : null;
}

export function recordLaunch(ctx: ProbeContext, app: AppKey, ms: number | null): void {
  if (ms === null) return;
  const all = (ctx.shared.get("launchToStateMs") as Record<string, number[]> | undefined) ?? {};
  (all[app] ??= []).push(ms);
  ctx.shared.set("launchToStateMs", all);
}

async function reopenOne(ctx: ProbeContext, app: AppKey): Promise<{ fact: unknown; at: string | null }> {
  const row = catalog[app];
  const displays = await ctx.kh.displays();
  const aw = displays.find((d) => /AW2724HF/i.test(d.name)) ?? displays.find((d) => !d.main);
  if (aw === undefined) return { fact: "no answer: no second display to move the window to", at: null };
  const started = ctx.clock.now();
  const first = await ctx.apps.launch(app, "probe-p10");
  recordLaunch(ctx, app, await msToState(ctx, first.app.pid, started).catch(() => null));
  let second: OwnedApp | null = null;
  try {
    const w = await mainWindow(ctx, first.app.pid);
    if (w === null) return { fact: "no answer: the launch showed no main window", at: null };
    const placed = await ctx.kh.setFrame(w.id, frameOn(aw, 800, 600));
    await ctx.apps.quitOwned(first.app);
    const reopenedAt = ctx.clock.now();
    await ctx.apps.reopen(app);
    // A new visible pid may belong to an app the owner opened after P10 quit its first instance.
    const pid = await until(
      async () => (await ctx.kh.appList()).find((a) => a.bundle === row.bundleId && a.pid !== first.app.pid)?.pid,
      { everyMs: 250, capMs: 15_000, what: `${row.name} to start again`, clock: ctx.clock },
    );
    if (!pid.ok) return { fact: "no answer: open -b started no new process within 15 s", at: null };
    // Only the app driver can register a process from its admitted launch.
    second = ctx.apps.owned().find((a) => a.app === app && a.pid === pid.value) ?? null;
    if (second === null) return { fact: `no answer: the suite did not launch the observed ${row.name} process`, at: null };
    recordLaunch(ctx, app, await msToState(ctx, pid.value, reopenedAt).catch(() => null));
    const win = await mainWindow(ctx, pid.value);
    if (win === null) return { fact: "no answer: the reopened app showed no main window", at: null };
    const frame = await settledFrame(ctx, win.id);
    const on = displayAt(displays, frame)?.name ?? "no display";
    const at = `${on} ${rectText(frame)}`;
    return { fact: { movedTo: rectText(placed), reopenedAt: at, sameFrame: rectText(placed) === rectText(frame) }, at };
  } finally {
    if (second !== null) await quitProbeApp(ctx, second).catch(() => undefined);
  }
}

export const p10: Probe = {
  id: "P10",
  question: "Where each app reopens",
  records:
    "For each app the suite launched itself: AX-move its main window (the largest titled one, once it holds still) to the AW, quit it, `open -b` it. Record which display and frame its main window reopens at",
  consumers: ["14", "10", "12", "15"],
  touches: ["suite-windows", "koko-state"],
  async run(ctx) {
    const list = suiteLaunchable(ctx, reopenable);
    if (list.length === 0) return noAnswer("no answer: every reopenable catalog app was running at the start");
    const facts: Record<string, unknown> = {};
    const apps: NonNullable<CatalogAnswer["apps"]> = {};
    for (const app of list) {
      try {
        const r = await reopenOne(ctx, app);
        facts[app] = r.fact;
        if (r.at !== null) apps[app] = { reopensAt: r.at };
      } catch (e) {
        facts[app] = `no answer: ${errorText(e)}`;
      }
    }
    const placed = Object.entries(apps).map(([k, v]) => `${catalog[k as AppKey].name} at ${v?.reopensAt}`);
    return { answered: placed.length > 0, summary: placed.length === 0 ? "no answer: no app reopened with a window" : placed.join("; "), facts, catalog: { apps } };
  },
};
