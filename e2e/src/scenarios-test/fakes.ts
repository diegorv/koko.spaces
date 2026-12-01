// Test-only: a run's ports for the desk fixtures' self-tests. koko is the real koko driver behind the real
// guard and proc, on a FakeMac whose koko CLI answers from a mutable schema-7 state that rename, new,
// template, variant-add, variant, send, zone and switch change, and `templates` from the built-in and seeded ones
// that `save` adds to; every argv is recorded. kh, the apps driver, desktop and the
// events log are small fakes on the same FakeClock, and the AX frames follow koko's zones.
import { readFileSync, realpathSync } from "node:fs";
import { join } from "node:path";
import { SEED_TEMPLATES } from "../../scenarios/fixtures";
import { until } from "../core/poll";
import type { T } from "../dsl/scenario";
import { catalog, type AppKey } from "../drivers/app-catalog";
import type { Apps } from "../drivers/apps";
import type { Desktop } from "../drivers/desktop";
import type { Kh } from "../drivers/kh";
import type { KhApp, KhControls, KhDisplay, KhDrag, KhDragPlan, KhFocused, KhFrame, KhGrab, KhPoint, KhPost, KhPressTarget, KhRect, KhWindow } from "../drivers/kh-types";
import { createKoko } from "../drivers/koko";
import type { OwnedWindow } from "../drivers/registry";
import { parseMessage, type Events, type LogLine } from "../oracles/events";
import { accordionRect, zoneRect, type Fractions } from "../oracles/frames";
import { parseState, type KokoState, type KWindow, type KWorkspace } from "../oracles/state";
import { settleDerived } from "../safety/fake-desk";
import { FakeMac } from "../safety/fake-mac";
import type { SafetyPort } from "../safety/session";

export const MB = "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0";
export const AW = "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0";

/** macOS's view of arrangement A: the sanity table's frames before koko's 54 pt inset. */
export const khDisplays: KhDisplay[] = [
  { cgId: 1, uuid: MB.slice(0, -2), main: true, builtIn: true, name: "Built-in Retina Display", frame: { x: 0, y: 0, w: 1470, h: 956 }, visible: { x: 0, y: 33, w: 1470, h: 857 } },
  { cgId: 2, uuid: AW.slice(0, -2), main: false, builtIn: false, name: "AW2724HF", frame: { x: -242, y: -1080, w: 1920, h: 1080 }, visible: { x: -242, y: -1050, w: 1920, h: 1050 } },
];

/** Captured owner geometry. These readings are independent of the catalogue's layout resolver. */
export const awMainDisplays: KhDisplay[] = [
  { cgId: 2, uuid: AW.slice(0, -2), main: true, builtIn: false, name: "AW2724HF", frame: { x: 0, y: 0, w: 1920, h: 1080 }, visible: { x: 0, y: 30, w: 1920, h: 984 } },
  { cgId: 1, uuid: MB.slice(0, -2), main: false, builtIn: true, name: "Built-in Retina Display", frame: { x: -1470, y: 711, w: 1470, h: 956 }, visible: { x: -1470, y: 744, w: 1470, h: 923 } },
];

/** A fake schema-6 reply with the two original workspaces numbered as in AW-main first launch. */
export function awMainState(base: KokoState): KokoState {
  const s = structuredClone(base);
  for (const k of s.displays) {
    const d = awMainDisplays.find(x => k.id === `${x.uuid}#0`)!;
    k.isMain = d.main;
    k.frame = { x: d.frame.x, y: d.frame.y, width: d.frame.w, height: d.frame.h };
    k.visibleFrame = { x: d.visible.x, y: d.visible.y + 54, width: d.visible.w, height: d.visible.h - 54 };
  }
  s.displays.reverse();
  for (const ws of s.workspaces) {
    if (ws.number === 1 || ws.number === 2) {
      const n = ws.number === 1 ? 2 : 1;
      if (ws.name === `Workspace ${ws.number}`) ws.name = `Workspace ${n}`;
      ws.number = n;
    }
  }
  return s;
}

/** koko's key of the display whose frame holds the centre of `r`, or null. */
const displayKeyAt = (displays: KhDisplay[], r: KhRect): string | null => {
  const cx = r.x + r.w / 2;
  const cy = r.y + r.h / 2;
  const d = displays.find((x) => cx >= x.frame.x && cx < x.frame.x + x.frame.w && cy >= x.frame.y && cy < x.frame.y + x.frame.h);
  return d === undefined ? null : `${d.uuid}#0`;
};

