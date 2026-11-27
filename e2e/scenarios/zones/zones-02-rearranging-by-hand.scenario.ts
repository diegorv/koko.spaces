import { after, scenario, unsure, type T, type Verdict } from "../../src/dsl/scenario";
import { catalog, type AppKey } from "../../src/drivers/app-catalog";
import type { KhDrag, KhPoint } from "../../src/drivers/kh-types";
import type { OwnedApp, OwnedWindow } from "../../src/drivers/registry";
import { isParked, rectText, type Fractions } from "../../src/oracles/frames";
import type { KokoState, KWindow, KWorkspace, Rect } from "../../src/oracles/state";
import {
  A,
  afterNotes,
  axFrame,
  displayAt,
  focusWindow,
  frameProblem,
  framesHeld,
  HALVES,
  inZone,
  kokoPid,
  launchCapMs,
  live,
  padding,
  passed,
  placeOf,
  postKey,
  readDesk,
  expectedLabel,
  rectOf,
  revision,
  roleWindow,
  settledFrames,
  stateNow,
  tracked,
  V,
  verdictOf,
  waitFor,
  waitMs,
  workspaceOf,
  WRITING,
  wsNumber,
  Z,
  type Desk,
  type Side,
} from "../fixtures";

type Drag = { drag?: KhDrag; skip?: string; mark: number };
type Ctx = {
  notesIds?: number[];
  kitty?: OwnedApp;
  k1?: OwnedWindow;
  v4?: OwnedWindow;
  set1?: { k1: Rect; v4: Rect };
  c2?: { drags: Drag[]; fallbacks: string[] };
  d3?: Drag;
  fallback3?: string;
  cycle4?: { front: number | null; before: Map<number, Rect> };
  d5?: Drag;
  fallback5?: string;
  f1?: OwnedWindow;
  f1How?: string;
  first6?: Rect;
  later6?: Rect;
  before6?: Map<number, Rect>;
  d7?: Drag;
  fallback7?: string;
  cycle8?: { fronts: (number | null)[]; frames: Map<number, Rect>; rev: string };
  before9?: Map<number, Rect>;
  d9?: Drag;
  d10?: Drag;
  f1At10?: Rect;
  termIds?: number[];
};

const seenBy = "koko state and kh windows frame";
const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));
const half = (i: 0 | 1): Fractions => HALVES[i] as Fractions;
/** Workspace 6, which day-04 made, and 7, which step 1 makes and step 13 deletes. */
const NOTES = 6;
const TERM = 7;

const shownOn = (s: KokoState, desk: Desk, side: Side): KWorkspace | undefined => s.workspaces.find((w) => w.id === s.displays.find((d) => d.id === desk[side].key)?.activeWorkspace);
const showsProblem = (s: KokoState, desk: Desk, side: Side, n: number): string[] => {
  const w = shownOn(s, desk, side);
  return w?.number === n ? [] : [`the ${side} shows ${w === undefined ? "no workspace" : `workspace ${w.number ?? `"${w.name}"`}`}, not ${n}`];
};
const macsOf = (desk: Desk) => desk.displays.map((d) => ({ uuid: d.uuid ?? "", cgId: d.cgId ?? 0, main: d.main, name: d.name, frame: rectOf(d.frame), visible: rectOf(d.visible) }));

/** Each of `ids` parked: off every display but 2 pt or less on one axis. */
async function parkedProblems(t: T, desk: Desk, ids: number[], what: string): Promise<string[]> {
  const out: string[] = [];
  for (const id of ids) {
    const f = await axFrame(t, id);
    if (!isParked(f, macsOf(desk))) out.push(`${what}'s window ${id} is visible at ${rectText(f)}`);
  }
  return out;
}

/** The status item's label for the workspaces shown, main display first (P06 may hide it). */
async function labelProblems(t: T, want: string): Promise<{ problems: string[]; fact?: string }> {
  const labels = (await live(t).desktop.menu()).labels;
  if (labels.length === 0) return { problems: [], fact: "the status item's label is not readable (P06)" };
  return { problems: labels[0] === want ? [] : [`the status item reads "${labels[0]}", not "${want}"`] };
}

/** A judged verdict that becomes CHECK, with the reasons, when a gesture took its fallback. */
const withFallback = (v: Verdict, reasons: (string | undefined)[]): Verdict => {
  const r = reasons.filter((x): x is string => x !== undefined);
  return r.length === 0 || v.status !== "PASS" ? v : unsure({ ...v, actual: `${v.actual}; ${r.join("; ")}` });
};

