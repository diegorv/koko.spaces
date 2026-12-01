// Test-only: the owner's desk behind a FakeMac, for the re-homing self-tests. koko's state is a mutable
// schema-7 read model that `send`, `zone` and `switch --window/--display` change the way the Contract says,
// and `kh` is a frame store. The real koko driver and guard sit in front of it.
import type { GuardContext } from "../core/guard";
import { createKoko } from "../drivers/koko";
import type { KhFrame, KhRect } from "../drivers/kh-types";
import { mutationLine } from "../fixtures/koko-replies";
import type { KokoState, KWindow, KWorkspace } from "../oracles/state";
import { FakeMac } from "./fake-mac";

export const mainKey = "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0";
export const awKey = "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0";

type Win = Partial<KWindow> & Pick<KWindow, "key" | "windowID" | "pid" | "bundleId">;

const zones = (display: string, ...ids: number[]) =>
  ids.map((id, i) => ({ id, number: i + 1, display, x: i / ids.length, y: 0, width: 1 / ids.length, height: 1, accordion: null, apps: [] }));

const ws = (id: number, number: number | null, name: string, z: KWorkspace["zones"]): KWorkspace => ({ id, number, preferredDisplay: null, name, windows: [], zones: z, variants: [], waiting: [] });

/**
 * Sets what koko derives from the desk, in step with it: each display's workspace number, and each window's
 * visibility (parked when its workspace is hidden and it is not left alone; shown otherwise, and under show all)
 * and zone number. Mutates and returns `state`.
 */
export function settleDerived(state: KokoState): KokoState {
  const shownIDs = new Set(state.displays.map((d) => d.activeWorkspace));
  for (const d of state.displays) d.activeWorkspaceNumber = state.workspaces.find((w) => w.id === d.activeWorkspace)?.number ?? null;
  for (const w of state.workspaces) {
    for (const win of w.windows) {
      win.visibility = shownIDs.has(w.id) || state.showingAll || win.leftAlone ? "shown" : "parked";
      win.zoneNumber = win.zone === null ? null : (w.zones.find((z) => z.id === win.zone)?.number ?? null);
    }
  }
  return state;
}

/**
 * The MacBook shows 1 "Code", the AW shows 2 "Web"; 3 "Dev" and the unnumbered "Notes" are hidden.
 * Code: zones 1–2 (ids 1, 2). Web: zones 1–2 (ids 3, 4). Dev: zones 1–2 (ids 5, 6). Notes: none.
 */
export function deskState(): KokoState {
  return {
    schemaVersion: 11,
    source: "live",
    revision: "68444:13",
    pid: 68444,
    ready: true,
    trust: "trusted",
    focusedDisplay: awKey,
    showingAll: false,
    displays: [
      { id: mainKey, isMain: true, frame: { x: 0, y: 0, width: 1470, height: 956 }, visibleFrame: { x: 0, y: 33, width: 1470, height: 923 }, activeWorkspace: 1, activeWorkspaceNumber: 1, name: null },
      { id: awKey, isMain: false, frame: { x: -242, y: -1080, width: 1920, height: 1080 }, visibleFrame: { x: -242, y: -1050, width: 1920, height: 1050 }, activeWorkspace: 2, activeWorkspaceNumber: 2, name: null },
    ],
    workspaces: [ws(1, 1, "Code", zones(mainKey, 1, 2)), ws(2, 2, "Web", zones(awKey, 3, 4)), ws(3, 3, "Dev", zones(awKey, 5, 6)), ws(4, null, "Notes", [])],
  };
}

export class FakeDesk {
  readonly mac = new FakeMac();
  state: KokoState = deskState();
  /** windowID → its AX frame. */
  readonly frames = new Map<number, KhRect>();
  /** Every koko mutation and kh call, as argv (the stand-in for the run's harness.ndjson). */
  readonly sent: string[][] = [];
  /** A bundle id seated in a workspace's zone: a send of its window there takes that zone. */
  readonly seats: { bundleId: string; wsId: number; zone: number }[] = [];
  /** A refusal for a koko mutation, by its args after the program; null lets it through. */
  refuse: (args: string[]) => { code: string; message: string; exit: number } | null = () => null;
  readonly guard: GuardContext;

  constructor() {
    this.guard = { backupHeld: true, pendingDir: this.mac.paths.pending, ownerStateLive: true };
    this.mac.koko.state = () => JSON.stringify(this.state);
    this.mac.koko.reply = (args) => this.reply(args);
  }

  /** The real koko driver on the FakeMac, behind the real guard. */
  koko() {
    return createKoko({ proc: this.mac.proc(() => this.guard), clock: this.mac.clock, paths: this.mac.paths });
  }