const testdata = join(import.meta.dir, "testdata");
export const stateFile = (name: "fresh" | "morning" | "midday" | "after-call" | "after-notes" | "coding" | "owner-split"): KokoState => parseState(readFileSync(join(testdata, `state-${name}.json`), "utf8"));

const inset = 54;
const builtIn: Record<string, { zones: Fractions[]; accordions: { zone: number; direction: "horizontal" | "vertical" }[] }> = {
  Halves: { zones: [{ x: 0, y: 0, w: 0.5, h: 1 }, { x: 0.5, y: 0, w: 0.5, h: 1 }], accordions: [] },
  Full: { zones: [{ x: 0, y: 0, w: 1, h: 1 }], accordions: [] },
  "60 / 40": { zones: [{ x: 0, y: 0, w: 0.6, h: 1 }, { x: 0.6, y: 0, w: 0.4, h: 1 }], accordions: [] },
  Priority: { zones: [{ x: 0, y: 0, w: 0.6, h: 1 }, { x: 0.6, y: 0, w: 0.4, h: 0.5 }, { x: 0.6, y: 0.5, w: 0.4, h: 0.5 }], accordions: [] },
};
const toKh = (r: { x: number; y: number; width: number; height: number }): KhRect => ({ x: r.x, y: r.y, w: r.width, h: r.height });
type Frac = { x: number; y: number; width: number; height: number };
const overlap = (a: Frac, b: Frac): number =>
  Math.max(0, Math.min(a.x + a.width, b.x + b.width) - Math.max(a.x, b.x)) * Math.max(0, Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y));
/** The zone of `zones` that overlaps `z` most, the first of equal ones (koko's `zone(overlappingMost:)`). */
const mostOverlapping = <Z extends Frac>(zones: Z[], z: Frac): Z | undefined =>
  zones.reduce<Z | undefined>((best, x) => (best === undefined || overlap(x, z) > overlap(best, z) + 1e-9 ? x : best), undefined);
const pidOf: Partial<Record<AppKey, number>> = { vscode: 70001, chrome: 53631, claude: 18905 };

/** The events log a fake koko writes to, on the run's clock. */
class FakeEvents implements Events {
  readonly buffer: LogLine[] = [];
  constructor(private readonly clock: FakeMac["clock"]) {}
  emit(message: string): void {
    this.buffer.push({ at: this.clock.now(), message, raw: message, event: parseMessage(message) });
  }
  async start(): Promise<void> {}
  async stop(): Promise<void> {}
  mark = (): number => this.clock.now();
  lines = (): LogLine[] => [...this.buffer];
  slice = (from: number, to: number): LogLine[] => this.buffer.filter((l) => l.at >= from && l.at < to);
  async waitFor(pattern: RegExp, w: { after: number; capMs: number }): Promise<boolean> {
    const seen = await until(async () => (this.buffer.some((l) => l.at >= w.after && pattern.test(l.message)) ? true : undefined), { everyMs: 100, capMs: w.capMs, what: String(pattern), clock: this.clock });
    return seen.ok;
  }
}

export class FakeRun {
  readonly mac = new FakeMac();
  readonly clock = this.mac.clock;
  state: KokoState;
  /** windowID → AX frame; zoned windows follow their zone after every mutation. */
  readonly frames = new Map<number, KhRect>();
  /** kh, apps and safety calls, as short lines. */
  readonly calls: string[] = [];
  /** Where a new window of each app opens; the MacBook when not listed. */
  opensOn: Partial<Record<AppKey, "MB" | "AW">> = {};
  /** The templates the fake seed holds; `koko save` adds the owner's after them. */
  seedTemplates = SEED_TEMPLATES;
  /** The state a fresh start leaves. */
  freshState: () => KokoState = () => this.displays === awMainDisplays ? awMainState(stateFile("fresh")) : stateFile("fresh");
  readonly events: FakeEvents;
  private rev: number;
  private nextId = 900;
  private readonly guard;
  private readonly bin: string;

  constructor(start: KokoState, readonly displays = khDisplays) {
    this.state = start;
    this.rev = Number(start.revision?.split(":")[1] ?? 1);
    this.events = new FakeEvents(this.clock);
    this.guard = { backupHeld: true, pendingDir: this.mac.paths.pending, ownerStateLive: false };
    this.bin = realpathSync(this.mac.paths.kokoCli);
    this.mac.koko.state = () => {
      this.activate();
      return JSON.stringify(settleDerived({ ...this.state, revision: `68444:${this.rev}` }));
    };
    this.mac.koko.reply = (args) => this.reply(args);
    this.layout();
  }

