// X3 (R2 C5): how long koko's `focusedDisplay` takes to follow each way the suite moves the focus.
import { closeProbeWindow, desk, keyOf, noAnswer, sinkOn, type Probe, type ProbeContext } from "../kit";

async function follows(ctx: ProbeContext, display: string, act: () => Promise<unknown>): Promise<number | string> {
  const started = ctx.clock.now();
  await act();
  const r = await ctx.koko.waitState((s) => s.focusedDisplay === display, `focusedDisplay to become ${display}`, 3_000);
  return r.ok ? ctx.clock.now() - started : "did not follow within 3 s";
}

export const x3: Probe = {
  id: "X3",
  question: "Focus latency (R2 C5)",
  records: "ms until `koko state` `focusedDisplay` follows `kh windows focus`, `apps.activate` and `koko focus`",
  consumers: ["08–16"],
  touches: ["suite-windows", "koko-state"],
  async run(ctx) {
    const { aw, main } = await desk(ctx);
    if (aw?.d === undefined || main?.d === undefined) return noAnswer("no answer: X3 needs the MacBook and the AW2724HF");
    // The AW's window is made last, so `apps.activate` (the newest instance) brings it forward.
    const onMain = await sinkOn(ctx, main.d, "koko-e2e-probe-x3-main");
    const onAw = await sinkOn(ctx, aw.d, "koko-e2e-probe-x3-aw");
    try {
      const mainKey = await keyOf(ctx, onMain.cg);
      const facts: Record<string, unknown> = {};
      facts["kh windows focus"] = await follows(ctx, main.k.id, () => ctx.kh.focus(onMain.cg));
      facts["apps.activate"] = await follows(ctx, aw.k.id, () => ctx.apps.activate("koko-e2e-window"));
      facts["koko focus"] = mainKey === null ? "no answer: koko did not track the window" : await follows(ctx, main.k.id, () => ctx.koko.focus(mainKey));
      return { answered: true, summary: Object.entries(facts).map(([k, v]) => `${k} ${typeof v === "number" ? `${v} ms` : v}`).join(", "), facts };
    } finally {
      await closeProbeWindow(ctx, onAw).catch(() => undefined);
      await closeProbeWindow(ctx, onMain).catch(() => undefined);
    }
  },
};
