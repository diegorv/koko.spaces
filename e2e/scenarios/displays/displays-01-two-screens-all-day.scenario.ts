import { after, scenario, unsure, type T } from "../../src/dsl/scenario";
import { catalog, spec } from "../../src/drivers/app-catalog";
import type { KhDrag, KhTexts } from "../../src/drivers/kh-types";
import type { OwnedWindow } from "../../src/drivers/registry";
import { isParked, mapFrame, overlap, rectText, type Fractions } from "../../src/oracles/frames";
import type { KokoState, KWorkspace, Rect } from "../../src/oracles/state";
import { hudLine } from "../../src/oracles/ui";
import {
  A,
  announcedSince,
  announcedWithin,
  axFrame,
  bindRole,
  borderProblems,
  devSplit,
  displayAt,
  droppedFraction,
  edgeDrag,
  focusWindow,
  frameProblem,
  framesHeld,
  framesOn,
  FULL,
  HALVES,
  hudShows,
  hudTexts,
  hudWatch,
  inZone,
  kokoPid,
  launchCapMs,
  live,
  offPlan,
  padding,
  placeOf,
  pollFocus,
  postKey,
  processedSince,
  readDesk,
  rectOf,
  revision,
  roleWindow,
  ROLES,
  seatProblem,
  settledFrames,
  shownBorders,
  splitAt,
  stateNow,
  titlesOf,
  tracked,
  twoScreens,
  V,
  verdictOf,
  waitFor,
  waitMs,
  windowFrames,
  workspaceOf,
  wsNumber,
  Z,
  zoneWidthProblem,
  type Desk,
  type DevSplit,
  type EdgeDrag,
  type Role,
  type Side,
} from "../fixtures";

/** What a step found while it ran, for a check judged after the whole run. */
type Found = { problems: string[]; facts: string[] };
type Ctx = {
  start?: Map<number, Rect>;
  split?: DevSplit;
  mark?: number;
  mbBefore?: Map<number, Rect>;
  awBefore?: Map<number, Rect>;
  allBefore?: Map<number, Rect>;
  ids?: number[];
  rev?: string;
  skip9?: string;
  before11?: Map<number, Rect>;
  members11?: Map<number, number | null>;
  hud11?: KhTexts | null;
  d12?: EdgeDrag;
  hud13?: KhTexts | null;
  d13?: EdgeDrag;
  c15?: Found;
  hud14?: KhTexts | null;
  chromeC?: OwnedWindow;
  how16?: string;
  d16?: { move?: KhDrag; edge?: EdgeDrag; skip?: string };
  tool18?: Rect;
  trip?: Rect;
  c22?: Found;
  c23?: Found;
};

const seenBy = "koko state and kh windows frame";
const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));
const chromeBundle = catalog.chrome.bundleId;
const ghBundle = catalog["github-desktop"].bundleId;
const half = (i: 0 | 1): Fractions => HALVES[i] as Fractions;
const full = FULL[0] as Fractions;
/** ⌃⌥⌘⇧→, the workspace move (ADR-0014); with two displays it reaches the other one from either side. */
const MOVE = "ctrl+alt+cmd+shift+right";
const WEB = 4;
const CALL = 5;

const shownOn = (s: KokoState, desk: Desk, side: Side): KWorkspace | undefined => s.workspaces.find((w) => w.id === s.displays.find((d) => d.id === desk[side].key)?.activeWorkspace);
const showsProblem = (s: KokoState, desk: Desk, side: Side, n: number): string[] => {
  const w = shownOn(s, desk, side);
  return w?.number === n ? [] : [`the ${side} shows ${w === undefined ? "no workspace" : `workspace ${w.number ?? `"${w.name}"`}`}, not ${n}`];
};
const hiddenProblem = (s: KokoState, n: number): string[] => (s.displays.some((d) => d.activeWorkspace === wsNumber(s, n).id) ? [`workspace ${n} is shown`] : []);
const macsOf = (desk: Desk) => desk.displays.map((d) => ({ uuid: d.uuid ?? "", cgId: d.cgId ?? 0, main: d.main, name: d.name, frame: rectOf(d.frame), visible: rectOf(d.visible) }));
const shownText = (s: KokoState, desk: Desk, side: Side): string => {
  const w = shownOn(s, desk, side);
  return w === undefined ? "no workspace" : `${w.number ?? "unnumbered"} "${w.name}"`;
};
/** The area a frame shares with the MacBook's whole frame. */
const mbOverlap = (desk: Desk, r: Rect): number => {
  const m = desk.MB.d.frame;
  return overlap(r.x, r.x + r.width, m.x, m.x + m.w) * overlap(r.y, r.y + r.height, m.y, m.y + m.h);
};
const tolOf = (bundle: string): number => (Object.values(catalog).find((r) => r.bundleId === bundle)?.tech === "electron" ? 4 : 2);

