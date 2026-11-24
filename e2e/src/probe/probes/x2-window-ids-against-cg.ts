// X2 (R2 §6.12): every window koko tracks is in the CG window list with the same pid, so the join oracle holds.
import type { Probe } from "../kit";

export const x2: Probe = {
  id: "X2",
  question: "`windows[].windowID` against the CG list (R2 §6.12)",
  records: "Every tracked window's `windowID` and `pid` from `koko state` are found in `kh windows list` with the same pid",
  consumers: ["03", "06"],
  touches: ["owner-read"],
  async run(ctx) {
    const [state, cg] = await Promise.all([ctx.koko.state(), ctx.kh.windows({})]);
    const tracked = state.workspaces.flatMap((w) => w.windows);
    const byId = new Map(cg.map((w) => [w.id, w.pid]));
    const missing = tracked.filter((w) => !byId.has(w.windowID)).map((w) => `${w.app ?? w.bundleId} ${w.windowID}`);
    const otherPid = tracked.filter((w) => byId.has(w.windowID) && byId.get(w.windowID) !== w.pid).map((w) => `${w.app ?? w.bundleId} ${w.windowID}: koko ${w.pid}, CG ${byId.get(w.windowID)}`);
    return {
      answered: true,
      summary: `${tracked.length} tracked windows: ${tracked.length - missing.length - otherPid.length} match, ${missing.length} missing from the CG list, ${otherPid.length} with another pid`,
      facts: { tracked: tracked.length, missing, otherPid },
    };
  },
};
