import { after, info, scenario, unsure, type T, type Verdict } from "../../src/dsl/scenario";
import { catalog, spec } from "../../src/drivers/app-catalog";
import type { KhControls, KhDrag, KhFocused } from "../../src/drivers/kh-types";
import { isParked, rectText, type Fractions } from "../../src/oracles/frames";
import type { KokoState, KWorkspace, Rect } from "../../src/oracles/state";
import { placementMisses } from "../../src/oracles/ui";
import {
  afterCall,
  appWindow,
  axFrame,
  bindRole,
  focusWindow,
  frameProblem,
  framesHeld,
  framesOn,
  HALVES,
  inZone,
  K,
  kokoPid,
  kokoWindow,
  live,
  midday,
  padding,
  placeOf,
  pollFocus,
  postKey,
  processedSince,
  readDesk,
  expectedLabel,
  rectOf,
  roleWindow,
  ROLES,
  seatProblem,
  settledFrames,
  shotOf,
  stateNow,
  titlesOf,
  typeInto,
  V,
  verdictOf,
  waitFor,
  waitMs,
  windowFrames,
  workspaceOf,
  wsNumber,
  Z,
  A,
  type Desk,
  type Role,
  type Side,
} from "../fixtures";

/** What a step found while it ran, for a check judged after the whole run. */
type Found = { problems: string[]; facts: string[] };
type Hop = { to: "WhatsApp" | "Claude"; line: string | null; awMoved: string[] };
type Ctx = {
  start?: Map<number, Rect>;
  sent1?: string;
  mbBefore?: Map<number, Rect>;
  devIds?: number[];
  mark?: number;
  prompt2?: KhControls;
  focused2?: KhFocused;
  typing3?: string | null;
  allBefore?: Map<number, Rect>;
  grab6?: { x: number; y: number };
  d6?: { drag?: KhDrag; skip?: string; mark: number };
  claudeBefore?: Rect;
  fallback7?: string;
  c9?: Found;
  waIds?: number[];
  awBefore?: Map<number, Rect>;
  hops?: Hop[];
};

const seenBy = "koko state and kh windows frame";
const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));
const chromeBundle = catalog.chrome.bundleId;
const whatsappBundle = catalog.whatsapp.bundleId;
const claudeBundle = catalog.claude.bundleId;
const half = (i: 0 | 1): Fractions => HALVES[i] as Fractions;
/** Workspace 5, made by step 2. */
const CALL = 5;

const shownOn = (s: KokoState, desk: Desk, side: Side): KWorkspace | undefined => s.workspaces.find((w) => w.id === s.displays.find((d) => d.id === desk[side].key)?.activeWorkspace);
const showsProblem = (s: KokoState, desk: Desk, side: Side, n: number): string[] => {
  const w = shownOn(s, desk, side);
  return w?.number === n ? [] : [`the ${side} shows ${w === undefined ? "no workspace" : `workspace ${w.number ?? `"${w.name}"`}`}, not ${n}`];
};
const hiddenProblem = (s: KokoState, n: number): string[] => (s.displays.some((d) => d.activeWorkspace === wsNumber(s, n).id) ? [`workspace ${n} is shown`] : []);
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