  readonly koko = () => createKoko({ proc: this.mac.proc(() => this.guard), clock: this.clock, paths: this.mac.paths });

  /** The koko mutations sent, as `send 3 --window 41`, without the program and `--json`. */
  mutations(): string[] {
    return this.kokoArgv().map((a) => a.filter((x) => x !== "--json").join(" "));
  }
  /** Every koko mutation argv after the program, `--json` included. */
  kokoArgv(): string[][] {
    return this.mac.calls.filter((c) => c[0] === this.bin && c[2] === "--json").map((c) => c.slice(1));
  }

  windows(): KWindow[] {
    return this.state.workspaces.flatMap((w) => w.windows);
  }

  t(): T {
    const koko = this.koko();
    return {
      clock: this.clock,
      ports: { koko, kh: this.kh, apps: this.apps, desktop: this.desktop, events: this.events, safety: this.safety },
      note: () => {},
      settled: () => {},
      spawns: () => 0,
      runDir: this.mac.home,
      cut: () => {},
    };
  }

  readonly safety: SafetyPort = {
    paths: this.mac.paths,
    seed: () => ({ barTopInset: inset, focusBorderColor: null }),
    seeded: () => ({ schemaVersion: 1, barTopInset: inset, templates: this.seedTemplates }),
    seedTemplates: SEED_TEMPLATES,
    freshStart: async (o) => {
      this.calls.push(`freshStart launch ${o.launch}`);
      this.state = this.freshState();
      this.layout();
      if (o.launch) this.launched();
    },
    launch: async () => {
      this.calls.push("launch");
      this.launched();
    },
    ping: async () => "{}",
    state: async () => JSON.stringify(settleDerived(this.state)),
    persist: async () => {},
  };

  private launched(): void {
    this.events.emit("#1 launched queued 1 displays changed effects 0");
    this.clock.advance(300);
    this.events.emit("#2 observed queued 1 displays same effects 0");
  }

  /**
   * The keys the fake kh posted, each with the display koko had focused and the window koko's front window there
   * is (its workspace's most recently focused member): `ctrl+alt+cmd+n on <display key> for <windowID | none>`.
   */
  readonly posts: string[] = [];
  /** Keys, panel presses and drags in the order they were made: `ctrl+alt+cmd+m`, `press Done`, `drag 105`. */
  readonly gestures: string[] = [];
  /** Where each drag grabbed, in order. */
  readonly dragFrom: KhPoint[] = [];
  /** The "Build mode" panel's frame, listed by `kh windows controls` while ⌃⌥⌘M has build mode on. */
  panelFrame: KhRect = { x: 485, y: 99, w: 500, h: 450 };
  private building = false;
  /** koko's own CG windows (overlay, HUD, border), listed for koko's pid. */
  kokoWindows: KhWindow[] = [];
  /** `<workspace id>:<variant name>` → where that variant last had each window: a zone number, or free. */
  private readonly memory = new Map<string, Map<number, number | "free">>();
  /** Workspace id → window key of its most recently focused member, the window ⌃⌥⌘F-n acts on. */
  private readonly lastFocused = new Map<number, number>();
  /** What macOS reports a moment after kh raises a window or koko focuses one, applied once the clock reaches `at`. */
  private landings: { at: number; apply: () => void }[] = [];
  /** The window `kh focused` reads: the one kh focused or the apps driver opened last, none after arming. */
  private front: number | null = null;
  private armed = false;
  /** The app activation a closed sink leaves pending, applied once the clock reaches `at`. */
  private activation: { at: number; display: string } | null = null;

  private activate(now = false): void {
    const due = this.landings.filter((l) => now || l.at <= this.clock.now());
    this.landings = this.landings.filter((l) => !due.includes(l));
    for (const l of due) l.apply();
    if (this.activation === null || (!now && this.clock.now() < this.activation.at)) return;
    this.state.focusedDisplay = this.activation.display;
    this.front = null;
    this.activation = null;
  }

