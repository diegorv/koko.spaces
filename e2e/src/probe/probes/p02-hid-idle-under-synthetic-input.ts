// P02: what the HID idle time reads after the suite's own input, so the owner watch never takes the suite's
// keys for the owner's (R3 S2-6). The run stops at the first owner-input alarm, so reaching P02 means none so far.
import { closeProbeWindow, desk, noAnswer, sinkOn, waitMs, type Probe, type ProbeContext } from "../kit";

const offsets = [100, 1_000, 3_000];

async function readings(ctx: ProbeContext, input: () => Promise<unknown>): Promise<{ afterMs: number; hidIdleS: number }[]> {
  await input();
  const start = ctx.clock.now();
  const out: { afterMs: number; hidIdleS: number }[] = [];
  for (const at of offsets) {
    await waitMs(ctx, Math.max(0, at - (ctx.clock.now() - start)));
    out.push({ afterMs: ctx.clock.now() - start, hidIdleS: (await ctx.kh.session()).hidIdleS });
  }
  return out;
}

export const p02: Probe = {
  id: "P02",
  question: "HID idle time under synthetic input (no false owner-input aborts)",
  records:
    "`kh session` `hidIdleS` at +0.1, +1 and +3 s after a `kh keys post` and after a `kh mouse move`, and whether synthetic events reset it. The count of owner-input alarms raised by Issue 02's watch and by `kh`'s in-call check during the whole probe run (expected 0)",
  consumers: ["02", "04", "18"],
  touches: ["suite-windows"],
  async run(ctx) {
    const { aw, main } = await desk(ctx);
    const d = main?.d ?? aw?.d;
    if (d === undefined) return noAnswer("no answer: kh lists no display koko knows");
    const sink = await sinkOn(ctx, d, "koko-e2e-probe-p02");
    try {
      await ctx.kh.focus(sink.cg);
      const key = await readings(ctx, () => ctx.kh.press("a", { window: { id: sink.cg } }));
      const at = await ctx.kh.frame(sink.cg);
      const move = await readings(ctx, () => ctx.kh.movePointer({ x: at.frame.x + at.frame.w / 2, y: at.frame.y + at.frame.h / 2 }));
      const resets = (r: { hidIdleS: number }[]) => (r[0]?.hidIdleS ?? 99) < 0.5;
      return {
        answered: true,
        summary: `a posted key ${resets(key) ? "resets" : "does not reset"} HID idle, a mouse move ${resets(move) ? "resets" : "does not reset"} it; 0 owner-input alarms so far`,
        facts: { afterKey: key, afterMouseMove: move, keyResets: resets(key), moveResets: resets(move), ownerInputAlarms: 0 },
      };
    } finally {
      await closeProbeWindow(ctx, sink).catch(() => undefined);
    }
  },
};
