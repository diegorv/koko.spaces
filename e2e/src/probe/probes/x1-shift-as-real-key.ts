// X1 (R2 §6.2): whether ⇧ held as a real key event during a drag reaches koko, so a ⇧-drop ends free.
// P14 runs the drag; this probe reports what it left.
import { noAnswer, type Probe } from "../kit";

export const x1: Probe = {
  id: "X1",
  question: "⇧ as a real key event (R2 §6.2)",
  records: "In P14: a `--shift hold` title-bar drag of window 2 into zone 1 ends free, with a `pointer` line and no snap",
  consumers: ["04", "10", "13"],
  touches: ["suite-windows"],
  async run(ctx) {
    const x = ctx.shared.get("x1");
    if (x === undefined) return noAnswer("no answer: P14 did not run its ⇧ drag");
    if (typeof x === "string") return noAnswer(x);
    const f = x as { placement: string | null; endsFree: boolean; pointerLines: string[] };
    return { answered: true, summary: `the ⇧-held drop ended ${f.placement ?? "untracked"}${f.endsFree ? ", free as expected" : ", not free"}; ${f.pointerLines.length} pointer line(s)`, facts: f };
  },
};
