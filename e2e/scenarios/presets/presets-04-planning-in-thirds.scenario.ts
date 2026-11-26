import { after, fail, scenario, unsure, type T, type Verdict } from "../../src/dsl/scenario";
import { catalog, spec, type AppKey } from "../../src/drivers/app-catalog";
import type { OwnedWindow } from "../../src/drivers/registry";
import type { Fractions } from "../../src/oracles/frames";
import type { KokoState, KWindow, KWorkspace, Rect } from "../../src/oracles/state";
import {
  cli,
  framesHeld,
  framesOn,
  FULL,
  frameProblem,
  inZone,
  kokoWindow,
  live,
  morning,
  openInto,
  placeOf,
  postKey,
  readDesk,
  seatProblem,
  settledFrames,
  shownAt,
  stateNow,
  THIRDS,
  verdictOf,
  waitFor,
  windowFrames,
  wsNumber,
  Z,
  type Desk,
} from "../fixtures";

type Role = "chromeP" | "finderP" | "finderQ";
type Ctx = {
  /** The AW's workspace and its windows' frames before step 1, which step 7 gives back. */
  before?: { number: number; frames: Map<number, Rect> };
  plan?: number;
  owned?: Partial<Record<Role, OwnedWindow>>;
  /** koko's keys, in the order the setup sent the windows to Plan. */
  keys?: Partial<Record<Role, number>>;
  facts?: string[];
  spread4?: Map<number, Rect>;
  /** c5, judged right after the first press. */
  c5?: Verdict;
};

const seenBy = "koko state and kh windows frame";
const c5Expected = "after the first ⌃⌥⌘L: Variant 1 active, Chrome-P, Finder-P and Finder-Q in its one zone at V(AW) ±2";
const chromeBundle = catalog.chrome.bundleId;
const finderBundle = catalog.finder.bundleId;
const appOf: Record<Role, AppKey> = { chromeP: "chrome", finderP: "finder", finderQ: "finder" };
const nameOf: Record<Role, string> = { chromeP: "Chrome-P", finderP: "Finder-P", finderQ: "Finder-Q" };
const third = (i: number): Fractions => THIRDS[i] as Fractions;
const byNumber = <Z extends { number: number }>(zs: Z[]): Z[] => [...zs].sort((a, b) => a.number - b.number);
const sameFractions = (zones: { x: number; y: number; width: number; height: number }[], want: Fractions[]): boolean =>
  zones.length === want.length && zones.every((z, i) => Math.abs(z.x - (want[i] as Fractions).x) < 1e-6 && Math.abs(z.y - (want[i] as Fractions).y) < 1e-6 && Math.abs(z.width - (want[i] as Fractions).w) < 1e-6 && Math.abs(z.height - (want[i] as Fractions).h) < 1e-6);
const zonesText = (zs: { x: number; y: number; width: number; height: number }[]): string => zs.map((z) => `(${+z.x.toFixed(4)}, ${+z.y.toFixed(4)}, ${+z.width.toFixed(4)}, ${+z.height.toFixed(4)})`).join(" ");
const zonesProblem = (w: KWorkspace, want: Fractions[]): string[] => (sameFractions(byNumber(w.zones), want) ? [] : [`Plan's zones are ${zonesText(byNumber(w.zones))}`]);

const planOf = (s: KokoState, ctx: Ctx): KWorkspace => wsNumber(s, ctx.plan ?? 0);
const windowOf = (s: KokoState, ctx: Ctx, role: Role): KWindow | undefined => s.workspaces.flatMap((w) => w.windows).find((w) => w.key === ctx.keys?.[role]);

/**
 * The window of `role` at `zone`, ±2 (Chrome and Finder are native). One whose probed minimum width is more than the
 * zone's keeps the zone's x, y and height at that width, and the check becomes CHECK "minimum from probe".
 */