  readonly kh = {
    ensureArmed: async (): Promise<boolean> => {
      if (this.armed) return false;
      this.armed = true;
      // Closing the canary's sink lets macOS activate an app on the other display about 15 ms later (live run 2:
      // #20 observed at 32.241, #21 activated at 32.255), after ensureArmed has returned.
      this.activation = { at: this.clock.now() + 15, display: this.state.focusedDisplay === MB ? AW : MB };
      return true;
    },
    press: async (combo: string, target: KhPressTarget): Promise<KhPost> => {
      if ((await this.kh.ensureArmed()) && "window" in target && target.window !== undefined) await this.kh.focus(target.window.id);
      // The fake's calls take no time, a real post comes well over 15 ms after arming: the activation has landed.
      this.activate(true);
      const shown = this.state.displays.find((d) => d.id === this.state.focusedDisplay)?.activeWorkspace;
      const key = shown === undefined || shown === null ? undefined : this.lastFocused.get(shown);
      this.posts.push(`${combo} on ${this.state.focusedDisplay} for ${this.windows().find((w) => w.key === key)?.windowID ?? "none"}`);
      this.gestures.push(combo);
      if (combo === "ctrl+alt+cmd+m") this.building = !this.building;
      return { ok: true, combo, keyCode: 0, flags: [], via: "hid", postedAt: this.clock.now(), focused: null, manualAccessibilitySet: false, focusRead: null };
    },
    focus: async (id: number): Promise<KhFocused> => {
      const w = this.windows().find((x) => x.windowID === id);
      if (w === undefined) throw new Error(`fake kh: no window ${id}`);
      // Raising the window already in front posts no activation and no focus change, so koko's focus stays
      // (live run 2 run 4: after `koko send`, `#39 observed … effects 0` and no `activated`; Issue 34).
      if (this.front === id) return { app: w.app, bundle: w.bundleId, pid: w.pid, window: id, element: null };
      // The window comes in front at once; koko's activation line follows a moment later (live: #20 observed at
      // 32.241, #21 activated at 32.255) and makes it its workspace's most recently focused member.
      this.front = id;
      this.landings.push({
        at: this.clock.now() + 15,
        apply: () => {
          this.state.focusedDisplay = w.display;
          const home = this.byKey(w.key)?.in;
          if (home !== undefined) this.lastFocused.set(home.id, w.key);
        },
      });
      return { app: w.app, bundle: w.bundleId, pid: w.pid, window: id, element: null };
    },
    focused: async (): Promise<KhFocused> => {
      this.activate();
      return { app: null, bundle: null, pid: null, window: this.front, element: null };
    },
    displays: async () => this.displays,
    windows: async (o: { pid?: number; titles?: boolean } = {}): Promise<KhWindow[]> =>
      this.windows()
        .filter((w) => o.pid === undefined || w.pid === o.pid)
        .map((w): KhWindow => ({ id: w.windowID, pid: w.pid, bundle: w.bundleId, layer: 0, onscreen: true, alpha: 1, frame: this.frames.get(w.windowID) ?? { x: 0, y: 0, w: 0, h: 0 }, ...(o.titles ? { title: w.title } : {}) }))
        .concat(this.kokoWindows.filter((w) => o.pid === undefined || w.pid === o.pid)),
    frame: async (id: number): Promise<KhFrame> => ({ id, frame: this.frames.get(id) ?? { x: 0, y: 0, w: 0, h: 0 }, minimized: false, axFound: this.frames.has(id) }),
    /**
     * An AX move. One that centres a tracked window on another display than its own is put back, as koko does
     * with a move that is not its own drag (docs/spec/displays.md, "A window moved to another display").
     */
    setFrame: async (id: number, r: { x: number; y: number; w?: number; h?: number }): Promise<KhRect> => {
      this.calls.push(`kh setFrame ${id}`);
      const was = this.frames.get(id) ?? { x: 0, y: 0, w: 0, h: 0 };
      const next = { x: r.x, y: r.y, w: r.w ?? was.w, h: r.h ?? was.h };
      const own = this.windows().find((w) => w.windowID === id)?.display;
      if (own !== undefined && displayKeyAt(this.displays, next) !== own) return was;
      this.frames.set(id, next);
      return next;
    },
    appList: async (): Promise<KhApp[]> => [...new Map(this.windows().map((w) => [w.pid, { pid: w.pid, bundle: w.bundleId, name: w.app, activationPolicy: "regular" as const }])).values()],
    controls: async (): Promise<KhControls[]> => (this.building ? [{ title: "Build mode", frame: this.panelFrame, fields: [], buttons: ["Done"] }] : []),
    /** A title-bar point 6 pt down, at 80 % of the width (one of kh's candidates). */
    grab: async (id: number): Promise<KhGrab> => {
      const f = this.frames.get(id) ?? { x: 0, y: 0, w: 0, h: 0 };
      return { point: { x: f.x + 0.8 * f.w, y: f.y + 6 }, role: "AXGroup", subrole: null, tried: [], manualAccessibilitySet: false };
    },
    drag: async (plan: KhDragPlan): Promise<KhDrag> => {
      this.gestures.push(`drag ${plan.window}`);
      this.dragFrom.push(plan.from);
      return { ok: true, followed: true, timeline: [], droppedFrame: null, shiftPhases: [] };
    },
  } as unknown as Kh;

