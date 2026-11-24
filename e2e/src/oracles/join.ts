// koko's windows joined to the windows macOS lists, by CoreGraphics window id (owner decision 8, R2 C4).
// No title join here: matching a relaunched app's window by bundle id and title is Issue 06's re-homing.
import type { KokoState, KWindow, Rect } from "./state";

/** One window as `kh windows` prints it (D1 §2b), titles left out. */
export type MacWindow = { id: number; pid: number; bundle: string | null; layer: number; onscreen: boolean; frame: Rect };

export type Joined = {
  /** `pid-mismatch` is a stale binding, `unsure` two koko windows naming one id: the judge gives CHECK. */
  status: "joined" | "pid-mismatch" | "missing" | "unsure";
  koko: KWindow;
  /** The id of the koko workspace holding the window. */
  workspace: number;
  mac: MacWindow | null;
};

export function join(state: KokoState, macWindows: MacWindow[]): { byKey: Map<number, Joined>; unmanaged: MacWindow[] } {
  const macById = new Map(macWindows.map((w) => [w.id, w]));
  const named = new Map<number, number>();
  for (const w of state.workspaces.flatMap((ws) => ws.windows)) named.set(w.windowID, (named.get(w.windowID) ?? 0) + 1);

  const byKey = new Map<number, Joined>();
  for (const ws of state.workspaces) {
    for (const w of ws.windows) {
      const m = macById.get(w.windowID) ?? null;
      const status = (named.get(w.windowID) ?? 0) > 1 ? "unsure" : m === null ? "missing" : m.pid === w.pid ? "joined" : "pid-mismatch";
      byKey.set(w.key, { status, koko: w, workspace: ws.id, mac: m });
    }
  }
  return { byKey, unmanaged: macWindows.filter((m) => m.layer === 0 && !named.has(m.id)) };
}
