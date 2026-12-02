import { after, scenario, unsure, type T, type Verdict } from "../../src/dsl/scenario";
import { catalog, spec } from "../../src/drivers/app-catalog";
import type { KhTexts } from "../../src/drivers/kh-types";
import { isParked, rectText, type Fractions } from "../../src/oracles/frames";
import type { KokoState, Rect } from "../../src/oracles/state";
import { hudLine } from "../../src/oracles/ui";
import {
  announcedSince,
  announcedWithin,
  axFrame,
  bindRole,
  droppedFraction,
  edgeDrag,
  focusWindow,
  frameProblem,
  framesHeld,
  framesOn,
  FULL,
  HALVES,
  hudShows,
  hudWatch,
  inZone,
  kokoPid,
  live,
  midday,
  offPlan,
  placeOf,
  postKey,
  processedSince,
  readDesk,
  rectOf,
  revision,
  roleWindow,
  seatProblem,
  settledFrames,
  stateNow,
  titlesOf,
  V,
  verdictOf,
  waitMs,
  windowFrames,
  wsNumber,
  Z,
  zoneWidthProblem,
  type Desk,
  type EdgeDrag,
} from "../fixtures";

/** What a step found while it ran, for a check that is judged after the whole run. */
type Found = { problems: string[]; facts: string[] };
type Ctx = {
  zoneIds?: number[];
  seatsBefore?: string[][];
  claudeBefore?: Rect;
  d1?: EdgeDrag;
  hud1?: KhTexts | null;
  split1?: Fractions[];
  c4?: Found;
  mark5?: number;
  hud5?: KhTexts | null;
  d3?: EdgeDrag;
  c7a?: Found;
  d4?: EdgeDrag;
  c8a?: Found;
  d5?: EdgeDrag;
  d6?: EdgeDrag;
  d8?: EdgeDrag;
};

const seenBy = "koko state and kh windows frame";
const chromeBundle = catalog.chrome.bundleId;
const half = (i: 0 | 1): Fractions => HALVES[i] as Fractions;
const left = (f: number): Fractions => ({ x: 0, y: 0, w: f, h: 1 });
const right = (f: number): Fractions => ({ x: f, y: 0, w: 1 - f, h: 1 });
const fractionsOf = (s: KokoState, n: number): Fractions[] =>
  [...wsNumber(s, n).zones].sort((a, b) => a.number - b.number).map((z) => ({ x: z.x, y: z.y, w: z.width, h: z.height }));
const sameFractions = (a: Fractions[], b: Fractions[]): boolean =>
  a.length === b.length && a.every((z, i) => ["x", "y", "w", "h"].every((k) => Math.abs(z[k as keyof Fractions] - (b[i] as Fractions)[k as keyof Fractions]) < 1e-6));

