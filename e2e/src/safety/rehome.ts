// Re-homing (owner decision 13): where each owner window was before the backup, and putting it back after
// the restore and the relaunches. Only what differs is fixed. Every step is input-free (CLI commands and
// AX frame writes), so it is the same step in the teardown, the abort replay and `e2e:restore`.
// The record holds window titles for the join; they never go into a report line (R3 S3-10).
import type { Clock } from "../core/clock";
import { stable, until } from "../core/poll";
import { catalog, rowOfBundle, type AppKey } from "../drivers/app-catalog";
import type { KhFrame, KhRect } from "../drivers/kh-types";
import { KokoAbort, KokoDown, type DisplaySel, type KokoResult, type Ping } from "../drivers/koko";
import { workspaceByNumber, type KokoState, type KWindow, type KWorkspace } from "../oracles/state";

export type WsRef = { id: number; number: number | null; name: string };
export type RecordedWindow = {
  windowID: number;
  pid: number;
  bundleId: string;
  title: string | null;
  app: string;
  workspace: WsRef;
  display: string;
  placement: "zone" | "free" | null;
  zoneNumber: number | null;
  shown: boolean;
  /** Read only for a free window whose workspace is shown: a parked frame is the park point. */
  freeFrame: KhRect | null;
};
export type RehomeRecord = { schema: 1; takenAt: string; revision: string | null; displays: { key: string; shownWorkspace: WsRef | null }[]; windows: RecordedWindow[] };

export type RehomeKoko = {
  ping(): Promise<Ping>;
  state(): Promise<KokoState>;
  send(ws: string, windowKey: number): Promise<KokoResult>;
  zone(n: number, windowKey: number): Promise<KokoResult>;
  switchTo(ws: string, display: DisplaySel): Promise<KokoResult>;
};
export type RehomeKh = { frame(id: number): Promise<KhFrame>; setFrame(id: number, rect: { x: number; y: number; w?: number; h?: number }): Promise<KhRect> };

/** An owner app the suite quit, from a `relaunch` entry of the restore file. */
export type Relaunch = { app: AppKey; bundleId: string };
export type Relaunched = Relaunch & { shown: boolean };

const readyCapMs = 15_000;
const appCapMs = 25_000;
const appsCapMs = 30_000;
const totalCapMs = 90_000;
const everyMs = 200;
// D1 §3: the round-trip tolerance of an AX frame.
const framePt = 2;

const ref = (ws: KWorkspace): WsRef => ({ id: ws.id, number: ws.number, name: ws.name });
const appName = (w: KWindow): string => w.app ?? rowOfBundle(w.bundleId)?.name ?? w.bundleId;
const isShown = (s: KokoState, wsId: number): boolean => s.displays.some((d) => d.activeWorkspace === wsId);
const allWindows = (s: KokoState): KWindow[] => s.workspaces.flatMap((w) => w.windows);
const workspaceOf = (s: KokoState, windowID: number): KWorkspace | undefined => s.workspaces.find((ws) => ws.windows.some((w) => w.windowID === windowID));
const zoneNumberOf = (ws: KWorkspace, w: KWindow): number | null => (w.placement === "zone" ? (ws.zones.find((z) => z.id === w.zone)?.number ?? null) : null);
const off = (a: KhRect, b: KhRect): number => Math.max(Math.abs(a.x - b.x), Math.abs(a.y - b.y), Math.abs(a.w - b.w), Math.abs(a.h - b.h));
const frameText = (f: KhRect): string => `${f.x},${f.y} ${f.w}×${f.h}`;
const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));