/** The point at fractions of the MacBook's zone area. */
const pointAt = (desk: Desk, fx: number, fy: number): KhPoint => {
  const v = V(desk.MB.d, desk.inset);
  return { x: v.x + fx * v.width, y: v.y + fy * v.height };
};

/**
 * A move drag of window `cg` by its title bar (P07: kitty and Finder, VS Code between the traffic lights and the
 * command centre, kh's `--electron` grab), with koko's overlay watched. The window is raised first, so its own title
 * bar takes the press. With no grab point or a refused drag, `skip` says why and nothing was dropped.
 */
async function titleDrag(t: T, cg: number, to: (from: KhPoint) => KhPoint, o: { electron?: boolean; shift?: "hold" } = {}): Promise<Drag> {
  const { kh, events } = live(t);
  await kh.focus(cg);
  let from: KhPoint | null = null;
  try {
    from = (await kh.grab(cg, "titlebar", o.electron === true)).point;
  } catch (e) {
    t.note(`kh windows grab ${cg} --kind titlebar: ${message(e)}`);
  }
  const mark = events.mark();
  if (from === null) return { skip: "no grab point on the title bar (P07)", mark };
  try {
    const drag = await kh.drag({ window: cg, from, to: to(from), kind: "move", watchPid: await kokoPid(t), ...(o.shift === undefined ? {} : { shift: o.shift }) });
    await events.waitFor(/^#\d+ pointer\b/, { after: mark, capMs: 3_000 });
    return { drag, mark };
  } catch (e) {
    return { skip: message(e), mark };
  }
}

const find = (s: KokoState, cg: number | undefined): KWindow | undefined => s.workspaces.flatMap((x) => x.windows).find((x) => x.windowID === cg);

/**
 * A drop on Term's zone `zone` by title-bar drag, or, with no drag, the window focused and the zone key posted;
 * the fallback reason is returned for a CHECK.
 */
async function dropOn(t: T, w: OwnedWindow | undefined, app: AppKey, zone: 1 | 2): Promise<{ d: Drag; fallback?: string }> {
  if (w === undefined) throw new Error(`no ${catalog[app].name} window`);
  const desk = await readDesk(t);
  const d = await titleDrag(t, w.cg, () => pointAt(desk, zone === 1 ? 0.25 : 0.75, 0.5), { electron: catalog[app].tech === "electron" });
  let fallback: string | undefined;
  if (d.drag === undefined) {
    fallback = `${catalog[app].name} drag not exercised: ${d.skip ?? "no drag"}`;
    t.note(fallback);
    await focusWindow(t, desk, w.cg, "MB");
    await postKey(t, desk, `ctrl+alt+cmd+f${zone}`, { side: "MB", window: w.cg });
  }
  await live(t).koko.waitState((s) => inZone(s, find(s, w.cg), TERM, zone), `${catalog[app].name} in Term zone ${zone}`, 3_000);
  await settledFrames(t, [w.cg], catalog[app].tech);
  return { d, fallback };
}

/** Term seats nothing: outside build mode no drop or zone key seats (owner decision on Issue 10). */
const noSeats = (w: KWorkspace): string[] => w.zones.filter((z) => z.apps.length > 0).map((z) => `Term zone ${z.number} seats [${z.apps.join(", ")}], not []`);

/** koko's layer-1000 overlay in the drags' timelines on any display but the MacBook. */
const overlayElsewhere = (desk: Desk, drags: (KhDrag | undefined)[]): string[] => [
  ...new Set(
    drags
      .flatMap((d) => d?.timeline ?? [])
      .flatMap((p) => p.koko ?? [])
      .filter((k) => k.layer === 1000 && k.frame.w > 1 && k.frame.h > 1 && displayAt(desk, rectOf(k.frame)) !== "MB")
      .map((k) => `a koko overlay at ${rectText(rectOf(k.frame))}, not on the MacBook`),
  ),
];

/** `w` in Term zone `zone` at `Z(MB, Halves zone)` within `tol`. */
async function inHalf(t: T, desk: Desk, w: OwnedWindow | undefined, zone: 1 | 2, tol: number, what: string): Promise<string[]> {
  const s = await stateNow(t);
  const k = find(s, w?.cg);
  if (!inZone(s, k, TERM, zone) || w === undefined) return [`${what} is ${placeOf(s, k)}, not in Term zone ${zone}`];
  return frameProblem(await axFrame(t, w.cg), Z(desk.MB.d, desk.inset, half(zone === 1 ? 0 : 1)), tol, what);
}

/** The window in front once it is not `from`, within `capMs`, else null. */
async function frontLeaves(t: T, from: number | null, capMs: number): Promise<number | null> {
  const r = await waitFor(t, async () => {
    const w = (await live(t).kh.focused()).window;
    return w !== null && w !== from ? w : undefined;
  }, capMs, "the front window to change");
  return r.ok ? r.value : null;
}

async function framesOf(t: T, ids: (number | undefined)[]): Promise<Map<number, Rect>> {
  const out = new Map<number, Rect>();
  for (const id of ids) if (id !== undefined) out.set(id, await axFrame(t, id));
  return out;
}

/** Waits until `side` shows workspace `n`. */
async function shows(t: T, desk: Desk, n: number): Promise<void> {
  await live(t).koko.waitState((s) => shownOn(s, desk, "MB")?.number === n, `workspace ${n} shown on the MacBook`, 3_000);
}

export default scenario<Ctx>({
  id: "zones-02",
  title: "Rearranging by hand on the laptop: swap sides, a third window arrives, stack it, float it, drop it on the menu bar",
  story:
    "A side task on the laptop next to the notes: a Term workspace with a terminal and an editor, put side by side by dragging, then swapped by hand; a Finder window arrives, joins the editor's half and is flipped through with ⌃⌥⌘C, floated out with ⇧ and dropped on the menu bar; a glance at the notes and back finds everything in place, and the task's windows and workspace are closed again.",
  catches:
    "A drop that misses its half, an overlay on the wrong display, a stack that does not form or a cycle that moves windows or goes by the last used window, a window that opens and is moved by koko, a ⇧-drop that snaps or shows the overlay, a drop on the menu bar that leaves the window under the bar, a switch that loses a frame, and a side task that leaves the notes desk changed.",
  tags: ["full"],
  start: after("day-04", afterNotes),
  mayMove: [],
  context: () => ({}),
  steps: [
    {
      text: "A side task on the laptop: a terminal and an editor",
      driver: "cli",
      why: "Setup: a small task needs a terminal and an editor on the laptop.",
      async run(t, ctx) {
        const { koko, apps, kh } = live(t);
        const desk = await readDesk(t);
        ctx.notesIds = wsNumber(desk.state, NOTES).windows.map((w) => w.windowID);
        const r = await koko.newWorkspace("Term", desk.MB.key);
        if (!r.reply.ok) throw new Error(`koko new --name Term answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
        await shows(t, desk, TERM);
        const kitty = await apps.launch("kitty", "k1");
        ctx.kitty = kitty.app;
        ctx.k1 = kitty.windows.find((w) => w.title.includes("koko-e2e-k1")) ?? kitty.windows[0];
        ctx.v4 = await apps.newWindow("vscode", "v4");
        for (const [w, app] of [[ctx.k1, "kitty"], [ctx.v4, "vscode"]] as const) {
          if (w === undefined) throw new Error(`no ${catalog[app].name} window`);
          const k = await tracked(t, w.cg, launchCapMs(app));
          if (k === null) throw new Error(`koko did not track the ${catalog[app].name} window ${w.cg}`);
          // A window that opened on the AW joined the workspace there; koko puts back an AX move across (Issue 33).
          if (workspaceOf(await stateNow(t), k.key)?.number !== TERM) {
            const sent = await koko.send(TERM, k.key);
            if (!sent.reply.ok) throw new Error(`koko send ${TERM} --window ${k.key} answered ${sent.reply.error?.code}`);
            t.note(`${catalog[app].name} opened outside Term; sent there by koko send`);
          }
        }
        const v = V(desk.MB.d, desk.inset);
        // Stand-ins for where the windows opened.
        await kh.setFrame(ctx.k1?.cg ?? 0, { x: v.x + 60, y: v.y + 60, w: 700, h: 450 });
        await kh.setFrame(ctx.v4.cg, { x: v.x + 500, y: v.y + 200, w: 800, h: 500 });
        ctx.set1 = { k1: { x: v.x + 60, y: v.y + 60, width: 700, height: 450 }, v4: { x: v.x + 500, y: v.y + 200, width: 800, height: 500 } };
        await settledFrames(t, [ctx.k1?.cg ?? 0, ctx.v4.cg], "electron");
      },
      checks: [
        {
          name: "zones02.c1 term-ready",
          expect: 'workspace 7 "Term" shows on the laptop with the terminal and the editor free where they were set, Notes is parked, and the menu bar lists Term and Dev in display order',
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "MB", TERM)];
            const term = s.workspaces.find((w) => w.number === TERM);
            if (term?.name !== "Term") problems.push(`workspace 7 is ${term === undefined ? "missing" : `"${term.name}"`}`);
            for (const [w, want, tol, what] of [[ctx.k1, ctx.set1?.k1, 2, "k1"], [ctx.v4, ctx.set1?.v4, 4, "v4"]] as const) {
              const k = find(s, w?.cg);
              if (k === undefined || workspaceOf(s, k.key)?.number !== TERM || k.placement !== "free") problems.push(`${what} is ${placeOf(s, k)}, not free in Term`);
              else if (want !== undefined) problems.push(...frameProblem(await axFrame(t, k.windowID), want, tol, what));
            }
            problems.push(...(await parkedProblems(t, desk, ctx.notesIds ?? [], "Notes")));
            const label = await labelProblems(t, expectedLabel(desk, [7, "Term"], [3, "Dev"]));
            problems.push(...label.problems);
            return verdictOf(problems, { expected: '7 "Term" shown on the MB; k1 and v4 free at their set frames ±2/±4; Notes parked; the main-first status label', ok: "the side task is ready", seenBy: "koko state, kh windows frame and the status item", tolerance: "±4 pt", facts: label.fact === undefined ? [] : [label.fact] });
          },
        },
      ],
    },
    {
      text: "Terminal left, editor right, by dragging",
      driver: "drag",
      why: "Terminal on the left, editor on the right.",
      async run(t, ctx) {
        const k1 = await dropOn(t, ctx.k1, "kitty", 1);
        const v4 = await dropOn(t, ctx.v4, "vscode", 2);
        ctx.c2 = { drags: [k1.d, v4.d], fallbacks: [k1.fallback, v4.fallback].filter((x): x is string => x !== undefined) };
      },
      checks: [
        {
          name: "zones02.c2 side-by-side",
          expect: "the terminal fills the left half and the editor the right, no seat is made, and the drags show the overlay on the laptop only",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...(await inHalf(t, desk, ctx.k1, 1, 2, "k1")), ...(await inHalf(t, desk, ctx.v4, 2, 4, "v4")), ...noSeats(wsNumber(s, TERM))];
            problems.push(...overlayElsewhere(desk, (ctx.c2?.drags ?? []).map((d) => d.drag)));
            const v = verdictOf(problems, { expected: "k1 at Z(MB, Halves 1) ±2, v4 at Z(MB, Halves 2) ±4; Term seats nothing (outside build mode a drop only places); overlay on the MB only", ok: "side by side, by hand", seenBy: "kh mouse drag, koko state and kh windows frame", tolerance: "±4 pt" });
            return withFallback(v, ctx.c2?.fallbacks ?? ["not run"]);
          },
        },
      ],
    },
    {
      text: "Swap sides: the terminal goes right",
      driver: "drag",
      why: "Today I want the editor on the left.",
      async run(t, ctx) {
        const r = await dropOn(t, ctx.k1, "kitty", 2);
        ctx.d3 = r.d;
        ctx.fallback3 = r.fallback;
      },
      checks: [
        {
          name: "zones02.c3 stacked-right",
          expect: "the terminal lands on the editor in the right half, a plain stack, and Term still seats nothing",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...(await inHalf(t, desk, ctx.k1, 2, 2, "k1")), ...(await inHalf(t, desk, ctx.v4, 2, 4, "v4")), ...noSeats(wsNumber(s, TERM))];
            const v = verdictOf(problems, { expected: "k1 and v4 both in Term zone 2 at Z(MB, Halves 2) (±2 and ±4); Term seats nothing", ok: "stacked on the right", seenBy, tolerance: "±4 pt" });
            return withFallback(v, [ctx.fallback3]);
          },
        },
      ],
    },
    {
      text: "Bring the editor forward",
      driver: "hotkey",
      why: "The editor is behind the terminal; I bring it forward.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const k1 = ctx.k1?.cg ?? 0;
        await focusWindow(t, desk, k1, "MB");
        const before = await framesOf(t, [ctx.k1?.cg, ctx.v4?.cg]);
        const mark = live(t).events.mark();
        await postKey(t, desk, "ctrl+alt+cmd+c", { side: "MB", window: k1 });
        await live(t).events.waitFor(/^#\d+ cycleZone\b/, { after: mark, capMs: 3_000 });
        ctx.cycle4 = { front: await frontLeaves(t, k1, 2_000), before };
      },
      checks: [
        {
          name: "zones02.c4 editor-forward",
          expect: "the editor comes in front of the terminal and neither moves",
          kind: "unchanged",
          handledBy: /^#\d+ cycleZone\b/,
          async judge(t, ctx) {
            const c = ctx.cycle4;
            const problems: string[] = [];
            if (c === undefined) problems.push("not run");
            else {
              if (c.front !== ctx.v4?.cg) problems.push(`window ${c.front ?? "none"} came in front, not v4 (${ctx.v4?.cg})`);
              problems.push(...framesHeld(c.before, await framesOf(t, [...c.before.keys()]), 1));
            }
            return verdictOf(problems, { expected: "v4 in front after ⌃⌥⌘C; k1 and v4 frames ±1", ok: "the editor in front, nothing moved", seenBy: "kh windows focused and kh windows frame", tolerance: "±1 pt" });
          },
        },
      ],
    },
    {
      text: "Editor to the left",
      driver: "drag",
      why: "The editor goes to the left half.",
      async run(t, ctx) {
        const r = await dropOn(t, ctx.v4, "vscode", 1);
        ctx.d5 = r.d;
        ctx.fallback5 = r.fallback;
      },
      checks: [
        {
          name: "zones02.c5 swapped",
          expect: "the editor fills the left half and the terminal the right, all done by hand, and Term still seats nothing",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...(await inHalf(t, desk, ctx.v4, 1, 4, "v4")), ...(await inHalf(t, desk, ctx.k1, 2, 2, "k1")), ...noSeats(wsNumber(s, TERM))];
            const v = verdictOf(problems, { expected: "v4 at Z(MB, Halves 1) ±4 and k1 at Z(MB, Halves 2) ±2, by hand, no CLI (R1 §1, D2-04); Term seats nothing", ok: "swapped by hand", seenBy, tolerance: "±4 pt" });
            return withFallback(v, [ctx.fallback5]);
          },
        },
      ],
    },
    {
      text: "A Finder window opens for a file",
      driver: "app",
      why: "I open a folder; the window should stay where macOS put it.",
      async run(t, ctx) {
        const { apps, koko } = live(t);
        ctx.before6 = await framesOf(t, [ctx.k1?.cg, ctx.v4?.cg]);
        ctx.f1 = await apps.newWindow("finder", "f1");
        const k = await tracked(t, ctx.f1.cg, launchCapMs("finder"));
        if (k === null) throw new Error(`koko did not track the Finder window ${ctx.f1.cg}`);
        ctx.first6 = await axFrame(t, ctx.f1.cg);
        if (workspaceOf(await stateNow(t), k.key)?.number !== TERM) {
          const r = await koko.send(TERM, k.key);
          if (!r.reply.ok) throw new Error(`koko send ${TERM} --window ${k.key} answered ${r.reply.error?.code}`);
          ctx.f1How = "Finder opened outside Term; sent there by koko send";
          t.note(ctx.f1How);
          ctx.first6 = (await settledFrames(t, [ctx.f1.cg], "native")).frames.get(ctx.f1.cg) ?? ctx.first6;
        }
        await waitMs(t, 2_000);
        ctx.later6 = await axFrame(t, ctx.f1.cg);
      },
      checks: [
        {
          name: "zones02.c6 finder-stays-put",
          expect: "the Finder window joins Term free where macOS put it, does not move for 2 s, and the halves do not move",
          kind: "unchanged",
          handledBy: /^#\d+ observed/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const f = find(s, ctx.f1?.cg);
            const problems: string[] = [];
            if (f === undefined || workspaceOf(s, f.key)?.number !== TERM || f.placement !== "free") problems.push(`f1 is ${placeOf(s, f)}, not free in Term`);
            if (ctx.first6 === undefined || ctx.later6 === undefined) problems.push("not run");
            else problems.push(...frameProblem(ctx.later6, ctx.first6, 1, "f1 2 s after it was first seen"));
            problems.push(...framesHeld(ctx.before6 ?? new Map(), await framesOf(t, [ctx.k1?.cg, ctx.v4?.cg]), 1));
            return verdictOf(problems, { expected: "f1 free in Term at its first frame ±1, the same 2 s later; k1 and v4 ±1; no seat or rule touches it", ok: "Finder stayed where it opened", seenBy, tolerance: "±1 pt", facts: [ctx.f1How, ctx.first6 === undefined ? undefined : `f1 first seen at ${rectText(ctx.first6)}`].filter((x): x is string => x !== undefined) });
          },
        },
      ],
    },
    {
      text: "Drag it into the editor's half",
      driver: "drag",
      why: "I keep the folder with the editor.",
      async run(t, ctx) {
        const r = await dropOn(t, ctx.f1, "finder", 1);
        ctx.d7 = r.d;
        ctx.fallback7 = r.fallback;
      },
      checks: [
        {
          name: "zones02.c7 finder-stacked",
          expect: "the Finder window takes the editor's frame in the left half, and Term still seats nothing",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...(await inHalf(t, desk, ctx.f1, 1, 2, "f1")), ...(await inHalf(t, desk, ctx.v4, 1, 4, "v4")), ...noSeats(wsNumber(s, TERM))];
            const v = verdictOf(problems, { expected: "f1 and v4 both in Term zone 1 at Z(MB, Halves 1) (±2 and ±4); Term seats nothing", ok: "the folder stacked with the editor", seenBy, tolerance: "±4 pt" });
            return withFallback(v, [ctx.fallback7]);
          },
        },
      ],
    },
    {
      text: "Flip through the stack: ⌃⌥⌘C twice",
      driver: "hotkey",
      why: "I flip between the folder and the editor.",
      async run(t, ctx) {
        const { events } = live(t);
        const desk = await readDesk(t);
        const f1 = ctx.f1?.cg ?? 0;
        await focusWindow(t, desk, f1, "MB");
        ctx.cycle8 = { fronts: [f1], frames: await framesOf(t, [ctx.f1?.cg, ctx.v4?.cg, ctx.k1?.cg]), rev: await revision(t) };
        for (let i = 0; i < 2; i++) {
          const front = ctx.cycle8.fronts.at(-1) ?? null;
          const mark = events.mark();
          await postKey(t, desk, "ctrl+alt+cmd+c", { side: "MB", window: front ?? undefined });
          if (!(await events.waitFor(/^#\d+ cycleZone\b/, { after: mark, capMs: 3_000 }))) throw new Error(`koko logged no cycleZone line after press ${i + 1}`);
          ctx.cycle8.fronts.push(await frontLeaves(t, front, 2_000));
        }
      },
      checks: [
        {
          name: "zones02.c8 cycle-by-key",
          expect: "each press brings forward the next window by key, wrapping to the lowest, so the folder and the editor take turns, and nothing moves",
          kind: "unchanged",
          handledBy: /^#\d+ cycleZone\b/,
          // The order is the window key, not which window was used last.
          asBuilt: "docs/spec/send-and-hotkeys.md#Cycling the windows stacked in a zone",
          async judge(t, ctx) {
            const c = ctx.cycle8;
            const expected = "fronts f1 → the next higher key in zone 1, wrapping to the lowest → the next (f1 → v4 → f1 with v4's key lower); frames ±1; the revision still";
            if (c === undefined) return verdictOf(["not run"], { expected, ok: "", seenBy });
            const s = await stateNow(t);
            const zone = wsNumber(s, TERM).zones.find((z) => z.number === 1)?.id;
            const stack = wsNumber(s, TERM).windows.filter((w) => w.zone === zone).sort((a, b) => a.key - b.key);
            const next = (cg: number | null): number | null => {
              const at = stack.findIndex((w) => w.windowID === cg);
              return at === -1 ? null : ((stack[at + 1] ?? stack[0])?.windowID ?? null);
            };
            const first = c.fronts[0] ?? null;
            const want = [first, next(first), next(next(first))];
            const problems: string[] = [];
            if (!Bun.deepEquals(c.fronts, want)) problems.push(`the front windows were ${c.fronts.join(" → ")}, not ${want.join(" → ")}`);
            problems.push(...framesHeld(c.frames, await framesOf(t, [...c.frames.keys()]), 1));
            const now = await revision(t);
            if (now !== c.rev) problems.push(`the revision moved from ${c.rev} to ${now}`);
            return verdictOf(problems, { expected, ok: "by window key, as built, nothing moved", seenBy: "kh windows focused, kh windows frame and koko ping", tolerance: "±1 pt", facts: [`zone 1 by key: ${stack.map((w) => `${w.windowID} (key ${w.key})`).join(", ")}`] });
          },
        },
      ],
    },
    {
      text: "Float the folder out with ⇧",
      driver: "drag",
      why: "With ⇧ I take it out of the stack and leave it floating.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.before9 = await framesOf(t, [ctx.k1?.cg]);
        ctx.d9 = await titleDrag(t, ctx.f1?.cg ?? 0, () => pointAt(desk, 0.75, 0.5), { shift: "hold" });
        if (ctx.d9.drag !== undefined) await settledFrames(t, [ctx.f1?.cg ?? 0], "native");
        else t.note(`⇧ drag not exercised: ${ctx.d9.skip ?? "no drag"}`);
      },
      checks: [
        {
          name: "zones02.c9 shift-floats",
          expect: "with ⇧ held no overlay comes, the folder ends free where it was dropped even over the right half, the editor stays alone on the left, and the terminal does not move",
          kind: "unchanged",
          handledBy: /^#\d+ pointer\b/,
          async judge(t, ctx) {
            const expected = "no koko layer-1000 window while ⇧ was held; f1 free at droppedFrame ±1, not snapped; zone 1 holds v4 only and Term seats nothing; k1 ±1";
            const d = ctx.d9;
            if (d?.drag === undefined) return unsure({ expected, actual: `⇧ drag not exercised: ${d?.skip ?? "no drag"}`, seenBy: "kh mouse drag" });
            if (d.drag.droppedFrame === null) return unsure({ expected, actual: "kh reported no dropped frame", seenBy: "kh mouse drag" });
            const s = await stateNow(t);
            const problems: string[] = [];
            const shown = d.drag.timeline.filter((p) => p.shift).flatMap((p) => p.koko ?? []).filter((k) => k.layer === 1000 && k.frame.w > 1 && k.frame.h > 1);
            if (shown.length > 0) problems.push(`a koko layer-1000 window at ${rectText(rectOf((shown[0] as { frame: { x: number; y: number; w: number; h: number } }).frame))} while ⇧ was held`);
            const f = find(s, ctx.f1?.cg);
            if (f === undefined || f.placement !== "free") problems.push(`f1 is ${placeOf(s, f)}, not free`);
            else problems.push(...frameProblem(await axFrame(t, f.windowID), rectOf(d.drag.droppedFrame), 1, "f1"));
            const term = wsNumber(s, TERM);
            const z1 = term.zones.find((z) => z.number === 1)?.id;
            const held = term.windows.filter((w) => w.zone === z1).map((w) => w.windowID);
            if (!Bun.deepEquals(held, [ctx.v4?.cg])) problems.push(`Term zone 1 holds [${held.join(", ")}], not v4 only`);
            problems.push(...noSeats(term), ...framesHeld(ctx.before9 ?? new Map(), await framesOf(t, [ctx.k1?.cg]), 1));
            return verdictOf(problems, { expected, ok: "floated with ⇧, not snapped", seenBy: "kh mouse drag, koko state and kh windows frame", tolerance: "±1 pt" });
          },
        },
      ],
    },
    {
      text: "Drop it on the menu bar",
      driver: "drag",
      why: "I let go with the window up at the menu bar; it must not end under the bar.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        // The cursor 10 pt below the MacBook's top edge (kh displays), in the menu bar. Native top tiling is off
        // (owner decision 10).
        const top = desk.MB.d.frame.y + 10;
        ctx.d10 = await titleDrag(t, ctx.f1?.cg ?? 0, (from) => ({ x: from.x, y: top }));
        if (ctx.d10.drag === undefined) {
          t.note(`menu-bar drop not exercised: ${ctx.d10.skip ?? "no drag"}`);
          return;
        }
        await live(t).events.waitFor(/^#\d+ observed\b/, { after: ctx.d10.mark, capMs: 3_000 });
        ctx.f1At10 = (await settledFrames(t, [ctx.f1?.cg ?? 0], "native")).frames.get(ctx.f1?.cg ?? 0);
      },
      checks: [
        {
          name: "zones02.c10 below-the-bar",
          expect: "the folder stays free with its top at the bar's edge, not under the bar",
          kind: "unchanged",
          handledBy: /^#\d+ pointer\b/,
          async judge(t, ctx) {
            const expected = "f1 free, its AX top at V(MB).y ±2";
            if (ctx.d10?.drag === undefined) return unsure({ expected, actual: `menu-bar drop not exercised: ${ctx.d10?.skip ?? "no drag"}`, seenBy: "kh mouse drag" });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const f = find(s, ctx.f1?.cg);
            const problems: string[] = [];
            if (f === undefined || f.placement !== "free") problems.push(`f1 is ${placeOf(s, f)}, not free`);
            const v = V(desk.MB.d, desk.inset);
            const at = await axFrame(t, ctx.f1?.cg ?? 0);
            if (Math.abs(at.y - v.y) > 2) problems.push(`f1's top is ${at.y}, not V(MB).y ${v.y} ±2`);
            return verdictOf(problems, { expected, ok: "below the bar", seenBy, tolerance: "±2 pt", facts: [`f1 at ${rectText(at)}`] });
          },
        },
      ],
    },
    {
      text: "A look at my notes",
      driver: "hotkey",
      why: "I check my notes for a moment.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.termIds = wsNumber(desk.state, TERM).windows.map((w) => w.windowID);
        await postKey(t, desk, "ctrl+alt+cmd+6", { side: "MB" });
        await shows(t, desk, NOTES);
        await settledFrames(t, wsNumber(await stateNow(t), NOTES).windows.map((w) => w.windowID), "electron");
      },
      checks: [
        {
          name: "zones02.c11 notes-glance",
          expect: "the laptop shows Notes as day-04 left it, and the side task's windows are parked",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "MB", NOTES)];
            const notes = wsNumber(s, NOTES);
            const z1 = notes.zones.find((z) => z.number === 1)?.id;
            const stack = notes.windows.filter((w) => w.zone === z1).sort((a, b) => a.key - b.key);
            const zone = Z(desk.MB.d, desk.inset, WRITING[0] as Fractions);
            for (const [i, m] of stack.entries()) problems.push(...frameProblem(await axFrame(t, m.windowID), A(zone, stack.length, i, "horizontal", padding(t)), 4, `${m.app ?? m.bundleId} (key ${m.key})`));
            const todoist = roleWindow(s, "todoist");
            if (!inZone(s, todoist, NOTES, 3) || todoist === undefined) problems.push(`Todoist is ${placeOf(s, todoist)}`);
            else problems.push(...frameProblem(await axFrame(t, todoist.windowID), Z(desk.MB.d, desk.inset, WRITING[2] as Fractions), 4, "Todoist"));
            problems.push(...(await parkedProblems(t, desk, ctx.termIds ?? [], "Term")));
            return verdictOf(problems, { expected: "MB shows Notes at afterNotes's frames ±4 (KokoBrain and Claude ↔ in zone 1 by key, Todoist in zone 3); Term's windows parked", ok: "the notes as they were", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "And back to the side task",
      driver: "hotkey",
      why: "Back to the task; everything must be where I left it.",
      async run(t) {
        const desk = await readDesk(t);
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "MB" });
        await shows(t, desk, TERM);
        await settledFrames(t, wsNumber(await stateNow(t), TERM).windows.map((w) => w.windowID), "electron");
      },
      checks: [
        {
          name: "zones02.c12 term-back",
          expect: "back on Term every window is where it was left: the folder up at the bar, the editor left, the terminal right",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "MB", TERM)];
            // With no menu-bar drop f1 has no frame of c10's to come back to: only the halves are judged.
            const skipped = ctx.d10?.drag === undefined ? `f1 not judged: the menu-bar drop was not exercised (${ctx.d10?.skip ?? "no drag"})` : undefined;
            if (skipped === undefined) {
              if (ctx.f1At10 === undefined) problems.push("no f1 frame from c10");
              else problems.push(...frameProblem(await axFrame(t, ctx.f1?.cg ?? 0), ctx.f1At10, 2, "f1"));
            }
            problems.push(...(await inHalf(t, desk, ctx.v4, 1, 4, "v4")), ...(await inHalf(t, desk, ctx.k1, 2, 2, "k1")));
            const v = verdictOf(problems, { expected: "f1 at c10's frame ±2; v4 at Z(MB, Halves 1) ±4 and k1 at Z(MB, Halves 2) ±2", ok: "everything where it was left", seenBy, tolerance: "±4 pt" });
            return withFallback(v, [skipped]);
          },
        },
      ],
    },
    {
      text: "Done with the side task",
      driver: "cli",
      why: "The task is done; I close its windows and its workspace.",
      async run(t, ctx) {
        const { apps, koko } = live(t);
        for (const w of [ctx.f1, ctx.v4]) if (w !== undefined) t.note(`close ${w.cg}: ${await apps.closeWindow(w)}`);
        // kitty goes only through the registry's pid and lstart check.
        if (ctx.kitty !== undefined) t.note(`kitty: ${await apps.quitOwned(ctx.kitty)}`);
        await koko.waitState((s) => wsNumber(s, TERM).windows.length === 0, "Term empty", 5_000);
        const desk = await readDesk(t);
        const r = await koko.deleteWorkspace("Term", NOTES, desk.MB.key);
        if (!r.reply.ok) throw new Error(`koko delete Term answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
        await koko.waitState((s) => !s.workspaces.some((w) => w.name === "Term"), "no Term workspace", 3_000);
        await shows(t, desk, NOTES);
      },
      checks: [
        {
          name: "zones02.c13 back-to-notes",
          expect: "the side task is gone: no Term workspace, the laptop shows Notes, and the desk is afterNotes again",
          async judge(t) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            if (s.workspaces.some((w) => w.name === "Term")) problems.push('a workspace named "Term" is left');
            problems.push(...showsProblem(s, desk, "MB", NOTES));
            const v = await afterNotes.holds(t);
            if (!passed(v)) problems.push(v.actual);
            return verdictOf(problems, { expected: `no workspace named Term; MB shows Notes; ${v.expected}`, ok: "afterNotes holds", seenBy: v.seenBy });
          },
        },
      ],
    },
  ],
  never: [
    { name: "no-content-presses", text: "no press inside kitty's terminal area or Finder's content: only title-bar drags" },
    { name: "finder-kept", text: "Finder is never quit" },
    { name: "shift-released", text: "⇧ is never left down after a step: kh releases it on exit" },
  ],
  leaves: `the ${afterNotes.name} desk again: Notes on the MacBook in its writing variant, Term deleted`,
});
