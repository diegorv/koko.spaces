// X5 (R2 B13, B15): the events log's numbering after a fresh start, and how many pointer lines one drag writes.
import type { Probe } from "../kit";

export const x5: Probe = {
  id: "X5",
  question: "Events-log counts (R2 B13, B15)",
  records: "The `#n` of the `launched` line after the fresh start, and how many `pointer` lines one drag writes",
  consumers: ["03", "10"],
  touches: ["owner-read"],
  async run(ctx) {
    const launched = ctx.events.lines().find((l) => l.event.type === "processed" && l.event.kind === "launched");
    const n = launched !== undefined && launched.event.type === "processed" ? launched.event.n : null;
    const perDrag = (ctx.shared.get("pointerLinesPerDrag") as number[] | undefined) ?? [];
    return {
      answered: n !== null || perDrag.length > 0,
      summary: `the launched line is ${n === null ? "not in the log" : `#${n}`}; pointer lines per drag: ${perDrag.length === 0 ? "no drag ran" : perDrag.join(", ")}`,
      facts: { launchedN: n, pointerLinesPerDrag: perDrag },
    };
  },
};
