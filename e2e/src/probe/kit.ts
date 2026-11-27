// What every probe of `bun run e2e:probe` shares (Issue 07): its types, and the helpers that keep the probe
// rules (only suite-launched apps are quit, an owner window gets its frame back in the same probe).
import { recover, withCleanup } from "../safety/recovery-scope";
import { Aborted } from "../safety/owner";
import type { Clock } from "../core/clock";
import { stable, until } from "../core/poll";
import type { Proc } from "../core/proc";
import type { AppKey, ProbedApp } from "../drivers/app-catalog";
import { catalog } from "../drivers/app-catalog";
import { isProtected, type Apps } from "../drivers/apps";
import type { Desktop } from "../drivers/desktop";
import { isFatalKhRefusal, type Kh } from "../drivers/kh";
import type { KhDisplay, KhRect, KhWindow } from "../drivers/kh-types";
import { KokoAbort, type Koko } from "../drivers/koko";
import type { OwnedApp, OwnedWindow, StartApp } from "../drivers/registry";
import type { Events } from "../oracles/events";
import type { KDisplay, KokoState } from "../oracles/state";

export type Touch = "koko-state" | "suite-windows" | "owner-window-move" | "owner-read";

/** What the probe adds to `app-catalog.probed.ts`. */
export type CatalogAnswer = {
  apps?: Partial<Record<AppKey, Partial<ProbedApp>>>;
  chrome?: { newWindowWithin10s?: boolean; appleScriptSees?: boolean };
};

export type Answer = { answered: boolean; summary: string; facts: Record<string, unknown>; catalog?: CatalogAnswer };

export type ProbeContext = {
  kh: Kh;
  /** Recheck before enrolling a new owner window for temporary changes and local recovery. */
  assertActive?: () => void;
  apps: Apps;
  desktop: Desktop;
  koko: Koko;
  events: Events;
  clock: Clock;
  proc: Proc;
  /** The apps running when the run started: the suite launches only the others. */
  startApps: StartApp[];
  /** Every owner window a probe moved or resized and put back, one line each, for the report. */
  ownerMoves: string[];
  /** The answers of the probes that ran before this one (P12 reads P10's and P11's launches). */
  answers: ReadonlyMap<string, Answer>;
  /** Facts one probe leaves for a later one (P14 leaves X1's ⇧-drop and X5's pointer lines). */
  shared: Map<string, unknown>;
  /** The `barTopInset` the run seeded (safety/seed.ts), for X4; null when the seed is not known. */
  barTopInset?: number | null;
};

export type Probe = {
  id: string;
  question: string;
  records: string;
  /** The real-e2e Issues that read the answer. */
  consumers: string[];
  touches: Touch[];
  run(ctx: ProbeContext): Promise<Answer>;
  /** Called at every probe boundary, from before the first probe to after the last (P15's sampling). */
  atBoundary?(ctx: ProbeContext, boundary: string): Promise<void>;
  /** Runs after every other probe, so its answer covers the whole run (P15). */
  last?: true;
  /**
   * Set when the probe's facts merge into the committed ones one by one (P07, per app): when this run's fact
   * is not an answer and the committed one is, the committed fact stays, and `summary` restates the Answer
   * from the merged facts.
   */
  mergeFacts?: { answered(fact: unknown): boolean; summary(facts: Record<string, unknown>): string };
};


const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));
export const errorText = message;

/** These errors end the whole run even inside a measurement that tolerates ordinary targeting refusals. */
export const isFatalProbeError = (e: unknown): e is Error => e instanceof Aborted || e instanceof KokoAbort || isFatalKhRefusal(e);

export const noAnswer = (summary: string, facts: Record<string, unknown> = {}): Answer => ({ answered: false, summary, facts });

/**
 * The catalog apps the suite may launch for a reopen or launch probe: not protected, launchable, and not
 * running when the run started, so no owner app is ever quit.
 */
export function suiteLaunchable(ctx: Pick<ProbeContext, "startApps">, keys: readonly AppKey[]): AppKey[] {
  const running = new Set(ctx.startApps.map((a) => a.bundleId));
  return keys.filter((k) => {
    const row = catalog[k];
    return !isProtected(row) && row.launch !== null && row.quit !== "never" && !running.has(row.bundleId);
  });
}

/**
 * Runs `fn` on an owner window and puts its frame back before returning, even when `fn` throws; the move
 * and the frame it was put back to go into `ctx.ownerMoves`.
 */
