// X4 (spec, Oracles; R2 B1, B2): koko's visible frame sits the seeded bar inset below macOS's, per display.
import { khDisplayOf, noAnswer, type Probe } from "../kit";

export const x4: Probe = {
  id: "X4",
  question: "The inset (spec, Oracles; R2 B1, B2)",
  records: "Per display: `koko state` `visibleFrame.y` minus `kh displays` `visible.y` equals the seeded `barTopInset` (54)",
  consumers: ["03"],
  touches: ["owner-read"],
  async run(ctx) {
    const [state, displays] = await Promise.all([ctx.koko.state(), ctx.kh.displays()]);
    const seeded = ctx.barTopInset ?? null;
    const per = state.displays.map((k) => {
      const d = khDisplayOf(displays, k);
      const inset = d === undefined ? null : k.visibleFrame.y - d.visible.y;
      return { display: k.name ?? k.id, inset, equalsSeed: seeded !== null && inset === seeded };
    });
    if (per.length === 0) return noAnswer("no answer: koko lists no display");
    const all = per.every((p) => p.equalsSeed);
    return { answered: true, summary: `${all ? "every display" : "not every display"} is inset by the seeded ${seeded ?? "unknown"} pt: ${per.map((p) => `${p.display} ${p.inset ?? "?"}`).join(", ")}`, facts: { seeded, displays: per } };
  },
};
