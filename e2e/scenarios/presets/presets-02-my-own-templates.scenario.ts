import { readFileSync } from "node:fs";
import { join } from "node:path";
import { after, fail, scenario, unsure, type T } from "../../src/dsl/scenario";
import { catalog } from "../../src/drivers/app-catalog";
import type { KhControls } from "../../src/drivers/kh-types";
import type { Template } from "../../src/drivers/koko";
import type { Fractions } from "../../src/oracles/frames";
import type { KokoState, KWorkspace, Rect } from "../../src/oracles/state";
import {
  A,
  axFrame,
  cli,
  droppedFraction,
  edgeDrag,
  frameProblem,
  framesHeld,
  framesOn,
  HALVES,
  hudTexts,
  inZone,
  kokoPid,
  kokoWindow,
  live,
  offPlan,
  openInto,
  ownerSplit,
  padding,
  parkedProblems,
  placeOf,
  postKey,
  probedFact,
  readDesk,
  SEED_TEMPLATES,
  seatProblem,
  settledFrames,
  shownAt,
  splitAt,
  stateNow,
  typeInto,
  verdictOf,
  waitFor,
  waitMs,
  windowFrames,
  workspaceOf,
  wsNumber,
  Z,
  type EdgeDrag,
} from "../fixtures";

type Ctx = {
  dev?: number;
  research?: number;
  frames1?: Map<number, Rect>;
  settings1?: { before: string | null; after: string | null };
  prompt1?: KhControls["fields"][number];
  typing?: string[];
  count2?: { before: number; after?: number };
  red2?: boolean;
  stayed2?: boolean;
  aiFrames3?: Map<number, Rect>;
  keys?: { finder: number; chromeR: number };
  facts3?: string[];
  devZones4?: Fractions[];
  awFrames4?: Map<number, Rect>;
  /** Code split's zone-1 width as koko saved it from Dev. */
  split?: number;
  d5?: EdgeDrag;
  menu?: string;
  before7?: { frames: Map<number, Rect>; count: number; devZones: Fractions[] };
};

const seenBy = "koko state and kh windows frame";
const BUILT_INS = ["Full", "Halves", "Thirds", "60 / 40", "40 / 60", "Quarters", "Priority"];
const finderBundle = catalog.finder.bundleId;
const chromeBundle = catalog.chrome.bundleId;
const TWO_THIRDS: Fractions = { x: 0, y: 0, w: 2 / 3, h: 1 };

const fractionsOf = (w: KWorkspace): Fractions[] => [...w.zones].sort((a, b) => a.number - b.number).map((z) => ({ x: z.x, y: z.y, w: z.width, h: z.height }));
const fracText = (fs: Fractions[]): string => fs.map((f) => `(${+f.x.toFixed(4)}, ${+f.y.toFixed(4)}, ${+f.w.toFixed(4)}, ${+f.h.toFixed(4)})`).join(" ");
const sameFractions = (a: Fractions[], b: Fractions[], tol = 1e-6): boolean => a.length === b.length && a.every((z, i) => (["x", "y", "w", "h"] as const).every((k) => Math.abs(z[k] - (b[i] as Fractions)[k]) <= tol));
const templateFractions = (x: Template): Fractions[] => [...x.zones].sort((a, b) => a.number - b.number).map((z) => ({ x: z.x, y: z.y, w: z.width, h: z.height }));
const marksOf = (x: Template): string => x.zones.map((z) => `${z.number}:${z.accordion ?? "none"}`).join(" ");
const devOf = (s: KokoState, ctx: Ctx): KWorkspace => wsNumber(s, ctx.dev ?? 3);
const researchOf = (s: KokoState, ctx: Ctx): KWorkspace => wsNumber(s, ctx.research ?? 0);

