import { describe, expect, test } from "bun:test";
import { FakeClock } from "../core/clock";
import type { AxNode, ProbeContext } from "./kit";
import { doesNotFitOnOwnerWindow } from "./probes/p05-hud-text-by-ax";
import { statusItems } from "./probes/p06-status-item-per-display";
import { dividerDrag } from "./probes/p14-drag-pacing-near-divider";
import type { KhDragPlan } from "../drivers/kh-types";

// The shape `agent-desktop snapshot --app koko.spaces --surface menu-bar-extras -i --include-bounds` returned on
// the owner's Mac (live run 1, 2026-11-24): the item under a root menu, and every menu row with bounds too.
const menuBarExtras = (): AxNode => ({
  role: "menu",
  bounds: { x: 683, y: -1077, width: 64, height: 24 },
  children: [
    {
      role: "menuitem",
      name: "koko.spaces, 1 | 2",
      ref_id: "@s:e1",
      bounds: { x: 683, y: -1077, width: 64, height: 24 },
      children: [
        {
          role: "menu",
          name: "koko.spaces",
          bounds: { x: 0, y: 956, width: 0, height: 0 },
          children: [
            { role: "menuitem", name: "Workspace 1 · 0 windows", ref_id: "@s:e2", bounds: { x: 683, y: -1053, width: 220, height: 22 } },
            { role: "menuitem", name: "Rename…", ref_id: "@s:e9", bounds: { x: 683, y: -900, width: 220, height: 22 } },
          ],
        },
      ],
    },
  ],
});

describe("probe bodies", () => {
  test("P06 counts the root's own status items, not the rows of the menu under them", () => {
    expect(statusItems(menuBarExtras()).map((n) => n.name)).toEqual(["koko.spaces, 1 | 2"]);
    const two = menuBarExtras();
    two.children?.push({ role: "menuitem", name: "koko.spaces, 1 | 2", bounds: { x: 477, y: 4.5, width: 64, height: 24 } });
    expect(statusItems(two)).toHaveLength(2);
    // An item without a size on screen is not one the owner can see.
    expect(statusItems({ role: "menu", children: [{ role: "menuitem", name: "x", bounds: { x: 0, y: 0, width: 0, height: 0 } }] })).toEqual([]);
  });

  test("P05's Doesn't fit moves the owner's GitHub Desktop by key only, watches the zone, and sends it back to its workspace and zone", async () => {
    const calls: string[] = [];
    // The owner's GitHub Desktop sits in zone 26 (number 2) of workspace 2 on the AW; the MacBook shows workspace 5.
    const state = {
      displays: [
        { id: "MB#0", isMain: true, activeWorkspace: 20 },
        { id: "AW#0", isMain: false, activeWorkspace: 2 },
      ],
      workspaces: [
        { id: 2, number: 2, zones: [{ id: 25, number: 1 }, { id: 26, number: 2 }], windows: [{ key: 308, bundleId: "com.github.GitHubClient", zone: 26 }] },
        { id: 20, number: 5, zones: [{ id: 80, number: 1 }, { id: 81, number: 2 }], windows: [] },
      ],
    };
    const koko = {
      state: async () => state,
      send: async (n: number, key: number) => void calls.push(`send ${n} --window ${key}`),
      zone: async (n: number, key: number) => void calls.push(`zone ${n} --window ${key}`),
    };
    const apps = { launch: async () => void calls.push("launch"), quitOwned: async () => void calls.push("quit") };
    const ctx = { koko, apps, ownerMoves: [] as string[], clock: new FakeClock(0) } as unknown as ProbeContext;
    const facts = await doesNotFitOnOwnerWindow(ctx, "MB#0", async (act) => {
      calls.push("watch start");
      await act();
      calls.push("watch end");
      return { seenByAx: false };
    });
    expect(facts).toEqual({ seenByAx: false });
    expect(calls).toEqual(["send 5 --window 308", "watch start", "zone 2 --window 308", "watch end", "send 2 --window 308", "zone 2 --window 308"]);
    expect(ctx.ownerMoves).toEqual(['GitHub Desktop (key 308): sent to workspace 5 for "Doesn\'t fit", then back to workspace 2, zone 2']);

    // Not running: nothing is moved.
    const none = { ...ctx, koko: { ...koko, state: async () => ({ ...state, workspaces: [{ ...state.workspaces[1] }] }) }, ownerMoves: [] } as unknown as ProbeContext;
    calls.length = 0;
    expect(await doesNotFitOnOwnerWindow(none, "MB#0", async () => ({}))).toBe("not exercised: koko tracks no GitHub Desktop window");
    expect(calls).toEqual([]);
  });

  test("P14 focuses window 1 before each divider drag, so window 2's resize area past its left edge is behind it", async () => {
    const calls: string[] = [];
    const kh = {
      focus: async (id: number) => void calls.push(`focus ${id}`),
      drag: async (plan: KhDragPlan) => {
        calls.push(`drag ${plan.window} ${plan.kind} from ${plan.from.x} step-ms ${plan.stepMs ?? "default"}`);
        return { ok: true, followed: true, timeline: [], droppedFrame: null, shiftPhases: [] };
      },
    };
    const ctx = { kh } as unknown as ProbeContext;
    await dividerDrag(ctx, 41, { from: { x: 716, y: -531.5 }, to: { x: 526, y: -531.5 }, watchPid: 900, stepMs: 8 });
    expect(calls).toEqual(["focus 41", "drag 41 edge from 716 step-ms 8"]);
  });
});
