// P01: whether koko's Carbon hotkeys fire when kh posts the modifiers on the key events only (R2 F1). The mode
// that works 3 of 3 is used for the rest of the probe run, and becomes KEY_MODIFIER_EVENTS in kh.ts.
import type { ModifierEvents } from "../../drivers/kh";
import { shownWorkspace } from "../../oracles/state";
import { closeProbeWindow, desk, linesSince, noAnswer, sinkOn, type Probe } from "../kit";

const perMode = 3;
// kh.ts's `lineCapMs`: a line later than this is a miss for the run.
const capMs = 2_000;
// After a miss, how much longer the probe waits to tell a late line from one that never came (probe run 1e).
const lateMs = 1_000;
const beforeMs = 1_000;

type Press = { came: string; lines: string[] };

export const p01: Probe = {
  id: "P01",
  question: "Carbon hotkeys from flags-only events",
  records:
    "For 3 re-assert presses (`kh keys post --global --mod-events flags`) with the sink in front: whether `hotkey switchToNumber <n>` appeared, and its latency. On any miss, the same 3 with `--mod-events flags-changed`. The mode that worked 3 of 3 becomes `KEY_MODIFIER_EVENTS` in `kh.ts`. Per press: whether the line came within 2 s, later (logged late, or logged in time and read late), or not within 3 s, and the events-log lines from 1 s before the press to the end of its wait",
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
    const presses: Partial<Record<ModifierEvents, Press[]>> = {};
    try {
      for (const mode of ["flags", "flags-changed"] as const) {
        const latencies: (number | null)[] = [];
        const pressed: Press[] = [];
        for (let i = 0; i < perMode; i++) {
          await ctx.kh.focus(sink.cg);
          const mark = ctx.events.mark();
          await ctx.kh.postGlobalWith(`ctrl+alt+cmd+${n}`, mode);
          const inTime = await ctx.events.waitFor(line, { after: mark, capMs });
          if (!inTime) await ctx.events.waitFor(line, { after: mark, capMs: lateMs });
          const at = linesSince(ctx, mark).find((l) => line.test(l.message))?.at;
          const ms = at === undefined ? null : at - mark;
          latencies.push(inTime ? ms : null);
          const came = inTime ? "in time" : ms === null ? `never within ${(capMs + lateMs) / 1000} s` : ms <= capMs ? `logged at ${ms} ms, read after ${capMs / 1000} s` : `late, logged at ${ms} ms`;
          const lines = ctx.events.slice(mark - beforeMs, ctx.events.mark() + 1).map((l) => `${l.at - mark} ms ${l.message}`);
          pressed.push({ came, lines });
        }
        tries[mode] = latencies;
        presses[mode] = pressed;
        if (latencies.every((x) => x !== null)) {
          ctx.kh.useModifierEvents(mode);
          return {
            answered: true,
            summary: `${mode} reached koko 3 of 3 (${latencies.join(", ")} ms); KEY_MODIFIER_EVENTS is "${mode}"`,
            facts: { workspace: n, ...tries, keyModifierEvents: mode, presses },
          };
        }
      }
      return { answered: true, summary: `neither mode reached koko 3 of 3: ${JSON.stringify(tries)}`, facts: { workspace: n, ...tries, keyModifierEvents: null, presses } };
    } finally {
      await closeProbeWindow(ctx, sink).catch(() => undefined);
    }
  },
};