  readonly apps = {
    /** The ⌘Tab stand-in: the app's lowest-key window comes in front and its display takes the focus. */
    activate: async (app: AppKey): Promise<string> => {
      this.calls.push(`apps activate ${app}`);
      const w = this.windows()
        .filter((x) => x.bundleId === catalog[app].bundleId)
        .sort((a, b) => a.key - b.key)[0];
      if (w === undefined) throw new Error(`fake apps: no ${app} window`);
      this.front = w.windowID;
      this.state.focusedDisplay = w.display;
      const home = this.byKey(w.key)?.in;
      if (home !== undefined) this.lastFocused.set(home.id, w.key);
      return `activated ${catalog[app].name} (⌘Tab stand-in)`;
    },
    ensureVSCodeProject: async (name: string) => this.apps.newWindow("vscode", name),
    newWindow: async (app: AppKey, name: string): Promise<OwnedWindow> => {
      this.calls.push(`apps newWindow ${app} ${name}`);
      return this.open(app, catalog[app].title(name));
    },
    launch: async (app: AppKey, name = "launch") => {
      this.calls.push(`apps launch ${app}`);
      const w = this.open(app, name);
      return { app: { app, pid: w.pid, lstart: w.lstart, launchedBySuite: true as const }, windows: [{ ...w, cameWithLaunch: true }] };
    },
  } as unknown as Apps;

  readonly desktop = {
    press: async (name: string): Promise<void> => {
      this.gestures.push(`press ${name}`);
      if (name === "Done") this.building = false;
    },
  } as unknown as Desktop;

  /**
   * A new free window of `app` in the workspace shown where `opensOn` says, centred there. It opens in front,
   * and koko's next observation hands it the keyboard, so its display becomes the focused one.
   */
  private open(app: AppKey, title: string): OwnedWindow {
    const side = this.opensOn[app] ?? "MB";
    const key = side === "MB" ? MB : AW;
    const ws = this.shownOn(key);
    const id = this.nextId++;
    const pid = pidOf[app] ?? 80000 + id;
    const w: KWindow = { app: catalog[app].name, bundleId: catalog[app].bundleId, display: key, visibility: "shown", title, placement: "free", zone: null, zoneNumber: null, key: Math.max(0, ...this.windows().map((x) => x.key)) + 1, windowID: id, pid, leftAlone: false };
    ws.windows.push(w);
    const d = this.displays.find((x) => x.builtIn === (side === "MB")) as KhDisplay;
    this.frames.set(id, { x: d.visible.x + (d.visible.w - 800) / 2, y: d.visible.y + 200, w: 800, h: 600 });
    this.front = id;
    this.state.focusedDisplay = key;
    this.lastFocused.set(ws.id, w.key);
    this.rev++;
    return { app, cg: id, pid, lstart: "Tue Nov 24 10:00:00 2026", title, cameWithLaunch: false };
  }

  /**
   * koko's focus of a display: the most recently focused member of the workspace it shows, else the one with the
   * lowest key, which becomes the most recently focused member. macOS raises it a moment later.
   */
  private focusEffect(displayKey: string): void {
    const ws = this.shownOn(displayKey);
    const kept = ws.windows.find((w) => w.key === this.lastFocused.get(ws.id));
    const member = kept ?? [...ws.windows].sort((a, b) => a.key - b.key)[0];
    if (member === undefined) return;
    this.lastFocused.set(ws.id, member.key);
    if (this.front === member.windowID) return;
    this.landings.push({ at: this.clock.now() + 15, apply: () => void (this.front = member.windowID) });
  }

  private shownOn(displayKey: string): KWorkspace {
    const id = this.state.displays.find((d) => d.id === displayKey)?.activeWorkspace;
    const ws = this.state.workspaces.find((w) => w.id === id);
    if (ws === undefined) throw new Error(`fake run: ${displayKey} shows no workspace`);
    return ws;
  }

  private bySel(sel: string): KWorkspace | undefined {
    if (/^\d+$/.test(sel)) return this.state.workspaces.find((w) => w.number === Number(sel));
    return this.state.workspaces.find((w) => w.name.toLowerCase() === sel.toLowerCase());
  }

  private byKey(key: number): { w: KWindow; in: KWorkspace } | undefined {
    for (const s of this.state.workspaces) {
      const w = s.windows.find((x) => x.key === key);
      if (w !== undefined) return { w, in: s };
    }
    return undefined;
  }