/** Where the owner's windows are now; before the backup quits koko, from the live read model only. */
export async function recordOwnerDesk(koko: { state(): Promise<KokoState> }, kh: Pick<RehomeKh, "frame">, clock: Clock): Promise<RehomeRecord> {
  const s = await koko.state();
  if (s.source !== "live") throw new Error("the re-home record needs koko state from the running koko; it read state.json");
  const windows: RecordedWindow[] = [];
  for (const ws of s.workspaces) {
    const shown = isShown(s, ws.id);
    for (const w of ws.windows) {
      let freeFrame: KhRect | null = null;
      if (w.placement === "free" && shown) {
        // A window kh cannot read keeps no frame; it must not stop the run before its backup.
        const f = await kh.frame(w.windowID).catch(() => null);
        freeFrame = f?.axFound === true ? f.frame : null;
      }
      windows.push({
        windowID: w.windowID,
        pid: w.pid,
        bundleId: w.bundleId,
        title: w.title,
        app: appName(w),
        workspace: ref(ws),
        display: w.display,
        placement: w.placement,
        zoneNumber: zoneNumberOf(ws, w),
        shown,
        freeFrame,
      });
    }
  }
  const displays = s.displays.map((d) => {
    const ws = s.workspaces.find((w) => w.id === d.activeWorkspace);
    return { key: d.id, shownWorkspace: ws === undefined ? null : ref(ws) };
  });
  return { schema: 1, takenAt: new Date(clock.now()).toISOString(), revision: s.revision, displays, windows };
}

export type Join = { recorded: RecordedWindow; live: KWindow; how: "windowID" | "title" | "app" } | { recorded: RecordedWindow; live: null; reason: string };

/** Each recorded window joined to a live one: by windowID and pid, then, for an app the suite relaunched, by title. */
export function joinRecord(record: RehomeRecord, live: KokoState, relaunched: Relaunched[]): Join[] {
  const windows = allWindows(live);
  const taken = new Set<number>();
  const byId = record.windows.map((r) => {
    const w = windows.find((x) => x.windowID === r.windowID && x.pid === r.pid);
    if (w !== undefined) taken.add(w.windowID);
    return w;
  });
  return record.windows.map((r, i): Join => {
    const same = byId[i];
    if (same !== undefined) return { recorded: r, live: same, how: "windowID" };
    const entry = relaunched.find((e) => e.bundleId === r.bundleId);
    if (entry === undefined) return { recorded: r, live: null, reason: "window gone" };
    if (!entry.shown) return { recorded: r, live: null, reason: "app not relaunched" };
    const open = windows.filter((x) => x.bundleId === r.bundleId && !taken.has(x.windowID));
    const titled = open.filter((x) => x.title === r.title);
    const join = (w: KWindow, how: "title" | "app"): Join => {
      taken.add(w.windowID);
      return { recorded: r, live: w, how };
    };
    if (titled.length === 1 && titled[0] !== undefined) return join(titled[0], "title");
    if (titled.length > 1) return { recorded: r, live: null, reason: "two candidates" };
    // An Electron or chat app's title changes on its own; one window of a single-window app is the same window.
    const single = catalog[entry.app].singleWindow && record.windows.filter((x) => x.bundleId === r.bundleId).length === 1;
    if (single && open.length === 1 && open[0] !== undefined) return join(open[0], "app");
    return { recorded: r, live: null, reason: open.length > 1 ? "two candidates" : "window gone" };
  });
}

type Who = { windowID: number; key: number; app: string };
export type ZoneStep = Who & { kind: "zone"; n: number; wsId: number; ws: string };
export type Step =
  | (Who & { kind: "send"; sel: string; ws: string })
  | ZoneStep
  /** Shows a hidden workspace on `display` for its zone steps; the display switch after puts the display back. */
  | { kind: "hidden-zones"; sel: string; display: string; ws: string; zones: ZoneStep[] }
  | { kind: "display"; sel: string; display: string; wsId: number; ws: string }
  | (Who & { kind: "frame"; frame: KhRect });
export type Unmatched = { recorded: RecordedWindow; live: KWindow | null; reason: string };
/** A joined window and the live workspace it belongs in, for the check after the steps. */
export type Target = { recorded: RecordedWindow; windowID: number; key: number; wsId: number };
export type RehomePlan = { steps: Step[]; unmatched: Unmatched[]; targets: Target[]; info: string[] };

/** The live workspace a recorded one names: by number, else by id, and only while its name still matches. */
function resolve(r: WsRef, live: KokoState): { sel: string; ws: KWorkspace } | null {
  const ws = r.number !== null ? workspaceByNumber(live, r.number) : live.workspaces.find((w) => w.id === r.id);
  if (ws === undefined || ws.name.toLowerCase() !== r.name.toLowerCase()) return null;
  return { sel: r.number !== null ? String(r.number) : `id:${r.id}`, ws };
}

