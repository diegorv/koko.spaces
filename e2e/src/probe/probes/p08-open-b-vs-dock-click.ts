// P08: whether `open -b` (the suite's reopen) gives koko the same events as a Dock click, in normal and in
// build mode. Only an app the suite launched itself is reopened, activated and quit.
import { catalog, type AppKey } from "../../drivers/app-catalog";
import { quitProbeApp, closeProbeWindow, axRoot, axWalk, desk, desktopCall, errorText, linesSince, noAnswer, sinkOn, suiteLaunchable, waitMs, type Probe, type ProbeContext } from "../kit";

const candidates: AppKey[] = ["claude", "chatgpt", "todoist", "kokobrain", "whatsapp", "github-desktop"];

async function dockClick(ctx: ProbeContext, app: AppKey): Promise<void> {
  const dock = axRoot(await desktopCall(ctx, ["snapshot", "--app", "Dock", "--surface", "dock", "-i"]));
  const item = dock === null ? undefined : [...axWalk(dock)].find((n) => n.name === catalog[app].name && n.ref_id !== undefined);
  if (item?.ref_id === undefined) throw new Error(`no Dock item named ${catalog[app].name}`);
  await desktopCall(ctx, ["click", item.ref_id]);
}

/** Each way in, with the events-log lines it caused within 1.5 s. */
async function ways(ctx: ProbeContext, app: AppKey): Promise<Record<string, unknown>> {
  const out: Record<string, unknown> = {};
  const acts: [string, () => Promise<unknown>][] = [
    ["open -b", () => ctx.apps.reopen(app)],
    ["activate", () => ctx.apps.activate(app)],
    ["Dock click", () => dockClick(ctx, app)],
  ];
  for (const [name, act] of acts) {
    const mark = ctx.events.mark();
    try {
      await act();
      await waitMs(ctx, 1_500);
      out[name] = linesSince(ctx, mark).map((l) => l.message);
    } catch (e) {
      out[name] = `no answer: ${errorText(e)}`;
    }
  }
  return out;
}

const kinds = (v: unknown): string => (Array.isArray(v) ? v.map((m: string) => m.replace(/^#\d+ /, "").split(" ")[0]).join(",") : String(v));

export const p08: Probe = {
  id: "P08",
  question: "`open -a` vs a Dock click",
  records:
    "For a suite-launched app (Claude when not running at the start), in normal mode and in build mode: the events-log lines and their order for `apps.reopen` (`open -b`), `apps.activate`, and an AXPress on its Dock item. Is `open -b` the same `activated` event as the Dock press?",
  consumers: ["08", "11", "15"],
  touches: ["suite-windows", "koko-state"],
  async run(ctx) {
    const app = suiteLaunchable(ctx, candidates)[0];
    if (app === undefined) return noAnswer("no answer: every candidate app was running at the start, so none is the suite's to reopen");
    const launched = await ctx.apps.launch(app, "probe-p08");
    const facts: Record<string, unknown> = { app };
    try {
      facts.normal = await ways(ctx, app);
      try {
        const { aw } = await desk(ctx);
        if (aw?.d === undefined) throw new Error("no AW2724HF for build mode");
        const sink = await sinkOn(ctx, aw.d, "koko-e2e-probe-p08");
        try {
          await ctx.kh.focus(sink.cg);
          await ctx.kh.press("ctrl+alt+cmd+m", { global: true });
          facts.buildMode = await ways(ctx, app);
          await ctx.desktop.press("Done", "Build mode");
        } finally {
          await closeProbeWindow(ctx, sink).catch(() => undefined);
        }
      } catch (e) {
        facts.buildMode = `no answer: ${errorText(e)}`;
      }
    } finally {
      await quitProbeApp(ctx, launched.app).catch(() => undefined);
    }
    const n = facts.normal as Record<string, unknown>;
    const same = kinds(n["open -b"]) === kinds(n["Dock click"]);
    return { answered: true, summary: `${catalog[app].name}: open -b gives ${kinds(n["open -b"]) || "no line"}, a Dock click ${kinds(n["Dock click"]) || "no line"} (${same ? "the same" : "different"})`, facts };
  },
};