const settingsPath = (t: T): string => join(live(t).safety.paths.kokoFolder, "settings.json");
function settingsText(t: T): string | null {
  try {
    return readFileSync(settingsPath(t), "utf8");
  } catch {
    return null;
  }
}
/** settings.json's template entries, or a problem. */
function settingsTemplates(text: string | null): { entries: Record<string, unknown>[]; problem?: string } {
  if (text === null) return { entries: [], problem: "settings.json could not be read" };
  try {
    const list = (JSON.parse(text) as { templates?: unknown }).templates;
    return Array.isArray(list) ? { entries: list as Record<string, unknown>[] } : { entries: [], problem: "settings.json has no templates list" };
  } catch (e) {
    return { entries: [], problem: `settings.json is not JSON: ${e instanceof Error ? e.message : String(e)}` };
  }
}

/** The build panel, after ⌃⌥⌘M. */
async function panelOpen(t: T): Promise<void> {
  if (!(await waitFor(t, () => kokoWindow(t, "Build mode"), 3_000, "the build panel")).ok) throw new Error("no Build mode window after ⌃⌥⌘M");
}
/** "Save as template…" in the panel, then its prompt. */
async function savePrompt(t: T): Promise<KhControls> {
  await live(t).desktop.press("Save as template…", "Build mode");
  const p = await waitFor(t, () => kokoWindow(t, "Save as template"), 3_000, "the Save as template prompt");
  if (!p.ok) throw new Error('no "Save as template" prompt after Save as template…');
  return p.value;
}

/**
 * Why a template's context menu is not used: P04 saw AXShowMenu fail on the panel, and the suite has no
 * control-click (desktop allows snapshot, find and click; kh has no modifier click).
 */
function menuSkip(): string {
  const f = probedFact("P04", "contextMenu") as { answered?: boolean; why?: string } | undefined;
  if (f === undefined) return "probe fact missing: P04.contextMenu";
  if (f.answered !== true) return `the template's context menu was not exercised: AXShowMenu did not answer in P04 (${f.why ?? "no reason recorded"}), and the suite has no control-click`;
  return "the template's context menu was not exercised: the desktop driver has no AXShowMenu press and kh no control-click";
}