/**
 * What differs, in this order: sends, zones on shown workspaces, zones on hidden workspaces, the display
 * switches, then AX frames. A frame write needs its workspace shown, so it comes after the switches.
 */
export function planRehome(record: RehomeRecord, live: KokoState, joins: Join[]): RehomePlan {
  const sends: Step[] = [];
  const shownZones: ZoneStep[] = [];
  const hidden = new Map<number, Extract<Step, { kind: "hidden-zones" }>>();
  const frames: Step[] = [];
  const unmatched: Unmatched[] = [];
  const targets: Target[] = [];
  const info: string[] = [];

  for (const j of joins) {
    if (j.live === null) {
      unmatched.push({ recorded: j.recorded, live: null, reason: j.reason });
      continue;
    }
    const r = j.recorded;
    const w = j.live;
    const who: Who = { windowID: w.windowID, key: w.key, app: r.app };
    const target = resolve(r.workspace, live);
    if (target === null) {
      unmatched.push({ recorded: r, live: w, reason: `workspace ${r.workspace.name} not found` });
      continue;
    }
    const zoned = r.placement === "zone" && r.zoneNumber !== null;
    if (zoned && !target.ws.zones.some((z) => z.number === r.zoneNumber)) {
      unmatched.push({ recorded: r, live: w, reason: `zone ${r.zoneNumber} not in the workspace` });
      continue;
    }
    const now = workspaceOf(live, w.windowID);
    const moving = now?.id !== target.ws.id;
    if (moving) sends.push({ kind: "send", ...who, sel: target.sel, ws: target.ws.name });
    targets.push({ recorded: r, windowID: w.windowID, key: w.key, wsId: target.ws.id });
    if (j.how === "app") info.push(`${r.app} joined by app (title changed)`);

    if (zoned && r.zoneNumber !== null && (moving || now === undefined || zoneNumberOf(now, w) !== r.zoneNumber)) {
      const step: ZoneStep = { kind: "zone", ...who, n: r.zoneNumber, wsId: target.ws.id, ws: target.ws.name };
      if (isShown(live, target.ws.id)) shownZones.push(step);
      else {
        const group = hidden.get(target.ws.id) ?? { kind: "hidden-zones", sel: target.sel, display: r.display, ws: target.ws.name, zones: [] };
        group.zones.push(step);
        hidden.set(target.ws.id, group);
      }
    }
    if (r.placement === "free") {
      if (r.freeFrame !== null) frames.push({ kind: "frame", ...who, frame: r.freeFrame });
      else if (j.how !== "windowID") info.push(`${r.app} kept the frame it reopened at`);
    }
  }

  const displays: Step[] = [];
  for (const d of record.displays) {
    if (d.shownWorkspace === null) continue;
    const target = resolve(d.shownWorkspace, live);
    if (target === null) info.push(`display ${d.key}: workspace ${d.shownWorkspace.name} not found, left as it is`);
    else displays.push({ kind: "display", sel: target.sel, display: d.key, wsId: target.ws.id, ws: target.ws.name });
  }
  return { steps: [...sends, ...shownZones, ...hidden.values(), ...displays, ...frames], unmatched, targets, info };
}

/** One plain-words leftover line per window; there is no title in it. */
export function notRehomedLine(o: { app: string; want: string; have: string; reason: string }): string {
  return `${o.app}: want ${o.want}, have ${o.have} (${o.reason})`;
}

function want(r: RecordedWindow, withFrame: boolean): string {
  const where = r.placement === "zone" && r.zoneNumber !== null ? `zone ${r.zoneNumber} of ${r.workspace.name}` : r.placement === "free" ? `free in ${r.workspace.name}` : `in ${r.workspace.name}`;
  return withFrame && r.freeFrame !== null ? `${where} at ${frameText(r.freeFrame)}` : where;
}

function have(s: KokoState, w: KWindow | undefined, frame: KhRect | null): string {
  const ws = w === undefined ? undefined : workspaceOf(s, w.windowID);
  if (w === undefined || ws === undefined) return "no window";
  const n = zoneNumberOf(ws, w);
  const where = n !== null ? `zone ${n} of ${ws.name}` : w.placement === "free" ? `free in ${ws.name}` : `in ${ws.name}`;
  return frame === null ? where : `${where} at ${frameText(frame)}`;
}