/** Each of `ids` parked; with `offMacBook`, also sharing no point with the MacBook. */
async function parkedProblems(t: T, desk: Desk, ids: number[], what: string, offMacBook = false): Promise<string[]> {
  const out: string[] = [];
  for (const id of ids) {
    const f = await axFrame(t, id);
    if (!isParked(f, macsOf(desk))) out.push(`${what}'s window ${id} is visible at ${rectText(f)}`);
    else if (offMacBook && mbOverlap(desk, f) > 0) out.push(`${what}'s window ${id} overlaps the MacBook by ${mbOverlap(desk, f)} pt² at ${rectText(f)}`);
  }
  return out;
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

/** Each window of workspace `n` in `frames` against its frame there, ±2 native and ±4 Electron. */
async function backAt(t: T, n: number, frames: ReadonlyMap<number, Rect>): Promise<string[]> {
  const s = await stateNow(t);
  const out: string[] = [];
  for (const w of wsNumber(s, n).windows) {
    const was = frames.get(w.windowID);
    if (was !== undefined) out.push(...frameProblem(await axFrame(t, w.windowID), was, tolOf(w.bundleId), `${w.app ?? w.bundleId} (window ${w.windowID})`));
  }
  return out;
}

/** Dev at the planned split `f` on `side`: Herdr in zone 1 ±2, the ↕ stack by key in zone 2 ±4 (an app wider than its zone at its minimum). */
async function devProblems(t: T, desk: Desk, side: Side, f: number): Promise<string[]> {
  const s = await stateNow(t);
  const dev = wsNumber(s, 3);
  const [z1, z2] = splitAt(f) as [Fractions, Fractions];
  const problems: string[] = [];
  const herdr = roleWindow(s, "herdr");
  if (herdr !== undefined) problems.push(...frameProblem(await axFrame(t, herdr.windowID), Z(desk[side].d, desk.inset, z1), 2, "Herdr"));
  const zone2 = dev.zones.find((z) => z.number === 2);
  const stack = dev.windows.filter((w) => w.zone === zone2?.id).sort((a, b) => a.key - b.key);
  const zone = Z(desk[side].d, desk.inset, z2);
  for (const [i, m] of stack.entries()) {
    const want = A(zone, stack.length, i, "vertical", padding(t));
    const minW = m.bundleId === ghBundle ? spec("github-desktop").minWidth : null;
    problems.push(...frameProblem(await axFrame(t, m.windowID), minW !== null && minW > want.width ? { ...want, width: minW } : want, 4, `${m.app ?? m.bundleId} (key ${m.key})`));
  }
  return problems;
}

/** Ai's zoned windows at their halves on `side`: Claude ±4 when Ai holds it, Chrome-A ±2. */
async function aiProblems(t: T, desk: Desk, side: Side): Promise<string[]> {
  const s = await stateNow(t);
  const problems: string[] = [];
  const claude = roleWindow(s, "claude");
  if (claude !== undefined && workspaceOf(s, claude.key)?.number === desk.ai && claude.placement === "zone") problems.push(...frameProblem(await axFrame(t, claude.windowID), Z(desk[side].d, desk.inset, half(0)), 4, "Claude"));
  const a = roleWindow(s, "chromeA", await titlesOf(t));
  if (!inZone(s, a, desk.ai, 2) || a === undefined) problems.push(`Chrome-A is ${placeOf(s, a)}`);
  else problems.push(...frameProblem(await axFrame(t, a.windowID), Z(desk[side].d, desk.inset, half(1)), 2, "Chrome-A"));
  return problems;
}

/** The one `#n` line from `mark` matching `re`, and the displays whose shown entry it changed. */
function shownChange(t: T, mark: number, re: RegExp): { line: string | null; changed: string[] } {
  const l = processedSince(t, mark, re)[0];
  if (l?.event.type !== "processed") return { line: null, changed: [] };
  const before = l.event.shownBefore ?? {};
  const after_ = l.event.shownAfter ?? {};
  return { line: l.message, changed: [...new Set([...Object.keys(before), ...Object.keys(after_)])].filter((k) => before[k] !== after_[k]) };
}

const memberships = (s: KokoState): Map<number, number | null> => new Map(s.workspaces.flatMap((w) => w.windows.map((x) => [x.key, w.number] as const)));
const membershipChanges = (a: ReadonlyMap<number, number | null>, b: ReadonlyMap<number, number | null>): string[] =>
  [...new Set([...a.keys(), ...b.keys()])].filter((k) => a.get(k) !== b.get(k)).map((k) => `window ${k}: ${a.get(k) ?? "none"} → ${b.get(k) ?? "none"}`);

/** A border shown on `side` around window `id`, and none on the other display. */
async function borderOn(t: T, desk: Desk, id: number, what: string, side: Side): Promise<string[]> {
  const problems = await borderProblems(t, id, what);
  const shown = shownBorders(desk, await live(t).kh.windows({ pid: await kokoPid(t) }));
  if (!shown.some((w) => displayAt(desk, rectOf(w.frame)) === side)) problems.push(`no koko border on the ${side}`);
  const other = shown.filter((w) => displayAt(desk, rectOf(w.frame)) !== side);
  if (other.length > 0) problems.push(`a koko border on the ${side === "MB" ? "AW" : "MB"} at ${rectText(rectOf((other[0] as { frame: { x: number; y: number; w: number; h: number } }).frame))}`);
  return problems;
}

/**
 * GitHub Desktop in a zone narrower than its minimum (D2 03.c; R2 B17): its x is the asked frame's ±4 and its
 * width `minW` ±4; the MacBook announces it with `hudLine`; for 4 s its frame holds within 1 pt and no koko line has
 * effects, so koko does not loop restoring it.
 */
async function ghDoesNotFit(t: T, desk: Desk, mark: number, hud: KhTexts | null | undefined): Promise<Found> {
  const s = await stateNow(t);
  const problems: string[] = [];
  const facts: string[] = [];
  const minW = spec("github-desktop").minWidth;
  const gh = roleWindow(s, "gh");
  if (minW === null) return { problems, facts: ["probe fact missing: P09.github-desktop"] };
  if (gh === undefined) return { problems: ["no GitHub Desktop window"], facts };
  const dev = wsNumber(s, 3);
  const z1 = dev.zones.find((z) => z.number === 1)?.width ?? 0.5;
  const zone2 = dev.zones.find((z) => z.number === 2);
  const stack = dev.windows.filter((w) => w.zone === zone2?.id).sort((a, b) => a.key - b.key);
  // The asked frame comes from the zone koko holds, which a drop only matches ±0.003.
  const asked = A(Z(desk.MB.d, desk.inset, { x: z1, y: 0, w: 1 - z1, h: 1 }), stack.length, stack.findIndex((w) => w.key === gh.key), "vertical", padding(t));
  const kept = await axFrame(t, gh.windowID);
  if (Math.abs(kept.x - asked.x) > 4) problems.push(`GitHub Desktop x ${kept.x}, not the asked ${asked.x} ±4`);
  if (Math.abs(kept.width - minW) > 4) problems.push(`GitHub Desktop width ${kept.width}, not its minimum ${minW} ±4`);
  const line = hudLine(catalog["github-desktop"].name, kept, asked);
  const screens = announcedSince(t, mark);
  if (!screens.includes(desk.MB.d.name)) problems.push(`announce on ${screens.join(", ") || "no screen"}, not ${desk.MB.d.name}`);
  if (hud === null || hud === undefined) facts.push("HUD text not readable by AX; see the announce line");
  else if (!hudShows(hud, line)) problems.push(`the HUD did not read "${line}"`);
  const quiet = live(t).events.mark();
  await waitMs(t, 4_000);
  const moved = processedSince(t, quiet, /^#\d+ /).filter((l) => l.event.type === "processed" && l.event.effects > 0);
  if (moved.length > 0) problems.push(`koko moved windows again within 4 s: ${moved.map((l) => l.message).join("; ")}`);
  problems.push(...frameProblem(await axFrame(t, gh.windowID), kept, 1, "GitHub Desktop 4 s later"));
  facts.push(`HUD expected: "${line}"`);
  return { problems, facts };
}

/** Polls until window `id` is parked again, within 3 s. */
async function reparked(t: T, desk: Desk, id: number): Promise<Rect | null> {
  const r = await waitFor(t, async () => {
    const f = await axFrame(t, id);
    return isParked(f, macsOf(desk)) && mbOverlap(desk, f) === 0 ? f : undefined;
  }, 3_000, `window ${id} parked again`);
  return r.ok ? r.value : null;
}

/** `koko swap` of Web onto `side`, once live state shows it there (ADR-0014: a swap there and back is the round trip). */
async function swapped(t: T, desk: Desk, side: Side): Promise<void> {
  const r = await live(t).koko.swap(WEB, desk[side].key);
  if (!r.reply.ok) throw new Error(`koko swap ${WEB} --display ${desk[side].key} answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
  if (!(await live(t).koko.waitState((s) => s.displays.find((d) => d.id === desk[side].key)?.activeWorkspace === wsNumber(s, WEB).id, `Web shown on the ${side}`, 3_000)).ok) throw new Error(`Web is not on the ${side} after koko swap`);
}

/**
 * `koko switch` of Call onto `side`. A pill or ⌃⌥⌘5 would show hidden Call on its own display, where WhatsApp was
 * last parked (ADR-0017); naming the display puts it on `side` whatever the run did before.
 */
async function callOn(t: T, desk: Desk, side: Side): Promise<void> {
  const r = await live(t).koko.switchTo(CALL, desk[side].key);
  if (!r.reply.ok) throw new Error(`koko switch ${CALL} --display ${desk[side].key} answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
}

const docsWhy = "I read the docs on the laptop for a while; koko swap trades the two screens, because a move there and back is no undo.";

export default scenario<Ctx>({
  id: "displays-01",
  title: "Two screens all day: each switches on its own, a click on the big screen's desktop, Dev and the docs go down to the laptop and back",
  story:
    "With the call desk: each screen switches on its own and back; the Ai workspace hotkey only moves the keyboard; the border follows the keyboard; a click on the big screen's empty desktop makes it the screen ⌃⌥⌘B switches; Dev moves down to the laptop by ⌃⌥⌘⇧→ for a review, where GitHub Desktop does not fit until the divider moves, and goes back up; a second docs window is floated, resized by a tool, swapped down to the laptop and back by koko swap, and re-parked when it shows itself while hidden.",
  catches:
    "A switch on one screen that moves the other, the Ai workspace hotkey that switches when it should only focus, a border on the wrong screen or around a free window, a desktop click that does not set the focused display, a workspace move that changes members or loses the keyboard, a window that does not fit and loops, a divider that misses its magnet, a tool's frame lost on a switch, a swap that cuts a wide window at the MacBook's edge, and a hidden window left peeking out.",
  tags: ["full"],
  start: after("day-03", twoScreens),
  // Herdr, GitHub Desktop and WhatsApp move with the switches, and so does whatever the owner keeps in the AW’s initial workspace.
  mayMove: Object.values(catalog).map((r) => r.bundleId),
  context: () => ({}),
  steps: [
    {
      text: "A WhatsApp message while I read on the laptop",
      driver: "cli",
      why: "A message comes in; I look at it on the laptop, by koko switch, since ⌃⌥⌘5 opens Call where it was last.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.start = await startFrames(t);
        ctx.split = devSplit(desk.state);
        await focusWindow(t, desk, (await bindRole(t, "chromeA")).windowID, "MB");
        ctx.awBefore = framesOn(desk, await windowFrames(t), "AW");
        ctx.ids = wsNumber(desk.state, desk.ai).windows.map((w) => w.windowID);
        ctx.mark = live(t).events.mark();
        await callOn(t, desk, "MB");
      },
      checks: [
        {
          name: "displays01.c1 laptop-switches-alone",
          expect: "only the laptop switches: it shows Call with WhatsApp on the right, Ai is parked, and the big screen still shows Dev unmoved",
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, CALL).id), "Call shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const sw = shownChange(t, ctx.mark ?? 0, /^#\d+ switchToNumber 5\b/);
            const problems: string[] = [];
            if (sw.line === null) problems.push("no #n switchToNumber 5 line");
            else if (!Bun.deepEquals(sw.changed, [desk.MB.key])) problems.push(`the switch changed shown on ${sw.changed.join(", ") || "no display"}`);
            problems.push(...showsProblem(s, desk, "MB", CALL), ...showsProblem(s, desk, "AW", 3));
            const wa = roleWindow(s, "whatsapp");
            const facts: string[] = [];
            if (!inZone(s, wa, CALL, 2) || wa === undefined) problems.push(`WhatsApp is ${placeOf(s, wa)}`);
            // Its width on the MacBook is a fact: WhatsApp's minimum may spill over the half.
            else facts.push(`WhatsApp at ${rectText((await settledFrames(t, [wa.windowID], "native")).frames.get(wa.windowID) ?? { x: 0, y: 0, width: 0, height: 0 })}`);
            problems.push(...(await parkedProblems(t, desk, ctx.ids ?? [], "Ai")));
            problems.push(...framesHeld(ctx.awBefore ?? new Map(), framesOn(desk, await windowFrames(t), "AW"), 1));
            return verdictOf(problems, { expected: "the switchToNumber 5 line changes only the MacBook's entry; MB shows Call, WhatsApp in zone 2; Ai parked; AW shows Dev, frames ±1", ok: "the laptop switched alone", seenBy: "koko's events log, koko state and kh windows frame", tolerance: "±1 pt", facts });
          },
        },
      ],
    },
    {
      text: "Reply sent, back to the page",
      driver: "hotkey",
      why: "Back to what I was reading.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.awBefore = framesOn(desk, await windowFrames(t), "AW");
        ctx.ids = wsNumber(desk.state, CALL).windows.map((w) => w.windowID);
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "MB" });
      },
      checks: [
        {
          name: "displays01.c2 laptop-back",
          expect: "Ai is back on the laptop where it started, Call is parked, and the big screen did not move",
          async judge(t, ctx) {
            const desk = await readDesk(t);
            await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, desk.ai).id), "Ai shown", 3_000);
            const s = await stateNow(t);
            await settledFrames(t, wsNumber(s, desk.ai).windows.map((w) => w.windowID), "electron");
            const problems = [...showsProblem(s, desk, "MB", desk.ai), ...(await backAt(t, desk.ai, ctx.start ?? new Map())), ...(await parkedProblems(t, desk, ctx.ids ?? [], "Call"))];
            problems.push(...framesHeld(ctx.awBefore ?? new Map(), framesOn(desk, await windowFrames(t), "AW"), 1));
            return verdictOf(problems, { expected: "MB shows Ai at its start frames ±2/±4; Call parked; AW frames ±1", ok: "the page is back", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "Docs on the big screen",
      driver: "cli",
      why: "I look up an API on the big screen, by koko switch, since ⌃⌥⌘4 opens Web where it was last.",
      async run(t, ctx) {
        const { apps } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("vscode"));
        if (!(await pollFocus(t, desk, "AW"))) await focusWindow(t, desk, (await bindRole(t, "vscode")).windowID, "AW");
        ctx.mbBefore = framesOn(desk, await windowFrames(t), "MB");
        ctx.ids = wsNumber(desk.state, 3).windows.map((w) => w.windowID);
        const r = await live(t).koko.switchTo(WEB, desk.AW.key);
        if (!r.reply.ok) throw new Error(`koko switch ${WEB} --display ${desk.AW.key} answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
      },
      checks: [
        {
          name: "displays01.c3 big-screen-switches-alone",
          expect: "only the big screen switches: it shows Web with Chrome-B full, Dev is parked off the laptop, and the laptop does not move",
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, WEB).id), "Web shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "AW", WEB)];
            const b = roleWindow(s, "chromeB", await titlesOf(t));
            if (b === undefined) problems.push("no Chrome-B window");
            else problems.push(...frameProblem((await settledFrames(t, [b.windowID], "native")).frames.get(b.windowID), Z(desk.AW.d, desk.inset, full), 2, "Chrome-B"));
            problems.push(...(await parkedProblems(t, desk, ctx.ids ?? [], "Dev", true)));
            problems.push(...framesHeld(ctx.mbBefore ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 1));
            return verdictOf(problems, { expected: "AW shows Web, Chrome-B at Z(AW, Full) ±2; each Dev window parked with 0 pt overlap with the MacBook; MB frames ±1", ok: "the big screen switched alone", seenBy, tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "Back to the code",
      driver: "hotkey",
      why: "I look up an API on the big screen.",
      async run(t) {
        await postKey(t, await readDesk(t), "ctrl+alt+cmd+b", { side: "AW" });
      },
      checks: [
        {
          name: "displays01.c4 big-screen-back",
          expect: "Dev is back on the big screen where it started",
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, 3).id), "Dev shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            await settledFrames(t, wsNumber(s, 3).windows.map((w) => w.windowID), "electron");
            return verdictOf([...showsProblem(s, desk, "AW", 3), ...(await backAt(t, 3, ctx.start ?? new Map()))], { expected: "AW shows Dev at its start frames ±2/±4", ok: "the code is back", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "The laptop by number, without the trackpad",
      driver: "hotkey",
      why: "I want to type on the laptop; Ai is already there.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.allBefore = await windowFrames(t);
        ctx.rev = await revision(t);
        ctx.mark = live(t).events.mark();
        await postKey(t, desk, `ctrl+alt+cmd+${desk.ai}`, { side: "AW" });
        await pollFocus(t, desk, "MB");
      },
      checks: [
        {
          name: "displays01.c5 focus-only",
          expect: "the Ai workspace hotkey for the workspace the laptop shows only moves the keyboard there: nothing switches or moves, and Chrome-A has the keyboard",
          kind: "unchanged",
          handledBy: /^#\d+ switchToNumber [12]\b/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const sw = shownChange(t, ctx.mark ?? 0, new RegExp(`^#\\d+ switchToNumber ${desk.ai}\\b`));
            const problems: string[] = [];
            if (sw.line === null) problems.push(`no switchToNumber ${desk.ai} line`);
            else if (sw.changed.length > 0) problems.push(`the switch changed shown on ${sw.changed.join(", ")}`);
            problems.push(...framesHeld(ctx.allBefore ?? new Map(), await windowFrames(t), 1));
            const rev = await revision(t);
            if (rev !== ctx.rev) problems.push(`the revision moved from ${ctx.rev} to ${rev}`);
            if (s.focusedDisplay !== desk.MB.key) problems.push(`focusedDisplay ${s.focusedDisplay}, not the MacBook`);
            const a = roleWindow(s, "chromeA", await titlesOf(t));
            const front = (await live(t).kh.focused()).window;
            if (front !== a?.windowID) problems.push(`window ${front ?? "none"} has the keyboard, not Chrome-A (Ai's most recently focused window)`);
            return verdictOf(problems, { expected: "shown the same before and after; frames ±1; revision unchanged; focusedDisplay MB; Chrome-A has the keyboard", ok: "only the keyboard moved", seenBy: "koko's events log, koko ping, kh windows list and kh windows focused", tolerance: "±1 pt" });
          },
        },
      ],
    },
    {
      text: "The border follows the keyboard: the editor",
      driver: "ax",
      why: "Where I type is outlined, on either screen.",
      async run(t) {
        const desk = await readDesk(t);
        await live(t).kh.focus((await bindRole(t, "vscode")).windowID);
        await pollFocus(t, desk, "AW");
      },
      checks: [
        {
          name: "displays01.c6 border-on-aw",
          expect: "the border goes around the editor at its stack frame, on the big screen (bug #14)",
          kind: "unchanged",
          handledBy: /^#\d+ activated\b/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const vs = roleWindow(s, "vscode", await titlesOf(t));
            if (vs === undefined) return verdictOf(["no VS Code window"], { expected: "border(vscode) on the AW", ok: "outlined on the big screen", seenBy });
            const dev = wsNumber(s, 3);
            const zone2 = dev.zones.find((z) => z.number === 2);
            const stack = dev.windows.filter((w) => w.zone === zone2?.id).sort((a, b) => a.key - b.key);
            const want = A(Z(desk.AW.d, desk.inset, (splitAt(ctx.split ?? 0.5) as [Fractions, Fractions])[1]), stack.length, stack.findIndex((w) => w.key === vs.key), "vertical", padding(t));
            const problems = [...frameProblem(await axFrame(t, vs.windowID), want, 4, "VS Code"), ...(await borderOn(t, desk, vs.windowID, "VS Code", "AW"))];
            return verdictOf(problems, { expected: `VS Code at its accordion frame ${rectText(want)} ±4; border(vscode) ±2, centred on the AW`, ok: "outlined on the big screen", seenBy: "kh windows frame and kh windows list", tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "And back to the laptop",
      driver: "ax",
      why: "Where I type is outlined, on either screen.",
      async run(t) {
        const desk = await readDesk(t);
        await live(t).kh.focus((await bindRole(t, "chromeA")).windowID);
        await pollFocus(t, desk, "MB");
      },
      checks: [
        {
          name: "displays01.c7 border-on-macbook",
          expect: "the border goes around Chrome on the laptop, and none is left on the big screen",
          async judge(t) {
            const desk = await readDesk(t);
            const a = await bindRole(t, "chromeA");
            return verdictOf(await borderOn(t, desk, a.windowID, "Chrome-A", "MB"), { expected: "border(chromeA) ±2 on the MacBook; no koko layer-3 window on the AW", ok: "outlined on the laptop", seenBy: "kh windows list", tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "The call notes on the big screen for a minute",
      driver: "cli",
      why: "I put the call workspace on the big screen to read the notes, by koko switch, since ⌃⌥⌘5 opens Call where it was last.",
      async run(t, ctx) {
        const { apps } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("vscode"));
        if (!(await pollFocus(t, desk, "AW"))) await focusWindow(t, desk, (await bindRole(t, "vscode")).windowID, "AW");
        ctx.mbBefore = framesOn(desk, await windowFrames(t), "MB");
        ctx.ids = wsNumber(desk.state, 3).windows.map((w) => w.windowID);
        await callOn(t, desk, "AW");
      },
      checks: [
        {
          name: "displays01.c8 call-on-aw",
          expect: "the big screen shows Call with WhatsApp on the right and nothing on the left; Dev is parked and the laptop does not move",
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, CALL).id), "Call shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "AW", CALL)];
            const wa = roleWindow(s, "whatsapp");
            if (!inZone(s, wa, CALL, 2) || wa === undefined) problems.push(`WhatsApp is ${placeOf(s, wa)}`);
            else problems.push(...frameProblem((await settledFrames(t, [wa.windowID], "native")).frames.get(wa.windowID), Z(desk.AW.d, desk.inset, half(1)), 4, "WhatsApp"));
            const call = wsNumber(s, CALL);
            const z1 = call.zones.find((z) => z.number === 1);
            const inZ1 = call.windows.filter((w) => w.zone === z1?.id);
            if (inZ1.length > 0) problems.push(`Call zone 1 holds ${inZ1.map((w) => w.app ?? w.bundleId).join(", ")}`);
            problems.push(...(await parkedProblems(t, desk, ctx.ids ?? [], "Dev")));
            problems.push(...framesHeld(ctx.mbBefore ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 1));
            return verdictOf(problems, { expected: "AW shows Call, WhatsApp at Z(AW, Halves 2) ±4, zone 1 empty; Dev parked; MB frames ±1", ok: "the notes on the big screen", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "A click on the big screen's empty desktop",
      driver: "click",
      why: "I click the big screen's empty desktop, meaning 'here'.",
      async run(t, ctx) {
        const { kh, events } = live(t);
        const desk = await readDesk(t);
        await focusWindow(t, desk, (await bindRole(t, "chromeA")).windowID, "MB");
        const z = Z(desk.AW.d, desk.inset, half(0));
        const at = { x: z.x + z.width / 2, y: z.y + z.height / 2 };
        // Re-checked right before the click: the point must be on no window. "Click wallpaper" is the harness's (owner decision 10).
        ctx.allBefore = await windowFrames(t);
        const on = [...ctx.allBefore].find(([, r]) => at.x >= r.x && at.x < r.x + r.width && at.y >= r.y && at.y < r.y + r.height);
        if (on !== undefined) {
          ctx.skip9 = `desktop click not exercised: window ${on[0]} covers (${at.x}, ${at.y})`;
          t.note(ctx.skip9);
          return;
        }
        ctx.mark = events.mark();
        await kh.clickDesktop(at);
        await pollFocus(t, desk, "AW");
      },
      checks: [
        {
          name: "displays01.c9 desktop-click-focuses-aw",
          expect: "the click makes the big screen the focused one, and nothing moves",
          kind: "unchanged",
          handledBy: /^#\d+ pointer\b/,
          async judge(t, ctx) {
            const expected = "focusedDisplay the AW; every frame ±1; Finder coming to the front is expected";
            if (ctx.skip9 !== undefined) return unsure({ expected, actual: ctx.skip9, seenBy: "kh windows list" });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = framesHeld(ctx.allBefore ?? new Map(), await windowFrames(t), 1);
            if (s.focusedDisplay !== desk.AW.key) problems.push(`focusedDisplay ${s.focusedDisplay}, not the AW`);
            return verdictOf(problems, { expected, ok: "the big screen is 'here'", seenBy: "koko state and kh windows list", tolerance: "±1 pt", facts: [`in front: ${(await live(t).kh.focused()).app ?? "nothing"}`] });
          },
        },
      ],
    },
    {
      text: "And go back to my code there",
      driver: "hotkey",
      why: "Back to the code on the screen I clicked.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.mbBefore = framesOn(desk, await windowFrames(t), "MB");
        // ⌃⌥⌘B reads the focused display; ⌃⌥⌘3 would show Dev on its own display whatever was clicked (ADR-0017).
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "AW" });
      },
      checks: [
        {
          name: "displays01.c10 code-where-i-clicked",
          expect: "⌃⌥⌘B on the clicked big screen brings Dev back where it started, and the laptop still shows Ai unmoved (bug #9)",
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, 3).id), "Dev shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            await settledFrames(t, wsNumber(s, 3).windows.map((w) => w.windowID), "electron");
            const problems = [...showsProblem(s, desk, "AW", 3), ...showsProblem(s, desk, "MB", desk.ai), ...(await backAt(t, 3, ctx.start ?? new Map()))];
            problems.push(...framesHeld(ctx.mbBefore ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 1));
            return verdictOf(problems, { expected: "AW shows Dev at its start frames ±2/±4; MB shows Ai, frames ±1", ok: "code where I clicked", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "Dev goes down to the laptop for a review",
      driver: "hotkey",
      why: "For a review I put my code on the laptop and the notes up top.",
      async run(t, ctx) {
        const { apps, kh, events } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("vscode"));
        if (!(await pollFocus(t, desk, "AW"))) await focusWindow(t, desk, (await bindRole(t, "vscode")).windowID, "AW");
        const s = await stateNow(t);
        ctx.members11 = memberships(s);
        ctx.ids = wsNumber(s, desk.ai).windows.map((w) => w.windowID);
        ctx.before11 = new Map();
        for (const n of [desk.ai, 3]) for (const w of wsNumber(s, n).windows) ctx.before11.set(w.windowID, await axFrame(t, w.windowID));
        const v = V(desk.MB.d, desk.inset);
        await kh.movePointer({ x: v.x + v.width / 2, y: v.y + v.height / 2 });
        const hud = await hudWatch(t, 4_000);
        ctx.mark = events.mark();
        // The move once, by the owner's gesture (ADR-0014); never `koko move-workspace`.
        await postKey(t, desk, MOVE, { side: "AW" });
        await live(t).koko.waitState((x) => x.displays.find((d) => d.id === desk.MB.key)?.activeWorkspace === wsNumber(x, 3).id, "Dev shown on the MacBook", 3_000);
        ctx.hud11 = await hud();
      },
      checks: [
        {
          name: "displays01.c11 dev-on-laptop",
          expect: "Dev moves to the laptop with its zones and the keyboard; Ai is hidden and parked, the big screen shows another workspace, and no window changes workspace",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            await settledFrames(t, wsNumber(s, 3).windows.map((w) => w.windowID), "electron");
            // A move is never a swap: what the MacBook showed is hidden, and the AW shows a hidden empty or a new workspace.
            const problems = [...showsProblem(s, desk, "MB", 3), ...hiddenProblem(s, desk.ai)];
            if (shownOn(s, desk, "AW")?.number === desk.ai) problems.push("the AW shows Ai");
            problems.push(...membershipChanges(ctx.members11 ?? new Map(), memberships(s)).map((c) => `a membership changed: ${c}`));
            problems.push(...(await parkedProblems(t, desk, ctx.ids ?? [], "Ai")));
            problems.push(...(await devProblems(t, desk, "MB", ctx.split ?? 0.5)));
            const vs = roleWindow(s, "vscode", await titlesOf(t));
            const front = (await live(t).kh.focused()).window;
            if (vs === undefined || front !== vs.windowID) problems.push(`window ${front ?? "none"} has the keyboard, not VS Code`);
            if (s.focusedDisplay !== desk.MB.key) problems.push(`focusedDisplay ${s.focusedDisplay}, not the MacBook`);
            if (vs !== undefined) problems.push(...(await borderOn(t, desk, vs.windowID, "VS Code", "MB")));
            return verdictOf(problems, {
              expected: `MB shows Dev, Ai hidden and parked, the AW not Ai; no membership changed; Herdr at Z(MB, split 1) ±2, the stack at A(Z(MB, split 2), n, i, ↕) ±4 (split ${ctx.split ?? 0.5}); VS Code has the keyboard, focusedDisplay MB, border(vscode) on the MacBook`,
              ok: "the code is on the laptop",
              seenBy: "koko state, kh windows frame, kh windows focused and kh windows list",
              tolerance: "±4 pt",
              facts: [`the AW shows ${shownText(s, desk, "AW")}`],
            });
          },
        },
        {
          name: "displays01.c12 gh-does-not-fit",
          expect: "GitHub Desktop keeps its minimum width at its zone's left edge, the laptop says so once, and koko does not keep restoring it",
          async judge(t, ctx) {
            const desk = await readDesk(t);
            const found = await ghDoesNotFit(t, desk, ctx.mark ?? 0, ctx.hud11);
            return verdictOf(found.problems, { expected: "GitHub Desktop at its asked x ±4, width minW(gh) ±4; announce on the MacBook with hudLine(GitHub Desktop, kept, its A(…) frame) (sanity \"… 960 × 773 pt in 735 × 773\"); its frame ±1 for 4 s with no effects > 0 (D2 03.c; R2 B17)", ok: "reported once, no loop", seenBy: "kh windows frame, kh windows texts and koko's events log", tolerance: "±4 pt", facts: found.facts });
          },
        },
      ],
    },
    {
      text: "Drag the divider until it fits",
      driver: "drag",
      why: "GitHub Desktop runs off the screen, so I widen its side.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        // VS Code is in front of the stack, so its left edge is the one the press takes.
        ctx.d12 = await edgeDrag(t, desk, "MB", (await bindRole(t, "vscode")).windowID, "left", 0.345, { electron: true });
        if (ctx.d12.drag !== undefined) {
          await live(t).events.waitFor(/^#\d+ pointer\b/, { after: ctx.d12.mark, capMs: 3_000 });
          await settledFrames(t, wsNumber(await stateNow(t), 3).windows.map((w) => w.windowID), "electron");
        }
      },
      checks: [
        {
          name: "displays01.c13 fits-at-two-thirds",
          expect: "the divider snaps to a third, Herdr fills it, the stack fills the two thirds with GitHub Desktop at the zone's width, and the laptop says nothing",
          kind: "unchanged",
          handledBy: /^#\d+ pointer\b/,
          async judge(t, ctx) {
            const expected = "Dev zone 1 exactly 1/3; Herdr at Z(MB, (0, 0, 1/3, 1)) ±2; the stack at A(Z(MB, (1/3, 0, 2/3, 1)), n, i, ↕) ±4, GitHub Desktop as wide as the zone ±4 (980 ≥ 960); no announce within 3 s (D3-09)";
            const d = ctx.d12;
            if (d?.drag === undefined) return unsure({ expected, actual: d?.skip ?? "no drag", seenBy: "kh mouse drag" });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const third = 1 / 3;
            const problems = [...zoneWidthProblem(wsNumber(s, 3), 1, third)];
            const facts: string[] = [];
            const herdrMin = spec("herdr").minWidth;
            const z1 = Z(desk.MB.d, desk.inset, { x: 0, y: 0, w: third, h: 1 });
            const herdrOver = herdrMin !== null && herdrMin > z1.width + 4;
            if (herdrOver) facts.push(`Herdr's minimum ${herdrMin} is over its ${z1.width} zone, so its frame and its HUD line are INFO`);
            const herdr = roleWindow(s, "herdr");
            if (herdr !== undefined && !herdrOver) problems.push(...frameProblem(await axFrame(t, herdr.windowID), z1, 2, "Herdr"));
            const dev = wsNumber(s, 3);
            const zone2 = dev.zones.find((z) => z.number === 2);
            const stack = dev.windows.filter((w) => w.zone === zone2?.id).sort((a, b) => a.key - b.key);
            const zone = Z(desk.MB.d, desk.inset, { x: third, y: 0, w: 1 - third, h: 1 });
            for (const [i, m] of stack.entries()) problems.push(...frameProblem(await axFrame(t, m.windowID), A(zone, stack.length, i, "vertical", padding(t)), 4, `${m.app ?? m.bundleId} (key ${m.key})`));
            const screens = await announcedWithin(t, d.mark, 3_000);
            if (herdrOver) facts.push(`announced on: ${screens.join(", ") || "no screen"} (Herdr's own announce is allowed)`);
            else if (screens.includes(desk.MB.d.name)) problems.push(`koko announced on ${desk.MB.d.name} although GitHub Desktop fits`);
            const f = droppedFraction(desk, "MB", d);
            const v = verdictOf(problems, { expected, ok: "it fits at two thirds", seenBy: "koko state, kh windows frame and koko's events log", tolerance: "|Δ| < 1e-6 for the magnet, ±4 pt", facts });
            return f === null ? v : offPlan(v, f, 0.345);
          },
        },
      ],
    },
    {
      text: "Back to half before it goes up",
      driver: "drag",
      why: "Up on the big screen half is enough.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const hud = await hudWatch(t, 4_000);
        ctx.d13 = await edgeDrag(t, desk, "MB", (await bindRole(t, "vscode")).windowID, "left", 0.49, { electron: true });
        if (ctx.d13.drag !== undefined) await live(t).events.waitFor(/^#\d+ pointer\b/, { after: ctx.d13.mark, capMs: 3_000 });
        ctx.hud13 = await hud();
      },
      checks: [
        {
          name: "displays01.c14 half-on-laptop",
          expect: "the divider snaps to half, and GitHub Desktop is reported again as not fitting, since every restore reports",
          async judge(t, ctx) {
            const expected = "Dev zone 1 exactly 0.5; GitHub Desktop as in c12: asked x ±4, minW ±4, announced on the MacBook with its HUD line, no loop for 4 s";
            const d = ctx.d13;
            if (d?.drag === undefined) return unsure({ expected, actual: d?.skip ?? "no drag", seenBy: "kh mouse drag" });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            await settledFrames(t, wsNumber(s, 3).windows.map((w) => w.windowID), "electron");
            const found = await ghDoesNotFit(t, desk, d.mark, ctx.hud13);
            const v = verdictOf([...zoneWidthProblem(wsNumber(s, 3), 1, 0.5), ...found.problems], { expected, ok: "half again, reported again", seenBy: "koko state, kh windows frame, kh windows texts and koko's events log", tolerance: "|Δ| < 1e-6 for the magnet, ±4 pt", facts: found.facts });
            const f = droppedFraction(desk, "MB", d);
            return f === null ? v : offPlan(v, f, 0.49);
          },
        },
      ],
    },
    {
      text: "The review is over",
      driver: "hotkey",
      why: "My code goes back up.",
      async run(t, ctx) {
        const { koko, events } = live(t);
        const desk = await readDesk(t);
        const problems: string[] = [];
        const facts: string[] = [];
        const hud = await hudWatch(t, 4_000);
        const mark = events.mark();
        // The same move, from the MacBook: Dev goes to the AW, which hides what it showed.
        await postKey(t, desk, MOVE, { side: "MB" });
        await koko.waitState((x) => x.displays.find((d) => d.id === desk.AW.key)?.activeWorkspace === wsNumber(x, 3).id, "Dev shown on the AW", 3_000);
        const s = await stateNow(t);
        problems.push(...showsProblem(s, desk, "AW", 3));
        if (s.focusedDisplay !== desk.AW.key) problems.push(`focusedDisplay ${s.focusedDisplay} after the move, not the AW`);
        const vs = roleWindow(s, "vscode", await titlesOf(t));
        if (vs !== undefined) problems.push(...(await borderOn(t, desk, vs.windowID, "VS Code", "AW")));
        facts.push(`after the move the MacBook shows ${shownText(s, desk, "MB")}`);
        ctx.hud14 = await hud();
        const fit = hudTexts(ctx.hud14).filter((x) => x.includes("doesn't fit"));
        if (fit.length > 0) problems.push(`a HUD said a window does not fit: ${fit.join("; ")}`);
        facts.push(`announced on: ${announcedSince(t, mark).join(", ") || "no screen"}`);
        // The MacBook's previous is Ai since step 11's move, so ⌃⌥⌘B there brings it back (displays spec, "Moving the shown workspace").
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "MB" });
        await koko.waitState((x) => x.displays.find((d) => d.id === desk.MB.key)?.activeWorkspace === wsNumber(x, desk.ai).id, "Ai shown on the MacBook", 3_000);
        ctx.c15 = { problems, facts };
      },
      checks: [
        {
          name: "displays01.c15 dev-back-up",
          expect: "Dev goes back up with the keyboard and its border and nothing says it does not fit; ⌃⌥⌘B on the laptop brings Ai back; every window of both is where it was before the review",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            await settledFrames(t, [...wsNumber(s, desk.ai).windows, ...wsNumber(s, 3).windows].map((w) => w.windowID), "electron");
            const problems = [...(ctx.c15?.problems ?? ["not run"]), ...showsProblem(s, desk, "AW", 3), ...showsProblem(s, desk, "MB", desk.ai), ...(await backAt(t, desk.ai, ctx.before11 ?? new Map()))];
            const facts = [...(ctx.c15?.facts ?? [])];
            // c14 left the divider at exactly 0.5: a Dev that started at 0.47 comes back at Halves, not at its old frames.
            if (ctx.split === 0.47) {
              problems.push(...(await devProblems(t, desk, "AW", 0.5)));
              facts.push("Dev started at 0.47; c14 put it at 0.5");
            } else problems.push(...(await backAt(t, 3, ctx.before11 ?? new Map())));
            return verdictOf(problems, {
              expected: "after ⌃⌥⌘⇧→ from the MacBook: AW shows Dev, focusedDisplay AW, border on the AW, no \"doesn't fit\" HUD; after ⌃⌥⌘B on the MacBook: Ai shown there; every window of Ai and Dev at its frame from before step 11 ±2/±4 (GitHub Desktop 960 wide at the zone's x)",
              ok: "the code is back up, Ai back on the laptop",
              seenBy: "koko state, kh windows frame, kh windows list and kh windows texts",
              tolerance: "±4 pt",
              facts,
            });
          },
        },
      ],
    },
    {
      text: "A second docs window",
      driver: "app",
      why: "I open a second page for the docs.",
      async run(t, ctx) {
        const { apps } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("vscode"));
        if (!(await pollFocus(t, desk, "AW"))) await focusWindow(t, desk, (await bindRole(t, "vscode")).windowID, "AW");
        await postKey(t, desk, "ctrl+alt+cmd+4", { side: "AW" });
        await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, WEB).id), "Web shown", 3_000);
        // Chrome opens its next window on the display of its focused window (P10).
        await focusWindow(t, desk, (await bindRole(t, "chromeB")).windowID, "AW");
        ctx.chromeC = await apps.newWindow("chrome", "C");
        const k = await tracked(t, ctx.chromeC.cg, launchCapMs("chrome"));
        if (k === null) throw new Error(`koko did not track Chrome-C (window ${ctx.chromeC.cg})`);
        const s = await stateNow(t);
        if (inZone(s, k, WEB, 1)) ctx.how16 = "by its seat (R2 B4)";
        else {
          ctx.how16 = `by koko send: it opened ${placeOf(s, k)}`;
          const r = await live(t).koko.send(WEB, k.key);
          if (!r.reply.ok) throw new Error(`koko send ${WEB} --window ${k.key} answered ${r.reply.error?.code}`);
          await live(t).koko.waitState((x) => inZone(x, roleWindow(x, "chromeC", new Map([[k.windowID, "koko-e2e-C"]])), WEB, 1), "Chrome-C in Web zone 1", 3_000);
        }
      },
      checks: [
        {
          name: "displays01.c16 chrome-c-seated",
          expect: "the second docs window lands in Web's zone, stacked on the first, both filling the big screen",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const titles = await titlesOf(t);
            const problems: string[] = [];
            const want = Z(desk.AW.d, desk.inset, full);
            for (const role of ["chromeC", "chromeB"] as const) {
              const w = roleWindow(s, role, titles);
              if (!inZone(s, w, WEB, 1) || w === undefined) problems.push(`${role} is ${placeOf(s, w)}`);
              else problems.push(...frameProblem((await settledFrames(t, [w.windowID], "native")).frames.get(w.windowID), want, 2, role));
            }
            return verdictOf(problems, { expected: "Chrome-C in Web zone 1 stacked on Chrome-B, both at Z(AW, Full) ±2", ok: "seated with the docs", seenBy, tolerance: "±2 pt", facts: [`Chrome-C came in ${ctx.how16 ?? "an unknown way"}`] });
          },
        },
      ],
    },
    {
      text: "Float it wide near the top left",
      driver: "drag",
      why: "I float the second page wide over the first.",
      async run(t, ctx) {
        const { kh, events } = live(t);
        const desk = await readDesk(t);
        const cg = ctx.chromeC?.cg;
        if (cg === undefined) throw new Error("no Chrome-C window from the step before");
        await kh.focus(cg);
        let from: { x: number; y: number } | null = null;
        try {
          from = (await kh.grab(cg, "titlebar")).point;
        } catch (e) {
          t.note(`kh windows grab ${cg} --kind titlebar: ${message(e)}`);
        }
        if (from === null) {
          ctx.d16 = { skip: "not exercised: no safe point on Chrome's tab strip (P07)" };
          return;
        }
        const v = V(desk.AW.d, desk.inset);
        const mark = events.mark();
        try {
          const move = await kh.drag({ window: cg, from, to: { x: v.x + 200, y: v.y + 60 }, kind: "move", shift: "hold", watchPid: await kokoPid(t) });
          ctx.d16 = { move };
        } catch (e) {
          ctx.d16 = { skip: `not exercised: ${message(e)}` };
          return;
        }
        await events.waitFor(/^#\d+ pointer\b/, { after: mark, capMs: 3_000 });
        const f = (await settledFrames(t, [cg], "native")).frames.get(cg) ?? (await axFrame(t, cg));
        ctx.d16.edge = await edgeDrag(t, desk, "AW", cg, "right", (f.x + 1700 - v.x) / v.width);
        if (ctx.d16.edge.drag !== undefined) await events.waitFor(/^#\d+ pointer\b/, { after: ctx.d16.edge.mark, capMs: 3_000 });
        await settledFrames(t, [cg], "native");
      },
      checks: [
        {
          name: "displays01.c17 floated-wide",
          expect: "the second page floats where it was dropped, 1700 wide, no zones showed while ⇧ was held, and Web still seats Chrome",
          async judge(t, ctx) {
            const expected = "Chrome-C free at droppedFrame ±1, 1700 ±2 wide; no koko layer-1000 window while ⇧ was held; Web zone 1 seats Chrome (Chrome-B in it)";
            const d = ctx.d16;
            if (d?.move === undefined || d.edge?.drag === undefined) return unsure({ expected, actual: d?.skip ?? d?.edge?.skip ?? "no drag", seenBy: "kh windows grab and kh mouse drag" });
            const s = await stateNow(t);
            const c = s.workspaces.flatMap((w) => w.windows).find((w) => w.windowID === ctx.chromeC?.cg);
            const problems: string[] = [];
            if (c === undefined || c.placement !== "free" || workspaceOf(s, c.key)?.number !== WEB) problems.push(`Chrome-C is ${placeOf(s, c)}, not free in Web`);
            const f = c === undefined ? undefined : await axFrame(t, c.windowID);
            const dropped = d.move.droppedFrame;
            if (dropped === null || f === undefined) problems.push("kh reported no dropped frame");
            else {
              if (Math.abs(f.x - dropped.x) > 1 || Math.abs(f.y - dropped.y) > 1) problems.push(`Chrome-C at ${rectText(f)}, not at the dropped x ${dropped.x}, y ${dropped.y} ±1`);
              if (Math.abs(f.width - 1700) > 2) problems.push(`Chrome-C is ${f.width} wide, not 1700 ±2`);
            }
            const overlays = d.move.timeline.filter((x) => x.shift).flatMap((x) => x.koko ?? []).filter((k) => k.layer === 1000);
            if (overlays.length > 0) problems.push(`a koko layer-1000 window at ${rectText(rectOf((overlays[0] as { frame: { x: number; y: number; w: number; h: number } }).frame))} while ⇧ was held`);
            problems.push(...seatProblem(wsNumber(s, WEB), 1, [chromeBundle]));
            if (!inZone(s, roleWindow(s, "chromeB", await titlesOf(t)), WEB, 1)) problems.push("Chrome-B is not in Web zone 1");
            return verdictOf(problems, { expected, ok: "floated wide", seenBy: "kh mouse drag --watch-pid, koko state and kh windows frame", tolerance: "±1 pt" });
          },
        },
      ],
    },
    {
      text: "A free window gets no border",
      driver: "ax",
      why: "Only windows in a zone are outlined.",
      async run(t, ctx) {
        const cg = ctx.chromeC?.cg;
        if (cg === undefined) throw new Error("no Chrome-C window");
        await live(t).kh.focus(cg);
        await pollFocus(t, await readDesk(t), "AW");
      },
      checks: [
        {
          name: "displays01.c18 no-border-free",
          expect: "with the free window focused, no border shows on either screen (D4-09 step 2)",
          kind: "unchanged",
          handledBy: /^#\d+ activated\b/,
          async judge(t) {
            const desk = await readDesk(t);
            const shown = shownBorders(desk, await live(t).kh.windows({ pid: await kokoPid(t) }));
            return verdictOf(
              shown.map((w) => `a koko border at ${rectText(rectOf(w.frame))}`),
              { expected: "no koko layer-3 window on either display", ok: "no border", seenBy: "kh windows list" },
            );
          },
        },
      ],
    },
    {
      text: "A window tool resizes it; I glance at code and come back",
      driver: "ax",
      why: "A tool put the page where I wanted; switching away must not undo that.",
      async run(t, ctx) {
        const { kh } = live(t);
        const desk = await readDesk(t);
        const cg = ctx.chromeC?.cg;
        if (cg === undefined) throw new Error("no Chrome-C window");
        const v = V(desk.AW.d, desk.inset);
        await kh.setFrame(cg, { x: v.x + 342, y: v.y + 96, w: 1500, h: 800 });
        ctx.tool18 = (await settledFrames(t, [cg], "native")).frames.get(cg) ?? (await axFrame(t, cg));
        await postKey(t, desk, "ctrl+alt+cmd+3", { side: "AW" });
        await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, 3).id), "Dev shown", 3_000);
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "AW" });
        await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, WEB).id), "Web shown", 3_000);
      },
      checks: [
        {
          name: "displays01.c19 tool-frame-kept",
          expect: "back on Web, the second page is where the tool put it and the first fills the screen",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const cg = ctx.chromeC?.cg;
            const problems = [...showsProblem(s, desk, "AW", WEB)];
            if (cg === undefined || ctx.tool18 === undefined) problems.push("no tool frame recorded");
            else problems.push(...frameProblem((await settledFrames(t, [cg], "native")).frames.get(cg), ctx.tool18, 2, "Chrome-C"));
            const b = roleWindow(s, "chromeB", await titlesOf(t));
            if (b !== undefined) problems.push(...frameProblem(await axFrame(t, b.windowID), Z(desk.AW.d, desk.inset, full), 2, "Chrome-B"));
            return verdictOf(problems, { expected: `Chrome-C at the tool's frame ${ctx.tool18 === undefined ? "" : rectText(ctx.tool18)} ±2 (DWG-14); Chrome-B at Z(AW, Full) ±2`, ok: "the tool's frame kept", seenBy, tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "Another nudge, then the docs go down to the laptop",
      driver: "cli",
      why: docsWhy,
      async run(t, ctx) {
        const { kh } = live(t);
        const desk = await readDesk(t);
        const cg = ctx.chromeC?.cg;
        if (cg === undefined) throw new Error("no Chrome-C window");
        const f = await axFrame(t, cg);
        await kh.setFrame(cg, { x: f.x + 50, y: f.y + 40 });
        ctx.trip = (await settledFrames(t, [cg], "native")).frames.get(cg) ?? (await axFrame(t, cg));
        await focusWindow(t, desk, cg, "AW");
        await swapped(t, desk, "MB");
      },
      checks: [
        {
          name: "displays01.c20 docs-on-laptop",
          expect: "the laptop shows Web with the second page mapped down, inside the laptop, and the first page full; the big screen shows Ai at its halves",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "MB", WEB), ...showsProblem(s, desk, "AW", desk.ai)];
            const cg = ctx.chromeC?.cg;
            const vMB = V(desk.MB.d, desk.inset);
            if (cg === undefined || ctx.trip === undefined) problems.push("no frame from before the trip");
            else {
              const want = mapFrame(ctx.trip, V(desk.AW.d, desk.inset), vMB);
              const f = (await settledFrames(t, [cg], "native")).frames.get(cg);
              problems.push(...frameProblem(f, want, 4, "Chrome-C"));
              if (f !== undefined && (f.x < vMB.x - 2 || f.y < vMB.y - 2 || f.x + f.width > vMB.x + vMB.width + 2 || f.y + f.height > vMB.y + vMB.height + 2)) problems.push(`Chrome-C at ${rectText(f)} is not inside V(MB)`);
            }
            const b = roleWindow(s, "chromeB", await titlesOf(t));
            if (b !== undefined) problems.push(...frameProblem(await axFrame(t, b.windowID), Z(desk.MB.d, desk.inset, full), 2, "Chrome-B"));
            problems.push(...(await aiProblems(t, desk, "AW")));
            return verdictOf(problems, { expected: "MB shows Web, Chrome-C at mapFrame(its AW frame, V(AW), V(MB)) ±4 (about 1148 wide) inside V(MB), Chrome-B at Z(MB, Full) ±2; AW shows Ai at its zones", ok: "the docs are on the laptop", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "And back up",
      driver: "cli",
      why: docsWhy,
      async run(t) {
        await swapped(t, await readDesk(t), "AW");
      },
      checks: [
        {
          name: "displays01.c21 docs-back-up",
          expect: "the second page is back at its wide-screen frame, beyond the width of the laptop and not clipped, and Ai is back on the laptop",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "AW", WEB), ...showsProblem(s, desk, "MB", desk.ai)];
            const cg = ctx.chromeC?.cg;
            if (cg === undefined || ctx.trip === undefined) problems.push("no frame from before the trip");
            else {
              const f = (await settledFrames(t, [cg], "native")).frames.get(cg);
              problems.push(...frameProblem(f, ctx.trip, 2, "Chrome-C"));
              const laptopWidth = desk.MB.d.frame.w;
              if (f && f.x + f.width - desk.AW.d.frame.x <= laptopWidth) problems.push(`Chrome-C's right edge on the AW does not extend beyond the laptop width ${laptopWidth} (DWG-15, bug #19)`);
            }
            await settledFrames(t, wsNumber(s, desk.ai).windows.map((w) => w.windowID), "electron");
            problems.push(...(await aiProblems(t, desk, "MB")));
            return verdictOf(problems, { expected: "Chrome-C at its frame from before the trip ±2, its right edge on the AW beyond the laptop width; Ai back on the MacBook ±2/±4", ok: "the docs are back up", seenBy, tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "Back to code; Chrome pops a hidden window back by itself",
      driver: "ax",
      why: "An app showing a hidden window on its own must not leave it peeking out.",
      async run(t, ctx) {
        const { kh } = live(t);
        const desk = await readDesk(t);
        const cg = ctx.chromeC?.cg;
        if (cg === undefined) throw new Error("no Chrome-C window");
        await postKey(t, desk, "ctrl+alt+cmd+3", { side: "AW" });
        await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, 3).id), "Dev shown", 3_000);
        const before = memberships(await stateNow(t));
        const v = V(desk.AW.d, desk.inset);
        // As an app restoring its parked window on its own display.
        await kh.setFrame(cg, { x: v.x + 300, y: v.y + 200 });
        const back = await reparked(t, desk, cg);
        const s = await stateNow(t);
        const problems: string[] = [];
        if (back === null) problems.push(`Chrome-C is not parked 3 s later: ${rectText(await axFrame(t, cg))}`);
        const c = s.workspaces.flatMap((w) => w.windows).find((w) => w.windowID === cg);
        if (workspaceOf(s, c?.key ?? -1)?.number !== WEB) problems.push(`Chrome-C is ${placeOf(s, c)}, not in Web`);
        problems.push(...membershipChanges(before, memberships(s)).map((x) => `a membership changed: ${x}`));
        ctx.c22 = { problems, facts: [] };
      },
      checks: [
        {
          name: "displays01.c22 repark-own-display",
          expect: "within 3 s the second page is parked again, off the laptop, still in Web, and Dev gained no window",
          async judge(_t, ctx) {
            return verdictOf(ctx.c22?.problems ?? ["not run"], { expected: "within 3 s Chrome-C parked with 0 pt overlap with the MacBook; still in Web; Dev gained no member (D4-08 step 2)", ok: "parked again", seenBy });
          },
        },
      ],
    },
    {
      text: "…and onto the other screen",
      driver: "ax",
      why: "An app showing a hidden window on its own must not leave it peeking out.",
      async run(t, ctx) {
        const { kh } = live(t);
        const desk = await readDesk(t);
        const b = await bindRole(t, "chromeB");
        const before = memberships(await stateNow(t));
        const v = V(desk.MB.d, desk.inset);
        await kh.setFrame(b.windowID, { x: v.x + 300, y: v.y + 300 });
        const back = await reparked(t, desk, b.windowID);
        const s = await stateNow(t);
        const problems: string[] = [];
        if (back === null) problems.push(`Chrome-B is not parked 3 s later: ${rectText(await axFrame(t, b.windowID))}`);
        if (workspaceOf(s, b.key)?.number !== WEB) problems.push(`Chrome-B is ${placeOf(s, roleWindow(s, "chromeB", await titlesOf(t)))}, not in Web`);
        problems.push(...membershipChanges(before, memberships(s)).map((x) => `a membership changed: ${x}`));
        ctx.c23 = { problems, facts: [] };
      },
      checks: [
        {
          name: "displays01.c23 repark-other-display",
          expect: "within 3 s the first page is parked again, off the laptop, still in Web, and Ai gained no window",
          async judge(_t, ctx) {
            return verdictOf(ctx.c23?.problems ?? ["not run"], { expected: "within 3 s Chrome-B parked with 0 pt overlap with the MacBook; still in Web; Ai gained no member (D4-08 step 3)", ok: "parked again", seenBy });
          },
        },
      ],
    },
    {
      text: "Close the extra docs window",
      driver: "ax",
      why: "I am done with the second page.",
      async run(t, ctx) {
        const { apps, koko } = live(t);
        const c = ctx.chromeC;
        if (c === undefined) return;
        t.note(`Chrome-C: ${await apps.closeWindow(c)}`);
        await koko.waitState((s) => !s.workspaces.some((w) => w.windows.some((x) => x.windowID === c.cg)), "Chrome-C gone from koko state", 3_000);
      },
      checks: [
        {
          name: "displays01.c24 desk-as-found",
          expect: "the desk is the two-screen desk again: Web holds only the first docs page, and every window is where it started",
          async judge(t, ctx) {
            const held = await twoScreens.holds(t);
            const s = await stateNow(t);
            const problems = held.status === "PASS" ? [] : [held.actual];
            const web = wsNumber(s, WEB);
            const b = roleWindow(s, "chromeB", await titlesOf(t));
            if (web.windows.length !== 1 || b === undefined || !inZone(s, b, WEB, 1)) problems.push(`Web holds ${web.windows.map((w) => w.title ?? w.app ?? w.bundleId).join(", ") || "nothing"}, not Chrome-B alone in zone 1`);
            const facts: string[] = [];
            if (ctx.start === undefined) problems.push("no start frames recorded");
            const start = new Map(ctx.start ?? []);
            // Dev started at presets-01's 0.47 and c14 put it at 0.5, which twoScreens accepts: its start frames do not apply.
            if (ctx.split === 0.47) {
              for (const w of wsNumber(s, 3).windows) start.delete(w.windowID);
              facts.push("Dev started at 0.47 and is at 0.5 now; its start frames are not compared");
            }
            for (const [id, was] of start) {
              const w = s.workspaces.flatMap((x) => x.windows).find((x) => x.windowID === id);
              const now = await axFrame(t, id);
              const tol = tolOf(w?.bundleId ?? "");
              if (["x", "y", "width", "height"].some((k) => Math.abs(now[k as keyof Rect] - was[k as keyof Rect]) > tol)) problems.push(`window ${id} moved from ${rectText(was)} to ${rectText(now)}`);
            }
            return verdictOf(problems, { expected: "twoScreens.holds() passes; Web holds Chrome-B alone in zone 1; every start frame ±2/±4", ok: "the desk as found", seenBy: "koko state, kh displays and kh windows frame", tolerance: "±4 pt", facts });
          },
        },
      ],
    },
  ],
  never: [
    { name: "no-owner-mouse-down", text: "no mouse-down in Herdr, GitHub Desktop or WhatsApp" },
    { name: "no-move-workspace", text: "no koko move-workspace: the hotkey ⌃⌥⌘⇧→ is the gesture, and koko swap the round trip" },
    { name: "suite-windows-only", text: "no AX frame set on a window that is not the suite's" },
    { name: "herdr-untouched", text: "Herdr is never activated, focused, typed into or quit" },
  ],
  leaves: `the ${twoScreens.name} desk: Ai on the MacBook, Dev on the AW, Web and Call hidden; the workspaces the moves minted stay hidden`,
});