export default scenario<Ctx>({
  id: "presets-02",
  title: "My own templates: save the code split, use it on the laptop, rename, overwrite",
  story:
    "The owner saves Dev's 0.47 split as the template Code split from the build panel, mistypes the same name again and backs out, makes a Research workspace on the laptop and gives it Code split, drags the divider to the 2/3 magnet, renames the template Two pane and overwrites it with the new zones, then goes back to Ai.",
  catches:
    "A template saved with the wrong zones or marks, out of order or with extra keys in settings.json, a save that moves a window, a taken name that is accepted in another case, a template that does not fit another display's size or carries apps and seats with it, a divider that misses the 2/3 magnet, a rename that moves the template or loses its zones, and an overwrite that changes the name, the place or the windows.",
  tags: ["presets", "full"],
  start: after("presets-01", ownerSplit),
  mayMove: [],
  context: () => ({}),
  steps: [
    {
      text: '⌃⌥⌘M on the AW, "Save as template…", "Code split", Save',
      driver: "panel",
      why: "I keep my coding split to reuse it.",
      async run(t, ctx) {
        const { kh, koko } = live(t);
        const desk = await readDesk(t);
        const dev = shownAt(desk.state, desk, "AW");
        if (dev?.name !== "Dev" || dev.number === null) throw new Error(`the AW shows ${dev === undefined ? "no workspace" : `"${dev.name}"`}, not Dev`);
        ctx.dev = dev.number;
        ctx.frames1 = await windowFrames(t);
        const before = settingsText(t);
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "AW" });
        await panelOpen(t);
        ctx.prompt1 = (await savePrompt(t)).fields[0];
        ctx.typing = [await typeInto(t, "Code split", "Save as template")].filter((x): x is string => x !== null);
        await kh.pressButton(await kokoPid(t), "Save as template", "Save");
        await waitFor(t, async () => ((await koko.templates()).some((x) => x.name === "Code split") ? true : undefined), 3_000, "Code split in koko templates");
        ctx.settings1 = { before, after: settingsText(t) };
      },
      checks: [
        {
          name: "presets02.c1 template-saved",
          expect:
            'the prompt offers "Dev", all selected; Code split comes after the built-in and seeded templates with Dev\'s 0.47 | 0.53 and zone 2 ↕; settings.json holds just its name, zones and marks and was rewritten (the positive control), and no window moved',
          async judge(t, ctx) {
            const s = await stateNow(t);
            const list = await live(t).koko.templates();
            const problems: string[] = [];
            if (ctx.prompt1?.value !== "Dev" || ctx.prompt1.selected !== "Dev") problems.push(`the prompt held "${ctx.prompt1?.value ?? ""}" with "${ctx.prompt1?.selected ?? ""}" selected, not "Dev" all selected`);
            const want = [...BUILT_INS, ...SEED_TEMPLATES.map((x) => x.name), "Code split"];
            const names = list.map((x) => x.name);
            if (!Bun.deepEquals(names, want)) problems.push(`koko templates lists [${names.join(", ")}], not [${want.join(", ")}]`);
            const builtIns = list.filter((x) => x.builtIn).map((x) => x.name);
            if (!Bun.deepEquals(builtIns, BUILT_INS)) problems.push(`the built-in templates are [${builtIns.join(", ")}]`);
            const saved = list.find((x) => x.name === "Code split");
            const devZones = fractionsOf(devOf(s, ctx));
            if (saved === undefined) problems.push("koko templates lists no Code split");
            else {
              if (saved.builtIn) problems.push("Code split is built in");
              const got = templateFractions(saved);
              if (!sameFractions(got, devZones)) problems.push(`Code split's zones are ${fracText(got)}, not Dev's ${fracText(devZones)}`);
              if (!sameFractions(got, splitAt(0.47), 0.003)) problems.push(`Code split's zones are ${fracText(got)}, not 0.47 | 0.53 ±0.003`);
              if (marksOf(saved) !== "1:none 2:vertical") problems.push(`Code split's marks are ${marksOf(saved)}`);
            }
            const after_ = settingsTemplates(ctx.settings1?.after ?? null);
            if (after_.problem !== undefined) problems.push(after_.problem);
            const entry = after_.entries.find((x) => x.name === "Code split");
            if (entry === undefined) problems.push("settings.json's templates hold no Code split");
            else if (!Bun.deepEquals(Object.keys(entry).sort(), ["accordions", "name", "zones"])) problems.push(`settings.json's Code split has the keys ${Object.keys(entry).join(", ")}`);
            if (ctx.settings1 === undefined || ctx.settings1.after === ctx.settings1.before) problems.push("settings.json was not rewritten (positive control)");
            problems.push(...framesHeld(ctx.frames1 ?? new Map(), await windowFrames(t), 1));
            return verdictOf(problems, {
              expected: `prompt "Dev", selected "Dev"; koko templates [${want.join(", ")}]; Code split zones = Dev's ±1e-6 and 0.47 | 0.53 ±0.003, zone 2 vertical; settings.json entry keys {name, zones, accordions}; settings.json rewritten; every window ±1`,
              ok: "Code split saved last",
              seenBy: "kh windows controls, koko templates, settings.json and kh windows list",
              facts: ctx.typing,
            });
          },
        },
      ],
    },
    {
      text: '"Save as template…" again, "code SPLIT"; then Cancel and Done',
      driver: "panel",
      why: "I mistype a name I already used.",
      async run(t, ctx) {
        const { desktop, kh, koko } = live(t);
        await savePrompt(t);
        ctx.count2 = { before: (await koko.templates()).length };
        const typed = await typeInto(t, "code SPLIT", "Save as template");
        if (typed !== null) ctx.typing?.push(typed);
        const pid = await kokoPid(t);
        // SwiftUI redraws the prompt after the value changes: poll for the line instead of one snapshot.
        ctx.red2 = (await waitFor(t, async () => (hudTexts(await kh.texts(pid)).some((x) => x.includes("Another template has this name.")) ? true : undefined), 1_000, "the name-taken line")).ok;
        // Save's enabled state is not in kh's or the snapshot's AX read: pressing it shows it does nothing.
        try {
          await kh.pressButton(pid, "Save as template", "Save");
        } catch (e) {
          t.note(`Save by AX: ${e instanceof Error ? e.message : String(e)}`);
        }
        await waitMs(t, 1_000);
        ctx.stayed2 = (await kokoWindow(t, "Save as template")) !== undefined;
        if (ctx.stayed2) await kh.pressButton(pid, "Save as template", "Cancel");
        await desktop.press("Done", "Build mode");
        ctx.count2.after = (await koko.templates()).length;
      },
      checks: [
        {
          name: "presets02.c2 name-taken",
          expect: 'the prompt says "Another template has this name." and Save does nothing; after Cancel there are as many templates as before',
          async judge(_t, ctx) {
            const problems: string[] = [];
            if (ctx.red2 !== true) problems.push('koko\'s texts hold no "Another template has this name."');
            if (ctx.stayed2 !== true) problems.push("the prompt closed when Save was pressed");
            if (ctx.count2?.after !== ctx.count2?.before) problems.push(`${ctx.count2?.after ?? "?"} templates after Cancel, not ${ctx.count2?.before ?? "?"}`);
            return verdictOf(problems, { expected: '"Another template has this name." in koko\'s texts; the prompt still open 1 s after Save by AX; the template count unchanged after Cancel', ok: "the taken name refused", seenBy: "kh windows texts, kh windows controls and koko templates", facts: ["Save's disabled state is judged by pressing it: AX enabled is not read"] });
          },
        },
      ],
    },
    {
      text: "Setup: a Research workspace on the MacBook with a Finder window in zone 1 and Chrome-R in zone 2",
      driver: "cli",
      why: "a research desk on the laptop; making it is not the point.",
      async run(t, ctx) {
        const { koko } = live(t);
        const desk = await readDesk(t);
        ctx.aiFrames3 = framesOn(desk, await windowFrames(t), "MB");
        await cli(t, koko.newWorkspace("Research", desk.MB.key));
        const research = shownAt(await stateNow(t), desk, "MB");
        if (research?.name !== "Research" || research.number === null) throw new Error(`the MacBook shows ${research === undefined ? "no workspace" : `"${research.name}"`}, not Research`);
        ctx.research = research.number;
        const finder = await openInto(t, research.number, "finder", "research");
        const chromeR = await openInto(t, research.number, "chrome", "research");
        ctx.facts3 = [finder.how, chromeR.how];
        for (const f of ctx.facts3) t.note(f);
        ctx.keys = { finder: finder.w.key, chromeR: chromeR.w.key };
        // Setup seats with --seat: c3 judges the seats travelling with the template (owner decision on Issue 10).
        await cli(t, koko.zone(1, finder.w.key, { seat: true }));
        await cli(t, koko.zone(2, chromeR.w.key, { seat: true }));
        const s = await stateNow(t);
        const r = researchOf(s, ctx);
        const gate = [
          ...(sameFractions(fractionsOf(r), HALVES) ? [] : [`Research's zones are ${fracText(fractionsOf(r))}, not Halves`]),
          ...(inZone(s, s.workspaces.flatMap((w) => w.windows).find((w) => w.key === finder.w.key), research.number, 1) ? [] : ["the Finder window is not in zone 1"]),
          ...(inZone(s, s.workspaces.flatMap((w) => w.windows).find((w) => w.key === chromeR.w.key), research.number, 2) ? [] : ["Chrome-R is not in zone 2"]),
        ];
        if (gate.length > 0) throw new Error(`gate: ${gate.join("; ")}`);
        await settledFrames(t, r.windows.map((w) => w.windowID), "native");
      },
      checks: [],
    },
    {
      text: '⌃⌥⌘M on the MacBook, the "Code split" tile, Done',
      driver: "panel",
      why: "the same split for research.",
      async run(t, ctx) {
        const { desktop, koko } = live(t);
        const desk = await readDesk(t);
        ctx.devZones4 = fractionsOf(devOf(desk.state, ctx));
        ctx.awFrames4 = framesOn(desk, await windowFrames(t), "AW");
        ctx.split = templateFractions((await koko.templates()).find((x) => x.name === "Code split") ?? { builtIn: false, name: "", zones: [] })[0]?.w;
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "MB" });
        await panelOpen(t);
        await desktop.press("Code split", "Build mode");
        await koko.waitState((s) => Math.abs((researchOf(s, ctx).zones.find((z) => z.number === 1)?.width ?? 0) - (ctx.split ?? 0.47)) < 1e-6, "Research at Code split", 3_000);
        await desktop.press("Done", "Build mode");
        await settledFrames(t, researchOf(await stateNow(t), ctx).windows.map((w) => w.windowID), "native");
      },
      checks: [
        {
          name: "presets02.c3 split-on-laptop",
          expect: "Research takes the code split on the laptop's size: the Finder window about 691 pt wide on the left, Chrome-R alone in the ↕ right zone, its seats as they were, nothing of Dev's travelled, and the big screen did not move",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const r = researchOf(s, ctx);
            // Research takes Code split's zones exactly; the rects come from the plan, 0.47, each off by at most the
            // points Code split sits from it (c1 holds that within 0.003).
            const saved = splitAt(ctx.split ?? 0.47);
            const split = splitAt(0.47);
            const slack = Math.ceil(Math.abs((ctx.split ?? 0.47) - 0.47) * desk.MB.d.visible.w);
            const problems: string[] = [];
            if (!sameFractions(fractionsOf(r), saved)) problems.push(`Research's zones are ${fracText(fractionsOf(r))}, not Code split's ${fracText(saved)}`);
            const mark = r.zones.find((z) => z.number === 2)?.accordion ?? null;
            if (mark !== "vertical") problems.push(`Research zone 2 accordion ${mark ?? "none"}, not vertical`);
            const find = (key: number | undefined) => r.windows.find((w) => w.key === key);
            const finder = find(ctx.keys?.finder);
            const chromeR = find(ctx.keys?.chromeR);
            const z1 = Z(desk.MB.d, desk.inset, split[0] as Fractions);
            const z2 = Z(desk.MB.d, desk.inset, split[1] as Fractions);
            if (!inZone(s, finder, ctx.research ?? 0, 1) || finder === undefined) problems.push(`the Finder window is ${placeOf(s, finder)}`);
            else problems.push(...frameProblem(await axFrame(t, finder.windowID), z1, 2 + slack, "the Finder window"));
            if (!inZone(s, chromeR, ctx.research ?? 0, 2) || chromeR === undefined) problems.push(`Chrome-R is ${placeOf(s, chromeR)}`);
            else problems.push(...frameProblem(await axFrame(t, chromeR.windowID), A(z2, 1, 0, "vertical", padding(t)), 2 + slack, "Chrome-R"));
            problems.push(...seatProblem(r, 1, [finderBundle]), ...seatProblem(r, 2, [chromeBundle]));
            const dev = fractionsOf(devOf(s, ctx));
            if (!sameFractions(dev, ctx.devZones4 ?? [])) problems.push(`Dev's zones moved to ${fracText(dev)}`);
            problems.push(...framesHeld(ctx.awFrames4 ?? new Map(), framesOn(desk, await windowFrames(t), "AW"), 1));
            return verdictOf(problems, {
              expected: `Research zones = Code split's ${fracText(saved)}, zone 2 vertical; the Finder window at Z(MB, (0, 0, 0.47, 1)) ±${2 + slack} (${Math.round(z1.width)} pt, not 902); Chrome-R alone at the ↕ zone 2 ±${2 + slack}; Research seats [${finderBundle}] | [${chromeBundle}]; Dev's zones and every AW frame ±1`,
              ok: "the code split on the laptop",
              seenBy,
              tolerance: "±2 pt",
              facts: ctx.facts3,
            });
          },
        },
      ],
    },
    {
      text: "Drag Chrome-R's left edge to fraction 0.66 of the MacBook",
      driver: "drag",
      why: "the file list needs more room.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const chromeR = researchOf(desk.state, ctx).windows.find((w) => w.key === ctx.keys?.chromeR);
        if (chromeR === undefined) throw new Error("no Chrome-R in Research");
        ctx.d5 = await edgeDrag(t, desk, "MB", chromeR.windowID, "left", 0.66);
        if (ctx.d5.drag === undefined) return;
        // The magnet may answer with no zone change: the mouse-up's pointer line is the wait (R2 B15).
        await live(t).events.waitFor(/^#\d+ pointer\b/, { after: ctx.d5.mark, capMs: 3_000 });
        await settledFrames(t, researchOf(await stateNow(t), ctx).windows.map((w) => w.windowID), "native");
      },
      checks: [
        {
          name: "presets02.c4 magnet-two-thirds",
          expect: "the divider snaps to exactly 2/3 and the Finder window is about 980 pt wide",
          kind: "unchanged",
          handledBy: /^#\d+ pointer\b/,
          async judge(t, ctx) {
            const expected = "Research zone 1 width 2/3 ±1e-4 (the magnet, 0.66 is 0.0067 from it); the Finder window at Z(MB, (0, 0, 2/3, 1)) ±2 (980 pt)";
            if (ctx.d5?.drag === undefined) return unsure({ expected, actual: ctx.d5?.skip ?? "no drag", seenBy: "kh mouse drag" });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const r = researchOf(s, ctx);
            const w = r.zones.find((z) => z.number === 1)?.width;
            const problems = w !== undefined && Math.abs(w - 2 / 3) <= 1e-4 ? [] : [`Research zone 1 width ${w ?? "none"}, not 2/3 ±1e-4`];
            const finder = r.windows.find((x) => x.key === ctx.keys?.finder);
            if (finder === undefined) problems.push("no Finder window in Research");
            else problems.push(...frameProblem(await axFrame(t, finder.windowID), Z(desk.MB.d, desk.inset, TWO_THIRDS), 2, "the Finder window"));
            const v = verdictOf(problems, { expected, ok: "the 2/3 magnet", seenBy: "kh mouse drag, koko state and kh windows frame", tolerance: "±1e-4 for the magnet, ±2 pt" });
            const f = droppedFraction(desk, "MB", ctx.d5);
            return f === null ? v : offPlan(v, f, 0.66);
          },
        },
      ],
    },
    {
      text: '⌃⌥⌘M on the MacBook, the context menu on "Code split", "Rename…", "Two pane", Rename',
      driver: "panel",
      why: "a better name.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "MB" });
        await panelOpen(t);
        ctx.menu = menuSkip();
        t.note(ctx.menu);
      },
      checks: [
        {
          name: "presets02.c5 renamed-in-place",
          expect: 'the prompt "Rename template" offers "Code split"; Two pane sits where Code split was, still 0.47 | 0.53 with zone 2 ↕',
          async judge(_t, ctx) {
            return unsure({ expected: '"Rename template" pre-filled "Code split"; Two pane at Code split\'s place in koko templates, zones 0.47 | 0.53 ±0.003, zone 2 vertical', actual: ctx.menu ?? "not run", seenBy: "the probe facts" });
          },
        },
      ],
    },
    {
      text: 'The context menu on "Two pane", "Overwrite with These Zones…", Overwrite, then Done',
      driver: "panel",
      why: "the template should match what I have now.",
      async run(t, ctx) {
        const s = await stateNow(t);
        ctx.before7 = { frames: await windowFrames(t), count: (await live(t).koko.templates()).length, devZones: fractionsOf(devOf(s, ctx)) };
        ctx.menu ??= menuSkip();
        await live(t).desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "presets02.c6 overwritten",
          expect: 'the alert reads "Overwrite “Two pane” with these zones?"; Two pane takes 2/3 | 1/3 with zone 2 ↕ at the same place, the count unchanged; settings.json rewritten (the positive control) and no window moved; Dev\'s zones unchanged',
          async judge(t, ctx) {
            const expected = "the alert's text; Two pane zones (0, 0, 2/3, 1) (2/3, 0, 1/3, 1) ±1e-4, zone 2 vertical, same place; count unchanged; settings.json rewritten; every window ±1; Dev's zones unchanged";
            if (ctx.before7 === undefined) return fail({ expected, actual: "not run", seenBy });
            // The rest of the step still happened (⌃⌥⌘M and Done): it must have moved nothing and saved nothing.
            const problems = framesHeld(ctx.before7.frames, await windowFrames(t), 1);
            const count = (await live(t).koko.templates()).length;
            if (count !== ctx.before7.count) problems.push(`${count} templates, not ${ctx.before7.count}`);
            const dev = fractionsOf(devOf(await stateNow(t), ctx));
            if (!sameFractions(dev, ctx.before7.devZones)) problems.push(`Dev's zones moved to ${fracText(dev)}`);
            if (problems.length > 0) return fail({ expected, actual: problems.join("; "), seenBy: "kh windows list, koko templates and koko state" });
            return unsure({ expected, actual: `${ctx.menu ?? menuSkip()}; nothing moved and no template changed`, seenBy: "the probe facts, kh windows list and koko templates" });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘B on the MacBook",
      driver: "hotkey",
      why: "research done, back to Ai.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "MB" });
        await live(t).koko.waitState((s) => shownAt(s, desk, "MB")?.name === "Ai", "Ai shown on the MacBook", 3_000);
        await settledFrames(t, [...(ctx.aiFrames3?.keys() ?? [])], "electron");
      },
      checks: [
        {
          name: "presets02.c7 back-to-ai",
          expect: "the laptop shows Ai with its windows where they were before Research, and Research is parked",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const shown = shownAt(s, desk, "MB");
            if (shown?.name !== "Ai") problems.push(`the MacBook shows ${shown === undefined ? "no workspace" : `"${shown.name}"`}, not Ai`);
            problems.push(...framesHeld(ctx.aiFrames3 ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 2));
            const research = s.workspaces.find((w) => w.number === ctx.research);
            problems.push(...(await parkedProblems(t, desk, research?.windows.map((w) => w.windowID) ?? [], "Research")));
            for (const key of [ctx.keys?.finder, ctx.keys?.chromeR]) if (key !== undefined && workspaceOf(s, key)?.number !== ctx.research) problems.push(`window ${key} left Research`);
            return verdictOf(problems, { expected: "the MacBook shows Ai; its windows at their frames from before step 3 ±2; Research's windows parked", ok: "back to Ai", seenBy, tolerance: "±2 pt" });
          },
        },
      ],
    },
  ],
  never: [
    { name: "no-esc-at-alert", text: "no Esc while an alert is open: buttons are pressed through AX" },
    { name: "no-built-in-menu", text: "no context menu on a built-in tile (R1 cut)" },
    { name: "herdr-untouched", text: "no key, click or focus on Herdr" },
  ],
  leaves:
    'the template "Two pane" (2/3 | 1/3, zone 2 ↕), or "Code split" at 0.47 | 0.53 while the template context menu is not drivable (P04); Research hidden on the MacBook with the Finder window in zone 1 (at 2/3 when the drag ran) and Chrome-R in zone 2 ↕',
});
