// P01: whether koko's Carbon hotkeys fire when kh posts the modifiers on the key events only (R2 F1). The mode
// that works 3 of 3 is used for the rest of the probe run, and becomes KEY_MODIFIER_EVENTS in kh.ts.
import type { ModifierEvents } from "../../drivers/kh";
import { shownWorkspace } from "../../oracles/state";
import { desk, linesSince, noAnswer, sinkOn, type Probe } from "../kit";

const presses = 3;

export const p01: Probe = {
  id: "P01",
  question: "Carbon hotkeys from flags-only events",
  records:
    "For 3 re-assert presses (`kh keys post --global --mod-events flags`) with the sink in front: whether `hotkey switchToNumber <n>` appeared, and its latency. On any miss, the same 3 with `--mod-events flags-changed`. The mode that worked 3 of 3 becomes `KEY_MODIFIER_EVENTS` in `kh.ts`",
  consumers: ["04", "08–16"],
  touches: ["suite-windows", "koko-state"],
  async run(ctx) {
    const { state, displays } = await desk(ctx);
    const k = state.displays.find((d) => d.id === state.focusedDisplay) ?? state.displays.find((d) => d.isMain);
    const d = k === undefined ? undefined : displays.find((x) => x.uuid !== null && k.id.startsWith(`${x.uuid}#`));
    if (k === undefined || d === undefined) return noAnswer("no answer: koko and kh agree on no display for the sink");
    const n = shownWorkspace(state, k.id)?.number;
    if (n === undefined || n === null || n < 1 || n > 9) return noAnswer(`no answer: ${k.name ?? k.id} shows no workspace 1–9 to re-assert`);
    const line = new RegExp(`^hotkey switchToNumber ${n}\\b`);
    const sink = await sinkOn(ctx, d, "koko-e2e-probe-p01");
    const tries: Partial<Record<ModifierEvents, (number | null)[]>> = {};
    try {
      for (const mode of ["flags", "flags-changed"] as const) {
        const latencies: (number | null)[] = [];
        for (let i = 0; i < presses; i++) {
          await ctx.kh.focus(sink.cg);
          const mark = ctx.events.mark();
          await ctx.kh.postGlobalWith(`ctrl+alt+cmd+${n}`, mode);
          const seen = await ctx.events.waitFor(line, { after: mark, capMs: 2_000 });
          const at = seen ? linesSince(ctx, mark).find((l) => line.test(l.message))?.at : undefined;
          latencies.push(at === undefined ? null : at - mark);
        }
        tries[mode] = latencies;
        if (latencies.every((x) => x !== null)) {
          ctx.kh.useModifierEvents(mode);
          return {
            answered: true,
            summary: `${mode} reached koko 3 of 3 (${latencies.join(", ")} ms); KEY_MODIFIER_EVENTS is "${mode}"`,
            facts: { workspace: n, ...tries, keyModifierEvents: mode },
          };
        }
      }
      return { answered: true, summary: `neither mode reached koko 3 of 3: ${JSON.stringify(tries)}`, facts: { workspace: n, ...tries, keyModifierEvents: null } };
    } finally {
      await ctx.apps.closeWindow(sink).catch(() => undefined);
    }
  },
};