  /** Every zoned window of a shown workspace at its zone's frame, stacked by key in an accordion zone. */
  private layout(): void {
    for (const d of this.state.displays) {
      const ws = this.state.workspaces.find((w) => w.id === d.activeWorkspace);
      const mac = this.displays.find((x) => d.id.startsWith(`${x.uuid}#`));
      if (ws === undefined || mac === undefined) continue;
      const display = { uuid: mac.uuid ?? "", cgId: mac.cgId ?? 0, main: mac.main, name: mac.name, frame: { x: mac.frame.x, y: mac.frame.y, width: mac.frame.w, height: mac.frame.h }, visible: { x: mac.visible.x, y: mac.visible.y, width: mac.visible.w, height: mac.visible.h } };
      for (const z of ws.zones) {
        const stack = ws.windows.filter((w) => w.zone === z.id).sort((a, b) => a.key - b.key);
        const rect = zoneRect(display, inset, { x: z.x, y: z.y, w: z.width, h: z.height });
        stack.forEach((w, i) => this.frames.set(w.windowID, toKh(z.accordion === null ? rect : accordionRect(rect, i, stack.length, z.accordion))));
      }
      for (const w of ws.windows) {
        w.display = d.id;
        const f = this.frames.get(w.windowID);
        const cx = f === undefined ? Number.NaN : f.x + f.w / 2;
        const cy = f === undefined ? Number.NaN : f.y + f.h / 2;
        const on = cx >= mac.frame.x && cx < mac.frame.x + mac.frame.w && cy >= mac.frame.y && cy < mac.frame.y + mac.frame.h;
        if (w.placement === "free" && !on) this.frames.set(w.windowID, { x: mac.visible.x + 100, y: mac.visible.y + inset + 100, w: f?.w ?? 800, h: f?.h ?? 600 });
      }
    }
    // A workspace no display shows is parked: every window of it far off every display.
    const shown = new Set(this.state.displays.map((d) => d.activeWorkspace));
    for (const ws of this.state.workspaces.filter((x) => !shown.has(x.id))) {
      for (const w of ws.windows) {
        const f = this.frames.get(w.windowID);
        if (f !== undefined) this.frames.set(w.windowID, { ...f, x: 100_000, y: 100_000 });
      }
    }
  }

