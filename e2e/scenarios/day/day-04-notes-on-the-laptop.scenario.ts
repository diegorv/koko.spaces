import { readFileSync } from "node:fs";
import { join } from "node:path";
import { after, info, scenario, unsure, type T, type Verdict } from "../../src/dsl/scenario";
import { catalog, spec } from "../../src/drivers/app-catalog";
import type { KhDrag, KhTexts } from "../../src/drivers/kh-types";
import { isParked, rectText, type Fractions } from "../../src/oracles/frames";
import type { KokoState, KWindow, KWorkspace, Rect } from "../../src/oracles/state";
import { hudLine } from "../../src/oracles/ui";
import {
  A,
  afterCall,
  afterNotes,
  announcedSince,
  announcedWithin,
  appWindow,
  axFrame,
  bindRole,
  displayAt,
  focusWindow,
  frameProblem,
  framesHeld,
  framesOn,
  HALVES,
  hudShows,
  hudWatch,
  inZone,
  kokoPid,
  kokoWindow,
  launchCapMs,
  live,
  padding,
  placeOf,
  postKey,
  PRIORITY,
  probedFact,
  processedSince,
  readDesk,
  expectedLabel,
  reassert,
  rectOf,
  revision,
  roleWindow,
  seatProblem,
  settledFrames,
  shotOf,
  SIXTY_FORTY,
  stateNow,
  templateProblems,
  titlesOf,
  typeInto,
  V,
  verdictOf,
  waitFor,
  waitMs,
  windowFrames,
  workspaceOf,
  WRITING,
  wsNumber,
  Z,
  type Desk,
  type Side,
} from "../fixtures";

/** What a step found while it ran, for a check judged after the whole run. */
type Found = { problems: string[]; facts: string[] };
type Ctx = {
  via1?: string;
  typing1?: string | null;
  awBefore?: Map<number, Rect>;
  aiIds?: number[];
  kbHow?: string;
  mark3?: number;
  notesIds?: number[];
  kb5?: Rect;
  c6?: Found;
  typing7?: string | null;
  mark8?: number;
  tdHow?: string;
  mark9?: number;
  hud9?: KhTexts | null;
  d10?: { drag?: KhDrag; skip?: string; mark: number };
  zone1Before?: Map<number, Rect>;
  /** Todoist's frame after the 1/3 drag, which c12 and c14 judge against. */
  todoist10?: Rect;
  frames10?: Map<number, Rect>;
  tdSkip?: string;
  c13?: Found;
  tdOpenedOn?: Side | null;
  writingBefore15?: boolean;
  rev15?: { before: string; after: string };
  typing15?: string | null;
  shot15?: string;
};

const seenBy = "koko state and kh windows frame";
const claudeBundle = catalog.claude.bundleId;
const kokobrainBundle = catalog.kokobrain.bundleId;
const todoistBundle = catalog.todoist.bundleId;
const half = (i: 0 | 1): Fractions => HALVES[i] as Fractions;
const at = (layout: Fractions[], i: number): Fractions => layout[i] as Fractions;
/** Workspace 6, made by step 1. */
const NOTES = 6;
const sameFractions = (zones: { x: number; y: number; width: number; height: number }[], want: Fractions[]): boolean =>
  zones.length === want.length &&
  zones.every((z, i) => ["x", "y", "w", "h"].every((k) => Math.abs((k === "w" ? z.width : k === "h" ? z.height : z[k as "x" | "y"]) - (want[i] as Fractions)[k as keyof Fractions]) < 1e-6));
const byNumber = <Z extends { number: number }>(zs: Z[]): Z[] => [...zs].sort((a, b) => a.number - b.number);
const zonesText = (zs: { x: number; y: number; width: number; height: number }[]): string => zs.map((z) => `(${+z.x.toFixed(4)}, ${+z.y.toFixed(4)}, ${+z.width.toFixed(4)}, ${+z.height.toFixed(4)})`).join(" ");
const zonesProblem = (w: KWorkspace, want: Fractions[], what: string): string[] => (sameFractions(byNumber(w.zones), want) ? [] : [`${what} zones are ${zonesText(byNumber(w.zones))}`]);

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

/** A judged verdict that becomes CHECK, with the reason, when the gesture took its fallback. */
const withFallback = (v: Verdict, reason: string | undefined): Verdict => (reason === undefined || v.status !== "PASS" ? v : unsure({ ...v, actual: `${v.actual}; ${reason}` }));

/** The one `#n` line from `mark` matching `re`, and the displays whose shown entry it changed. */
function shownChange(t: T, mark: number, re: RegExp): { line: string | null; changed: string[] } {
  const l = processedSince(t, mark, re)[0];
  if (l?.event.type !== "processed") return { line: null, changed: [] };
  const before = l.event.shownBefore ?? {};
  const after_ = l.event.shownAfter ?? {};
  return { line: l.message, changed: [...new Set([...Object.keys(before), ...Object.keys(after_)])].filter((k) => before[k] !== after_[k]) };
}