/** The text of a step for the teardown list. */
export function stepText(s: Step): string {
  switch (s.kind) {
    case "send":
      return `send ${s.app} window ${s.key} to "${s.ws}"`;
    case "zone":
      return `zone ${s.app} window ${s.key} into zone ${s.n} of "${s.ws}"`;
    case "hidden-zones":
      return `show "${s.ws}" on display ${s.display} to zone ${s.zones.map((z) => `${z.app} window ${z.key}`).join(", ")}`;
    case "display":
      return `switch display ${s.display} back to "${s.ws}"`;
    case "frame":
      return `put ${s.app} window ${s.key} back at ${frameText(s.frame)}`;
  }
}

/**
 * `e2e:restore --dry-run`'s lines: the plan against the koko running now, or, with koko not running, how
 * many windows will be joined. It sends nothing.
 */
export function previewRehome(record: RehomeRecord | null, live: KokoState | null, relaunch: Relaunch[]): string[] {
  if (record === null) return ["no re-home record"];
  if (live === null) return [`after koko is relaunched, ${record.windows.length} recorded windows will be joined`];
  const plan = planRehome(record, live, joinRecord(record, live, relaunch.map((r) => ({ ...r, shown: true }))));
  const steps = plan.steps.filter((s) => s.kind !== "display" || live.displays.find((d) => d.id === s.display)?.activeWorkspace !== s.wsId);
  return [...steps.map(stepText), ...plan.unmatched.map((u) => `${u.recorded.app}: ${u.reason}`), ...plan.info.map((i) => `info: ${i}`)];
}

export type RehomeOutcome = {
  teardown: string[];
  /** One line per owner window: the report's `leftovers.ownerWindowsNotRehomed`. */
  notRehomed: string[];
  /** A display that does not show its recorded workspace: the report's `leftovers.other`. */
  other: string[];
};

const windowsOfStep = (s: Step): number[] => (s.kind === "hidden-zones" ? s.zones.map((z) => z.windowID) : s.kind === "display" ? [] : [s.windowID]);
const kokoStopped = (e: unknown): boolean => e instanceof KokoAbort || e instanceof KokoDown;

/** Every recorded window as a leftover with one reason, for re-homing that could not start or failed outright. */
export function noneRehomed(record: RehomeRecord | null, reason: string): string[] {
  if (record === null) return ["no re-home record"];
  return record.windows.map((r) => notRehomedLine({ app: r.app, want: want(r, false), have: "unknown", reason }));
}

/**
 * Waits for koko and the relaunched apps, joins, plans and runs one step at a time, then checks every
 * joined window and display against the record. A refusal lists its window and goes on; koko stopping or
 * the cap ends the steps, and the check after them lists what is left.
 */
function unknownDisplays(record: RehomeRecord, why: string): string[] {
  return record.displays.flatMap((d) => d.shownWorkspace ? [`display ${d.key}: want "${d.shownWorkspace.name}" shown, have unknown (${why})`] : []);
}

