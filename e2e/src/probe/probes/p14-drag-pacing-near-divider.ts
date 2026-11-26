// P14: how divider drags land near koko's magnet (0.40 stays, 0.49 snaps to 1/2, 0.345 to 1/3) at the default
// pacing and at --step-ms 8. It also leaves X1 (a ⇧ title-bar drop) and X5 (pointer lines per drag) their facts.
import type { DisplaySel } from "../../drivers/koko";
import type { KhDrag, KhDragPlan, KhRect } from "../../drivers/kh-types";
import { shownWorkspace } from "../../oracles/state";
import { closeProbeWindow, desk, errorText, isFatalProbeError, keyOf, linesSince, noAnswer, settledFrame, sinkOn, type Probe, type ProbeContext } from "../kit";

const targets = [0.4, 0.49, 0.345];
const pacings: { name: string; stepMs?: number }[] = [{ name: "default" }, { name: "step-ms 8", stepMs: 8 }];

const pointerLines = (ctx: ProbeContext, mark: number) =>
  linesSince(ctx, mark).filter((l) => l.event.type === "processed" && l.event.kind === "pointer").map((l) => l.message);

/**
 * An edge drag of `window`, focused first: window 2, zoned last, is in front and flush against window 1's right
 * edge, and its resize area past its own left edge may take the press (probe run 1c resized nothing; kh refuses
 * `neighbour_in_front`).
 */
export async function dividerDrag(ctx: ProbeContext, window: number, plan: Omit<KhDragPlan, "window" | "kind">): Promise<KhDrag> {
  await ctx.kh.focus(window);
  return ctx.kh.drag({ ...plan, window, kind: "edge" });
}

export const p14: Probe = {
  id: "P14",
  question: "Drag pacing and drop accuracy near the divider magnet",
  records:
    "`koko new --name Probe --display <AW>`, Halves, and two `KokoE2EWindow` windows put in zones 1 and 2 by `koko zone --window`. Divider drags (window 1 focused, its right edge, 2 pt inside) to 0.40 (stays), 0.49 (→ 1/2) and 0.345 (→ 1/3), at the default pacing and at `--step-ms 8`. Record the fraction from `koko state` and from AX, the `#n pointer … effects k` lines per drag, and the dropped edge vs the plan",
  consumers: ["04", "10", "12"],
  touches: ["suite-windows", "koko-state"],
  async run(ctx) {
    const { aw } = await desk(ctx);
    if (aw?.d === undefined) return noAnswer("no answer: no AW2724HF that koko and kh agree on");
    const display = aw.k.id as DisplaySel;
    await ctx.koko.newWorkspace("Probe", display);
    const kokoPid = (await ctx.koko.ping()).pid;
    const w1 = await sinkOn(ctx, aw.d, "koko-e2e-probe-w1");
    const w2 = await sinkOn(ctx, aw.d, "koko-e2e-probe-w2");
    const facts: Record<string, unknown> = {};
    const perDrag: number[] = [];
    try {
      const [k1, k2] = [await keyOf(ctx, w1.cg), await keyOf(ctx, w2.cg)];
      if (k1 === null || k2 === null) return noAnswer("no answer: koko did not track the two probe windows");
      const place = async () => {
        const shown = shownWorkspace(await ctx.koko.state(), display);
        if (shown === undefined) throw new Error("the AW2724HF shows no workspace");
        await ctx.koko.template("Halves", `id:${shown.id}`);
        await ctx.koko.zone(1, k1);
        await ctx.koko.zone(2, k2);
      };
      const vis: KhRect = aw.d.visible;
      const drags: Record<string, unknown>[] = [];
      for (const pacing of pacings) {
        for (const target of targets) {
          try {
            await place();
            const f = await settledFrame(ctx, w1.cg);
            const from = { x: f.x + f.w - 2, y: f.y + f.h / 2 };
            const to = { x: vis.x + target * vis.w, y: from.y };
            const mark = ctx.events.mark();
            const d = await dividerDrag(ctx, w1.cg, { from, to, watchPid: kokoPid, ...(pacing.stepMs === undefined ? {} : { stepMs: pacing.stepMs }) });
            const after = await settledFrame(ctx, w1.cg);
            const ws = shownWorkspace(await ctx.koko.state(), aw.k.id);
            const zones = (ws?.zones ?? []).filter((z) => z.display === aw.k.id || z.display === null).map((z) => ({ number: z.number, x: z.x, width: z.width }));
            const z1 = zones.find((z) => z.number === 1);
            const lines = pointerLines(ctx, mark);
            perDrag.push(lines.length);
            drags.push({
              pacing: pacing.name,
              target,
              zone1: z1 ?? null,
              // koko's zone widths are already fractions of the display.
              kokoFraction: z1 === undefined ? null : Math.round(z1.width * 1000) / 1000,
              axFraction: Math.round(((after.x + after.w - vis.x) / vis.w) * 1000) / 1000,
              droppedEdge: d.droppedFrame === null ? null : d.droppedFrame.x + d.droppedFrame.w,
              plannedEdge: to.x,
              followed: d.followed,
              pointerLines: lines,
            });
          } catch (e) {
            if (isFatalProbeError(e)) throw e;
            drags.push({ pacing: pacing.name, target, answer: `no answer: ${errorText(e)}` });
          }
        }
      }
      facts.drags = drags;
      ctx.shared.set("pointerLinesPerDrag", perDrag);
      // X1: ⇧ held as a real key during a title-bar drag of window 2 into zone 1 drops it free, with no snap.
      try {
        await place();
        const g = await ctx.kh.grab(w2.cg, "titlebar");
        if (g.point === null) throw new Error("no title-bar grab point on the probe window");
        const z1 = await settledFrame(ctx, w1.cg);
        const mark = ctx.events.mark();
        await ctx.kh.drag({ window: w2.cg, from: g.point, to: { x: z1.x + z1.w / 2, y: z1.y + 20 }, kind: "move", shift: "hold", watchPid: kokoPid });
        const placement = (await ctx.koko.state()).workspaces.flatMap((w) => w.windows).find((w) => w.key === k2)?.placement ?? null;
        ctx.shared.set("x1", { placement, endsFree: placement === "free", pointerLines: pointerLines(ctx, mark) });
      } catch (e) {
        if (isFatalProbeError(e)) throw e;
        ctx.shared.set("x1", `no answer: ${errorText(e)}`);
      }
      return { answered: true, summary: drags.map((d) => `${d.pacing} ${d.target} → ${d.kokoFraction ?? d.answer}`).join("; "), facts };
    } finally {
      await closeProbeWindow(ctx, w1).catch(() => undefined);
      await closeProbeWindow(ctx, w2).catch(() => undefined);
    }
  },
};