async function placedProblems(t: T, ctx: Ctx, role: Role, zone: Rect, frames: Map<number, Rect>): Promise<{ problems: string[]; minimum?: string; missing?: string }> {
  const s = await stateNow(t);
  const w = windowOf(s, ctx, role);
  if (w === undefined) return { problems: [`${nameOf[role]} is not in koko state`] };
  const got = frames.get(w.windowID);
  const minW = spec(appOf[role]).minWidth;
  // Chrome's minimum decides the third's width; without the probe it would be judged at the plain zone.
  const missing = appOf[role] === "chrome" && minW === null ? "probe fact missing: P09.chrome" : undefined;
  if (minW !== null && minW > zone.width) {
    return { problems: frameProblem(got, { ...zone, width: minW }, 2, nameOf[role]), minimum: `minimum from probe: ${nameOf[role]} ${minW} pt in a ${Math.round(zone.width)} pt zone (P09)` };
  }
  return { problems: frameProblem(got, zone, 2, nameOf[role]), missing };
}

/** Each role in its zone of Plan at `layout`'s rect on the AW; one CHECK when an app's minimum decides. */
async function layoutVerdict(t: T, ctx: Ctx, places: [Role, number][], layout: Fractions[], v: { expected: string; ok: string; more?: string[] }): Promise<Verdict> {
  const s = await stateNow(t);
  const desk = await readDesk(t, s);
  const ids = places.flatMap(([r]) => windowOf(s, ctx, r)?.windowID ?? []);
  const { frames } = await settledFrames(t, ids, "native");
  const problems = [...(v.more ?? [])];
  const minimums: string[] = [];
  const missing: string[] = [];
  for (const [role, zone] of places) {
    const w = windowOf(s, ctx, role);
    if (!inZone(s, w, ctx.plan ?? 0, zone)) {
      problems.push(`${nameOf[role]} is ${placeOf(s, w)}, not in Plan zone ${zone}`);
      continue;
    }
    const r = await placedProblems(t, ctx, role, Z(desk.AW.d, desk.inset, layout[zone - 1] as Fractions), frames);
    problems.push(...r.problems);
    if (r.minimum !== undefined) minimums.push(r.minimum);
    if (r.missing !== undefined && !missing.includes(r.missing)) missing.push(r.missing);
  }
  const verdict = verdictOf(problems, { expected: v.expected, ok: v.ok, seenBy, tolerance: "±2 pt", facts: ctx.facts });
  const unproven = [...missing, ...minimums];
  return verdict.status === "PASS" && unproven.length > 0 ? unsure({ ...verdict, actual: unproven.join("; ") }) : verdict;
}

/** ⌃⌥⌘M on the AW, the tile `name`, then Done, once Plan has that many zones. */
async function chooseTile(t: T, ctx: Ctx, name: string, zones: number): Promise<void> {
  const { desktop, koko } = live(t);
  const desk = await readDesk(t);
  await postKey(t, desk, "ctrl+alt+cmd+m", { side: "AW" });
  if (!(await waitFor(t, () => kokoWindow(t, "Build mode"), 3_000, "the build panel")).ok) throw new Error("no Build mode window after ⌃⌥⌘M");
  await desktop.press(name, "Build mode");
  await koko.waitState((s) => planOf(s, ctx).zones.length === zones, `Plan at ${zones} zones`, 3_000);
  await desktop.press("Done", "Build mode");
}

/** ⌃⌥⌘L on the AW, then still frames, once `variant` is active. */
async function cycle(t: T, ctx: Ctx, variant: string): Promise<Map<number, Rect>> {
  const desk = await readDesk(t);
  await postKey(t, desk, "ctrl+alt+cmd+l", { side: "AW" });
  await live(t).koko.waitState((s) => planOf(s, ctx).variants.find((v) => v.active)?.name === variant, `Plan's ${variant} active`, 3_000);
  const s = await stateNow(t);
  return (await settledFrames(t, planOf(s, ctx).windows.map((w) => w.windowID), "native")).frames;
}

/** koko ready, the AW showing a workspace, a number from 1 to 9 free: any running desk will do. */
async function anyDesk(t: T): Promise<Verdict> {
  const expected = "koko ready; the AW shows a workspace; a workspace number from 1 to 9 is free";
  let desk: Desk;
  try {
    desk = await readDesk(t);
  } catch (e) {
    return fail({ expected, actual: `could not read the desk: ${e instanceof Error ? e.message : String(e)}`, seenBy: "koko state and kh displays" });
  }
  const problems: string[] = [];
  if (!(await live(t).koko.ping()).ready) problems.push("koko is not ready");
  if (shownAt(desk.state, desk, "AW") === undefined) problems.push("the AW shows no workspace");
  const used = new Set(desk.state.workspaces.map((w) => w.number));
  if ([1, 2, 3, 4, 5, 6, 7, 8, 9].every((n) => used.has(n))) problems.push("no workspace number from 1 to 9 is free");
  return verdictOf(problems, { expected, ok: "a running desk", seenBy: "koko ping and koko state" });
}