/** The drag's settle: its last pointer line after mouse-up (R2 B15), then still frames of Ai's two windows. */
async function settle(t: T, d: EdgeDrag): Promise<void> {
  await live(t).events.waitFor(/^#\d+ pointer\b/, { after: d.mark, capMs: 3_000 });
  const s = await stateNow(t);
  const ids = ["claude", "chromeA"].flatMap((r) => roleWindow(s, r as "claude" | "chromeA")?.windowID ?? []);
  await settledFrames(t, ids, "electron");
}

/**
 * The Claude rule after a divider move to `f` (zones01.c3): when Claude does not fit (`round(f·V.w) < minW − 4`),
 * the MacBook announces `hudLine("Claude", kept, Z(MB, (0,0,f,1)))`, Claude keeps x `V.x` ±4 and width `minW` ±1 in
 * zone 1, and for 5 s no koko line has effects (a move loop), Claude holds within 1 pt and the revision stays.
 * Otherwise no HUD comes within 3 s.
 */
async function claudeFit(t: T, desk: Desk, f: number, mark: number, hud: KhTexts | null | undefined): Promise<Found> {
  const s = await stateNow(t);
  const v = V(desk.MB.d, desk.inset);
  const minW = spec("claude").minWidth;
  const problems: string[] = [];
  const facts: string[] = [];
  const claude = roleWindow(s, "claude");
  if (minW === null) return { problems, facts: ["probe fact missing: P09.claude minWidth"] };
  if (Math.round(f * v.width) >= minW - 4) {
    const screens = await announcedWithin(t, mark, 3_000);
    if (screens.length > 0) problems.push(`koko announced on ${screens.join(", ")} although Claude fits ${Math.round(f * v.width)} pt`);
    return { problems, facts };
  }
  if (claude === undefined) return { problems: ["no Claude window"], facts };
  if (!inZone(s, claude, desk.ai, 1)) problems.push(`Claude is ${placeOf(s, claude)}`);
  const kept = await axFrame(t, claude.windowID);
  if (Math.abs(kept.x - v.x) > 4) problems.push(`Claude x ${kept.x}, not ${v.x} ±4`);
  if (Math.abs(kept.width - minW) > 1) problems.push(`Claude width ${kept.width}, not its minimum ${minW} ±1`);
  // The HUD names the zone koko asked for, from its own width, which the dropped edge only matches ±0.003.
  const asked = wsNumber(s, desk.ai).zones.find((z) => z.number === 1)?.width ?? f;
  const line = hudLine(catalog.claude.name, kept, Z(desk.MB.d, desk.inset, left(asked)));
  const screens = announcedSince(t, mark);
  if (!screens.includes(desk.MB.d.name)) problems.push(`announce on ${screens.join(", ") || "no screen"}, not ${desk.MB.d.name}`);
  if (hud === null || hud === undefined) facts.push("HUD text not readable by AX; see the announce line");
  else if (!hudShows(hud, line)) problems.push(`the HUD did not read "${line}"`);
  // A loop: koko keeps moving Claude after the drop with nobody touching the desk.
  const rev = await revision(t);
  const quiet = live(t).events.mark();
  await waitMs(t, 5_000);
  const moved = processedSince(t, quiet, /^#\d+ /).filter((l) => l.event.type === "processed" && l.event.effects > 0);
  if (moved.length > 0) problems.push(`koko moved windows again within 5 s: ${moved.map((l) => l.message).join("; ")}`);
  problems.push(...frameProblem(await axFrame(t, claude.windowID), kept, 1, "Claude 5 s later"));
  const now = await revision(t);
  if (now !== rev) problems.push(`the revision moved from ${rev} to ${now}`);
  facts.push(`HUD expected: "${line}"`);
  return { problems, facts };
}

/** Ai's split is exactly `f` (a magnet or a clamp), Claude and Chrome-A at their zone frames. */
async function exactSplit(t: T, desk: Desk, f: number): Promise<string[]> {
  const s = await stateNow(t);
  const problems = zoneWidthProblem(wsNumber(s, desk.ai), 1, f);
  const claude = roleWindow(s, "claude");
  const chromeA = roleWindow(s, "chromeA", await titlesOf(t));
  if (chromeA !== undefined) problems.push(...frameProblem(await axFrame(t, chromeA.windowID), Z(desk.MB.d, desk.inset, right(f)), 2, "Chrome-A"));
  // Claude cannot be narrower than its minimum: only its zone's frame when it fits.
  const minW = spec("claude").minWidth ?? 0;
  const zone = Z(desk.MB.d, desk.inset, left(f));
  if (claude !== undefined && zone.width >= minW - 4) problems.push(...frameProblem(await axFrame(t, claude.windowID), zone, 4, "Claude"));
  return problems;
}

/** A divider drop on Chrome-A's left edge, settled. */
async function dropAt(t: T, frac: number): Promise<EdgeDrag> {
  const desk = await readDesk(t);
  const d = await edgeDrag(t, desk, "MB", (await bindRole(t, "chromeA")).windowID, "left", frac);
  if (d.drag !== undefined) await settle(t, d);
  return d;
}

/** Why steps 6-9 cannot judge: step 5's drag back to half was refused, so Ai's split is still where its first drop left it. */
function splitNotRestored(ctx: Ctx, expected: string): Verdict | undefined {
  if (ctx.d5 === undefined || ctx.d5.drag !== undefined) return undefined;
  return unsure({ expected, actual: `step 5's drag back to half was refused (${ctx.d5.skip ?? "no drag"}), so the split was not put back to half`, seenBy: "kh mouse drag" });
}

/** zones01.c9 and c11: Chrome-A free at its dropped frame ±1 and still there 1 s later, the split exactly 0.5, Claude ±1, the seat kept. */
async function floats(t: T, ctx: Ctx, d: EdgeDrag | undefined, what: string): Promise<Verdict> {
  const expected = `Chrome-A free at the dropped frame ±1 and 1 s later; Ai's zones exactly 0.5; Claude ±1; Ai zone 2 still seats [${chromeBundle}]`;
  if (d?.drag?.droppedFrame === null || d?.drag === undefined) return unsure({ expected, actual: d?.skip ?? "the drag reported no dropped frame", seenBy: "kh mouse drag" });
  const dropped = rectOf(d.drag.droppedFrame);
  const s = await stateNow(t);
  const chromeA = roleWindow(s, "chromeA", await titlesOf(t));
  const problems: string[] = [];
  if (chromeA === undefined || chromeA.placement !== "free") problems.push(`Chrome-A is ${placeOf(s, chromeA)}`);
  if (chromeA !== undefined) {
    problems.push(...frameProblem(await axFrame(t, chromeA.windowID), dropped, 1, "Chrome-A"));
    await waitMs(t, 1_000);
    problems.push(...frameProblem(await axFrame(t, chromeA.windowID), dropped, 1, "Chrome-A 1 s later"));
  }
  const desk = await readDesk(t, s);
  const ai = wsNumber(s, desk.ai);
  problems.push(...zoneWidthProblem(ai, 1, 0.5), ...seatProblem(ai, 2, [chromeBundle]));
  const claude = roleWindow(s, "claude");
  if (claude !== undefined && ctx.claudeBefore !== undefined) problems.push(...frameProblem(await axFrame(t, claude.windowID), ctx.claudeBefore, 1, "Claude"));
  return verdictOf(problems, { expected, ok: `${what}: Chrome-A floats, the seat stays`, seenBy, tolerance: "±1 pt" });
}

export default scenario<Ctx>({
  id: "zones-01",
  title: "Fiddling with the split: give Chrome 60 %, overshoot to the edge, resize from the outer edge, ⇧-resize",
  story:
    "On the laptop's Ai workspace the owner drags the line between Claude and Chrome: 60 % for the docs, a glance at Web and back, about half, a third, almost to the screen edge, then narrows Chrome from its outer edge and with ⇧, and snaps it back each time. The desk ends as it started.",
  catches:
    "A divider that does not land where the edge was dropped, Claude moving before mouse-up, a split lost after a switch, a magnet that misses half or a third, a clamp below a tenth, a HUD that loops when Claude does not fit, an outer-edge or ⇧ resize that moves the divider or drops the seat, and a zone key that does not snap back.",
  tags: ["full"],
  start: after("day-02", midday),
  // Claude when it is the owner's: it sits in Ai's left half and moves with the divider.
  mayMove: [catalog.claude.bundleId],
  context: () => ({}),
  steps: [
    {
      text: "Give Chrome 60 %",
      driver: "drag",
      why: "The docs page is cramped at half width.",
      async run(t, ctx) {
        const { kh } = live(t);
        const desk = await readDesk(t);
        const ai = wsNumber(desk.state, desk.ai);
        const zones = [...ai.zones].sort((a, b) => a.number - b.number);
        ctx.zoneIds = zones.map((z) => z.id);
        ctx.seatsBefore = zones.map((z) => [...z.apps]);
        ctx.claudeBefore = await axFrame(t, (await bindRole(t, "claude")).windowID);
        const v = V(desk.MB.d, desk.inset);
        // Before a gesture that can raise a HUD the pointer goes to the display under test (Issue 08, HUD rule).
        await kh.movePointer({ x: v.x + v.width / 2, y: v.y + v.height / 2 });
        const hud = await hudWatch(t, 6_000);
        ctx.d1 = await edgeDrag(t, desk, "MB", (await bindRole(t, "chromeA")).windowID, "left", 0.4, { watchPid: await kokoPid(t) });
        ctx.hud1 = await hud();
        if (ctx.d1.drag !== undefined) {
          await settle(t, ctx.d1);
          ctx.split1 = fractionsOf(await stateNow(t), desk.ai);
        }
      },
      checks: [
        {
          name: "zones01.c1 nothing-moves-mid-drag",
          expect: "while Chrome's edge is dragged, Claude does not move until the mouse is let go",
          async judge(t, ctx) {
            const expected = "Claude's frame in the drag timeline equals its frame before the drag ±1 until mouse-up";
            if (ctx.d1?.drag === undefined) return unsure({ expected, actual: ctx.d1?.skip ?? "no drag", seenBy: "kh mouse drag" });
            const claude = roleWindow(await stateNow(t), "claude");
            const near = ctx.d1.drag.timeline.flatMap((x) => x.near ?? []).filter((n) => n.id === claude?.windowID);
            const moved = near.filter((n) => ctx.claudeBefore === undefined || frameProblem(rectOf(n.frame), ctx.claudeBefore, 1, "").length > 0);
            const problems = moved.length === 0 ? [] : [`Claude moved before mouse-up, to ${rectText(rectOf((moved[0] as { frame: { x: number; y: number; w: number; h: number } }).frame))}`];
            const facts = near.length === 0 ? ["Claude was not near the press, so the timeline holds no frame of it"] : [];
            return verdictOf(problems, { expected, ok: "Claude held still", seenBy: "kh mouse drag (its timeline)", tolerance: "±1 pt", facts });
          },
        },
        {
          name: "zones01.c2 split-040",
          expect: "the line lands where Chrome's edge was dropped, Chrome fills the rest, and the zones and seats stay the same",
          async judge(t, ctx) {
            const expected = "zone 1 width f ±0.003 (f from the dropped edge); zone ids unchanged; Chrome-A at Z(MB, (f, 0, 1−f, 1)) ±2; seats unchanged";
            const desk = await readDesk(t);
            const f = droppedFraction(desk, "MB", ctx.d1);
            if (f === null) return unsure({ expected, actual: ctx.d1?.skip ?? "the drag reported no dropped frame", seenBy: "kh mouse drag" });
            const s = desk.state;
            const ai = wsNumber(s, desk.ai);
            const zones = [...ai.zones].sort((a, b) => a.number - b.number);
            const problems: string[] = [];
            const z1 = zones[0];
            if (z1 === undefined || Math.abs(z1.width - f) > 0.003) problems.push(`zone 1 width ${z1?.width}, the drop ${f.toFixed(4)}`);
            if (!Bun.deepEquals(zones.map((z) => z.id), ctx.zoneIds)) problems.push(`zone ids ${zones.map((z) => z.id).join(", ")}, were ${ctx.zoneIds?.join(", ")}`);
            if (!Bun.deepEquals(zones.map((z) => z.apps), ctx.seatsBefore)) problems.push("the seats changed");
            const chromeA = roleWindow(s, "chromeA", await titlesOf(t));
            if (chromeA !== undefined) problems.push(...frameProblem(await axFrame(t, chromeA.windowID), Z(desk.MB.d, desk.inset, right(f)), 2, "Chrome-A"));
            const v = verdictOf(problems, { expected, ok: `the line at ${f.toFixed(4)}`, seenBy: "kh mouse drag, koko state and kh windows frame", tolerance: "±0.003 of the dropped edge" });
            return offPlan(v, f, 0.4);
          },
        },
        {
          name: "zones01.c3 claude-does-not-fit",
          expect: "when Claude cannot be that narrow, the laptop's HUD says so once, Claude keeps its minimum width in its zone, and nothing loops",
          async judge(t, ctx) {
            const desk = await readDesk(t);
            const f = droppedFraction(desk, "MB", ctx.d1);
            const expected = "HUD on the MacBook with hudLine(Claude, kept, Z(MB, (0, 0, f, 1))) when round(f·V.w) < minW(claude) − 4, Claude at V.x ±4 and minW ±1, no further effects for 5 s; else no HUD within 3 s";
            if (f === null) return unsure({ expected, actual: ctx.d1?.skip ?? "no drop", seenBy: "kh mouse drag" });
            const r = await claudeFit(t, desk, f, ctx.d1?.mark ?? 0, ctx.hud1);
            return verdictOf(r.problems, { expected, ok: "reported as built, no loop", seenBy: "koko's events log, kh windows texts and kh windows frame", facts: r.facts });
          },
        },
      ],
    },
    {
      text: "A glance at the docs on the laptop, and back",
      driver: "cli",
      why: "I check the docs page on the laptop for a moment, by koko switch, since ⌃⌥⌘4 opens Web where it was last; my 60/40 must still be there.",
      async run(t, ctx) {
        const { koko, events } = live(t);
        const desk = await readDesk(t);
        await focusWindow(t, desk, (await bindRole(t, "chromeA")).windowID, "MB");
        const awBefore = framesOn(desk, await windowFrames(t), "AW");
        const aiIds = wsNumber(desk.state, desk.ai).windows.map((w) => w.windowID);
        // ⌃⌥⌘4 would show hidden Web on its own display, where Chrome-B was last parked (ADR-0017); naming the display puts it on the MacBook.
        const sw = await koko.switchTo(4, desk.MB.key);
        if (!sw.reply.ok) throw new Error(`koko switch 4 --display ${desk.MB.key} answered ${sw.reply.error?.code}: ${sw.reply.error?.message}`);
        const web = wsNumber(desk.state, 4).id;
        const shown = await koko.waitState((s) => s.displays.find((d) => d.id === desk.MB.key)?.activeWorkspace === web, "Web shown on the MacBook", 3_000);
        const problems: string[] = [];
        if (!shown.ok) problems.push("the MacBook does not show Web 3 s after koko switch 4 --display MB");
        const s = await stateNow(t);
        const chromeB = roleWindow(s, "chromeB", await titlesOf(t));
        if (chromeB === undefined) problems.push("no Chrome-B window");
        else {
          const settled = await settledFrames(t, [chromeB.windowID], "native");
          problems.push(...frameProblem(settled.frames.get(chromeB.windowID), Z(desk.MB.d, desk.inset, FULL[0] as Fractions), 2, "Chrome-B"));
        }
        const macs = desk.displays.map((d) => ({ uuid: d.uuid ?? "", cgId: d.cgId ?? 0, main: d.main, name: d.name, frame: rectOf(d.frame), visible: rectOf(d.visible) }));
        for (const id of aiIds) {
          const f = await axFrame(t, id);
          if (!isParked(f, macs)) problems.push(`Ai's window ${id} is visible at ${rectText(f)}`);
        }
        problems.push(...framesHeld(awBefore, framesOn(desk, await windowFrames(t), "AW"), 1));
        ctx.c4 = { problems, facts: [] };

        ctx.mark5 = events.mark();
        const hud = await hudWatch(t, 6_000);
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "MB" });
        const ai = wsNumber(desk.state, desk.ai).id;
        await koko.waitState((x) => x.displays.find((d) => d.id === desk.MB.key)?.activeWorkspace === ai, "Ai shown on the MacBook again", 3_000);
        ctx.hud5 = await hud();
      },
      checks: [
        {
          name: "zones01.c4 docs-on-laptop",
          expect: "after koko switch 4 --display MB the laptop shows Web with Chrome-B full, Ai's windows are parked, and the big screen still shows Dev",
          async judge(_t, ctx) {
            return verdictOf(ctx.c4?.problems ?? ["not run"], { expected: "MB shows Web, Chrome-B at Z(MB, Full) ±2; Ai's windows parked; AW frames ±1", ok: "Web on the laptop", seenBy, tolerance: "±2 pt" });
          },
        },
        {
          name: "zones01.c5 split-survives",
          expect: "after ⌃⌥⌘B the 60/40 split is exactly as it was, Claude's HUD comes again when it does not fit, and Dev and the Focus variant are untouched",
          async judge(t, ctx) {
            const expected = "Ai's fractions equal c2's exactly; Chrome-A ±2; the Claude HUD as in c3; Dev zone 1 width 0.5; Focus still Full";
            if (ctx.split1 === undefined) return unsure({ expected, actual: ctx.d1?.skip ?? "no split from step 1", seenBy: "kh mouse drag" });
            const desk = await readDesk(t);
            const s = desk.state;
            const problems: string[] = [];
            const now = fractionsOf(s, desk.ai);
            if (!sameFractions(now, ctx.split1)) problems.push(`Ai's zones are ${now.map((z) => `${z.x}+${z.w}`).join(", ")}, not ${ctx.split1.map((z) => `${z.x}+${z.w}`).join(", ")}`);
            const f = ctx.split1[0]?.w ?? 0.5;
            const chromeA = roleWindow(s, "chromeA", await titlesOf(t));
            if (chromeA !== undefined) problems.push(...frameProblem(await axFrame(t, chromeA.windowID), Z(desk.MB.d, desk.inset, right(f)), 2, "Chrome-A"));
            problems.push(...zoneWidthProblem(wsNumber(s, 3), 1, 0.5));
            const focus = wsNumber(s, desk.ai).variants.find((v) => v.name === "Focus");
            const full = FULL[0] as Fractions;
            if (focus?.zones.length !== 1 || !sameFractions(focus.zones.map((z) => ({ x: z.x, y: z.y, w: z.width, h: z.height })), [full])) problems.push("the Focus variant is not Full");
            // Every restore reports a window that does not fit, so the switch back reports Claude again.
            const r = await claudeFit(t, desk, f, ctx.mark5 ?? 0, ctx.hud5);
            problems.push(...r.problems);
            return verdictOf(problems, { expected, ok: "the split came back exactly", seenBy, tolerance: "exact fractions; ±2 pt", facts: r.facts });
          },
        },
      ],
    },
    {
      text: "About half",
      driver: "drag",
      why: "Back to about half; the magnet makes it exact.",
      async run(t, ctx) {
        ctx.d3 = await dropAt(t, 0.49);
      },
      checks: [
        {
          name: "zones01.c6 magnet-half",
          expect: "the line snaps to exactly half, both windows are back at midday's frames, and no HUD comes",
          kind: "unchanged",
          handledBy: /^#\d+ pointer\b/,
          async judge(t, ctx) {
            const expected = "zone 1 width exactly 0.5; Claude at Z(MB, Halves 1) ±4, Chrome-A at Z(MB, Halves 2) ±2; no announce within 3 s";
            if (ctx.d3?.drag === undefined) return unsure({ expected, actual: ctx.d3?.skip ?? "no drag", seenBy: "kh mouse drag" });
            const desk = await readDesk(t);
            const problems = await exactSplit(t, desk, 0.5);
            const screens = await announcedWithin(t, ctx.d3.mark, 3_000);
            if (screens.length > 0) problems.push(`koko announced on ${screens.join(", ")}`);
            return verdictOf(problems, { expected, ok: "exactly half", seenBy, tolerance: "|Δ| < 1e-6 for the magnet" });
          },
        },
      ],
    },
    {
      text: "A third for Claude, then back",
      driver: "drag",
      why: "I try a narrow Claude, then undo it.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const v = V(desk.MB.d, desk.inset);
        await live(t).kh.movePointer({ x: v.x + v.width / 2, y: v.y + v.height / 2 });
        const hud = await hudWatch(t, 6_000);
        const first = await dropAt(t, 0.345);
        const texts = await hud();
        if (first.drag === undefined) ctx.c7a = { problems: [first.skip ?? "no drag"], facts: [] };
        else {
          const r = await claudeFit(t, desk, 1 / 3, first.mark, texts);
          ctx.c7a = { problems: [...zoneWidthProblem(wsNumber(await stateNow(t), desk.ai), 1, 1 / 3), ...r.problems], facts: r.facts };
        }
        ctx.d4 = await dropAt(t, 0.49);
      },
      checks: [
        {
          name: "zones01.c7 third-then-half",
          expect: "the first drop snaps to exactly a third with Claude's HUD, the second back to exactly half",
          async judge(t, ctx) {
            const expected = "after the first drop zone 1 exactly 1/3 with a Claude HUD at round(V.w/3); after the second exactly 0.5";
            if (ctx.d4?.drag === undefined || ctx.c7a?.problems[0]?.startsWith("drag not exercised")) {
              return unsure({ expected, actual: ctx.c7a?.problems[0] ?? ctx.d4?.skip ?? "no drag", seenBy: "kh mouse drag" });
            }
            const problems = [...(ctx.c7a?.problems ?? []), ...(await exactSplit(t, await readDesk(t), 0.5))];
            return verdictOf(problems, { expected, ok: "a third, then half", seenBy: "koko state, kh windows texts and koko's events log", tolerance: "|Δ| < 1e-6 for the magnet", facts: ctx.c7a?.facts });
          },
        },
      ],
    },
    {
      text: "Overshoot to the screen edge, then back",
      driver: "drag",
      why: "I overshoot the divider almost to the edge.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const v = V(desk.MB.d, desk.inset);
        await live(t).kh.movePointer({ x: v.x + v.width / 2, y: v.y + v.height / 2 });
        const hud = await hudWatch(t, 6_000);
        const first = await dropAt(t, 0.03);
        const texts = await hud();
        if (first.drag === undefined) ctx.c8a = { problems: [first.skip ?? "no drag"], facts: [] };
        else {
          const s = await stateNow(t);
          const problems = [...zoneWidthProblem(wsNumber(s, desk.ai), 1, 0.1), ...zoneWidthProblem(wsNumber(s, desk.ai), 2, 0.9)];
          const chromeA = roleWindow(s, "chromeA", await titlesOf(t));
          if (chromeA !== undefined) problems.push(...frameProblem(await axFrame(t, chromeA.windowID), Z(desk.MB.d, desk.inset, right(0.1)), 2, "Chrome-A"));
          const r = await claudeFit(t, desk, 0.1, first.mark, texts);
          ctx.c8a = { problems: [...problems, ...r.problems], facts: r.facts };
        }
        ctx.d5 = await dropAt(t, 0.49);
      },
      checks: [
        {
          name: "zones01.c8 clamped-to-a-tenth",
          expect: "the overshoot stops at exactly a tenth, Chrome fills the rest, Claude's HUD says it does not fit with no loop, and the second drop is exactly half",
          async judge(t, ctx) {
            const expected = "after the first drop zone 1 exactly 0.1 and zone 2 0.9, Chrome-A ±2, the Claude HUD at round(0.1·V.w) with no loop; after the second exactly 0.5";
            if (ctx.d5?.drag === undefined || ctx.c8a?.problems[0]?.startsWith("drag not exercised")) {
              return unsure({ expected, actual: ctx.c8a?.problems[0] ?? ctx.d5?.skip ?? "no drag", seenBy: "kh mouse drag" });
            }
            const problems = [...(ctx.c8a?.problems ?? []), ...(await exactSplit(t, await readDesk(t), 0.5))];
            return verdictOf(problems, { expected, ok: "clamped, then half", seenBy: "koko state, kh windows texts and koko's events log", tolerance: "|Δ| < 1e-6 for the clamp", facts: ctx.c8a?.facts });
          },
        },
      ],
    },
    {
      text: "Narrow Chrome from its outer edge",
      driver: "drag",
      why: "I grab Chrome by its right edge to make it narrower; that should just float it.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.claudeBefore = await axFrame(t, (await bindRole(t, "claude")).windowID);
        // Its right edge lies on the screen border: an outer edge, with no divider behind it.
        ctx.d6 = await edgeDrag(t, desk, "MB", (await bindRole(t, "chromeA")).windowID, "right", 0.85);
        if (ctx.d6.drag !== undefined) await live(t).events.waitFor(/^#\d+ pointer\b/, { after: ctx.d6.mark, capMs: 3_000 });
      },
      checks: [
        {
          name: "zones01.c9 outer-edge-floats",
          expect: "Chrome becomes free where it was dropped and stays there, the split and Claude do not move, and Ai's right half still seats Chrome",
          asBuilt: "docs/spec/zone-resize.md#Resizing by an outer edge makes the window free",
          async judge(t, ctx) {
            // Outside build mode a placement only places (build-mode spec, "Seats"): a new Chrome window still lands in zone 2.
            return splitNotRestored(ctx, "Chrome-A free at the dropped frame ±1 and 1 s later; Ai's zones exactly 0.5; Claude ±1; Ai zone 2 still seats Chrome") ?? (await floats(t, ctx, ctx.d6, "an outer-edge resize"));
          },
        },
      ],
    },
    {
      text: "Snap it back",
      driver: "hotkey",
      why: "The keyboard puts it back in its half.",
      async run(t) {
        await snapBack(t);
      },
      checks: [
        {
          name: "zones01.c10 snapped-back",
          expect: "Chrome is back in Ai's right half, which still seats it",
          async judge(t, ctx) {
            return splitNotRestored(ctx, "Chrome-A in Ai zone 2 at Z(MB, Halves 2) ±2; zone 2 seats Chrome") ?? (await halfAgain(t));
          },
        },
      ],
    },
    {
      text: "⇧-resize without touching the layout",
      driver: "drag",
      why: "With ⇧ I resize Chrome alone and leave the split as it is.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.claudeBefore = await axFrame(t, (await bindRole(t, "claude")).windowID);
        // macOS keeps the aspect ratio during a ⇧ resize, so a full-height window can only shrink (X1; zone-resize spec).
        ctx.d8 = await edgeDrag(t, desk, "MB", (await bindRole(t, "chromeA")).windowID, "left", 0.58, { shift: "hold" });
        if (ctx.d8.drag !== undefined) await live(t).events.waitFor(/^#\d+ pointer\b/, { after: ctx.d8.mark, capMs: 3_000 });
      },
      checks: [
        {
          name: "zones01.c11 shift-resize-floats",
          expect: "with ⇧ Chrome becomes free at the size it was dropped at and is not put back, the split stays half, and the seat stays",
          kind: "unchanged",
          handledBy: /^#\d+ pointer\b/,
          async judge(t, ctx) {
            return splitNotRestored(ctx, "Chrome-A free at the dropped frame ±1 and 1 s later; Ai's zones exactly 0.5; Claude ±1; Ai zone 2 still seats Chrome") ?? (await floats(t, ctx, ctx.d8, "a ⇧ resize"));
          },
        },
      ],
    },
    {
      text: "Snap it back again",
      driver: "hotkey",
      why: "The keyboard puts it back in its half.",
      async run(t) {
        await snapBack(t);
      },
      checks: [
        {
          name: "zones01.c12 back-to-midday",
          expect: "the desk is midday again: Chrome in Ai's right half with its seat, the split exactly half",
          async judge(t, ctx) {
            return splitNotRestored(ctx, "the desk is midday again: Chrome in Ai's right half with its seat, the split exactly half") ?? (await midday.holds(t));
          },
        },
      ],
    },
  ],
  never: [
    { name: "no-claude-clicks", text: "no mouse-down inside Claude" },
    { name: "shift-released", text: "⇧ is never left down after a step: kh releases it on exit" },
    { name: "only-ai", text: "nothing outside Ai moves, but for step 2's glance at Web on the laptop, shown there by koko switch" },
  ],
  leaves: `the ${midday.name} desk again: Ai on the MacBook at exactly 50/50 with its seats, Dev on the AW, Web hidden`,
});

