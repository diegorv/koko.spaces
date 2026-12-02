// The invariants checked after every step (spec §Oracles "Desk invariants after every step"; D1 §3):
// nothing parked is visible, no window is off every display, Herdr and T3 Code still run, and no owner
// window moved unless the step meant it to. Windows are named by app, bundle id and window id, never title.
import { fail, pass, type Verdict } from "../dsl/scenario";
import { actualText, isParked, misses, overlap, rectText, type MacDisplay } from "./frames";
import { join, type MacWindow } from "./join";
import type { KokoState, KWindow, Rect } from "./state";

export type DeskInputs = {
  state: KokoState;
  displays: MacDisplay[];
  windows: MacWindow[];
  /** Window ids the suite opened (Issue 05). */
  owned: Set<number>;
  /** The scenario's bundle ids. */
  mayMove: string[];
  /** Herdr and T3 Code, with the pid and start time Issue 05's preflight read. */
  protectedApps: { bundleId: string; pid: number; lstart: string }[];
  alive(pid: number, lstart: string): Promise<boolean>;
};

/** The rows `check` returns, in its order. */
export const deskCheckNames = ["desk.parked-not-visible", "desk.on-some-display", "desk.protected-apps-running", "desk.owner-windows-still"] as const;

const protectedNames: Record<string, string> = {"dev.herdr.app": "Herdr", "com.t3tools.t3code": "T3 Code" };
/** koko's own windows (its focus border sits at the normal level and follows the focused window) are never the owner's. */
const kokoBundle = "dev.diegorv.koko-spaces";
const seenBy = "kh windows and koko state";
const stillTolerance = 2;

const nameOf = (mac: MacWindow, k?: KWindow): string => {
  const bundle = k?.bundleId ?? mac.bundle;
  return `${k?.app ?? bundle ?? "an unknown app"} (${bundle ?? "no bundle id"}) window ${mac.id}`;
};
const offDisplays = (frame: Rect, displays: MacDisplay[]): boolean =>
  !displays.some((d) => overlap(frame.x, frame.x + frame.width, d.frame.x, d.frame.x + d.frame.width) > 2 && overlap(frame.y, frame.y + frame.height, d.frame.y, d.frame.y + d.frame.height) > 2);

export function createDesk(): { check(inputs: DeskInputs): Promise<{ name: string; verdict: Verdict }[]> } {
  /** Each owner window's last frame while it was shown or unmanaged. */
  const last = new Map<number, Rect>();

  return {
    async check(i) {
      const joined = join(i.state, i.windows);
      const shownIds = new Set(i.state.displays.map((d) => d.activeWorkspace));
      const hidden = [...joined.byKey.values()].filter((x) => !shownIds.has(x.workspace));
      const hiddenIds = new Set(hidden.map((x) => x.koko.windowID));
      const kokoById = new Map([...joined.byKey.values()].map((x) => [x.koko.windowID, x.koko]));

      // Minimized windows are those macOS lists off screen: `MacWindow` has no minimized flag.
      const visible = i.state.showingAll ? [] : hidden.filter((x) => x.mac !== null && x.mac.onscreen && !x.koko.leftAlone && !isParked(x.mac.frame, i.displays));
      const parkedV = {
        expected: "every window of a hidden workspace is parked, at most a 2 pt sliver inside any visible frame (minimized and left-alone windows and show all exempt)",
        actual: i.state.showingAll
          ? "show all is on"
          : visible.length === 0
            ? `${hidden.length} windows of hidden workspaces, none visible`
            : visible.map((x) => `${nameOf(x.mac as MacWindow, x.koko)} is visible at ${rectText((x.mac as MacWindow).frame)}`).join("; "),
        seenBy,
      };

      const off = i.windows.filter((w) => w.layer === 0 && w.onscreen && !hiddenIds.has(w.id) && offDisplays(w.frame, i.displays));
      const offV = {
        expected: "every on-screen window overlaps some display by more than 2 pt both ways",
        actual: off.length === 0 ? "every window is on a display" : off.map((w) => `${nameOf(w, kokoById.get(w.id))} is off every display at ${rectText(w.frame)}`).join("; "),
        seenBy,
      };

      const gone: string[] = [];
      for (const p of i.protectedApps) {
        if (!(await i.alive(p.pid, p.lstart))) gone.push(`${protectedNames[p.bundleId] ?? p.bundleId} (${p.bundleId}) pid ${p.pid} is not running with its start time ${p.lstart}`);
      }
      const aliveV = {
        expected: "Herdr and T3 Code run with the pids and start times preflight saw",
        actual: gone.length === 0 ? `${i.protectedApps.map((p) => protectedNames[p.bundleId] ?? p.bundleId).join(" and ") || "none listed"} running` : gone.join("; "),
        seenBy: "ps -o lstart",
      };

      // Judged per window against its last shown frame, so a switch that parks owner windows is no move.
      const movedText: string[] = [];
      for (const w of i.windows) {
        const k = kokoById.get(w.id);
        const bundle = k?.bundleId ?? w.bundle;
        if (w.layer !== 0 || i.owned.has(w.id) || bundle === kokoBundle || (bundle !== null && i.mayMove.includes(bundle)) || hiddenIds.has(w.id)) continue;
        const before = last.get(w.id);
        last.set(w.id, w.frame);
        if (before === undefined) continue;
        if (misses(w.frame, before, stillTolerance).length > 0) movedText.push(`${nameOf(w, k)} moved: ${actualText(w.frame, before, stillTolerance)}`);
      }
      const stillV = {
        expected: "no owner window of a shown workspace, nor an unmanaged one, moved more than 2 pt since the last step",
        actual: movedText.length === 0 ? "none moved" : movedText.join("; "),
        seenBy,
        tolerance: `±${stillTolerance} pt`,
      };

      return [
        { name: "desk.parked-not-visible", verdict: visible.length === 0 ? pass(parkedV) : fail(parkedV) },
        { name: "desk.on-some-display", verdict: off.length === 0 ? pass(offV) : fail(offV) },
        { name: "desk.protected-apps-running", verdict: gone.length === 0 ? pass(aliveV) : fail(aliveV) },
        { name: "desk.owner-windows-still", verdict: movedText.length === 0 ? pass(stillV) : fail(stillV) },
      ];
    },
  };
}