/** Waits for a send's revision in live state, or the step fails. */
async function sent(t: T, n: number, key: number): Promise<void> {
  const { koko } = live(t);
  const r = await koko.send(n, key);
  if (!r.reply.ok) throw new Error(`koko send ${n} --window ${key} answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
  if (!(await koko.waitState((s) => workspaceOf(s, key)?.number === n, `window ${key} in workspace ${n}`, 3_000)).ok) throw new Error(`window ${key} is not in workspace ${n} after koko send`);
}

/** The build panel, after ⌃⌥⌘M or a new workspace's Create. */
async function panelOpen(t: T, after_: string): Promise<void> {
  if (!(await waitFor(t, () => kokoWindow(t, "Build mode"), 3_000, "the build panel")).ok) throw new Error(`no Build mode window after ${after_}`);
}

/**
 * The window of KokoBrain or Todoist in Notes: the owner's when the app runs, else one the suite launches. One that
 * is not in Notes (an owner window elsewhere, or a launch that opened on the AW, P10) goes there by `koko send`: koko
 * puts back an AX move onto the other display (docs/spec/displays.md, "A window moved to another display"; Issue 33).
 */
async function intoNotes(t: T, role: "kokobrain" | "todoist"): Promise<{ w: KWindow; how: string }> {
  const { kh } = live(t);
  const bundle = catalog[role].bundleId;
  const name = catalog[role].name;
  const owner = (await kh.appList()).some((a) => a.bundle === bundle);
  const w = await appWindow(t, "day-04", role);
  const desk = await readDesk(t);
  const opened = displayAt(desk, await axFrame(t, w.windowID));
  const home = workspaceOf(await stateNow(t), w.key)?.number;
  let how = owner ? `the owner's ${name} ran (window in workspace ${home})` : `the suite launched ${name}; it opened on ${opened ?? "no display"}`;
  if (home !== NOTES) {
    await sent(t, NOTES, w.key);
    how += `; sent to Notes by koko send (setup)`;
  }
  t.note(how);
  return { w, how };
}

/**
 * ⌃⌥⌘M on the MacBook, the window focused and its zone key posted, then Done: only a snap in build mode seats
 * (owner decision on Issue 10). `o.before` runs right before the key, `o.placed` once koko has placed the window.
 */
async function seatByKey(t: T, role: "kokobrain" | "claude" | "todoist", zone: number, o: { before?: () => Promise<void>; placed?: () => Promise<void> } = {}): Promise<void> {
  const { desktop, koko } = live(t);
  const desk = await readDesk(t);
  await postKey(t, desk, "ctrl+alt+cmd+m", { side: "MB" });
  await panelOpen(t, "⌃⌥⌘M");
  const w = await bindRole(t, role);
  await focusWindow(t, desk, w.windowID, "MB");
  await o.before?.();
  await postKey(t, desk, `ctrl+alt+cmd+f${zone}`, { side: "MB", window: w.windowID });
  await koko.waitState((s) => inZone(s, roleWindow(s, role), NOTES, zone), `${catalog[role].name} in Notes zone ${zone}`, 3_000);
  await o.placed?.();
  await desktop.press("Done", "Build mode");
}

/** Before a gesture that can raise a HUD: the pointer on the MacBook (Issue 08, HUD rule), a HUD watch, an events mark. */
async function hudReady(t: T, desk: Desk): Promise<{ mark: number; hud: () => Promise<KhTexts | null> }> {
  const v = V(desk.MB.d, desk.inset);
  await live(t).kh.movePointer({ x: v.x + v.width / 2, y: v.y + v.height / 2 });
  const hud = await hudWatch(t, 6_000);
  return { mark: live(t).events.mark(), hud };
}

/**
 * day04.c6, read once Claude is placed and before Done, so no line of the harness's own lands in the 5 s watch:
 * Claude seated in zone 2, at its minimum width from the zone's left edge with the MacBook's HUD when it does not
 * fit (else at the zone ±4), KokoBrain ±1, and for 5 s no effects > 0 line and Claude within 1 pt.
 */
async function claudeRight(t: T, desk: Desk, ctx: Ctx, watch: { mark: number; hud: () => Promise<KhTexts | null> }): Promise<Found> {
  const s = await stateNow(t);
  const claude = roleWindow(s, "claude");
  const problems = [...seatProblem(wsNumber(s, NOTES), 2, [claudeBundle])];
  const facts: string[] = [];
  if (claude === undefined) return { problems: [...problems, "no Claude window"], facts };
  const kept = (await settledFrames(t, [claude.windowID], "electron")).frames.get(claude.windowID);
  if (kept === undefined) return { problems: [...problems, "Claude has no AX frame"], facts };
  const zone = Z(desk.MB.d, desk.inset, at(SIXTY_FORTY, 1));
  const minW = spec("claude").minWidth;
  if (minW === null) facts.push("probe fact missing: P09.claude");
  else if (minW > zone.width + 4) {
    if (Math.abs(kept.x - zone.x) > 4) problems.push(`Claude x ${kept.x}, not ${zone.x} ±4`);
    if (Math.abs(kept.width - minW) > 1) problems.push(`Claude width ${kept.width}, not its minimum ${minW} ±1`);
    const line = hudLine(catalog.claude.name, kept, zone);
    const screens = announcedSince(t, watch.mark);
    if (!screens.includes(desk.MB.d.name)) problems.push(`announce on ${screens.join(", ") || "no screen"}, not ${desk.MB.d.name}`);
    const texts = await watch.hud();
    if (texts === null) facts.push("HUD text not readable by AX; see the announce line");
    else if (!hudShows(texts, line)) problems.push(`the HUD did not read "${line}"`);
    facts.push(`HUD expected: "${line}"`);
  } else problems.push(...frameProblem(kept, zone, 4, "Claude"));
  const kb = roleWindow(s, "kokobrain");
  if (kb !== undefined && ctx.kb5 !== undefined) problems.push(...frameProblem(await axFrame(t, kb.windowID), ctx.kb5, 1, "KokoBrain"));
  // A loop: koko keeps moving Claude with nobody touching the desk.
  const quiet = live(t).events.mark();
  await waitMs(t, 5_000);
  const moved = processedSince(t, quiet, /^#\d+ /).filter((l) => l.event.type === "processed" && l.event.effects > 0);
  if (moved.length > 0) problems.push(`koko moved windows again within 5 s: ${moved.map((l) => l.message).join("; ")}`);
  problems.push(...frameProblem(await axFrame(t, claude.windowID), kept, 1, "Claude 5 s later"));
  return { problems, facts };
}

/** KokoBrain and Claude ↔ in Notes zone 1 of `layout`, by key, ±4. */
async function stackProblems(t: T, desk: Desk, layout: Fractions[]): Promise<string[]> {
  const s = await stateNow(t);
  const notes = wsNumber(s, NOTES);
  const z1 = notes.zones.find((z) => z.number === 1);
  const stack = notes.windows.filter((w) => w.zone === z1?.id).sort((a, b) => a.key - b.key);
  const problems: string[] = [];
  const names = stack.map((w) => w.bundleId);
  if (!(names.length === 2 && names.includes(kokobrainBundle) && names.includes(claudeBundle))) problems.push(`Notes zone 1 holds [${names.join(", ")}], not KokoBrain and Claude`);
  const zone = Z(desk.MB.d, desk.inset, at(layout, 0));
  for (const [i, m] of stack.entries()) problems.push(...frameProblem(await axFrame(t, m.windowID), A(zone, stack.length, i, "horizontal", padding(t)), 4, `${m.app ?? m.bundleId} (key ${m.key})`));
  return problems;
}

/** Claude at `Z(MB, Halves 1)` ±4 and Chrome-A at `Z(MB, Halves 2)` ±2: Ai at `afterCall`'s frames. */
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

/** A frame's x within `tol` of `want`'s; the width is not judged (an app wider than its zone). */
const xProblem = (f: Rect | undefined, want: Rect, tol: number, what: string): string[] =>
  f === undefined ? [`${what} has no AX frame`] : Math.abs(f.x - want.x) > tol ? [`${what} x ${f.x}, not ${want.x} ±${tol}`] : [];

/** settings.json's template `name` against `zones` (±1e-6) and the ↔ mark on zone 1 only. */
function settingsProblems(t: T, name: string, zones: Fractions[]): string[] {
  const path = join(live(t).safety.paths.kokoFolder, "settings.json");
  let parsed: unknown;
  try {
    parsed = JSON.parse(readFileSync(path, "utf8"));
  } catch (e) {
    return [`settings.json could not be read: ${e instanceof Error ? e.message : String(e)}`];
  }
  const list = (parsed as { templates?: unknown }).templates;
  const entry = Array.isArray(list) ? (list as { name?: unknown; zones?: unknown; accordions?: unknown }[]).find((x) => x.name === name) : undefined;
  if (entry === undefined) return [`settings.json's templates hold no ${name}`];
  const got = Array.isArray(entry.zones) ? (entry.zones as { x: number; y: number; w: number; h: number }[]) : [];
  const problems: string[] = [];
  if (!sameFractions(got.map((z) => ({ x: z.x, y: z.y, width: z.w, height: z.h })), zones)) problems.push(`settings.json's ${name} zones are ${JSON.stringify(entry.zones)}`);
  if (!Bun.deepEquals(entry.accordions, [{ zone: 1, direction: "horizontal" }])) problems.push(`settings.json's ${name} accordions are ${JSON.stringify(entry.accordions)}`);
  return problems;
}

export default scenario<Ctx>({
  id: "day-04",
  title: "Notes on the laptop: KokoBrain and Claude side by side or stacked, Todoist in a corner, saved as a template",
  story:
    "After the call: the owner makes a Notes workspace on the laptop at 60 / 40, puts KokoBrain on the left with the zone key, fetches Claude from Ai and sends it over, where it does not fit beside KokoBrain; a writing variant on Priority stacks both side by side in the big zone, Todoist goes in the corner and its top edge is dragged to the 1/3 magnet; the two variants are flipped both ways, Todoist is restarted and finds its corner, and the layout is saved as the template Writing.",
  catches:
    "A workspace made on the wrong display, a zone key that misses its zone or seats nothing while building, an activation that switches the wrong display, a send that loses the window or the keyboard, a HUD that loops when Claude does not fit, a new variant that is not a copy or loses the old one, a ↔ stack that does not take both windows, a corner drag that moves the wrong line or misses the magnet, a variant change that forgets where each window was, a restarted app that misses its seat, and a template saved with the wrong zones or marks.",
  tags: ["day", "full"],
  start: after("day-03", afterCall),
  // KokoBrain and Todoist when they are the owner's, and Claude, which goes from Ai's left half to Notes and its stack.
  mayMove: [claudeBundle, kokobrainBundle, todoistBundle],
  context: () => ({}),
  steps: [
    {
      text: "A notes workspace on the laptop, from the menu",
      driver: "menu",
      why: "Afternoon writing happens on the laptop; I make its workspace from the menu.",
      async run(t, ctx) {
        const { kh, desktop } = live(t);
        const desk = await readDesk(t);
        // An AXPress picks no display: the re-assert does (R2 §1b).
        await reassert(t, desk, "MB");
        ctx.awBefore = framesOn(desk, await windowFrames(t), "AW");
        ctx.aiIds = wsNumber(desk.state, desk.ai).windows.map((w) => w.windowID);
        const reached = probedFact("P06", "renameReached");
        ctx.via1 =
          reached === undefined
            ? "probe fact missing: P06.renameReached"
            : reached === true
              ? "New Workspace not pressed: the suite has no status-menu press; ⌃⌥⌘N on the MacBook instead"
              : "New Workspace not pressed: the status item is off every display (P06); ⌃⌥⌘N on the MacBook instead";
        t.note(ctx.via1);
        await postKey(t, desk, "ctrl+alt+cmd+n", { side: "MB" });
        if (!(await waitFor(t, () => kokoWindow(t, "New workspace"), 3_000, "the New workspace prompt")).ok) throw new Error("no New workspace prompt after ⌃⌥⌘N");
        ctx.typing1 = await typeInto(t, "Notes", "New workspace");
        await kh.pressButton(await kokoPid(t), "New workspace", "Create");
        await panelOpen(t, "Create");
        await desktop.press("60 / 40", "Build mode");
        await desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "day04.c1 notes-on-laptop",
          expect: 'workspace 6 "Notes" shows on the laptop at 60 / 40, not on the big screen; Ai is parked, the big screen does not move, and the menu bar lists Notes and Dev in display order',
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => s.workspaces.some((w) => w.number === NOTES && s.displays.some((d) => d.activeWorkspace === w.id)), "Notes shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "MB", NOTES)];
            const notes = s.workspaces.find((w) => w.number === NOTES);
            if (notes === undefined) problems.push("no workspace 6");
            else {
              if (notes.name !== "Notes") problems.push(`workspace 6 is "${notes.name}"`);
              problems.push(...zonesProblem(notes, SIXTY_FORTY, "Notes"));
            }
            problems.push(...(await parkedProblems(t, desk, ctx.aiIds ?? [], "Ai")));
            problems.push(...framesHeld(ctx.awBefore ?? new Map(), framesOn(desk, await windowFrames(t), "AW"), 1));
            // "6 Notes | 3 Dev" is 15 characters, so numbers only (R2 B10).
            const label = await labelProblems(t, expectedLabel(desk, [6, "Notes"], [3, "Dev"]));
            problems.push(...label.problems);
            const facts = [ctx.typing1, label.fact].filter((x): x is string => typeof x === "string");
            const v = verdictOf(problems, { expected: '6 "Notes" shown on the MB, zones 60 / 40; Ai\'s windows parked; AW frames ±1; the main-first status label', ok: "Notes on the laptop", seenBy: "koko state, kh windows frame and the status item", tolerance: "±1 pt", facts });
            return withFallback(v, ctx.via1);
          },
        },
      ],
    },
    {
      text: "KokoBrain on the left, with the zone key",
      driver: "hotkey",
      why: "KokoBrain's title bar cannot be grabbed, so I use the key.",
      async run(t, ctx) {
        ctx.kbHow = (await intoNotes(t, "kokobrain")).how;
        await seatByKey(t, "kokobrain", 1);
      },
      checks: [
        {
          name: "day04.c2 kokobrain-left",
          expect: "KokoBrain fills Notes' left zone on the laptop, and that zone seats KokoBrain",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const kb = roleWindow(s, "kokobrain");
            const problems: string[] = [];
            if (!inZone(s, kb, NOTES, 1) || kb === undefined) problems.push(`KokoBrain is ${placeOf(s, kb)}`);
            else problems.push(...frameProblem((await settledFrames(t, [kb.windowID], "native")).frames.get(kb.windowID), Z(desk.MB.d, desk.inset, at(SIXTY_FORTY, 0)), 4, "KokoBrain"));
            problems.push(...seatProblem(wsNumber(s, NOTES), 1, [kokobrainBundle]));
            return verdictOf(problems, { expected: `KokoBrain in Notes zone 1 at Z(MB, 60 / 40 1) ±4 (882 fits minW 800); Notes zone 1 seats [${kokobrainBundle}]`, ok: "KokoBrain on the left, seated", seenBy, tolerance: "±4 pt", facts: ctx.kbHow === undefined ? [] : [ctx.kbHow] });
          },
        },
      ],
    },
    {
      text: "I go and get Claude from Ai",
      driver: "app",
      why: "Claude is on the other laptop workspace; switching to it takes me there.",
      async run(t, ctx) {
        const { apps, events, koko } = live(t);
        const desk = await readDesk(t);
        ctx.notesIds = wsNumber(desk.state, NOTES).windows.map((w) => w.windowID);
        ctx.awBefore = framesOn(desk, await windowFrames(t), "AW");
        ctx.mark3 = events.mark();
        t.note(await apps.activate("claude"));
        await events.waitFor(/^#\d+ activated\b/, { after: ctx.mark3, capMs: 3_000 });
        const ai = wsNumber(desk.state, desk.ai).id;
        await koko.waitState((s) => s.displays.find((d) => d.id === desk.MB.key)?.activeWorkspace === ai, "Ai shown on the MacBook", 3_000);
        await settledFrames(t, wsNumber(await stateNow(t), desk.ai).windows.map((w) => w.windowID), "electron");
      },
      checks: [
        {
          name: "day04.c3 fetch-claude",
          expect: "the activation switches only the laptop, which shows Ai as the call left it; Notes is parked and the big screen does not move",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const sw = shownChange(t, ctx.mark3 ?? 0, /^#\d+ activated\b/);
            const problems: string[] = [];
            if (sw.line === null) problems.push("koko logged no #n activated line");
            else if (!Bun.deepEquals(sw.changed, [desk.MB.key])) problems.push(`the activation changed shown on ${sw.changed.join(", ") || "no display"}`);
            problems.push(...showsProblem(s, desk, "MB", desk.ai), ...(await aiHalves(t, desk)), ...(await parkedProblems(t, desk, ctx.notesIds ?? [], "Notes")));
            problems.push(...framesHeld(ctx.awBefore ?? new Map(), framesOn(desk, await windowFrames(t), "AW"), 1));
            return verdictOf(problems, {
              expected: "the #n activated line changes only the MB's shown entry; MB shows Ai at afterCall's frames ±2/±4; Notes parked; AW frames ±1",
              ok: "the desk followed Claude on the laptop",
              seenBy: "koko's events log, koko state and kh windows frame",
              tolerance: "±4 pt",
              facts: sw.line === null ? [] : [sw.line],
            });
          },
        },
      ],
    },
    {
      text: "…and send it to Notes",
      driver: "hotkey",
      why: "Claude comes along to my notes.",
      async run(t) {
        const desk = await readDesk(t);
        const claude = await bindRole(t, "claude");
        await focusWindow(t, desk, claude.windowID, "MB");
        await postKey(t, desk, "ctrl+alt+cmd+shift+6", { side: "MB", window: claude.windowID });
        await live(t).koko.waitState((s) => workspaceOf(s, claude.key)?.number === NOTES, "Claude in Notes", 3_000);
      },
      checks: [
        {
          name: "day04.c4 claude-sent",
          expect: "Claude joins Notes and is parked with it; Ai's left half still seats Claude, and Chrome, the next window in Ai, has the keyboard",
          // A send never changes a seat, in either workspace (owner decision on Issue 10), so a new Claude window still goes to Ai's left half.
          asBuilt: "docs/spec/build-mode-and-templates.md#Seats: which app goes in which zone",
          async judge(t) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const claude = roleWindow(s, "claude");
            const problems: string[] = [];
            if (claude === undefined || workspaceOf(s, claude.key)?.number !== NOTES) problems.push(`Claude is ${placeOf(s, claude)}, not in Notes`);
            else problems.push(...(await parkedProblems(t, desk, [claude.windowID], "Claude")));
            problems.push(...seatProblem(wsNumber(s, desk.ai), 1, [claudeBundle]));
            const chromeA = roleWindow(s, "chromeA", await titlesOf(t));
            const front = await live(t).kh.focused();
            if (chromeA === undefined || front.window !== chromeA.windowID) problems.push(`window ${front.window ?? "none"} has the keyboard, not Chrome-A`);
            return verdictOf(problems, { expected: `Claude a member of Notes, parked; Ai zone 1 still seats [${claudeBundle}]; Chrome-A has the keyboard`, ok: "sent, the seat kept, as built", seenBy: "koko state, kh windows frame and kh windows focused" });
          },
        },
      ],
    },
    {
      text: "Back to my notes",
      driver: "hotkey",
      why: "Back to the notes, with Claude there now.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "MB" });
        const notes = wsNumber(desk.state, NOTES).id;
        await live(t).koko.waitState((s) => s.displays.find((d) => d.id === desk.MB.key)?.activeWorkspace === notes, "Notes shown on the MacBook", 3_000);
        const s = await stateNow(t);
        const settled = await settledFrames(t, wsNumber(s, NOTES).windows.map((w) => w.windowID), "electron");
        const kb = roleWindow(s, "kokobrain");
        if (kb !== undefined) ctx.kb5 = settled.frames.get(kb.windowID);
      },
      checks: [
        {
          name: "day04.c5 back-to-notes",
          expect: "the laptop shows Notes: KokoBrain on the left, Claude free at the half it had in Ai, and Ai parked",
          async judge(t) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "MB", NOTES)];
            const kb = roleWindow(s, "kokobrain");
            if (kb !== undefined) problems.push(...frameProblem(await axFrame(t, kb.windowID), Z(desk.MB.d, desk.inset, at(SIXTY_FORTY, 0)), 4, "KokoBrain"));
            const claude = roleWindow(s, "claude");
            if (claude === undefined || workspaceOf(s, claude.key)?.number !== NOTES || claude.placement !== "free") problems.push(`Claude is ${placeOf(s, claude)}, not free in Notes`);
            else problems.push(...frameProblem(await axFrame(t, claude.windowID), Z(desk.MB.d, desk.inset, half(0)), 4, "Claude"));
            problems.push(...(await parkedProblems(t, desk, wsNumber(s, desk.ai).windows.map((w) => w.windowID), "Ai")));
            return verdictOf(problems, { expected: "MB shows Notes; KokoBrain at c2's frame ±4; Claude free on the MB at its last shown frame Z(MB, Halves 1) ±4; Ai parked", ok: "back to the notes", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "Claude to the right of KokoBrain",
      driver: "hotkey",
      why: "Claude next to my notes.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        let watch: { mark: number; hud: () => Promise<KhTexts | null> } | undefined;
        // The zone key goes while building, so Notes zone 2 seats Claude (owner decision on Issue 10).
        await seatByKey(t, "claude", 2, {
          before: async () => void (watch = await hudReady(t, desk)),
          placed: async () => {
            if (watch !== undefined) ctx.c6 = await claudeRight(t, desk, ctx, watch);
          },
        });
      },
      checks: [
        {
          name: "day04.c6 claude-does-not-fit",
          expect: "Claude goes to the right zone, seated there, keeps its minimum width at the zone's left edge, the laptop's HUD says it does not fit, KokoBrain stays, and nothing loops",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const claude = roleWindow(s, "claude");
            const problems = [...(ctx.c6?.problems ?? ["not run"])];
            if (!inZone(s, claude, NOTES, 2)) problems.push(`Claude is ${placeOf(s, claude)}`);
            return verdictOf(problems, {
              expected: `Claude in Notes zone 2, seated [${claudeBundle}]; x Z(MB, 60 / 40 2).x ±4, width minW(claude) ±1; announce on the MB with hudLine(Claude, kept, Z(MB, 60 / 40 2)) ("600 × 803 pt in 588 × 803"); KokoBrain ±1; for 5 s Claude within 1 pt and no effects > 0 line`,
              ok: "Claude kept its minimum, reported once, no loop",
              seenBy: "koko's events log, kh windows texts and kh windows frame",
              facts: ctx.c6?.facts,
            });
          },
        },
      ],
    },
    {
      text: "A writing variant with Priority",
      driver: "panel",
      why: "Side by side does not fit, so I keep a second layout for writing.",
      async run(t, ctx) {
        const { desktop, kh, koko } = live(t);
        const desk = await readDesk(t);
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "MB" });
        await panelOpen(t, "⌃⌥⌘M");
        await desktop.press("New variant…", "Build mode");
        if (!(await waitFor(t, () => kokoWindow(t, "New variant"), 3_000, "the New variant prompt")).ok) throw new Error('no "New variant" prompt after New variant…');
        ctx.typing7 = await typeInto(t, "writing", "New variant");
        await kh.pressButton(await kokoPid(t), "New variant", "Add");
        if (!(await koko.waitState((s) => wsNumber(s, NOTES).variants.some((v) => v.name === "writing" && v.active), "the writing variant active", 3_000)).ok) throw new Error("no active writing variant after Add");
        await desktop.press("Priority", "Build mode");
        await koko.waitState((s) => wsNumber(s, NOTES).zones.length === 3, "Notes at three zones", 3_000);
      },
      checks: [
        {
          name: "day04.c7 writing-priority",
          expect: "Notes has a second variant, writing, active on Priority with KokoBrain in the big zone and Claude in the top corner by the tie; Variant 1 keeps the 60 / 40 and its seats",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const notes = wsNumber(s, NOTES);
            const problems: string[] = [];
            const names = notes.variants.map((v) => v.name);
            if (!Bun.deepEquals(names, ["Variant 1", "writing"])) problems.push(`Notes' variants are [${names.join(", ")}]`);
            if (notes.variants.find((v) => v.active)?.name !== "writing") problems.push("writing is not the active variant");
            problems.push(...zonesProblem(notes, PRIORITY, "Notes"));
            await settledFrames(t, notes.windows.map((w) => w.windowID), "electron");
            const kb = roleWindow(s, "kokobrain");
            if (!inZone(s, kb, NOTES, 1) || kb === undefined) problems.push(`KokoBrain is ${placeOf(s, kb)}`);
            else problems.push(...frameProblem(await axFrame(t, kb.windowID), Z(desk.MB.d, desk.inset, at(PRIORITY, 0)), 4, "KokoBrain"));
            // Its old zone overlaps zones 2 and 3 equally, and the tie goes to the first (DWG-11).
            const claude = roleWindow(s, "claude");
            if (!inZone(s, claude, NOTES, 2) || claude === undefined) problems.push(`Claude is ${placeOf(s, claude)}, not in zone 2`);
            else problems.push(...xProblem(await axFrame(t, claude.windowID), Z(desk.MB.d, desk.inset, at(PRIORITY, 1)), 4, "Claude"));
            const v1 = notes.variants.find((v) => v.name === "Variant 1");
            const v1z = byNumber(v1?.zones ?? []);
            if (!sameFractions(v1z, SIXTY_FORTY)) problems.push(`Variant 1's zones are ${zonesText(v1z)}`);
            if (!Bun.deepEquals(v1z.map((z) => z.apps), [[kokobrainBundle], [claudeBundle]])) problems.push(`Variant 1 seats ${JSON.stringify(v1z.map((z) => z.apps))}`);
            return verdictOf(problems, {
              expected: `variants [Variant 1, writing], writing active with Priority; KokoBrain in zone 1 ±4; Claude in zone 2, x ±4; Variant 1 60 / 40 seating [${kokobrainBundle}] | [${claudeBundle}]`,
              ok: "a writing variant, the 60 / 40 kept",
              seenBy,
              tolerance: "±4 pt",
              facts: ctx.typing7 === null || ctx.typing7 === undefined ? [] : [ctx.typing7],
            });
          },
        },
      ],
    },
    {
      text: "Zone 1 side by side as a stack, and Claude joins KokoBrain there",
      driver: "panel",
      why: "In a ↔ stack both fit in the big zone.",
      async run(t, ctx) {
        const { desktop, events, koko } = live(t);
        const desk = await readDesk(t);
        await desktop.press("↔", "Build mode", "Zone 1");
        const claude = await bindRole(t, "claude");
        await focusWindow(t, desk, claude.windowID, "MB");
        ctx.mark8 = events.mark();
        // The zone key before Done, so Claude's seat moves to zone 1 (owner decision on Issue 10).
        await postKey(t, desk, "ctrl+alt+cmd+f1", { side: "MB", window: claude.windowID });
        await koko.waitState((s) => inZone(s, roleWindow(s, "claude"), NOTES, 1), "Claude in Notes zone 1", 3_000);
        await desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "day04.c8 side-by-side-stack",
          expect: "zone 1 is a ↔ stack with KokoBrain and Claude side by side, both fit so no HUD comes, and zone 1 seats both while zone 2 seats nothing",
          kind: "unchanged",
          handledBy: /^#\d+ putFrontWindowInZone 1\b/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const notes = wsNumber(s, NOTES);
            const problems: string[] = [];
            const mark = notes.zones.find((z) => z.number === 1)?.accordion ?? null;
            if (mark !== "horizontal") problems.push(`Notes zone 1 accordion ${mark ?? "none"}, not horizontal`);
            await settledFrames(t, notes.windows.map((w) => w.windowID), "electron");
            problems.push(...(await stackProblems(t, desk, PRIORITY)));
            const screens = await announcedWithin(t, ctx.mark8 ?? 0, 3_000);
            if (screens.length > 0) problems.push(`koko announced on ${screens.join(", ")}`);
            problems.push(...seatProblem(notes, 1, [kokobrainBundle, claudeBundle]), ...seatProblem(notes, 2, []));
            return verdictOf(problems, {
              expected: `zone 1 accordion horizontal; KokoBrain and Claude at A(Z(MB, Priority 1), 2, i, ↔) ±4 by key (852 wide each); no announce within 3 s; zone 1 seats [${kokobrainBundle}, ${claudeBundle}], zone 2 []`,
              ok: "both side by side in the big zone",
              seenBy: "koko state, kh windows frame and koko's events log",
              tolerance: "±4 pt",
            });
          },
        },
      ],
    },
    {
      text: "Todoist in the corner",
      driver: "hotkey",
      why: "My task list sits in the bottom-right corner.",
      async run(t, ctx) {
        ctx.tdHow = (await intoNotes(t, "todoist")).how;
        const desk = await readDesk(t);
        let watch: { mark: number; hud: () => Promise<KhTexts | null> } | undefined;
        await seatByKey(t, "todoist", 3, {
          before: async () => {
            watch = await hudReady(t, desk);
            ctx.mark9 = watch.mark;
          },
          placed: async () => void (ctx.hud9 = (await watch?.hud()) ?? null),
        });
      },
      checks: [
        {
          name: "day04.c9 todoist-corner",
          expect: "Todoist fills the bottom-right corner of the writing layout, or koko says it does not fit, and the corner seats Todoist",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const td = roleWindow(s, "todoist");
            const zone = Z(desk.MB.d, desk.inset, at(PRIORITY, 2));
            const problems = [...seatProblem(wsNumber(s, NOTES), 3, [todoistBundle])];
            const facts = ctx.tdHow === undefined ? [] : [ctx.tdHow];
            const expected = `Todoist in Notes zone 3 at Z(MB, Priority 3) ±4 when minW(todoist) ≤ Z.w + 4 and it answers no taller, else an announce with hudLine(Todoist, kept, Z); Notes zone 3 seats [${todoistBundle}]`;
            if (!inZone(s, td, NOTES, 3) || td === undefined) return verdictOf([...problems, `Todoist is ${placeOf(s, td)}`], { expected, ok: "", seenBy, facts });
            const f = (await settledFrames(t, [td.windowID], "electron")).frames.get(td.windowID);
            const minW = spec("todoist").minWidth;
            if (minW === null) return unsure({ expected, actual: "probe fact missing: P09.todoist", seenBy });
            if (f !== undefined && minW <= zone.width + 4 && f.height <= zone.height + 4) {
              problems.push(...frameProblem(f, zone, 4, "Todoist"));
              return verdictOf(problems, { expected, ok: "Todoist in the corner, seated", seenBy, tolerance: "±4 pt", facts });
            }
            // D7: Todoist's own minimum decides where it ends; koko only reports it.
            const line = f === undefined ? null : hudLine(catalog.todoist.name, f, zone);
            const announced = announcedSince(t, ctx.mark9 ?? 0).includes(desk.MB.d.name);
            if (!announced) problems.push("no announce on the MacBook although Todoist does not fit");
            if (line !== null && ctx.hud9 !== null && ctx.hud9 !== undefined && !hudShows(ctx.hud9, line)) problems.push(`the HUD did not read "${line}"`);
            const v = verdictOf(problems, { expected, ok: "Todoist reported as not fitting", seenBy, facts: [...facts, `Todoist at ${f === undefined ? "no frame" : rectText(f)} in a ${rectText(zone)} zone`] });
            return v.status === "PASS" ? unsure({ ...v, actual: "Todoist's minimum decides" }) : v;
          },
        },
      ],
    },
    {
      text: "A taller corner",
      driver: "drag",
      why: "The corner is too short for my list, so I drag its top edge up.",
      async run(t, ctx) {
        const { kh, events } = live(t);
        const desk = await readDesk(t);
        const s = desk.state;
        const td = await bindRole(t, "todoist");
        ctx.zone1Before = new Map();
        for (const role of ["kokobrain", "claude"] as const) {
          const w = roleWindow(s, role);
          if (w !== undefined) ctx.zone1Before.set(w.windowID, await axFrame(t, w.windowID));
        }
        await kh.focus(td.windowID);
        let from: { x: number; y: number } | null = null;
        try {
          from = (await kh.grab(td.windowID, "edge:top", true)).point;
        } catch (e) {
          t.note(`kh windows grab ${td.windowID} --kind edge:top --electron: ${e instanceof Error ? e.message : String(e)}`);
        }
        const mark = events.mark();
        if (from === null) {
          ctx.d10 = { skip: "drag not exercised: no grab point on Todoist's top edge (P07)", mark };
          t.note(ctx.d10.skip ?? "");
          return;
        }
        const v = V(desk.MB.d, desk.inset);
        try {
          const drag = await kh.drag({ window: td.windowID, from, to: { x: from.x, y: v.y + 0.337 * v.height }, kind: "edge" });
          ctx.d10 = { drag, mark };
        } catch (e) {
          ctx.d10 = { skip: `drag not exercised: ${e instanceof Error ? e.message : String(e)}`, mark };
          t.note(ctx.d10.skip ?? "");
          return;
        }
        await events.waitFor(/^#\d+ pointer\b/, { after: mark, capMs: 3_000 });
        const now = await stateNow(t);
        const settled = await settledFrames(t, wsNumber(now, NOTES).windows.map((w) => w.windowID), "electron");
        ctx.frames10 = settled.frames;
        ctx.todoist10 = settled.frames.get(td.windowID);
      },
      checks: [
        {
          name: "day04.c10 corner-magnet-third",
          expect: "only the right column's line moves, to exactly a third, Todoist fills the taller corner, and the stack in the big zone does not move",
          kind: "unchanged",
          handledBy: /^#\d+ pointer\b/,
          async judge(t, ctx) {
            const expected = "zone 2 exactly (.6, 0, .4, 1/3) and zone 3 exactly (.6, 1/3, .4, 2/3), zone 1 unchanged; KokoBrain and Claude ±1; Todoist at Z(MB, Writing 3) ±4";
            if (ctx.d10?.drag === undefined) return unsure({ expected, actual: ctx.d10?.skip ?? "no drag", seenBy: "kh mouse drag" });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = zonesProblem(wsNumber(s, NOTES), WRITING, "Notes");
            const now = new Map<number, Rect>();
            for (const id of ctx.zone1Before?.keys() ?? []) now.set(id, await axFrame(t, id));
            problems.push(...framesHeld(ctx.zone1Before ?? new Map(), now, 1));
            problems.push(...frameProblem(ctx.todoist10, Z(desk.MB.d, desk.inset, at(WRITING, 2)), 4, "Todoist"));
            return verdictOf(problems, { expected, ok: "the corner line at exactly a third", seenBy: "kh mouse drag, koko state and kh windows frame", tolerance: "|Δ| < 1e-6 for the magnet" });
          },
        },
      ],
    },
    {
      text: "Back to the first layout",
      driver: "hotkey",
      why: "I look at the plain split again.",
      async run(t) {
        const desk = await readDesk(t);
        await postKey(t, desk, "ctrl+alt+cmd+l", { side: "MB" });
        await live(t).koko.waitState((s) => wsNumber(s, NOTES).variants.find((v) => v.active)?.name === "Variant 1", "Variant 1 active", 3_000);
        await settledFrames(t, wsNumber(await stateNow(t), NOTES).windows.map((w) => w.windowID), "electron");
      },
      checks: [
        {
          name: "day04.c11 first-variant-memory",
          expect: "Variant 1 is back at 60 / 40 with KokoBrain on the left and Claude on the right where it left them; Todoist, which Variant 1 never had, shares the right zone",
          // The memory: with every zone taken, a window with no place and no seat shares the zone that overlaps its own most.
          asBuilt: "docs/spec/build-mode-and-templates.md#Variants",
          async judge(t) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const notes = wsNumber(s, NOTES);
            const problems: string[] = [];
            const active = notes.variants.find((v) => v.active)?.name;
            if (active !== "Variant 1") problems.push(`the active variant is ${active ?? "none"}`);
            problems.push(...zonesProblem(notes, SIXTY_FORTY, "Notes"));
            const left = Z(desk.MB.d, desk.inset, at(SIXTY_FORTY, 0));
            const right = Z(desk.MB.d, desk.inset, at(SIXTY_FORTY, 1));
            const kb = roleWindow(s, "kokobrain");
            if (!inZone(s, kb, NOTES, 1) || kb === undefined) problems.push(`KokoBrain is ${placeOf(s, kb)}`);
            else problems.push(...frameProblem(await axFrame(t, kb.windowID), left, 4, "KokoBrain"));
            for (const role of ["claude", "todoist"] as const) {
              const w = roleWindow(s, role);
              if (!inZone(s, w, NOTES, 2) || w === undefined) problems.push(`${catalog[role].name} is ${placeOf(s, w)}, not in zone 2`);
              else problems.push(...xProblem(await axFrame(t, w.windowID), right, 4, catalog[role].name));
            }
            return verdictOf(problems, { expected: "Variant 1 active with 60 / 40; KokoBrain in zone 1 ±4; Claude in zone 2 by its memory, x ±4; Todoist sharing zone 2, x ±4", ok: "the first layout came back as built", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "And back to writing",
      driver: "hotkey",
      why: "Back to my writing layout.",
      async run(t) {
        const desk = await readDesk(t);
        await postKey(t, desk, "ctrl+alt+cmd+l", { side: "MB" });
        await live(t).koko.waitState((s) => wsNumber(s, NOTES).variants.find((v) => v.active)?.name === "writing", "writing active", 3_000);
        await settledFrames(t, wsNumber(await stateNow(t), NOTES).windows.map((w) => w.windowID), "electron");
      },
      checks: [
        {
          name: "day04.c12 writing-memory",
          expect: "writing comes back exactly: KokoBrain and Claude side by side in the big zone and Todoist in its taller corner, each in its place",
          async judge(t, ctx) {
            const expected = "writing active; KokoBrain and Claude ↔ in zone 1 and Todoist in zone 3, each at c10's frame ±4 (bug #12)";
            if (ctx.frames10 === undefined) return unsure({ expected, actual: ctx.d10?.skip ?? "no frames from c10", seenBy: "kh mouse drag" });
            const s = await stateNow(t);
            const problems: string[] = [];
            const active = wsNumber(s, NOTES).variants.find((v) => v.active)?.name;
            if (active !== "writing") problems.push(`the active variant is ${active ?? "none"}`);
            for (const [role, zone] of [["kokobrain", 1], ["claude", 1], ["todoist", 3]] as const) {
              const w = roleWindow(s, role);
              if (!inZone(s, w, NOTES, zone) || w === undefined) {
                problems.push(`${catalog[role].name} is ${placeOf(s, w)}, not in zone ${zone}`);
                continue;
              }
              const was = ctx.frames10.get(w.windowID);
              if (was !== undefined) problems.push(...frameProblem(await axFrame(t, w.windowID), was, 4, catalog[role].name));
            }
            return verdictOf(problems, { expected, ok: "each window back in its place", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "Todoist stops syncing: I quit it",
      driver: "app",
      why: "Todoist stopped syncing, so I restart it.",
      async run(t, ctx) {
        const { apps, koko, kh } = live(t);
        const ran = (await kh.appList()).some((a) => a.bundle === todoistBundle);
        // Owner decision 2: an owner Todoist is quit only when its unsaved-work check passes. A Todoist the suite
        // launched is quit, and the driver then answers that none runs.
        const out = await apps.ensureNotRunning("todoist");
        if (!("quit" in out) || (!out.quit && !ran)) {
          ctx.tdSkip = "check" in out || "skipped" in out ? `not run: Todoist is yours (owner decision 2); ${"check" in out ? out.check : out.skipped}` : "not run: Todoist was not running";
          t.note(ctx.tdSkip);
          return;
        }
        const gone = await koko.waitState((s) => roleWindow(s, "todoist") === undefined, "no Todoist window in koko state", 3_000);
        ctx.c13 = { problems: [...(gone.ok ? [] : ["a Todoist window is still in koko state 3 s after the quit"]), ...seatProblem(wsNumber(await stateNow(t), NOTES), 3, [todoistBundle])], facts: [] };
      },
      checks: [
        {
          name: "day04.c13 todoist-forgotten",
          expect: "within 3 s of the quit no Todoist window is left in koko, and writing's corner still seats Todoist",
          async judge(_t, ctx) {
            const expected = `no Todoist window in state within 3 s; writing's zone 3 seats [${todoistBundle}]`;
            if (ctx.tdSkip !== undefined) return info({ expected, actual: ctx.tdSkip, seenBy: "the unsaved-work check" });
            return verdictOf(ctx.c13?.problems ?? ["not run"], { expected, ok: "forgotten, the seat kept", seenBy });
          },
        },
      ],
    },
    {
      text: "…and open it again",
      driver: "app",
      why: "It should go back to its corner by itself.",
      async run(t, ctx) {
        if (ctx.tdSkip !== undefined) return;
        const { apps, kh, koko } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.reopen("todoist"));
        // The first frame the new window shows, read before koko tracks and seats it. No Todoist ran since the quit.
        const first = await waitFor(t, async () => (await kh.windows()).find((x) => x.bundle === todoistBundle && x.layer === 0 && x.onscreen), launchCapMs("todoist"), "a new Todoist window");
        if (first.ok) ctx.tdOpenedOn = displayAt(desk, rectOf(first.value.frame));
        await koko.waitState((s) => roleWindow(s, "todoist") !== undefined, "a new Todoist window in koko state", launchCapMs("todoist"));
      },
      checks: [
        {
          name: "day04.c14 todoist-seat-catches",
          expect: "with no gesture the new Todoist window goes back to writing's corner, at the frame it had after the drag",
          async judge(t, ctx) {
            const expected = "within the P12 cap, Todoist in Notes zone 3 at c10's Todoist frame ±4 (at Z(MB, Priority 3) when c10's drag was not exercised); from the AW (P10) also focusedDisplay MB";
            if (ctx.tdSkip !== undefined) return info({ expected, actual: ctx.tdSkip, seenBy: "the unsaved-work check" });
            const seated = await live(t).koko.waitState((s) => inZone(s, roleWindow(s, "todoist"), NOTES, 3), "Todoist in Notes zone 3", launchCapMs("todoist"));
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const td = roleWindow(s, "todoist");
            const problems: string[] = [];
            if (!seated.ok || td === undefined) problems.push(`Todoist is ${placeOf(s, td)}`);
            else {
              // With c10's drag not exercised the zones are still Priority, so the corner is Priority's zone 3.
              const want = ctx.d10?.drag === undefined ? Z(desk.MB.d, desk.inset, at(PRIORITY, 2)) : (ctx.todoist10 ?? Z(desk.MB.d, desk.inset, at(WRITING, 2)));
              problems.push(...frameProblem((await settledFrames(t, [td.windowID], "electron")).frames.get(td.windowID), want, 4, "Todoist"));
            }
            if (ctx.tdOpenedOn === "AW" && s.focusedDisplay !== desk.MB.key) problems.push(`focusedDisplay ${s.focusedDisplay}, not the MacBook`);
            const facts = [`Todoist first appeared on ${ctx.tdOpenedOn ?? "no display"}${ctx.tdOpenedOn === "AW" ? ": the daily-workflow-gaps Issue 18 path" : ": a seated newcomer"}`];
            return verdictOf(problems, { expected, ok: "caught by its seat", seenBy, tolerance: "±4 pt", facts });
          },
        },
      ],
    },
    {
      text: "Save it as a template for tomorrow",
      driver: "panel",
      why: "I want this layout again tomorrow.",
      async run(t, ctx) {
        const { desktop, kh, koko } = live(t);
        const desk = await readDesk(t);
        ctx.writingBefore15 = (await koko.templates()).some((x) => !x.builtIn && x.name.toLowerCase() === "writing");
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "MB" });
        await panelOpen(t, "⌃⌥⌘M");
        await desktop.press("Save as template…", "Build mode");
        if (!(await waitFor(t, () => kokoWindow(t, "Save as template"), 3_000, "the Save as template prompt")).ok) throw new Error('no "Save as template" prompt after Save as template…');
        ctx.typing15 = await typeInto(t, "Writing", "Save as template");
        const before = await revision(t);
        await kh.pressButton(await kokoPid(t), "Save as template", "Save");
        await waitFor(t, async () => ((await koko.templates()).some((x) => x.name === "Writing") ? true : undefined), 3_000, "Writing in koko templates");
        ctx.rev15 = { before, after: await revision(t) };
        // The panel's tiles, Writing after the built-ins and the seeded e2e templates, kept as a shot.
        ctx.shot15 = await shotOf(t, "day04-c15-panel", desk, "MB");
        await desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "day04.c15 template-saved",
          expect: "koko lists Writing as one of the owner's templates with the writing zones and zone 1 ↔, settings.json holds it, the revision did not move, and build mode is closed",
          async judge(t, ctx) {
            const expected = "koko templates lists Writing, not built in, zones Writing ±1e-6 (Priority, as CHECK, when c10's drag was not exercised), accordions [zone 1 horizontal]; settings.json's templates the same; the revision unchanged by the save; no Build mode window";
            // With c10's drag not exercised the zones in effect are still Priority: the rest is judged, the zones only as CHECK.
            const dragged = ctx.d10?.drag !== undefined;
            const zones = dragged ? WRITING : PRIORITY;
            const problems = [...(await templateProblems(t, "Writing", zones, { 1: "horizontal" })), ...settingsProblems(t, "Writing", zones)];
            if (ctx.rev15 === undefined) problems.push("not run");
            else if (ctx.rev15.before !== ctx.rev15.after) problems.push(`the revision moved from ${ctx.rev15.before} to ${ctx.rev15.after}`);
            if ((await kokoWindow(t, "Build mode")) !== undefined) problems.push("a Build mode window remains");
            const facts = [ctx.typing15, ctx.shot15 === undefined ? undefined : `the panel's tiles: shot ${ctx.shot15}`].filter((x): x is string => typeof x === "string");
            const v = verdictOf(problems, { expected, ok: "saved as Writing", seenBy: "koko templates, settings.json, koko ping and kh windows controls", tolerance: "±1e-6", facts });
            if (v.status !== "PASS") return v;
            if (ctx.writingBefore15 === true) return unsure({ ...v, actual: "a Writing template was there before the save, so Save stayed disabled" });
            if (!dragged) return unsure({ ...v, actual: `saved as Writing with Priority's zones; the 1/3 line was not dragged (c10): ${ctx.d10?.skip ?? "no drag"}` });
            return v;
          },
        },
      ],
    },
  ],
  never: [
    { name: "no-typing-into-apps", text: "no typing into KokoBrain, Claude or Todoist: text goes only to koko's prompts" },
    { name: "kokobrain-title-bar", text: "no mouse-down on KokoBrain's title bar" },
    { name: "owner-apps-kept", text: "no quit of an owner app that fails its unsaved-work check (owner decision 2)" },
  ],
  leaves: `the ${afterNotes.name} desk: ${afterCall.name} with Ai hidden, plus 6 "Notes" on the MacBook in its writing variant (KokoBrain and Claude ↔, Todoist in the corner) and the template Writing`,
});