/** Chrome-A focused on the MacBook, then ⌃⌥⌘F2. */
async function snapBack(t: T): Promise<void> {
  const desk = await readDesk(t);
  const cg = (await bindRole(t, "chromeA")).windowID;
  await focusWindow(t, desk, cg, "MB");
  await postKey(t, desk, "ctrl+alt+cmd+f2", { side: "MB", window: cg });
}

/** zones01.c10: Chrome-A at Z(MB, Halves 2) ±2 in zone 2, which still seats Chrome. */
async function halfAgain(t: T): Promise<Verdict> {
  const { ai } = await readDesk(t);
  await live(t).koko.waitState((s) => inZone(s, roleWindow(s, "chromeA", new Map()), ai, 2), "Chrome-A in Ai zone 2", 3_000);
  const desk = await readDesk(t);
  const s = desk.state;
  const chromeA = roleWindow(s, "chromeA", await titlesOf(t));
  const problems: string[] = [];
  if (!inZone(s, chromeA, desk.ai, 2)) problems.push(`Chrome-A is ${placeOf(s, chromeA)}`);
  else if (chromeA !== undefined) problems.push(...frameProblem(await axFrame(t, chromeA.windowID), Z(desk.MB.d, desk.inset, half(1)), 2, "Chrome-A"));
  problems.push(...seatProblem(wsNumber(s, desk.ai), 2, [chromeBundle]));
  return verdictOf(problems, { expected: `Chrome-A in Ai zone 2 at Z(MB, Halves 2) ±2; zone 2 seats [${chromeBundle}]`, ok: "back in its half", seenBy, tolerance: "±2 pt" });
}