  readonly kh = {
    frame: async (id: number): Promise<KhFrame> => {
      this.sent.push(["kh", "windows", "frame", String(id)]);
      const f = this.frames.get(id);
      return { id, frame: f ?? { x: 0, y: 0, w: 0, h: 0 }, minimized: false, axFound: f !== undefined };
    },
    setFrame: async (id: number, r: { x: number; y: number; w?: number; h?: number }): Promise<KhRect> => {
      this.sent.push(["kh", "windows", "set-frame", String(id), String(r.x), String(r.y), String(r.w), String(r.h)]);
      const now = { x: r.x, y: r.y, w: r.w ?? 0, h: r.h ?? 0 };
      this.frames.set(id, now);
      return now;
    },
  };

  /** Adds a window to workspace `wsId`; `zone` is a zone number of that workspace. */
  put(wsId: number, w: Win & { zoneNumber?: number; frame?: KhRect }): KWindow {
    const target = this.ws(wsId);
    const zone = w.zoneNumber === undefined ? null : (target.zones.find((z) => z.number === w.zoneNumber)?.id ?? null);
    const win: KWindow = {
      app: w.app ?? null,
      bundleId: w.bundleId,
      display: w.display ?? target.zones[0]?.display ?? awKey,
      visibility: this.shown(wsId) ? "shown" : "parked",
      title: w.title ?? null,
      placement: w.placement ?? (zone === null ? "free" : "zone"),
      zone,
      zoneNumber: zone === null ? null : (w.zoneNumber ?? null),
      key: w.key,
      windowID: w.windowID,
      pid: w.pid,
      leftAlone: false,
    };
    target.windows.push(win);
    if (w.frame !== undefined) this.frames.set(w.windowID, w.frame);
    return win;
  }

  ws(id: number): KWorkspace {
    const found = this.state.workspaces.find((w) => w.id === id);
    if (found === undefined) throw new Error(`fake desk: no workspace id ${id}`);
    return found;
  }

  /** The koko mutations sent, as `send 3 --window 41`, without the program and `--json`. */
  mutations(): string[] {
    return this.sent.filter((a) => a[0] === "koko").map((a) => a.slice(1).filter((x) => x !== "--json").join(" "));
  }

  private byKey(key: number): { w: KWindow; in: KWorkspace } | undefined {
    for (const s of this.state.workspaces) {
      const w = s.windows.find((x) => x.key === key);
      if (w !== undefined) return { w, in: s };
    }
    return undefined;
  }

  private bySel(sel: string): KWorkspace | undefined {
    if (sel.startsWith("id:")) return this.state.workspaces.find((w) => w.id === Number(sel.slice(3)));
    if (/^\d+$/.test(sel)) return this.state.workspaces.find((w) => w.number === Number(sel));
    return this.state.workspaces.find((w) => w.name.toLowerCase() === sel.toLowerCase());
  }

  private shown(wsId: number): boolean {
    return this.state.displays.some((d) => d.activeWorkspace === wsId);
  }

  private reply(args: string[]): { stdout: string; exit: number } | null {
    const [cmd, json, a, flag, b] = args;
    if (json !== "--json" || !["send", "zone", "switch"].includes(cmd ?? "")) return null;
    this.sent.push(["koko", ...args]);
    const no = this.refuse(args);
    const error = (code: string, message: string, exit: number) => ({ stdout: `${JSON.stringify({ error: { choices: [], code, message }, ok: false })}\n`, exit });
    if (no !== null) return error(no.code, no.message, no.exit);
    if (cmd === "send" && flag === "--window") {
      const found = this.byKey(Number(b));
      const target = this.bySel(a ?? "");
      if (found === undefined) return error("no_such_window", `No window ${b}`, 3);
      if (target === undefined) return error("no_such_workspace", `No workspace ${a}`, 3);
      found.in.windows.splice(found.in.windows.indexOf(found.w), 1);
      const seat = this.seats.find((s) => s.bundleId === found.w.bundleId && s.wsId === target.id);
      found.w.placement = seat === undefined ? "free" : "zone";
      found.w.zone = seat === undefined ? null : (target.zones.find((z) => z.number === seat.zone)?.id ?? null);
      target.windows.push(found.w);
    } else if (cmd === "zone" && flag === "--window") {
      const found = this.byKey(Number(b));
      if (found === undefined) return error("no_such_window", `No window ${b}`, 3);
      if (!this.shown(found.in.id)) return error("refused", "The window's workspace is not shown", 4);
      const z = found.in.zones.find((x) => x.number === Number(a));
      if (z === undefined) return error("no_such_zone", `No zone ${a}`, 3);
      found.w.placement = "zone";
      found.w.zone = z.id;
    } else if (cmd === "switch" && flag === "--display") {
      const target = this.bySel(a ?? "");
      const d = this.state.displays.find((x) => x.id === b);
      if (target === undefined) return error("no_such_workspace", `No workspace ${a}`, 3);
      if (d === undefined) return error("no_such_display", `No display ${b}`, 3);
      d.activeWorkspace = target.id;
    } else return null;
    settleDerived(this.state);
    return { stdout: `${mutationLine.text}\n`, exit: 0 };
  }
}