export default scenario<Ctx>({
  id: "presets-04",
  title: "Planning in thirds: Halves → Thirds remap; a variant made before any window spreads them",
  story:
    "The owner makes a Plan workspace on the big screen with a spare variant, spread, set to Thirds before any window is there, and puts a Chrome page and a Finder window side by side. Choosing Thirds moves the right half to the third column; a task list goes in the middle; Full stacks all three; ⌃⌥⌘L to spread lays them out oldest first, and the two variants flip back and forth by memory. Plan goes away again.",
  catches:
    "A template change that maps a window or a seat by the wrong overlap (the right half must go to the third third), a new zone that is not empty, Full not holding every window, a variant with no memory and no seat that does not spread windows oldest first, two windows sharing a zone while one is empty, a spread that records a seat, and a variant memory that loses a window's place.",
  tags: ["presets", "full", "corners"],
  start: after("displays-01", { holds: anyDesk, build: (t) => morning.build(t) }),
  mayMove: [],
  context: () => ({}),
  steps: [
    {
      text: "Setup: a Plan workspace on the AW with a spread variant on Thirds, then Chrome-P and Finder-P in Halves",
      driver: "cli",
      why: "a planning desk on the big screen.",
      async run(t, ctx) {
        const { koko } = live(t);
        const desk = await readDesk(t);
        const shown = shownAt(desk.state, desk, "AW");
        if (shown?.number === null || shown === undefined) throw new Error("the AW shows no numbered workspace");
        ctx.before = { number: shown.number, frames: framesOn(desk, await windowFrames(t), "AW") };
        await cli(t, koko.newWorkspace("Plan", desk.AW.key));
        // Its number from koko state, by name, as the one the AW now shows.
        const plan = shownAt(await stateNow(t), desk, "AW");
        if (plan?.name !== "Plan" || plan.number === null) throw new Error(`the AW shows ${plan === undefined ? "no workspace" : `"${plan.name}"`}, not Plan`);
        ctx.plan = plan.number;
        // The variant commands name their workspace and take no --display (explicit-cli Issue 07).
        await cli(t, koko.variantAdd("spread", plan.number));
        await cli(t, koko.template("Thirds", plan.number));
        await cli(t, koko.variant("Variant 1", plan.number));
        ctx.owned = {};
        ctx.keys = {};
        ctx.facts = [];
        for (const [role, name] of [["chromeP", "plan"], ["finderP", "plan"]] as const) {
          const o = await openInto(t, plan.number, appOf[role], name);
          ctx.owned[role] = o.owned;
          ctx.keys[role] = o.w.key;
          ctx.facts.push(o.how);
          t.note(o.how);
        }
        // Setup seats with --seat: c1 judges the seats moving with the zones (owner decision on Issue 10).
        await cli(t, koko.zone(1, ctx.keys.chromeP ?? 0, { seat: true }));
        await cli(t, koko.zone(2, ctx.keys.finderP ?? 0, { seat: true }));
        const s = await stateNow(t);
        const p = planOf(s, ctx);
        const spread = p.variants.find((v) => v.name === "spread");
        const gate = [
          ...(Bun.deepEquals(p.variants.map((v) => v.name), ["Variant 1", "spread"]) ? [] : [`Plan's variants are [${p.variants.map((v) => v.name).join(", ")}]`]),
          ...(p.variants.find((v) => v.active)?.name === "Variant 1" ? [] : ["Variant 1 is not active"]),
          ...(spread !== undefined && sameFractions(byNumber(spread.zones), THIRDS) ? [] : ["spread's zones are not thirds"]),
          ...(spread?.zones.every((z) => z.apps.length === 0) === true ? [] : ["spread seats an app"]),
          ...(inZone(s, windowOf(s, ctx, "chromeP"), plan.number, 1) && inZone(s, windowOf(s, ctx, "finderP"), plan.number, 2) ? [] : ["Chrome-P and Finder-P are not in Plan's halves"]),
        ];
        if (gate.length > 0) throw new Error(`gate: ${gate.join("; ")}`);
        await settledFrames(t, p.windows.map((w) => w.windowID), "native");
      },
      checks: [],
    },
    {
      text: "⌃⌥⌘M on the AW, the Thirds tile, Done",
      driver: "panel",
      why: "I need a third column for the tasks.",
      async run(t, ctx) {
        await chooseTile(t, ctx, "Thirds", 3);
      },
      checks: [
        {
          name: "presets04.c1 thirds-remap",
          expect: "Plan is in thirds: the Chrome page in the first third, the Finder window from the right half in the third third, the middle empty, and the seats moved the same way",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const p = planOf(s, ctx);
            const more = [...zonesProblem(p, THIRDS), ...seatProblem(p, 1, [chromeBundle]), ...seatProblem(p, 2, []), ...seatProblem(p, 3, [finderBundle])];
            const middle = p.windows.filter((w) => w.zone === p.zones.find((z) => z.number === 2)?.id);
            if (middle.length > 0) more.push(`Plan zone 2 holds ${middle.map((w) => `window ${w.key}`).join(", ")}`);
            return layoutVerdict(t, ctx, [["chromeP", 1], ["finderP", 3]], THIRDS, {
              expected: `Plan's zones THIRDS; Chrome-P at Z(AW, Thirds 1) ±2, Finder-P at Z(AW, Thirds 3) ±2 (D2-06: the right half goes to the third third); zone 2 empty; seats [${chromeBundle}] | [] | [${finderBundle}]`,
              ok: "Halves remapped onto Thirds",
              more,
            });
          },
        },
      ],
    },
    {
      text: "Setup: Finder-Q sent to Plan and put in zone 2",
      driver: "cli",
      why: "the task list goes in the middle.",
      async run(t, ctx) {
        const o = await openInto(t, ctx.plan ?? 0, "finder", "plan-tasks");
        ctx.owned = { ...ctx.owned, finderQ: o.owned };
        ctx.keys = { ...ctx.keys, finderQ: o.w.key };
        ctx.facts?.push(o.how);
        t.note(o.how);
        await cli(t, live(t).koko.zone(2, o.w.key));
      },
      checks: [
        {
          name: "presets04.c2 middle-filled",
          expect: "the task list fills the middle third",
          judge: (t, ctx) => layoutVerdict(t, ctx, [["finderQ", 2]], THIRDS, { expected: "Finder-Q in Plan zone 2 at Z(AW, Thirds 2) ±2", ok: "the middle third filled" }),
        },
      ],
    },
    {
      text: "⌃⌥⌘M on the AW, the Full tile, Done",
      driver: "panel",
      why: "one page at a time, all three big.",
      async run(t, ctx) {
        await chooseTile(t, ctx, "Full", 1);
      },
      checks: [
        {
          name: "presets04.c3 all-full",
          expect: "Plan has one zone and the three windows fill the big screen",
          async judge(t, ctx) {
            const p = planOf(await stateNow(t), ctx);
            return layoutVerdict(t, ctx, [["chromeP", 1], ["finderP", 1], ["finderQ", 1]], FULL, { expected: "Plan's zones FULL; Chrome-P, Finder-P and Finder-Q at Z(AW, Full) = V(AW) ±2", ok: "all three full", more: zonesProblem(p, FULL) });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘L on the AW",
      driver: "hotkey",
      why: "spread them again with the variant I made before any window was here.",
      async run(t, ctx) {
        ctx.spread4 = await cycle(t, ctx, "spread");
      },
      checks: [
        {
          name: "presets04.c4 spread-oldest-first",
          expect: "spread lays the three windows out in the order they came, one per third, and records no seat",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const p = planOf(s, ctx);
            const more = [...zonesProblem(p, THIRDS)];
            if (p.variants.find((v) => v.active)?.name !== "spread") more.push("spread is not the active variant");
            for (const z of p.zones) if (z.apps.length > 0) more.push(`spread zone ${z.number} seats [${z.apps.join(", ")}]`);
            const zoneOf = (r: Role) => windowOf(s, ctx, r)?.zone;
            if (new Set((["chromeP", "finderP", "finderQ"] as Role[]).map(zoneOf)).size < 3) more.push("two windows share a zone");
            // DWG-19, D5-09: with no memory and no seat, each goes to the first empty zone, oldest first.
            return layoutVerdict(t, ctx, [["chromeP", 1], ["finderP", 2], ["finderQ", 3]], THIRDS, {
              expected: "spread active, zones THIRDS; Chrome-P, Finder-P, Finder-Q (the order the setup sent them) in zones 1, 2, 3 at Z(AW, Thirds n) ±2; no zone of spread seats an app",
              ok: "spread oldest first, nothing seated",
              more,
            });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘L, then ⌃⌥⌘L, on the AW",
      driver: "hotkey",
      why: "full to read, then spread to compare.",
      async run(t, ctx) {
        await cycle(t, ctx, "Variant 1");
        ctx.c5 = await layoutVerdict(t, ctx, [["chromeP", 1], ["finderP", 1], ["finderQ", 1]], FULL, { expected: c5Expected, ok: "Full by memory" });
        await cycle(t, ctx, "spread");
      },
      checks: [
        {
          name: "presets04.c5 full-by-memory",
          expect: "after the first press Variant 1 is back and all three fill the big screen",
          judge: async (_t, ctx) => ctx.c5 ?? fail({ expected: c5Expected, actual: "not run", seenBy }),
        },
        {
          name: "presets04.c6 spread-by-memory",
          expect: "after the second press each window is back in its third, where c4 had it",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const p = planOf(s, ctx);
            const problems: string[] = [];
            if (p.variants.find((v) => v.active)?.name !== "spread") problems.push("spread is not the active variant");
            const { frames } = await settledFrames(t, p.windows.map((w) => w.windowID), "native");
            for (const role of ["chromeP", "finderP", "finderQ"] as Role[]) {
              const w = windowOf(s, ctx, role);
              const was = w === undefined ? undefined : ctx.spread4?.get(w.windowID);
              if (w === undefined || was === undefined) problems.push(`${nameOf[role]} has no frame from c4`);
              else problems.push(...frameProblem(frames.get(w.windowID), was, 2, nameOf[role]));
            }
            return verdictOf(problems, { expected: "spread active; Chrome-P, Finder-P and Finder-Q at their c4 frames ±2", ok: "spread by memory", seenBy, tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "Cleanup: the three windows closed by AX, koko delete Plan",
      driver: "cli",
      why: "planning is done: the big screen goes back to how I found it.",
      async run(t, ctx) {
        const { apps, koko } = live(t);
        for (const role of ["chromeP", "finderP", "finderQ"] as Role[]) {
          const o = ctx.owned?.[role];
          if (o !== undefined) t.note(`${nameOf[role]}: ${await apps.closeWindow(o)}`);
        }
        await koko.waitState((s) => planOf(s, ctx).windows.length === 0, "Plan empty", 5_000);
        const desk = await readDesk(t);
        // The CLI needs --into; Plan is empty by now, so it is the workspace the AW showed before.
        await cli(t, koko.deleteWorkspace(ctx.plan ?? 0, ctx.before?.number ?? 0, desk.AW.key));
        await settledFrames(t, [...(ctx.before?.frames.keys() ?? [])], "electron");
      },
      checks: [
        {
          name: "presets04.c7 desk-as-found",
          expect: "Plan is gone and the big screen shows the workspace it showed before, with its windows where they were",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            if (s.workspaces.some((w) => w.number === ctx.plan && w.name === "Plan")) problems.push(`workspace ${ctx.plan} "Plan" still exists`);
            const shown = shownAt(s, desk, "AW");
            if (shown?.number !== ctx.before?.number) problems.push(`the AW shows ${shown?.number ?? "no workspace"}, not ${ctx.before?.number}`);
            problems.push(...framesHeld(ctx.before?.frames ?? new Map(), framesOn(desk, await windowFrames(t), "AW"), 2));
            return verdictOf(problems, { expected: `no workspace "Plan"; the AW shows workspace ${ctx.before?.number}; every window it showed before step 1 at that frame ±2`, ok: "the desk as found", seenBy: "koko state and kh windows list", tolerance: "±2 pt" });
          },
        },
      ],
    },
  ],
  never: [
    { name: "herdr-untouched", text: "no key, click or focus on Herdr" },
    { name: "owner-windows-kept", text: "no owner window moves: Plan holds only the suite's Chrome-P, Finder-P and Finder-Q" },
  ],
  leaves: "the desk as it found it: Plan deleted and its three suite windows closed",
});