export async function runRehome(d: { koko: RehomeKoko; kh: RehomeKh; clock: Clock }, record: RehomeRecord | null, relaunch: Relaunch[], verifyOnly = false): Promise<RehomeOutcome> {
  if (record === null) return { teardown: [], notRehomed: ["no re-home record"], other: [] };
  const { koko, kh, clock } = d;
  // The spec's "90 s in all": the waits for koko and the apps count too.
  const started = clock.now();
  const teardown: string[] = [];
  const notRehomed: string[] = [];
  const other: string[] = [];
  const wait = <T>(probe: () => Promise<T | undefined>, capMs: number, what: string) => until(probe, { everyMs, capMs, what, clock });

  const ready = await wait(
    async () => {
      try {
        const p = await koko.ping();
        return p.ready && p.trust === "trusted" ? true : undefined;
      } catch {
        return undefined;
      }
    },
    readyCapMs,
    "koko ping to say ready and trusted",
  );
  if (!ready.ok) {
    const reason = `koko was not ready and trusted within ${readyCapMs / 1000} s`;
    return { teardown: [`re-homing skipped: ${reason}`], notRehomed: noneRehomed(record, reason), other: unknownDisplays(record, reason) };
  }

  let live: KokoState;
  const relaunched: Relaunched[] = [];
  try {
    // Each relaunched app must show a window in koko before its windows can join (research 09 #30).
    const appsStart = clock.now();
    for (const e of relaunch.filter((x, i) => relaunch.findIndex((y) => y.bundleId === x.bundleId) === i)) {
      const left = appsCapMs - (clock.now() - appsStart);
      const seen = left > 0 && (await wait(async () => ((await koko.state()).workspaces.some((ws) => ws.windows.some((w) => w.bundleId === e.bundleId)) ? true : undefined), Math.min(appCapMs, left), `a ${e.bundleId} window in koko`)).ok;
      if (!seen) teardown.push(`${catalog[e.app].name} showed no window in koko; its windows are skipped`);
      relaunched.push({ ...e, shown: seen });
    }
    live = await koko.state();
  } catch (e) {
    if (!kokoStopped(e)) throw e;
    teardown.push(`re-homing stopped before its first step: ${message(e)}`);
    return { teardown, notRehomed: noneRehomed(record, "koko stopped answering"), other: unknownDisplays(record, "koko stopped answering") };
  }
  const plan = planRehome(record, live, joinRecord(record, live, relaunched));
  for (const line of plan.info) teardown.push(`info: ${line}`);
  for (const u of plan.unmatched) {
    const has = u.live === null ? (u.reason === "two candidates" ? "two windows like it" : "no window") : have(live, u.live, null);
    notRehomed.push(notRehomedLine({ app: u.recorded.app, want: want(u.recorded, false), have: has, reason: u.reason }));
  }

  /** Why a window or display step did not land: koko's refusal or the error it threw. */
  const refused = new Map<number | string, string>();
  let stoppedAt: number | null = null;
  let stopReason = "";

  async function zoneIfNeeded(z: ZoneStep): Promise<void> {
    const s = await koko.state();
    const ws = workspaceOf(s, z.windowID);
    const w = ws?.windows.find((x) => x.windowID === z.windowID);
    if (ws?.id === z.wsId && w !== undefined && zoneNumberOf(ws, w) === z.n) {
      teardown.push(`${stepText(z)}: already there`);
      return;
    }
    outcome(z, await koko.zone(z.n, z.key), [z.windowID]);
  }

  function outcome(s: Step, r: KokoResult, keys: (number | string)[]): void {
    if (r.reply.ok) {
      teardown.push(`${stepText(s)}: done`);
      return;
    }
    const why = `koko refused: ${r.reply.error?.message ?? r.reply.error?.code ?? "no reason"}`;
    teardown.push(`${stepText(s)}: ${why}`);
    for (const k of keys) refused.set(k, why);
  }

  async function run(s: Step): Promise<void> {
    switch (s.kind) {
      case "send":
        return outcome(s, await koko.send(s.sel, s.key), [s.windowID]);
      case "zone":
        return zoneIfNeeded(s);
      case "hidden-zones": {
        const st = await koko.state();
        const pending = s.zones.filter((z) => {
          const ws = workspaceOf(st, z.windowID);
          const w = ws?.windows.find((x) => x.windowID === z.windowID);
          return !(ws?.id === z.wsId && w !== undefined && zoneNumberOf(ws, w) === z.n);
        });
        if (pending.length === 0) return;
        const shown = await koko.switchTo(s.sel, s.display as DisplaySel);
        outcome(s, shown, pending.map((z) => z.windowID));
        if (!shown.reply.ok) return;
        for (const z of pending) await zoneIfNeeded(z);
        return;
      }
      case "display": {
        const st = await koko.state();
        if (st.displays.find((x) => x.id === s.display)?.activeWorkspace === s.wsId) return;
        return outcome(s, await koko.switchTo(s.sel, s.display as DisplaySel), [s.display]);
      }
      case "frame": {
        const st = await koko.state();
        const ws = workspaceOf(st, s.windowID);
        if (ws === undefined || !isShown(st, ws.id)) {
          teardown.push(`${stepText(s)}: its workspace is not shown, frame not written`);
          return;
        }
        const now = await kh.frame(s.windowID);
        if (now.axFound && off(now.frame, s.frame) <= framePt) return;
        await kh.setFrame(s.windowID, s.frame);
        const held = await stable(async () => (await kh.frame(s.windowID)).frame, { reads: 2, everyMs, capMs: 2_000, same: (a, b) => off(a, b) <= framePt, what: "the frame to hold still", clock });
        teardown.push(`${stepText(s)}: ${held.ok ? "done" : "did not settle"}`);
      }
    }
  }

  // On standalone recovery an owner's intervening move cannot be distinguished from a suite move.
  // Join and check the current desk below; only the original session may apply planned corrections.
  for (const [i, s] of (verifyOnly ? [] : plan.steps).entries()) {
    if (clock.now() - started >= totalCapMs) {
      stoppedAt = i;
      stopReason = `re-homing ran out of its ${totalCapMs / 1000} s`;
      teardown.push(`${stopReason} with ${plan.steps.length - i} steps left`);
      break;
    }
    try {
      await run(s);
    } catch (e) {
      if (kokoStopped(e)) {
        stoppedAt = i;
        stopReason = "koko stopped answering";
        teardown.push(`${stepText(s)}: ${message(e)}; re-homing stopped`);
        break;
      }
      const why = message(e);
      teardown.push(`${stepText(s)}: ${why}`);
      for (const id of windowsOfStep(s)) refused.set(id, why);
      if (s.kind === "display") refused.set(s.display, why);
    }
  }

  // The windows and displays whose steps never ran, when re-homing stopped.
  const left = new Set<number | string>(stoppedAt === null ? [] : plan.steps.slice(stoppedAt).flatMap((s): (number | string)[] => (s.kind === "display" ? [s.display] : windowsOfStep(s))));
  const reasonOf = (k: number | string): string => refused.get(k) ?? (left.has(k) ? stopReason : "still differs after re-homing");

  let after: KokoState;
  try {
    after = await koko.state();
  } catch (e) {
    if (!kokoStopped(e)) throw e;
    // Nothing can be confirmed: every joined window and recorded display is listed.
    teardown.push(`the check after re-homing: ${message(e)}`);
    for (const t of plan.targets) notRehomed.push(notRehomedLine({ app: t.recorded.app, want: want(t.recorded, false), have: "unknown", reason: refused.get(t.windowID) ?? "koko stopped answering" }));
    for (const r of record.displays) if (r.shownWorkspace !== null) other.push(`display ${r.key}: want "${r.shownWorkspace.name}" shown, have unknown (${refused.get(r.key) ?? "koko stopped answering"})`);
    return { teardown, notRehomed, other };
  }

  for (const t of plan.targets) {
    const r = t.recorded;
    const w = allWindows(after).find((x) => x.windowID === t.windowID);
    const ws = w === undefined ? undefined : workspaceOf(after, w.windowID);
    // A recorded free window has zone number null: one a seat zoned on its send differs too.
    let differs = w === undefined || ws === undefined || ws.id !== t.wsId || (r.placement !== null && zoneNumberOf(ws, w) !== r.zoneNumber);
    let frame: KhRect | null = null;
    let reason = reasonOf(t.windowID);
    if (!differs && r.placement === "free" && r.freeFrame !== null) {
      try {
        const f = await kh.frame(t.windowID);
        if (!f.axFound || off(f.frame, r.freeFrame) > framePt) {
          differs = true;
          frame = f.frame;
        }
      } catch (e) {
        differs = true;
        reason = `its AX frame could not be read: ${message(e)}`;
      }
    }
    if (differs) notRehomed.push(notRehomedLine({ app: r.app, want: want(r, frame !== null), have: have(after, w, frame), reason }));
  }

  for (const r of record.displays) {
    if (r.shownWorkspace === null) continue;
    const shownId = after.displays.find((x) => x.id === r.key)?.activeWorkspace;
    const target = resolve(r.shownWorkspace, after);
    if (target !== null && shownId === target.ws.id) continue;
    const now = after.workspaces.find((x) => x.id === shownId);
    const has = shownId === undefined ? "no such display" : now === undefined ? "nothing shown" : `"${now.name}" shown`;
    const why = target === null ? `workspace ${r.shownWorkspace.name} not found` : reasonOf(r.key);
    other.push(`display ${r.key}: want "${r.shownWorkspace.name}" shown, have ${has} (${why})`);
  }
  return { teardown, notRehomed, other };
}