/** Every `#n` line from `mark` that changed what a display shows. */
const switchesSince = (t: T, mark: number): string[] =>
  processedSince(t, mark, /^#\d+ /).flatMap((l) => (l.event.type === "processed" && l.event.shownBefore !== undefined && !Bun.deepEquals(l.event.shownBefore, l.event.shownAfter) ? [l.message] : []));

/** The status item's label for the workspaces shown, main display first (P06 may hide it). */
async function labelProblems(t: T, want: string): Promise<{ problems: string[]; fact?: string }> {
  const labels = (await live(t).desktop.menu()).labels;
  if (labels.length === 0) return { problems: [], fact: "the status item's label is not readable (P06)" };
  return { problems: labels[0] === want ? [] : [`the status item reads "${labels[0]}", not "${want}"`] };
}

/** Every role window's AX frame on a shown workspace: the scenario's start frames. */
async function startFrames(t: T): Promise<Map<number, Rect>> {
  const s = await stateNow(t);
  const titles = await titlesOf(t);
  const shown = new Set(s.displays.map((d) => d.activeWorkspace));
  const out = new Map<number, Rect>();
  for (const role of Object.keys(ROLES) as Role[]) {
    const w = roleWindow(s, role, titles);
    if (w !== undefined && shown.has(workspaceOf(s, w.key)?.id ?? null)) out.set(w.windowID, await axFrame(t, w.windowID));
  }
  return out;
}

/** Claude at `Z(MB, Halves 1)` ±4 and Chrome-A at `Z(MB, Halves 2)` ±2: Ai at 50/50. */
async function aiHalves(t: T, desk: Desk): Promise<string[]> {
  const s = await stateNow(t);
  const problems: string[] = [];
  const claude = roleWindow(s, "claude");
  const chromeA = roleWindow(s, "chromeA", await titlesOf(t));
  if (claude === undefined) problems.push("no Claude window");
  else problems.push(...frameProblem(await axFrame(t, claude.windowID), Z(desk.MB.d, desk.inset, half(0)), 4, "Claude"));
  if (chromeA === undefined) problems.push("no Chrome-A window");
  else problems.push(...frameProblem(await axFrame(t, chromeA.windowID), Z(desk.MB.d, desk.inset, half(1)), 2, "Chrome-A"));
  return problems;
}

/** Dev at `morning`'s frames on the AW: Herdr in the left half ±2, the ↕ stack by key in the right half ±4. */
async function devFrames(t: T, desk: Desk): Promise<string[]> {
  const s = await stateNow(t);
  const dev = wsNumber(s, 3);
  const problems: string[] = [];
  const herdr = roleWindow(s, "herdr");
  if (herdr !== undefined) problems.push(...frameProblem(await axFrame(t, herdr.windowID), Z(desk.AW.d, desk.inset, half(0)), 2, "Herdr"));
  const z2 = dev.zones.find((z) => z.number === 2);
  const stack = dev.windows.filter((w) => w.zone === z2?.id).sort((a, b) => a.key - b.key);
  const zone = Z(desk.AW.d, desk.inset, half(1));
  for (const [i, m] of stack.entries()) problems.push(...frameProblem(await axFrame(t, m.windowID), A(zone, stack.length, i, "vertical", padding(t)), 4, `${m.app ?? m.bundleId} (key ${m.key})`));
  return problems;
}

/** Workspace number of each window, by key. */
const memberships = (s: KokoState): Map<number, number | null> => new Map(s.workspaces.flatMap((w) => w.windows.map((x) => [x.key, w.number] as const)));
const membershipChanges = (a: Map<number, number | null>, b: Map<number, number | null>): string[] =>
  [...new Set([...a.keys(), ...b.keys()])].filter((k) => a.get(k) !== b.get(k)).map((k) => `window ${k}: ${a.get(k) ?? "none"} → ${b.get(k) ?? "none"}`);

/** A judged verdict that becomes CHECK, with the reason, when the gesture took its fallback. */
const withFallback = (v: Verdict, reason: string | undefined): Verdict => (reason === undefined || v.status !== "PASS" ? v : unsure({ ...v, actual: `${v.actual}; ${reason}` }));

/** Waits for a mutation's revision in live state, or the step fails. */
async function sent(t: T, n: number, key: number): Promise<void> {
  const { koko } = live(t);
  const r = await koko.send(n, key);
  if (!r.reply.ok) throw new Error(`koko send ${n} --window ${key} answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
  if (!(await koko.waitState((s) => workspaceOf(s, key)?.number === n, `window ${key} in workspace ${n}`, 3_000)).ok) throw new Error(`window ${key} is not in workspace ${n} after koko send`);
}

/** The point to drop Chrome-A at, and where kh grabs it: its tab strip (P07), or null when kh finds no safe point. */
async function tabStrip(t: T, cg: number): Promise<{ x: number; y: number } | null> {
  try {
    return (await live(t).kh.grab(cg, "titlebar")).point;
  } catch (e) {
    t.note(`kh windows grab ${cg} --kind titlebar: ${message(e)}`);
    return null;
  }
}

/** Place Chrome's title near the laptop's top edge so the dropped window still belongs to Ai.
 * With an AW above, its screen can receive the pointer beyond that edge. With the AW beside
 * the laptop, stay on the panel and let the bar clamp the window after mouse-up. */
function shortDragTarget(desk: Desk, from: { x: number; y: number }, frame: Rect) {
  const mb = desk.MB.d.frame, aw = desk.AW.d.frame;
  const overlapLeft = Math.max(mb.x, aw.x), overlapRight = Math.min(mb.x + mb.w, aw.x + aw.w);
  const acrossTop = aw.y + aw.h === mb.y && overlapRight - overlapLeft > 40;
  const x = acrossTop ? Math.min(Math.max(from.x, overlapLeft + 20), overlapRight - 20) : from.x;
  const y = acrossTop ? Math.max(mb.y - 150, mb.y + from.y - frame.y - frame.height / 2 + 2) : mb.y + 1;
  return { x, y };
}

export default scenario<Ctx>({
  id: "day-03",
  title: "A call: WhatsApp and the shared Chrome page on the big screen, then everything goes home",
  story:
    "After midday: a call starts, so the owner makes a Call workspace on the big screen in one quick move, brings WhatsApp into it while building and puts it on the right; the shared Chrome page is dragged up from the laptop, first too short with ⇧, then onto the left half; after the call it goes home by its workspace number, a stray move is sent straight back, the big screen returns to code, and the owner alternates fast between Claude and WhatsApp.",
  catches:
    "A new workspace on the display the keyboard is not on, a typed name that does not replace the suggestion, a window brought in while building that is left behind, a short drag that leaves Chrome over the bar or changes its seat, a cross-display drop that misses the zone, a send home that does not take the seat or moves the keyboard, a send back that loses the window's size, and fast alternation that leaves a window of a hidden workspace on screen or the keyboard on a parked window.",
  tags: ["day", "full"],
  start: after("day-02", midday),
  // WhatsApp, Herdr and GitHub Desktop move with the switches, and so does whatever the owner keeps in the AW’s initial workspace.
  mayMove: Object.values(catalog).map((r) => r.bundleId),
  context: () => ({}),
  steps: [
    {
      text: "WhatsApp waits in the AW’s initial workspace",
      driver: "cli",
      why: "Like every morning, WhatsApp sits in the other workspace until a call.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.start = await startFrames(t);
        const wa = await appWindow(t, "day-03", "whatsapp");
        const s = await stateNow(t);
        const home = workspaceOf(s, wa.key);
        if (home?.number !== desk.spare) {
          await sent(t, desk.spare, wa.key);
          ctx.sent1 = `WhatsApp was in workspace ${home?.number ?? home?.name}, sent to ${desk.spare} by koko send`;
          t.note(ctx.sent1);
        }
      },
      checks: [
        {
          name: "day03.c1 whatsapp-waiting",
          expect: "WhatsApp is in the AW’s initial workspace, which is hidden, and its window is parked",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const wa = roleWindow(s, "whatsapp");
            const problems: string[] = [];
            if (wa === undefined) problems.push("no WhatsApp window in koko state");
            else {
              if (workspaceOf(s, wa.key)?.number !== desk.spare) problems.push(`WhatsApp is ${placeOf(s, wa)}`);
              problems.push(...hiddenProblem(s, desk.spare), ...(await parkedProblems(t, desk, [wa.windowID], "WhatsApp")));
            }
            return verdictOf(problems, { expected: "WhatsApp a member of the hidden initial AW workspace; WhatsApp parked", ok: "waiting in the spare workspace", seenBy, facts: ctx.sent1 === undefined ? [] : [ctx.sent1] });
          },
        },
      ],
    },
    {
      text: "A call starts: a workspace on the big screen in one quick move",
      driver: "hotkey",
      why: "The call starts; I flick to the big screen and make a workspace in the same breath.",
      async run(t, ctx) {
        const { apps, events } = live(t);
        const desk = await readDesk(t);
        ctx.mbBefore = framesOn(desk, await windowFrames(t), "MB");
        ctx.devIds = wsNumber(desk.state, 3).windows.map((w) => w.windowID);
        const mark = events.mark();
        t.note(await apps.activate("vscode"));
        // Sequenced on koko's handling, then 100 ms: fast, but not a raw race (R3 §2.6). VS Code already in front
        // posts no activation, and the AW is focused the usual way.
        if (await events.waitFor(/^#\d+ activated\b/, { after: mark, capMs: 3_000 })) await waitMs(t, 100);
        else {
          t.note("koko logged no activated line after activating VS Code; it was already in front");
          if (!(await pollFocus(t, desk, "AW"))) await focusWindow(t, desk, (await bindRole(t, "vscode")).windowID, "AW");
        }
        ctx.mark = events.mark();
        await postKey(t, desk, "ctrl+alt+cmd+n", { side: "AW" });
        const prompt = await waitFor(t, () => kokoWindow(t, "New workspace"), 3_000, "the New workspace prompt");
        if (prompt.ok) ctx.prompt2 = prompt.value;
        ctx.focused2 = await live(t).kh.focused(await kokoPid(t));
      },
      checks: [
        {
          name: "day03.c2 new-follows-keyboard",
          expect: "workspace 5 shows on the big screen, not the laptop; Dev is parked and the laptop does not move; the name field holds the focus and the window in front is not a parked one",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "AW", CALL)];
            if (shownOn(s, desk, "MB")?.number === CALL) problems.push("workspace 5 is on the MacBook");
            problems.push(...(await parkedProblems(t, desk, ctx.devIds ?? [], "Dev")));
            problems.push(...framesHeld(ctx.mbBefore ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 1));
            const f = ctx.focused2;
            const el = f?.appElement ?? null;
            if (el?.pid !== (await kokoPid(t)) || el.role !== "AXTextField" || el.windowTitle !== "New workspace") problems.push(`koko's focused element is ${el === null ? "none" : `${el.role} in "${el.windowTitle}"`}`);
            if (f?.window !== null && f?.window !== undefined && isParked(await axFrame(t, f.window), macsOf(desk))) problems.push(`the front app's focused window ${f.window} is parked`);
            return verdictOf(problems, {
              expected: "5 shown on the AW, not the MacBook; Dev's windows parked; MB frames ±1; koko's focused element the New workspace field; the front window not parked",
              ok: "the call workspace came up where the keyboard was",
              seenBy: "koko state, kh windows frame and kh windows focused --pid",
              tolerance: "±1 pt",
              // P13: the system-wide focused element is empty for koko's prompt, so koko's own app focus is read (Issue 23).
              facts: [`system-wide focused element: ${f?.element === null || f?.element === undefined ? "none" : `${f.element.role} of pid ${f.element.pid}`}`],
            });
          },
        },
      ],
    },
    {
      text: "Name it Call",
      driver: "panel",
      why: "Typing a name must replace the suggested one.",
      async run(t, ctx) {
        const { kh } = live(t);
        ctx.typing3 = await typeInto(t, "Call", "New workspace");
        await kh.pressButton(await kokoPid(t), "New workspace", "Create");
        if (!(await waitFor(t, () => kokoWindow(t, "Build mode"), 3_000, "the build panel")).ok) throw new Error("no Build mode window after Create");
      },
      checks: [
        {
          name: "day03.c3 named-call",
          expect: 'workspace 5 is "Call", the build panel is at the top of the big screen, and the menu bar lists Ai and Call in display order',
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const call = s.workspaces.find((w) => w.number === CALL);
            if (call?.name !== "Call") problems.push(`workspace 5 is ${call === undefined ? "missing" : `"${call.name}"`}`);
            const panel = await kokoWindow(t, "Build mode");
            if (panel?.frame === null || panel === undefined) problems.push("no Build mode window with a frame");
            else problems.push(...placementMisses(rectOf(panel.frame), K(desk.AW.d), "panel"));
            // "1 Ai | 5 Call" is 13 characters, so numbers only (R2 B10).
            const label = await labelProblems(t, expectedLabel(desk, [desk.ai, "Ai"], [5, "Call"]));
            problems.push(...label.problems);
            const facts = [ctx.typing3, label.fact].filter((x): x is string => typeof x === "string");
            return verdictOf(problems, { expected: '5 "Call"; "Build mode" at panelTop(K(AW)) centred ±2; the main-first status label', ok: "named Call, the panel open", seenBy: "koko state, kh windows controls and the status item", tolerance: "±2 pt", facts });
          },
        },
      ],
    },
    {
      text: "WhatsApp joins while I build",
      driver: "app",
      why: "I bring WhatsApp in for the call.",
      async run(t, ctx) {
        const { apps, events } = live(t);
        ctx.mark = events.mark();
        t.note(await apps.activate("whatsapp"));
        await events.waitFor(/^#\d+ activated\b/, { after: ctx.mark, capMs: 3_000 });
        await live(t).koko.waitState((s) => workspaceOf(s, roleWindow(s, "whatsapp")?.key ?? -1)?.number === CALL, "WhatsApp in Call", 3_000);
      },
      checks: [
        {
          name: "day03.c4 whatsapp-brought-in",
          expect: "no display switches; WhatsApp is a free member of Call on the big screen, almost all inside it, and the AW’s initial workspace no longer lists it",
          kind: "unchanged",
          handledBy: /^#\d+ activated\b/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const wa = roleWindow(s, "whatsapp");
            const problems = switchesSince(t, ctx.mark ?? 0).map((l) => `a display switched: ${l}`);
            if (wa === undefined) problems.push("no WhatsApp window");
            else {
              if (workspaceOf(s, wa.key)?.number !== CALL || wa.placement !== "free") problems.push(`WhatsApp is ${placeOf(s, wa)}, not free in Call`);
              if (wa.display !== desk.AW.key) problems.push(`WhatsApp's display is ${wa.display}, not the AW`);
              const f = await axFrame(t, wa.windowID);
              const v = V(desk.AW.d, desk.inset);
              const inside = (Math.max(0, Math.min(f.x + f.width, v.x + v.width) - Math.max(f.x, v.x)) * Math.max(0, Math.min(f.y + f.height, v.y + v.height) - Math.max(f.y, v.y))) / (f.width * f.height);
              if (!(inside >= 0.95)) problems.push(`only ${(inside * 100).toFixed(1)} % of WhatsApp is inside V(AW)`);
            }
            if (wsNumber(s, desk.spare).windows.some((w) => w.bundleId === whatsappBundle)) problems.push("the AW’s initial workspace still lists WhatsApp");
            return verdictOf(problems, { expected: "no shown change; WhatsApp free in Call, display AW, ≥ 95 % inside V(AW); not in the AW’s initial workspace", ok: "brought in", seenBy: "koko's events log, koko state and kh windows frame" });
          },
        },
      ],
    },
    {
      text: "WhatsApp to the right half",
      driver: "hotkey",
      why: "WhatsApp goes beside the page I will share.",
      async run(t) {
        const { desktop } = live(t);
        const desk = await readDesk(t);
        const wa = await bindRole(t, "whatsapp");
        await focusWindow(t, desk, wa.windowID, "AW");
        // The zone key before Done: build mode is the seat editor, so Call zone 2 seats WhatsApp (owner decision on Issue 10).
        await postKey(t, desk, "ctrl+alt+cmd+f2", { side: "AW", window: wa.windowID });
        await live(t).koko.waitState((s) => inZone(s, roleWindow(s, "whatsapp"), CALL, 2), "WhatsApp in Call zone 2", 3_000);
        await desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "day03.c5 whatsapp-right-half",
          expect: "WhatsApp fills Call's right half on the big screen, or keeps its minimum width at the half's left edge, and that half seats WhatsApp",
          async judge(t) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const wa = roleWindow(s, "whatsapp");
            const problems: string[] = [];
            const facts: string[] = [];
            const zone = Z(desk.AW.d, desk.inset, half(1));
            const minW = spec("whatsapp").minWidth;
            if (minW === null) facts.push("probe fact missing: P09.whatsapp");
            const want = minW !== null && minW > zone.width + 4 ? { ...zone, width: minW } : zone;
            if (want !== zone) facts.push(`WhatsApp is ${minW} wide in a ${zone.width} zone`);
            if (!inZone(s, wa, CALL, 2) || wa === undefined) problems.push(`WhatsApp is ${placeOf(s, wa)}`);
            else problems.push(...frameProblem((await settledFrames(t, [wa.windowID], "native")).frames.get(wa.windowID), want, 4, "WhatsApp"));
            problems.push(...seatProblem(wsNumber(s, CALL), 2, [whatsappBundle]));
            return verdictOf(problems, { expected: `WhatsApp in Call zone 2 at Z(AW, Halves 2) ±4 (minW at x ±4 when it does not fit); Call zone 2 seats [${whatsappBundle}]`, ok: "WhatsApp on the right", seenBy, tolerance: "±4 pt", facts });
          },
        },
      ],
    },
    {
      text: "A too-short first drag of Chrome, holding ⇧",
      driver: "drag",
      why: "I meant to float the page over the big screen, but let go too early.",
      async run(t, ctx) {
        const { kh, events } = live(t);
        const desk = await readDesk(t);
        const chromeA = await bindRole(t, "chromeA");
        await kh.focus(chromeA.windowID);
        const from = await tabStrip(t, chromeA.windowID);
        const mark = events.mark();
        if (from === null) {
          ctx.d6 = { skip: "not exercised: no safe point on Chrome's tab strip (P07)", mark };
          t.note(ctx.d6.skip ?? "");
          return;
        }
        ctx.grab6 = from;
        const to = shortDragTarget(desk, from, await axFrame(t, chromeA.windowID));
        try {
          const drag = await kh.drag({ window: chromeA.windowID, from, to, kind: "move", shift: "hold", watchPid: await kokoPid(t) });
          ctx.d6 = { drag, mark };
        } catch (e) {
          ctx.d6 = { skip: `not exercised: ${message(e)}`, mark };
          t.note(ctx.d6.skip ?? "");
          return;
        }
        await events.waitFor(/^#\d+ observed\b/, { after: mark, capMs: 3_000 });
        await settledFrames(t, [chromeA.windowID], "native");
      },
      checks: [
        {
          name: "day03.c6 short-drag-stays",
          expect: "Chrome stays a free member of Ai on the laptop, moved down below the bar with its dropped x and width, and Ai's right half still seats Chrome",
          kind: "unchanged",
          handledBy: /^#\d+ pointer\b/,
          // Outside build mode no drop changes a seat (owner decision on Issue 10), so the ⇧-drop keeps it.
          asBuilt: "docs/spec/build-mode-and-templates.md#Seats: which app goes in which zone",
          async judge(t, ctx) {
            const expected = `Chrome-A free in Ai only, display MB; top V(MB).y ±2, x and width droppedFrame's ±2 (R2 B8); Ai zone 2 seats [${chromeBundle}]`;
            const d = ctx.d6;
            if (d?.drag === undefined) return unsure({ expected, actual: d?.skip ?? "no drag", seenBy: "kh windows grab and kh mouse drag" });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const a = roleWindow(s, "chromeA", await titlesOf(t));
            const problems: string[] = [];
            if (a === undefined) problems.push("no Chrome-A window");
            else {
              if (workspaceOf(s, a.key)?.number !== desk.ai || a.placement !== "free") problems.push(`Chrome-A is ${placeOf(s, a)}, not free in Ai`);
              if (a.display !== desk.MB.key) problems.push(`Chrome-A's display is ${a.display}, not the MacBook`);
              const f = await axFrame(t, a.windowID);
              const dropped = d.drag.droppedFrame;
              if (Math.abs(f.y - V(desk.MB.d, desk.inset).y) > 2) problems.push(`Chrome-A's top is ${f.y}, not V(MB).y ${V(desk.MB.d, desk.inset).y} ±2`);
              if (dropped === null) problems.push("kh reported no dropped frame");
              else if (Math.abs(f.x - dropped.x) > 2 || Math.abs(f.width - dropped.w) > 2) problems.push(`Chrome-A's x and width are ${f.x}, ${f.width}, not the dropped ${dropped.x}, ${dropped.w} ±2`);
            }
            problems.push(...seatProblem(wsNumber(s, desk.ai), 2, [chromeBundle]));
            return verdictOf(problems, { expected, ok: "stayed on the laptop, below the bar, the seat kept, as built", seenBy: "kh mouse drag, koko state and kh windows frame", tolerance: "±2 pt", facts: ctx.grab6 === undefined ? [] : [`grabbed at (${ctx.grab6.x}, ${ctx.grab6.y})`] });
          },
        },
      ],
    },
    {
      text: "Then I drop it on the big screen's left half",
      driver: "drag",
      why: "The shared page goes on the left of the big screen for the call.",
      async run(t, ctx) {
        const { kh, events } = live(t);
        const desk = await readDesk(t);
        const chromeA = await bindRole(t, "chromeA");
        const claude = roleWindow(desk.state, "claude");
        if (claude !== undefined) ctx.claudeBefore = await axFrame(t, claude.windowID);
        await kh.focus(chromeA.windowID);
        const from = await tabStrip(t, chromeA.windowID);
        const v = V(desk.AW.d, desk.inset);
        const mb = desk.MB.d.frame;
        const overlapTop = Math.max(mb.y, v.y), overlapBottom = Math.min(mb.y + mb.h, v.y + v.height);
        const y = overlapBottom > overlapTop ? (overlapBottom + overlapTop) / 2 : v.y + v.height / 2;
        const to = { x: v.x + v.width / 4, y };
        if (from === null) ctx.fallback7 = "cross-display drag not exercised: no safe point on Chrome's tab strip (P07)";
        else {
          const mark = events.mark();
          try {
            await kh.drag({ window: chromeA.windowID, from, to, kind: "move", watchPid: await kokoPid(t) });
            t.note(`dragged from (${from.x}, ${from.y}) to the AW's left half at (${to.x}, ${to.y})`);
            await events.waitFor(/^#\d+ pointer\b/, { after: mark, capMs: 3_000 });
          } catch (e) {
            ctx.fallback7 = `cross-display drag not exercised: ${message(e)}`;
          }
        }
        if (ctx.fallback7 !== undefined) {
          t.note(ctx.fallback7);
          await sent(t, CALL, chromeA.key);
          await focusWindow(t, desk, chromeA.windowID, "AW");
          await postKey(t, desk, "ctrl+alt+cmd+f1", { side: "AW", window: chromeA.windowID });
        }
        await live(t).koko.waitState((s) => inZone(s, roleWindow(s, "chromeA"), CALL, 1), "Chrome-A in Call zone 1", 3_000);
      },
      checks: [
        {
          name: "day03.c7 chrome-crossed",
          expect: "Chrome fills Call's left half on the big screen, seating nothing there; Ai has no Chrome left and Claude does not move; the menu bar still lists Ai and Call",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const a = roleWindow(s, "chromeA", await titlesOf(t));
            const problems: string[] = [];
            if (!inZone(s, a, CALL, 1) || a === undefined) problems.push(`Chrome-A is ${placeOf(s, a)}`);
            else {
              problems.push(...frameProblem((await settledFrames(t, [a.windowID], "native")).frames.get(a.windowID), Z(desk.AW.d, desk.inset, half(0)), 2, "Chrome-A"));
              if (a.display !== desk.AW.key) problems.push(`Chrome-A's display is ${a.display}, not the AW`);
            }
            // Outside build mode a drop seats nothing (owner decision on Issue 10).
            problems.push(...seatProblem(wsNumber(s, CALL), 1, []));
            if (wsNumber(s, desk.ai).windows.some((w) => w.bundleId === chromeBundle)) problems.push("Ai still holds a Chrome window");
            const claude = roleWindow(s, "claude");
            if (claude !== undefined && ctx.claudeBefore !== undefined) problems.push(...frameProblem(await axFrame(t, claude.windowID), ctx.claudeBefore, 4, "Claude"));
            const label = await labelProblems(t, expectedLabel(desk, [desk.ai, "Ai"], [5, "Call"]));
            problems.push(...label.problems);
            const shots = [await shotOf(t, "day03-c7-macbook", desk, "MB"), await shotOf(t, "day03-c7-aw", desk, "AW")].filter((x): x is string => x !== undefined);
            const v = verdictOf(problems, {
              expected: `Chrome-A in Call zone 1 at Z(AW, Halves 1) ±2, display AW; Call zone 1 seats []; no Chrome in Ai, Claude ±4; the main-first status label`,
              ok: "the shared page is on the big screen",
              seenBy,
              tolerance: "±2 pt",
              facts: [...(label.fact === undefined ? [] : [label.fact]), ...shots.slice(1).map((p) => `shot: ${p}`)],
              shot: shots[0],
            });
            return withFallback(v, ctx.fallback7);
          },
        },
      ],
    },
    {
      text: "The call ends: Chrome goes home with the send-to-Ai hotkey",
      driver: "hotkey",
      why: "After the call the page goes back to the laptop, by its workspace number.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const chromeA = await bindRole(t, "chromeA");
        await focusWindow(t, desk, chromeA.windowID, "AW");
        ctx.mark = live(t).events.mark();
        await postKey(t, desk, `ctrl+alt+cmd+shift+${desk.ai}`, { side: "AW", window: chromeA.windowID });
        await live(t).koko.waitState((s) => workspaceOf(s, roleWindow(s, "chromeA")?.key ?? -1)?.number === desk.ai, "Chrome-A in Ai", 3_000);
      },
      checks: [
        {
          name: "day03.c8 sent-home-keyboard-stays",
          expect: "Chrome goes back to Ai's right half on the laptop, which still seats it; the keyboard stays on the big screen with WhatsApp, and nothing switches",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const a = roleWindow(s, "chromeA", await titlesOf(t));
            const problems: string[] = [];
            // Ai still seats Chrome (c6), so the send takes the seat's zone (owner decision on Issue 10).
            if (!inZone(s, a, desk.ai, 2) || a === undefined) problems.push(`Chrome-A is ${placeOf(s, a)}, not in Ai zone 2`);
            else problems.push(...frameProblem((await settledFrames(t, [a.windowID], "native")).frames.get(a.windowID), Z(desk.MB.d, desk.inset, half(1)), 2, "Chrome-A"));
            const front = await live(t).kh.focused();
            if (front.bundle !== whatsappBundle) problems.push(`${front.bundle ?? "nothing"} has the keyboard, not WhatsApp`);
            if (s.focusedDisplay !== desk.AW.key) problems.push(`focusedDisplay ${s.focusedDisplay}, not the AW`);
            problems.push(...switchesSince(t, ctx.mark ?? 0).map((l) => `a display switched: ${l}`));
            problems.push(...seatProblem(wsNumber(s, CALL), 1, []));
            return verdictOf(problems, {
              expected: "Chrome-A in Ai zone 2 at Z(MB, Halves 2) ±2; WhatsApp has the keyboard, focusedDisplay AW (send-and-hotkeys, \"Sending to the workspace another display shows\"); no shown change; Call zone 1 seats []",
              ok: "home by number, the keyboard kept",
              seenBy: "koko state, kh windows frame, kh windows focused and koko's events log",
              tolerance: "±2 pt",
            });
          },
        },
      ],
    },
    {
      text: "A window tool throws it up; I send it back at once",
      driver: "hotkey",
      why: "A window tool flung the page to the big screen by mistake, and I send it straight back.",
      async run(t, ctx) {
        const { koko } = live(t);
        const before = memberships(await stateNow(t));
        const desk = await readDesk(t);
        const chromeA = await bindRole(t, "chromeA");
        const problems: string[] = [];
        const facts: string[] = [];
        // koko puts back an AX move onto another display (owner decision 2 on this Issue; Issue 33), so the tool is a send.
        await sent(t, CALL, chromeA.key);
        const mid = memberships(await stateNow(t));
        const midChanges = membershipChanges(before, mid);
        if (!Bun.deepEquals(midChanges, [`window ${chromeA.key}: ${desk.ai} → ${CALL}`])) problems.push(`the send changed ${midChanges.join(", ") || "nothing"}`);
        // The send back goes right after the crossing (bug #8, D4 S-D4-05), so the AW frame is one unwaited read, kept as a fact.
        facts.push(`Chrome-A on the AW at ${rectText(await axFrame(t, chromeA.windowID))} when the send back went`);
        await focusWindow(t, desk, chromeA.windowID, "AW");
        await postKey(t, desk, `ctrl+alt+cmd+shift+${desk.ai}`, { side: "AW", window: chromeA.windowID });
        await koko.waitState((s) => inZone(s, roleWindow(s, "chromeA"), desk.ai, 2), "Chrome-A in Ai zone 2", 3_000);
        const end = membershipChanges(before, memberships(await stateNow(t)));
        if (end.length > 0) problems.push(`after the send back the members differ: ${end.join(", ")}`);
        ctx.c9 = { problems, facts };
      },
      checks: [
        {
          name: "day03.c9 tool-move-then-send",
          expect: "only Chrome's membership changes, to Call and back; it comes back to Ai's right half on the laptop, on screen, and the keyboard stays on the big screen",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const a = roleWindow(s, "chromeA", await titlesOf(t));
            const problems = [...(ctx.c9?.problems ?? ["not run"])];
            if (!inZone(s, a, desk.ai, 2) || a === undefined) problems.push(`Chrome-A is ${placeOf(s, a)}, not in Ai zone 2`);
            else {
              const f = (await settledFrames(t, [a.windowID], "native")).frames.get(a.windowID);
              problems.push(...frameProblem(f, Z(desk.MB.d, desk.inset, half(1)), 2, "Chrome-A"));
              if (f !== undefined && isParked(f, macsOf(desk))) problems.push("Chrome-A is off screen");
            }
            if (s.focusedDisplay !== desk.AW.key) problems.push(`focusedDisplay ${s.focusedDisplay}, not the AW`);
            return verdictOf(problems, {
              expected: "only Chrome-A's membership changes, Ai → Call → Ai; sent back at once, right after the crossing; back in Ai zone 2 at Z(MB, Halves 2) ±2 (the seat stays); on screen; focusedDisplay AW",
              ok: "sent straight back",
              seenBy,
              tolerance: "±2 pt",
              facts: ctx.c9?.facts,
            });
          },
        },
      ],
    },
    {
      text: "Chrome back in its half",
      driver: "hotkey",
      why: "The page goes back beside Claude.",
      async run(t) {
        const desk = await readDesk(t);
        const chromeA = await bindRole(t, "chromeA");
        await focusWindow(t, desk, chromeA.windowID, "MB");
        await postKey(t, desk, "ctrl+alt+cmd+f2", { side: "MB", window: chromeA.windowID });
      },
      checks: [
        {
          name: "day03.c10 chrome-home",
          expect: "Chrome fills Ai's right half on the laptop, and that half seats Chrome",
          async judge(t) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const a = roleWindow(s, "chromeA", await titlesOf(t));
            const problems: string[] = [];
            if (!inZone(s, a, desk.ai, 2) || a === undefined) problems.push(`Chrome-A is ${placeOf(s, a)}`);
            else problems.push(...frameProblem((await settledFrames(t, [a.windowID], "native")).frames.get(a.windowID), Z(desk.MB.d, desk.inset, half(1)), 2, "Chrome-A"));
            problems.push(...seatProblem(wsNumber(s, desk.ai), 2, [chromeBundle]));
            return verdictOf(problems, { expected: `Chrome-A at Z(MB, Halves 2) ±2; Ai zone 2 seats [${chromeBundle}]`, ok: "beside Claude", seenBy, tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "Back to code on the big screen",
      driver: "hotkey",
      why: "The call is over; back to my code.",
      async run(t, ctx) {
        const { apps } = live(t);
        const desk = await readDesk(t);
        // WhatsApp is shown on the AW, so its activation moves nothing.
        t.note(await apps.activate("whatsapp"));
        if (!(await pollFocus(t, desk, "AW"))) await focusWindow(t, desk, (await bindRole(t, "whatsapp")).windowID, "AW");
        ctx.waIds = wsNumber(desk.state, CALL).windows.map((w) => w.windowID);
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "AW" });
      },
      checks: [
        {
          name: "day03.c11 back-to-dev",
          expect: "the big screen shows Dev where it was this morning, WhatsApp is parked, and the menu bar lists Ai and Dev",
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, 3).id), "Dev shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            await settledFrames(t, wsNumber(s, 3).windows.map((w) => w.windowID), "electron");
            const problems = [...showsProblem(s, desk, "AW", 3), ...(await devFrames(t, desk)), ...(await parkedProblems(t, desk, ctx.waIds ?? [], "Call"))];
            const label = await labelProblems(t, expectedLabel(desk, [desk.ai, "Ai"], [3, "Dev"]));
            problems.push(...label.problems);
            return verdictOf(problems, { expected: 'AW shows Dev at morning\'s frames ±2/±4; WhatsApp parked; the main-first status label', ok: "back to code", seenBy: "koko state, kh windows frame and the status item", tolerance: "±4 pt", facts: label.fact === undefined ? [] : [label.fact] });
          },
        },
      ],
    },
    {
      text: "Alternating fast between Claude and WhatsApp",
      driver: "app",
      why: "I answer a message, check Claude, answer again, quickly, four times.",
      async run(t, ctx) {
        const { apps, events } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("claude"));
        if (!(await pollFocus(t, desk, "MB"))) throw new Error("focus did not move to the MacBook after activating Claude");
        ctx.awBefore = framesOn(desk, await windowFrames(t), "AW");
        ctx.hops = [];
        // Each hop goes as soon as koko logged the last one's activation, with no frame wait (R1 §3.4).
        for (const to of ["whatsapp", "claude", "whatsapp", "claude"] as const) {
          const mark = events.mark();
          t.note(await apps.activate(to));
          const seen = await events.waitFor(/^#\d+ activated\b/, { after: mark, capMs: 3_000 });
          const line = seen ? (processedSince(t, mark, /^#\d+ activated\b/)[0] ?? null) : null;
          const awMoved = framesHeld(ctx.awBefore, framesOn(desk, await windowFrames(t), "AW"), 1);
          ctx.hops.push({ to: to === "whatsapp" ? "WhatsApp" : "Claude", line: line?.message ?? null, awMoved });
        }
        const s = await stateNow(t);
        await settledFrames(t, wsNumber(s, desk.ai).windows.map((w) => w.windowID), "electron");
      },
      checks: [
        {
          name: "day03.c12 alternation-ends-on-ai",
          expect: "after the last hop the laptop shows Ai at 50/50, Call is hidden with WhatsApp parked, Claude has the keyboard, and the big screen kept Dev still",
          asBuilt: "docs/spec/switching-and-show-all.md#⌘-Tab to an app whose windows are all elsewhere: the desk follows",
          async judge(t, ctx) {
            const hops = ctx.hops;
            const expected = "MB shows Ai with c10's frames ±2/±4; Call hidden, WhatsApp parked; Claude has the keyboard, not a parked window; AW frames ±1 (D7; R1 §3.4)";
            if (hops === undefined) return info({ expected, actual: "not run", seenBy });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "MB", desk.ai), ...hiddenProblem(s, CALL), ...(await aiHalves(t, desk))];
            const wa = roleWindow(s, "whatsapp");
            if (wa !== undefined) problems.push(...(await parkedProblems(t, desk, [wa.windowID], "WhatsApp")));
            const front = await live(t).kh.focused();
            if (front.bundle !== claudeBundle) problems.push(`${front.bundle ?? "nothing"} has the keyboard, not Claude`);
            if (front.window !== null && isParked(await axFrame(t, front.window), macsOf(desk))) problems.push(`the keyboard is on parked window ${front.window}`);
            problems.push(...framesHeld(ctx.awBefore ?? new Map(), framesOn(desk, await windowFrames(t), "AW"), 1));
            // Hop-level results are INFO and never change the status (R3 §2.6).
            const facts = [
              "four switches of the MacBook expected",
              ...hops.map((h, i) => `hop ${i + 1} to ${h.to}: ${h.line ?? "no activated line within 3 s"}${h.awMoved.length > 0 ? `; AW moved: ${h.awMoved.join(", ")}` : ""}`),
            ];
            return verdictOf(problems, { expected, ok: "ended on Ai, the call workspace came and went on the laptop, as built", seenBy: "koko state, kh windows frame, kh windows focused and koko's events log", tolerance: "±4 pt", facts });
          },
        },
      ],
    },
  ],
  never: [
    { name: "whatsapp-untouched", text: "no click or key inside WhatsApp: only title-bar drags, activations and koko's own hotkeys" },
    { name: "never-quit", text: "WhatsApp, Herdr and T3 Code are never quit" },
    { name: "herdr-untouched", text: "Herdr is never activated, focused or typed into" },
  ],
  leaves: `the ${afterCall.name} desk: ${midday.name}, plus 5 "Call" hidden with WhatsApp seated in zone 2 and zone 1 empty`,
});