  private reply(args: string[]): { stdout: string; exit: number } | null {
    const [cmd, json, ...rest] = args;
    if (cmd === "templates" && args.length === 1) {
      const shape = (builtIn: boolean) => (x: { name: string; zones: Fractions[]; accordions: { zone: number; direction: "horizontal" | "vertical" }[] }) => ({
        builtIn,
        name: x.name,
        zones: x.zones.map((f, i) => ({ accordion: x.accordions.find((m) => m.zone === i + 1)?.direction ?? null, height: f.h, number: i + 1, width: f.w, x: f.x, y: f.y })),
      });
      const list = [...Object.entries(builtIn).map(([name, x]) => shape(true)({ name, ...x })), ...this.seedTemplates.map(shape(false))];
      return { stdout: `${JSON.stringify(list)}\n`, exit: 0 };
    }
    if (json !== "--json") return null;
    const error = (code: string, msg: string, exit: number) => ({ stdout: `${JSON.stringify({ error: { choices: [], code, message: msg }, ok: false })}\n`, exit });
    const zonesOf = (display: string, fr: Fractions[], marks: { zone: number; direction: "horizontal" | "vertical" }[]) => {
      let id = Math.max(0, ...this.state.workspaces.flatMap((w) => w.zones.map((z) => z.id))) + 1;
      return fr.map((f, i) => ({ id: id++, number: i + 1, display, x: f.x, y: f.y, width: f.w, height: f.h, accordion: marks.find((m) => m.zone === i + 1)?.direction ?? null, apps: [] as string[] }));
    };
    const zoneCopy = (ws: KWorkspace) => ws.zones.map((z) => ({ accordion: z.accordion, apps: [...z.apps], height: z.height, number: z.number, width: z.width, x: z.x, y: z.y }));
    /** The active variant holds the current zones and seats (there is no Save). */
    const variantOf = (ws: KWorkspace) => {
      const active = ws.variants.find((v) => v.active);
      if (active === undefined) ws.variants = [{ active: true, name: "Variant 1", number: 1, zones: zoneCopy(ws) }];
      else active.zones = zoneCopy(ws);
    };
    const placements = (ws: KWorkspace) =>
      new Map(ws.windows.map((w) => [w.key, w.placement === "zone" ? (ws.zones.find((z) => z.id === w.zone)?.number ?? ("free" as const)) : ("free" as const)]));
    const remember = (ws: KWorkspace) => {
      const active = ws.variants.find((v) => v.active);
      if (active !== undefined) this.memory.set(`${ws.id}:${active.name}`, placements(ws));
    };
    if (cmd === "rename") {
      const ws = this.bySel(rest[0] ?? "");
      if (ws === undefined) return error("no_such_workspace", `No workspace ${rest[0]}`, 3);
      ws.name = rest[1] ?? "";
    } else if (cmd === "new") {
      const name = rest[rest.indexOf("--name") + 1] ?? "";
      const display = rest[rest.indexOf("--display") + 1] ?? "";
      const d = this.state.displays.find((x) => x.id === display);
      if (d === undefined) return error("no_such_display", `No display ${display}`, 3);
      const used = new Set(this.state.workspaces.map((w) => w.number));
      let number = 1;
      while (used.has(number)) number++;
      const ws: KWorkspace = { id: Math.max(...this.state.workspaces.map((w) => w.id)) + 1, number, preferredDisplay: null, name, windows: [], zones: zonesOf(display, builtIn.Halves?.zones ?? [], []), variants: [], waiting: [] };
      variantOf(ws);
      this.state.workspaces.push(ws);
      d.activeWorkspace = ws.id;
    } else if (cmd === "template") {
      const name = rest[0] ?? "";
      const ws = this.bySel(rest[rest.indexOf("--workspace") + 1] ?? "");
      const tpl = builtIn[name] ?? this.seedTemplates.find((x) => x.name === name);
      if (ws === undefined) return error("no_such_workspace", "No such workspace", 3);
      if (tpl === undefined) return error("no_such_template", `No template ${name}`, 3);
      const display = ws.zones[0]?.display ?? MB;
      const old = ws.zones;
      ws.zones = zonesOf(display, tpl.zones, tpl.accordions);
      // Windows and seats go to the new zone that overlaps their old one most; joined seat lists keep the old order.
      for (const z of old) {
        const to = mostOverlapping(ws.zones, z);
        for (const app of z.apps) if (to !== undefined && !to.apps.includes(app)) to.apps.push(app);
      }
      for (const w of ws.windows) {
        const was = old.find((z) => z.id === w.zone);
        const z = was === undefined ? undefined : mostOverlapping(ws.zones, was);
        w.zone = z?.id ?? null;
        w.placement = z === undefined ? "free" : "zone";
      }
      variantOf(ws);
    } else if (cmd === "variant-add") {
      const name = rest[0] ?? "";
      const ws = this.bySel(rest[rest.indexOf("--workspace") + 1] ?? "");
      if (ws === undefined) return error("no_such_workspace", "No such workspace", 3);
      variantOf(ws);
      remember(ws);
      const from = ws.variants.find((v) => v.active);
      this.memory.set(`${ws.id}:${name}`, new Map(this.memory.get(`${ws.id}:${from?.name}`) ?? []));
      for (const v of ws.variants) v.active = false;
      ws.variants.push({ active: true, name, number: ws.variants.length + 1, zones: zoneCopy(ws) });
    } else if (cmd === "variant") {
      const sel = rest[0] ?? "";
      const ws = this.bySel(rest[rest.indexOf("--workspace") + 1] ?? "");
      if (ws === undefined) return error("no_such_workspace", "No such workspace", 3);
      const to = ws.variants.find((v) => v.name.toLowerCase() === sel.toLowerCase() || String(v.number) === sel);
      if (to === undefined) return error("no_such_variant", `No variant ${sel}`, 3);
      remember(ws);
      for (const v of ws.variants) v.active = v === to;
      const display = ws.zones[0]?.display ?? MB;
      ws.zones = zonesOf(display, to.zones.map((z) => ({ x: z.x, y: z.y, w: z.width, h: z.height })), to.zones.flatMap((z) => (z.accordion === null ? [] : [{ zone: z.number, direction: z.accordion }])));
      for (const [i, z] of ws.zones.entries()) z.apps = [...(to.zones[i]?.apps ?? [])];
      // Each window goes where the variant remembers it, else to its app's seat there, else it stays free.
      const memory = this.memory.get(`${ws.id}:${to.name}`);
      for (const w of ws.windows) {
        const kept = memory?.get(w.key);
        const z = kept === undefined ? ws.zones.find((x) => x.apps.includes(w.bundleId)) : kept === "free" ? undefined : ws.zones.find((x) => x.number === kept);
        w.zone = z?.id ?? null;
        w.placement = z === undefined ? "free" : "zone";
      }
    } else if (cmd === "send" && rest[1] === "--window") {
      const found = this.byKey(Number(rest[2]));
      const target = this.bySel(rest[0] ?? "");
      if (found === undefined) return error("no_such_window", `No window ${rest[2]}`, 3);
      if (target === undefined) return error("no_such_workspace", `No workspace ${rest[0]}`, 3);
      found.in.windows.splice(found.in.windows.indexOf(found.w), 1);
      // `sendWindow` focuses nothing and sets no most recently focused member; the source loses its own.
      if (this.lastFocused.get(found.in.id) === found.w.key) this.lastFocused.delete(found.in.id);
      const seat = target.zones.find((z) => z.apps.includes(found.w.bundleId));
      found.w.placement = seat === undefined ? "free" : "zone";
      found.w.zone = seat?.id ?? null;
      target.windows.push(found.w);
    } else if (cmd === "zone" && rest[1] === "--window") {
      const found = this.byKey(Number(rest[2]));
      if (found === undefined) return error("no_such_window", `No window ${rest[2]}`, 3);
      if (!this.state.displays.some((d) => d.activeWorkspace === found.in.id)) return error("refused", "The window's workspace is not shown", 4);
      const z = found.in.zones.find((x) => x.number === Number(rest[0]));
      if (z === undefined) return error("no_such_zone", `No zone ${rest[0]}`, 3);
      found.w.placement = "zone";
      found.w.zone = z.id;
      // Outside build mode only `--seat` seats, and an app sits in one zone (docs/spec/build-mode-and-templates.md, "Seats").
      if (rest.includes("--seat")) {
        for (const other of found.in.zones) other.apps = other.apps.filter((a) => a !== found.w.bundleId);
        z.apps.push(found.w.bundleId);
      }
      variantOf(found.in);
    } else if (cmd === "switch" && rest[1] === "--display") {
      const target = this.bySel(rest[0] ?? "");
      const d = this.state.displays.find((x) => x.id === rest[2]);
      if (target === undefined || d === undefined) return error("no_such_workspace", `No workspace ${rest[0]}`, 3);
      const changes = d.activeWorkspace !== target.id;
      d.activeWorkspace = target.id;
      // A switch with --display focuses that display, as a re-assert does (R2 §1b), and the workspace it shows
      // only when that changes: a switch to the shown one focuses no window.
      this.state.focusedDisplay = d.id;
      if (changes) this.focusEffect(d.id);
    } else if (cmd === "save") {
      const name = rest[0] ?? "";
      const ws = this.bySel(rest[rest.indexOf("--workspace") + 1] ?? "");
      if (ws === undefined) return error("no_such_workspace", "No such workspace", 3);
      const taken = this.seedTemplates.findIndex((x) => x.name.toLowerCase() === name.toLowerCase());
      if (taken !== -1 && !rest.includes("--overwrite")) return error("refused", "Another template has this name.", 4);
      const zones = [...ws.zones].sort((a, b) => a.number - b.number);
      const tpl = { name, zones: zones.map((z) => ({ x: z.x, y: z.y, w: z.width, h: z.height })), accordions: zones.flatMap((z) => (z.accordion === null ? [] : [{ zone: z.number, direction: z.accordion }])) };
      this.seedTemplates = taken === -1 ? [...this.seedTemplates, tpl] : this.seedTemplates.map((x, i) => (i === taken ? { ...tpl, name: x.name } : x));
      // A settings write moves no revision (docs/spec/cli.md, "koko save").
      const reply = { acted: {}, app: "0.4.0 (57)", changed: true, display: null, dryRun: false, ended: [], focusOnly: false, messages: [], ok: true, protocol: 1, revision: `68444:${this.rev}`, workspace: null };
      return { stdout: `${JSON.stringify(reply)}\n`, exit: 0 };
    } else if (cmd === "focus-display") {
      const d = this.state.displays.find((x) => x.id === rest[0]);
      if (d === undefined) return error("no_such_display", `No display ${rest[0]}`, 3);
      this.state.focusedDisplay = d.id;
      this.focusEffect(d.id);
    } else return null;
    this.rev++;
    this.layout();
    const reply = { acted: {}, app: "0.4.0 (57)", changed: true, display: null, dryRun: false, ended: [], focusOnly: false, messages: [], ok: true, protocol: 1, revision: `68444:${this.rev}`, workspace: null };
    return { stdout: `${JSON.stringify(reply)}\n`, exit: 0 };
  }
}
