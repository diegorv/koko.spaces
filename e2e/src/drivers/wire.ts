// Builds the drivers together, and gives Issue 04's hotkeys-armed gate its real parts: koko's pid from
// `ping`, the events oracle's line wait, a KokoE2EWindow sink on the focused display, and the ⌃⌥⌘ digit of
// the workspace that display already shows (a re-assert that moves no window, R3 S1-1).
import type { OwnerWatch } from "../safety/owner";
import type { Clock } from "../core/clock";
import type { Proc } from "../core/proc";
import type { EventsPort } from "../dsl/runner";
import { shownWorkspace, type KokoState } from "../oracles/state";
import { createApps, type Apps } from "./apps";
import { createDesktop, type Desktop } from "./desktop";
import { createKh, type Kh } from "./kh";
import type { HotkeyArming, KhDisplay, KhRect } from "./kh-types";
import type { Ping } from "./koko";
import { createRegistry, type Entry } from "./registry";

declare module "../dsl/scenario" {
  interface Ports {
    kh?: Kh;
    apps?: Apps;
    desktop?: Desktop;
  }
}

const sinkTitle = "koko-e2e-sink";
const sinkSize = { w: 400, h: 300 };
const sinkInset = 40;

/** koko's display for a `kh displays` one: its key starts with the display's UUID. */
const kokoDisplayOf = (state: KokoState, d: KhDisplay) => state.displays.find((k) => d.uuid !== null && k.id.startsWith(`${d.uuid}#`));

/** A sink frame near the top-left of the visible frame, kept inside it. */
function sinkFrame(visible: KhRect): KhRect {
  const w = Math.min(sinkSize.w, visible.w);
  const h = Math.min(sinkSize.h, visible.h);
  return { x: visible.x + Math.min(sinkInset, visible.w - w), y: visible.y + Math.min(sinkInset, visible.h - h), w, h };
}

export type Drivers = ReturnType<typeof makeDrivers>;

/**
 * `run.runsDir` is the reports folder (safety/paths.ts `runs`). `restore` is the run's restore file
 * (safety/restore.ts `RestoreFile.putRegistry`): every registry entry is on disk before its call returns.
 */
export function makeDrivers<K extends { ping(): Promise<Ping>; state(): Promise<KokoState> }>(o: {
  run: { proc: Proc; clock: Clock; runsDir: string; tmpRoot?: string };
  runId: string;
  owner?: Pick<OwnerWatch, "abort" | "assertActive" | "assertMayPost">;
  restore: { putRegistry(entries: Entry[]): Promise<void> };
  koko: K;
  events: EventsPort;
}) {
  const { proc, clock } = o.run;
  const arming: HotkeyArming = {
    kokoPid: async () => (await o.koko.ping()).pid,
    waitLine: (line, afterMs, capMs) => o.events.waitFor(line, { after: afterMs, capMs }),
    async sink() {
      const [displays, state] = await Promise.all([kh.displays(), o.koko.state()]);
      const focused = displays.find((d) => kokoDisplayOf(state, d)?.id === state.focusedDisplay) ?? displays.find((d) => d.main);
      if (focused === undefined) throw new Error("kh displays lists no display for the hotkey sink");
      const w = await apps.newWindow("koko-e2e-window", sinkTitle, { frame: sinkFrame(focused.visible) });
      return {
        id: w.cg,
        async close() {
          await apps.closeWindow(w);
        },
      };
    },
    async reassert(display) {
      const state = await o.koko.state();
      const k = kokoDisplayOf(state, display);
      const n = k === undefined ? undefined : shownWorkspace(state, k.id)?.number;
      // Only workspaces 1–9 have a ⌃⌥⌘ digit.
      if (n === undefined || n === null || n < 1 || n > 9) return null;
      return { combo: `ctrl+alt+cmd+${n}`, line: new RegExp(`^hotkey switchToNumber ${n}\\b`) };
    },
  };
  const kh = createKh({ proc, clock, arming, owner: o.owner });
  const registry = createRegistry({ proc, kh, persist: (entries) => o.restore.putRegistry(entries), runId: o.runId, clock, tmpRoot: o.run.tmpRoot, assertActive: o.owner?.assertActive });
  const apps = createApps({ proc, kh, registry, clock, assertActive: o.owner?.assertActive });
  const desktop = createDesktop({ proc, runsDir: o.run.runsDir, runId: o.runId });
  return { koko: o.koko, kh, apps, desktop, registry };
}