export async function withOwnerFrame<T>(ctx: Pick<ProbeContext, "kh" | "ownerMoves" | "assertActive">, id: number, label: string, fn: () => Promise<T>): Promise<T> {
  ctx.assertActive?.();
  const before = (await ctx.kh.frame(id)).frame;
  ctx.assertActive?.();
  return withCleanup(fn, async () => {
    const back = await ctx.kh.setFrame(id, before);
    const same = sameRect(back, before);
    ctx.ownerMoves.push(`${label} (window ${id}): changed and put back to ${rectText(before)}${same ? "" : `, but it settled at ${rectText(back)}`}`);
  });
}

export const rectText = (r: KhRect): string => `${Math.round(r.x)},${Math.round(r.y)} ${Math.round(r.w)}×${Math.round(r.h)}`;
export const sameRect = (a: KhRect, b: KhRect, tol = 1): boolean =>
  Math.abs(a.x - b.x) <= tol && Math.abs(a.y - b.y) <= tol && Math.abs(a.w - b.w) <= tol && Math.abs(a.h - b.h) <= tol;

/** The window's frame once two reads 150 ms apart agree, within 2 s. */
export async function settledFrame(ctx: Pick<ProbeContext, "kh" | "clock">, id: number): Promise<KhRect> {
  const r = await stable(async () => (await ctx.kh.frame(id)).frame, { reads: 3, everyMs: 150, capMs: 2_000, same: (a, b) => sameRect(a, b), what: `window ${id}'s frame to settle`, clock: ctx.clock });
  return r.ok ? r.value : (r.last ?? (await ctx.kh.frame(id)).frame);
}

/**
 * The app's main window: its largest titled layer-0 window, once the same window holds the same frame over three
 * reads 150 ms apart, or null at the cap. Not the first window a launch reads: ChatGPT first shows a 1920×30
 * strip, and an Electron app replaces its first window, whose id is gone by the time a probe moves it (run 1d).
 */
export async function mainWindow(ctx: Pick<ProbeContext, "kh" | "clock">, pid: number, capMs = 15_000): Promise<KhWindow | null> {
  const read = async () =>
    (await ctx.kh.windows({ pid, titles: true }))
      .filter((w) => w.layer === 0 && (w.title ?? "") !== "")
      .reduce<KhWindow | null>((best, w) => (best === null || w.frame.w * w.frame.h > best.frame.w * best.frame.h ? w : best), null);
  const same = (a: KhWindow | null, b: KhWindow | null) => a !== null && b !== null && a.id === b.id && sameRect(a.frame, b.frame);
  const r = await stable(read, { reads: 3, everyMs: 150, capMs, same, what: `pid ${pid}'s main window`, clock: ctx.clock });
  return r.ok ? r.value : null;
}

/** The external AW2724HF in koko's state, or the first display that is not main. */
export function awDisplay(state: KokoState): KDisplay | undefined {
  const named = state.displays.find((d) => /AW2724HF/i.test(d.name ?? ""));
  const external = named ?? state.displays.find((d) => !d.isMain);
  return external?.id === mainDisplay(state)?.id ? undefined : external;
}
export const mainDisplay = (state: KokoState): KDisplay | undefined => state.displays.find((d) => d.isMain);

/** kh's display for koko's: koko's key starts with the display's UUID. */
export const khDisplayOf = (displays: KhDisplay[], k: KDisplay): KhDisplay | undefined => displays.find((d) => d.uuid !== null && k.id.startsWith(`${d.uuid}#`));

/** A frame inside the visible frame of `d`, `inset` points from its top-left. */
export function frameOn(d: KhDisplay, w: number, h: number, inset = 60): KhRect {
  const v = d.visible;
  return { x: v.x + Math.min(inset, Math.max(0, v.w - w)), y: v.y + Math.min(inset, Math.max(0, v.h - h)), w: Math.min(w, v.w), h: Math.min(h, v.h) };
}

/** The display whose frame holds the centre of `r`. */
export function displayAt(displays: KhDisplay[], r: KhRect): KhDisplay | undefined {
  const cx = r.x + r.w / 2;
  const cy = r.y + r.h / 2;
  return displays.find((d) => cx >= d.frame.x && cx < d.frame.x + d.frame.w && cy >= d.frame.y && cy < d.frame.y + d.frame.h);
}

/** Min, median and max of a list of numbers, or null for none. */
export function spread(xs: number[]): { min: number; median: number; max: number } | null {
  if (xs.length === 0) return null;
  const s = [...xs].sort((a, b) => a - b);
  return { min: s[0] as number, median: s[Math.floor(s.length / 2)] as number, max: s.at(-1) as number };
}

/** Waits `ms` on the run's clock, through core/poll.ts like every other wait. */
export async function waitMs(ctx: Pick<ProbeContext, "clock">, ms: number): Promise<void> {
  const start = ctx.clock.now();
  await until(async () => (ctx.clock.now() - start >= ms ? true : undefined), { everyMs: Math.min(50, ms), capMs: ms, what: `${ms} ms`, clock: ctx.clock });
}

/** koko's events-log lines from `mark` (an events-log mark, the run clock's ms) up to now. */
export const linesSince = (ctx: Pick<ProbeContext, "events">, mark: number) => ctx.events.slice(mark, ctx.events.mark() + 1);

export type AxNode = { ref_id?: string; role?: string; name?: string; shortcut?: string; bounds?: { x: number; y: number; width: number; height: number }; children?: AxNode[] };

/**
 * One agent-desktop call the desktop driver has no method for (a right-click, a Dock snapshot, bounds): its
 * envelope's data, or a throw with its error code. The guard still classifies the argv.
 */
export async function desktopCall(ctx: Pick<ProbeContext, "proc">, args: string[]): Promise<unknown> {
  const r = await ctx.proc.run(["agent-desktop", ...args], { timeoutMs: 15_000 });
  type Envelope = { ok?: boolean; data?: unknown; error?: { code?: string; message?: string } };
  const env = ((): Envelope | null => {
    try {
      return JSON.parse(r.stdout) as Envelope;
    } catch {
      return null;
    }
  })();
  if (r.exit === 0 && env?.ok === true) return env.data;
  throw new Error(`agent-desktop ${args[0]}: ${env?.error?.code ?? `exit ${r.exit}`} ${env?.error?.message ?? r.stderr.trim()}`.trim());
}

/** The snapshot's root, `data.tree` or `data`. */
export function axRoot(data: unknown): AxNode | null {
  if (typeof data !== "object" || data === null) return null;
  const tree = (data as { tree?: unknown }).tree;
  return (typeof tree === "object" && tree !== null ? tree : data) as AxNode;
}

export function* axWalk(n: AxNode): Generator<AxNode> {
  yield n;
  for (const c of Array.isArray(n.children) ? n.children : []) yield* axWalk(c);
}

/** A node as one short line: role, name and ref. */
export const axLine = (n: AxNode): string => `${n.role ?? "?"} "${n.name ?? ""}"${n.ref_id === undefined ? "" : ` ${n.ref_id}`}`;

/** Input-free cleanup in a probe's finally block. Experimental closes and quits use the ordinary drivers. */
export const closeProbeWindow = (ctx: Pick<ProbeContext, "apps">, w: OwnedWindow) => recover(() => ctx.apps.closeWindow(w));
export const quitProbeApp = (ctx: Pick<ProbeContext, "apps">, a: OwnedApp) => recover(() => ctx.apps.quitOwned(a));

/** A KokoE2EWindow on `d` for a probe to focus, drag or close; the suite owns it. */
export const sinkOn = (ctx: Pick<ProbeContext, "apps">, d: KhDisplay, name: string, size = { w: 400, h: 300 }) =>
  ctx.apps.newWindow("koko-e2e-window", name, { frame: frameOn(d, size.w, size.h) });

/** koko's and kh's view of the AW and the MacBook, read together. */
export async function desk(ctx: Pick<ProbeContext, "koko" | "kh">) {
  const [state, displays] = await Promise.all([ctx.koko.state(), ctx.kh.displays()]);
  const awK = awDisplay(state);
  const mainK = mainDisplay(state);
  return {
    state,
    displays,
    aw: awK === undefined ? undefined : { k: awK, d: khDisplayOf(displays, awK) },
    main: mainK === undefined ? undefined : { k: mainK, d: khDisplayOf(displays, mainK) },
  };
}

/** koko's window key for a CG window, once koko tracks it (3 s), or null. */
export async function keyOf(ctx: Pick<ProbeContext, "koko">, cg: number, capMs = 3_000): Promise<number | null> {
  const find = (s: KokoState) => s.workspaces.flatMap((w) => w.windows).find((w) => w.windowID === cg);
  const r = await ctx.koko.waitState((s) => find(s) !== undefined, `koko to track window ${cg}`, capMs);
  return r.ok ? (find(r.value)?.key ?? null) : null;
}
