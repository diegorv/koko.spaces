import { after, info, scenario, unsure, type T, type Verdict } from "../../src/dsl/scenario";
import { catalog } from "../../src/drivers/app-catalog";
import type { KhDrag, KhTexts } from "../../src/drivers/kh-types";
import { rectText, type Fractions } from "../../src/oracles/frames";
import { workspaceByName, type KokoState, type KVariantZone, type KWindow, type KWorkspace, type Rect } from "../../src/oracles/state";
import {
  A,
  announcedSince,
  axFrame,
  coding,
  devSplit,
  droppedFraction,
  edgeDrag,
  focusWindow,
  frameProblem,
  framesHeld,
  framesOn,
  gatherPick,
  hudTexts,
  hudWatch,
  inZone,
  kokoPid,
  kokoWindow,
  live,
  padding,
  parkedProblems,
  placeOf,
  postKey,
  probedFact,
  processedSince,
  readDesk,
  revision,
  roleWindow,
  seatProblem,
  settledFrames,
  shotOf,
  shownAt,
  splitAt,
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
  type Desk,
  type EdgeDrag,
} from "../fixtures";

type Keys = { herdr: number; gh: number; vscode: number; chromeA: number; chromeB: number };
type Ctx = {
  dev?: number;
  web?: number;
  /** Dev's planned split: the start's (0.5 or 0.47), then each drag's plan once it ran. The stack frames follow it. */
  split?: number;
  keys?: Keys;
  /** The window a gather takes, read at the start (R2 1b, Gather). */
  pick?: number;
  aiFrames?: Map<number, Rect>;
  vsStart?: Rect;
  d1?: { drag?: KhDrag; skip?: string; mark: number };
  d3?: EdgeDrag;
  hud3?: KhTexts | null;
  held3?: string[];
  d4?: EdgeDrag;
  announced4?: string[];
  /** Herdr's and the stack's frames once step 4 settled, which later checks give back. */
  c4?: Map<number, Rect>;
  frames5?: Map<number, Rect>;
  prompt5?: { value: string; selected: string };
  typing?: string[];
  rev5?: { before: string; after: string };
  frames6?: Map<number, Rect>;
  seats6?: KVariantZone[];
  rev6?: { before: string; after: string | undefined };
  /** Chrome-B's workspace after the ⌃⌥⌘L of step 8 and before the Gather. */
  afterCycle8?: number | null;
  gatherShown?: boolean;
  focus8?: { before: number | null; afterGather: number | null; after: number | null };
  chromeA8?: Rect;
  preSend?: Rect;
};

const seenBy = "koko state and kh windows frame";
const chromeBundle = catalog.chrome.bundleId;
const ghBundle = catalog["github-desktop"].bundleId;
const vscodeBundle = catalog.vscode.bundleId;
const herdrBundle = catalog.herdr.bundleId;
const GHD_LINE = /^GitHub Desktop doesn't fit its zone: (\d+) × (\d+) pt in (\d+) × (\d+)$/;

const devOf = (s: KokoState, ctx: Ctx): KWorkspace => wsNumber(s, ctx.dev ?? 3);
const webOf = (s: KokoState, ctx: Ctx): KWorkspace => wsNumber(s, ctx.web ?? 4);
const byKey = (s: KokoState, key: number | undefined): KWindow | undefined => s.workspaces.flatMap((w) => w.windows).find((w) => w.key === key);
const activeName = (w: KWorkspace): string => w.variants.find((v) => v.active)?.name ?? "none";
const variantZones = (w: KWorkspace, name: string): KVariantZone[] => [...(w.variants.find((v) => v.name === name)?.zones ?? [])].sort((a, b) => a.number - b.number);
const zoneMembers = (w: KWorkspace, n: number): KWindow[] => w.windows.filter((x) => x.zone === w.zones.find((z) => z.number === n)?.id).sort((a, b) => a.key - b.key);
/** ±4 pt for Electron (GitHub Desktop, VS Code), ±2 for native (Herdr, Chrome). */
const tolOf = (bundle: string): number => (Object.values(catalog).find((r) => r.bundleId === bundle)?.tech === "electron" ? 4 : 2);
const zone2 = (desk: Desk, f: number): Rect => Z(desk.AW.d, desk.inset, splitAt(f)[1] as Fractions);
const withSkip = (expected: string, d: { drag?: unknown; skip?: string } | undefined): Verdict | null => (d?.drag === undefined ? unsure({ expected, actual: d?.skip ?? "no drag", seenBy: "kh mouse drag" }) : null);

/**
 * Dev's zone-2 stack: exactly `n` windows, each at `A(zone 2 at the plan f, n, i, ↕)` in key order, off by at most
 * the points koko's divider sits from the plan (the split checks hold it within 0.003).
 */
async function stackProblems(t: T, ctx: Ctx, n: number, f: number): Promise<string[]> {
  const s = await stateNow(t);
  const desk = await readDesk(t, s);
  const dev = devOf(s, ctx);
  const stack = zoneMembers(dev, 2);
  const slack = Math.ceil(Math.abs((dev.zones.find((z) => z.number === 1)?.width ?? f) - f) * desk.AW.d.visible.w);
  const problems = stack.length === n ? [] : [`Dev zone 2 holds ${stack.length} windows (${stack.map((w) => w.app ?? w.bundleId).join(", ")}), not ${n}`];
  const { frames } = await settledFrames(t, stack.map((w) => w.windowID), "electron");
  for (const [i, w] of stack.entries()) problems.push(...frameProblem(frames.get(w.windowID), A(zone2(desk, f), stack.length, i, "vertical", padding(t)), tolOf(w.bundleId) + slack, `${w.app ?? w.bundleId} (key ${w.key})`));
  return problems;
}

/** Herdr and the two-window stack at the frames step 4 left (±2 native, ±4 Electron). */
async function backAtC4(t: T, ctx: Ctx): Promise<string[]> {
  const s = await stateNow(t);
  const problems: string[] = [];
  const keys = [ctx.keys?.herdr, ctx.keys?.gh, ctx.keys?.vscode];
  const ws = keys.flatMap((k) => byKey(s, k) ?? []);
  const { frames } = await settledFrames(t, ws.map((w) => w.windowID), "electron");
  for (const w of ws) {
    const was = ctx.c4?.get(w.windowID);
    if (was === undefined) problems.push(`no c4 frame for ${w.app ?? w.bundleId}`);
    else problems.push(...frameProblem(frames.get(w.windowID), was, tolOf(w.bundleId), `${w.app ?? w.bundleId}`));
  }
  if (!inZone(s, byKey(s, ctx.keys?.herdr), ctx.dev ?? 3, 1)) problems.push(`Herdr is ${placeOf(s, byKey(s, ctx.keys?.herdr))}`);
  return problems;
}

/** The build panel, after ⌃⌥⌘M. */
async function panelOpen(t: T): Promise<void> {
  if (!(await waitFor(t, () => kokoWindow(t, "Build mode"), 3_000, "the build panel")).ok) throw new Error("no Build mode window after ⌃⌥⌘M");
}

/** ⌃⌥⌘L on the AW, until `name` is Dev's active variant, then still frames. */
async function cycleTo(t: T, ctx: Ctx, name: string): Promise<void> {
  const desk = await readDesk(t);
  await postKey(t, desk, "ctrl+alt+cmd+l", { side: "AW" });
  if (!(await live(t).koko.waitState((s) => activeName(devOf(s, ctx)) === name, `Dev's ${name} active`, 3_000)).ok) throw new Error(`Dev's ${name} is not active after ⌃⌥⌘L`);
  await settledFrames(t, devOf(await stateNow(t), ctx).windows.map((w) => w.windowID), "electron");
}

/** An edge drag of VS Code's left edge on the AW to `frac`, then the mouse-up's pointer line (R2 B15) and still frames. */
async function dividerTo(t: T, ctx: Ctx, frac: number): Promise<EdgeDrag> {
  const desk = await readDesk(t);
  const vs = byKey(desk.state, ctx.keys?.vscode);
  if (vs === undefined) throw new Error("no VS Code window in koko state");
  const d = await edgeDrag(t, desk, "AW", vs.windowID, "left", frac, { electron: true, watchPid: await kokoPid(t) });
  if (d.drag === undefined) return d;
  await live(t).events.waitFor(/^#\d+ pointer\b/, { after: d.mark, capMs: 3_000 });
  await settledFrames(t, devOf(await stateNow(t), ctx).windows.map((w) => w.windowID), "electron");
  return d;
}

/** Dev's zone-1 width within 0.003 of the plan, or one problem. */
const splitProblem = (s: KokoState, ctx: Ctx, plan: number): string[] => {
  const w = devOf(s, ctx).zones.find((z) => z.number === 1)?.width;
  return w !== undefined && Math.abs(w - plan) <= 0.003 ? [] : [`Dev zone 1 width ${w ?? "none"}, not ${plan} ±0.003`];
};

export default scenario<Ctx>({
  id: "presets-01",
  title: "The coding desk gets a review layout that pulls Chrome in, then goes back",
  story:
    "On the big screen's Dev the owner ⇧-drags VS Code out of the stack while building and puts it back with the zone key, so its seat goes last; drags the split too far, where GitHub Desktop does not fit, and back to the usual 0.47 where it just fits; makes a review variant and seats Chrome in its stack; flips back to coding, then to review and gathers the PR page from the hidden Web workspace (never Chrome-A, which the laptop shows); flips back to coding with the page still stacked, sends it home to Web, checks it there full and puts the big screen back on Dev.",
  catches:
    "A ⇧-drop that does not free the window or keep the seat list, a re-seat that does not go last, a divider that loops or keeps a window that does not fit, a HUD that is silent or wrong, a new variant that is not a copy or moves a window, a seat command that moves something, a variant change that gathers, a gather that takes the wrong window, takes one from the workspace another display shows, focuses it or touches a seat, a variant that drops a gathered window, a send that loses the window, and a seat that does not catch a window sent home.",
  tags: ["presets", "full"],
  start: after("zones-02", coding),
  mayMove: [herdrBundle, ghBundle],
  context: () => ({}),
  steps: [
    {
      text: "⌃⌥⌘M on the AW, then ⇧-drag VS Code's title bar 400 pt left, onto Herdr's half",
      driver: "drag",
      why: "I pull VS Code out of the stack for a moment to read it beside the terminal.",
      async run(t, ctx) {
        const { kh, events } = live(t);
        const desk = await readDesk(t);
        const s = desk.state;
        const dev = shownAt(s, desk, "AW");
        if (dev?.name !== "Dev" || dev.number === null) throw new Error(`the AW shows ${dev === undefined ? "no workspace" : `"${dev.name}"`}, not Dev`);
        ctx.dev = dev.number;
        ctx.web = workspaceByName(s, "Web")?.number ?? undefined;
        if (ctx.web === undefined) throw new Error("no workspace named Web");
        ctx.split = devSplit(s);
        const titles = await titlesOf(t);
        const key = (role: Parameters<typeof roleWindow>[1]) => {
          const w = roleWindow(s, role, titles);
          if (w === undefined) throw new Error(`no ${role} window in koko state`);
          return w.key;
        };
        ctx.keys = { herdr: key("herdr"), gh: key("gh"), vscode: key("vscode"), chromeA: key("chromeA"), chromeB: key("chromeB") };
        ctx.pick = gatherPick(s, chromeBundle)?.key;
        ctx.aiFrames = framesOn(desk, await windowFrames(t), "MB");
        // In build mode: the ⇧-drop removes the seat and the zone key then seats it last (owner decision on Issue 10).
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "AW" });
        await panelOpen(t);
        const vs = byKey(s, ctx.keys.vscode);
        if (vs === undefined) throw new Error("no VS Code window");
        await kh.focus(vs.windowID);
        ctx.vsStart = await axFrame(t, vs.windowID);
        let from: { x: number; y: number } | null = null;
        try {
          from = (await kh.grab(vs.windowID, "titlebar", true)).point;
        } catch (e) {
          t.note(`kh windows grab ${vs.windowID} --kind titlebar --electron: ${e instanceof Error ? e.message : String(e)}`);
        }
        const mark = events.mark();
        if (from === null) {
          ctx.d1 = { skip: "drag not exercised: no grab point on VS Code's title bar (P07)", mark };
          t.note(ctx.d1.skip ?? "");
          return;
        }
        try {
          // ⇧ goes down before the mouse-down and up after the mouse-up (R2 F4; X1).
          ctx.d1 = { drag: await kh.drag({ window: vs.windowID, from, to: { x: from.x - 400, y: from.y }, kind: "move", shift: "hold" }), mark };
        } catch (e) {
          ctx.d1 = { skip: `drag not exercised: ${e instanceof Error ? e.message : String(e)}`, mark };
          t.note(ctx.d1.skip ?? "");
          return;
        }
        await events.waitFor(/^#\d+ pointer\b/, { after: mark, capMs: 3_000 });
        await settledFrames(t, devOf(await stateNow(t), ctx).windows.map((w) => w.windowID), "electron");
      },
      checks: [
        {
          name: "presets01.c1 vscode-free",
          expect: "VS Code floats where it was dropped, 400 pt left; GitHub Desktop alone fills the right zone, which now seats only GitHub Desktop (a ⇧-drop while building removes the seat)",
          async judge(t, ctx) {
            const expected = `VS Code free in Dev at its start frame moved by (−400, 0) ±4; Dev zone 2 holds [${ghBundle}] and seats [${ghBundle}]; GitHub Desktop at Z(AW, zone 2) ±4`;
            const skipped = withSkip(expected, ctx.d1);
            if (skipped !== null) return skipped;
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const dev = devOf(s, ctx);
            const vs = byKey(s, ctx.keys?.vscode);
            const problems: string[] = [];
            if (vs === undefined || workspaceOf(s, vs.key)?.id !== dev.id || vs.placement !== "free") problems.push(`VS Code is ${placeOf(s, vs)}, not free in Dev`);
            else if (ctx.vsStart !== undefined) problems.push(...frameProblem(await axFrame(t, vs.windowID), { ...ctx.vsStart, x: ctx.vsStart.x - 400 }, 4, "VS Code"));
            const members = zoneMembers(dev, 2).map((w) => w.bundleId);
            if (!Bun.deepEquals(members, [ghBundle])) problems.push(`Dev zone 2 holds [${members.join(", ")}]`);
            problems.push(...seatProblem(dev, 2, [ghBundle]));
            const gh = byKey(s, ctx.keys?.gh);
            if (gh !== undefined) problems.push(...frameProblem(await axFrame(t, gh.windowID), zone2(desk, ctx.split ?? 0.5), 4, "GitHub Desktop"));
            return verdictOf(problems, { expected, ok: "VS Code out of the stack, its seat gone", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘F2 on VS Code, then Done",
      driver: "hotkey",
      why: "back into the stack.",
      async run(t, ctx) {
        const { desktop, koko } = live(t);
        const desk = await readDesk(t);
        const vs = byKey(desk.state, ctx.keys?.vscode);
        if (vs === undefined) throw new Error("no VS Code window");
        await focusWindow(t, desk, vs.windowID, "AW");
        await postKey(t, desk, "ctrl+alt+cmd+f2", { side: "AW", window: vs.windowID });
        await koko.waitState((s) => inZone(s, byKey(s, ctx.keys?.vscode), ctx.dev ?? 3, 2), "VS Code in Dev zone 2", 3_000);
        await desktop.press("Done", "Build mode");
        await settledFrames(t, devOf(await stateNow(t), ctx).windows.map((w) => w.windowID), "electron");
      },
      checks: [
        {
          name: "presets01.c2 reseat-goes-last",
          expect: "VS Code is back in the stack and its seat comes after GitHub Desktop's; both sit at their ↕ frames in key order",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const dev = devOf(s, ctx);
            // With no ⇧-drop the seat never left: then the list is the one the desk started with, as CHECK.
            const dropped = ctx.d1?.drag !== undefined;
            const want = dropped ? [ghBundle, vscodeBundle] : (dev.zones.find((z) => z.number === 2)?.apps ?? []);
            const problems = [...seatProblem(dev, 2, want), ...(await stackProblems(t, ctx, 2, ctx.split ?? 0.5))];
            const v = verdictOf(problems, { expected: `Dev zone 2 seats [${ghBundle}, ${vscodeBundle}]; GitHub Desktop and VS Code at A(Z(AW, zone 2), 2, i, ↕) ±4 by key`, ok: "re-seated last", seenBy, tolerance: "±4 pt" });
            return dropped || v.status !== "PASS" ? v : unsure({ ...v, actual: `the seat order was not exercised: ${ctx.d1?.skip ?? "no drag"}` });
          },
        },
      ],
    },
    {
      text: "Drag the left edge of the front stack window to 0.53 of the AW",
      driver: "drag",
      why: "I give the terminal a bit more room.",
      async run(t, ctx) {
        const watch = await hudWatch(t, 6_000);
        ctx.d3 = await dividerTo(t, ctx, 0.53);
        ctx.hud3 = ctx.d3.drag === undefined ? null : await watch();
        if (ctx.d3.drag === undefined) return;
        // Should step 4's drag not run, the stack stays at this split.
        ctx.split = 0.53;
        // A move loop: GitHub Desktop keeps moving with nobody touching the desk.
        const gh = byKey(await stateNow(t), ctx.keys?.gh);
        if (gh === undefined) return;
        const was = await axFrame(t, gh.windowID);
        await waitMs(t, 3_000);
        ctx.held3 = frameProblem(await axFrame(t, gh.windowID), was, 1, "GitHub Desktop 3 s later");
      },
      checks: [
        {
          name: "presets01.c3 ghd-does-not-fit",
          expect: "the split moves to 0.53, the HUD says GitHub Desktop does not fit the narrower stack, and GitHub Desktop then holds still",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const v = V(desk.AW.d, desk.inset);
            const w = Math.round(0.47 * v.width);
            const slack = Math.ceil(0.003 * v.width) + 1;
            const expected = `Dev zone 1 width 0.53 ±0.003; a HUD line "GitHub Desktop doesn't fit its zone: W × H pt in w × h" with w = round(0.47 × ${v.width}) = ${w} ±${slack}, or the announce on ${desk.AW.d.name} when AX cannot read it; GitHub Desktop within 1 pt for 3 s`;
            const skipped = withSkip(expected, ctx.d3);
            if (skipped !== null) return skipped;
            const problems = [...splitProblem(s, ctx, 0.53), ...(ctx.held3 ?? [])];
            const facts: string[] = [];
            // The HUD path needs AX to read the HUD (P05); with the fact missing nothing is judged by it.
            const fit = probedFact("P05", "doesNotFit") as { seenByAx?: unknown } | undefined;
            const viaHud = fit?.seenByAx === true && ctx.hud3 !== null && ctx.hud3 !== undefined;
            const lines = hudTexts(ctx.hud3).flatMap((x) => x.split("\n")).filter((l) => GHD_LINE.test(l));
            if (!viaHud) {
              const screens = announcedSince(t, ctx.d3?.mark ?? 0);
              if (!screens.includes(desk.AW.d.name ?? "")) problems.push(`announce on ${screens.join(", ") || "no screen"}, not ${desk.AW.d.name}`);
              facts.push("HUD text not read by AX: judged by the announce line");
            } else if (!lines.some((l) => Math.abs(Number(GHD_LINE.exec(l)?.[3]) - w) <= slack)) problems.push(`no HUD line naming GitHub Desktop in a ${w} pt zone (read: ${lines.join(" | ") || "none"})`);
            const f = droppedFraction(desk, "AW", ctx.d3);
            if (f !== null) facts.push(`dropped at ${f.toFixed(4)}`);
            const shot = viaHud ? undefined : await shotOf(t, "presets01-c3", desk, "AW");
            const verdict = verdictOf(problems, { expected, ok: "GitHub Desktop reported as not fitting, no loop", seenBy: "kh mouse drag, kh windows texts, koko's events log and koko state", facts, shot });
            return fit === undefined && verdict.status === "PASS" ? unsure({ ...verdict, actual: "probe fact missing: P05.doesNotFit" }) : verdict;
          },
        },
      ],
    },
    {
      text: "Drag the same edge to 0.47",
      driver: "drag",
      why: "too far: my usual split gives the stack a little more than half, and GitHub Desktop just fits.",
      async run(t, ctx) {
        ctx.d4 = await dividerTo(t, ctx, 0.47);
        if (ctx.d4.drag !== undefined) {
          // The next window-id scan comes within 2 s of the mouse-up.
          await waitMs(t, 2_000);
          ctx.announced4 = announcedSince(t, ctx.d4.mark);
          ctx.split = 0.47;
        }
        const s = await stateNow(t);
        const ids = [ctx.keys?.herdr, ctx.keys?.gh, ctx.keys?.vscode].flatMap((k) => byKey(s, k)?.windowID ?? []);
        ctx.c4 = (await settledFrames(t, ids, "electron")).frames;
      },
      checks: [
        {
          name: "presets01.c4 ghd-fits",
          expect: "the split is back at the owner's 0.47: the stack fills the right zone, GitHub Desktop is at least 956 pt wide and nothing is announced",
          async judge(t, ctx) {
            const expected = "Dev zone 1 width 0.47 ±0.003; GitHub Desktop and VS Code at A(Z(AW, (0.47, 0, 0.53, 1)), 2, i, ↕) ±4, plus the points koko's divider sits off 0.47; GitHub Desktop width ≥ 956; a #n pointer line after the mouse-up (positive control) and no announce through the next 2 s";
            const skipped = withSkip(expected, ctx.d4);
            if (skipped !== null) return skipped;
            const s = await stateNow(t);
            const problems = [...splitProblem(s, ctx, 0.47), ...(await stackProblems(t, ctx, 2, ctx.split ?? 0.47))];
            const gh = byKey(s, ctx.keys?.gh);
            if (gh !== undefined) {
              const f = await axFrame(t, gh.windowID);
              if (f.width < 956) problems.push(`GitHub Desktop is ${Math.round(f.width)} pt wide, under 956`);
            }
            if (processedSince(t, ctx.d4?.mark ?? 0, /^#\d+ pointer\b/).length === 0) problems.push("koko logged no #n pointer line after the drag");
            if ((ctx.announced4 ?? []).length > 0) problems.push(`koko announced on ${ctx.announced4?.join(", ")}`);
            return verdictOf(problems, { expected, ok: "GitHub Desktop just fits", seenBy: "kh mouse drag, koko state, kh windows frame and koko's events log", tolerance: "±0.003, ±4 pt" });
          },
        },
      ],
    },
    {
      text: '⌃⌥⌘M on the AW, "New variant…", "review", Add, Done',
      driver: "panel",
      why: "a review layout for PR time, a copy of my coding desk.",
      async run(t, ctx) {
        const { desktop, kh, koko } = live(t);
        const desk = await readDesk(t);
        ctx.frames5 = await windowFrames(t);
        const before = await revision(t);
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "AW" });
        await panelOpen(t);
        await desktop.press("New variant…", "Build mode");
        const prompt = await waitFor(t, () => kokoWindow(t, "New variant"), 3_000, "the New variant prompt");
        if (!prompt.ok) throw new Error('no "New variant" prompt after New variant…');
        const field = prompt.value.fields[0];
        if (field !== undefined) ctx.prompt5 = { value: field.value, selected: field.selected };
        const typed = await typeInto(t, "review", "New variant");
        ctx.typing = typed === null ? [] : [typed];
        await kh.pressButton(await kokoPid(t), "New variant", "Add");
        if (!(await koko.waitState((s) => activeName(devOf(s, ctx)) === "review", "Dev's review active", 3_000)).ok) throw new Error("no active review variant after Add");
        await desktop.press("Done", "Build mode");
        ctx.rev5 = { before, after: await revision(t) };
      },
      checks: [
        {
          name: "presets01.c5 review-is-a-copy",
          expect: 'the prompt offers "Variant 2", all selected; Dev now has Variant 1 and review, review active with the same zones and marks; the revision moved (the positive control) and no AX frame moved',
          kind: "unchanged",
          handledBy: /^#\d+ addVariant\b/,
          async judge(t, ctx) {
            const dev = devOf(await stateNow(t), ctx);
            const problems: string[] = [];
            if (ctx.prompt5?.value !== "Variant 2" || ctx.prompt5.selected !== "Variant 2") problems.push(`the prompt held "${ctx.prompt5?.value ?? ""}" with "${ctx.prompt5?.selected ?? ""}" selected`);
            const names = dev.variants.map((v) => v.name);
            if (!Bun.deepEquals(names, ["Variant 1", "review"])) problems.push(`Dev's variants are [${names.join(", ")}]`);
            if (activeName(dev) !== "review") problems.push(`${activeName(dev)} is active, not review`);
            const shape = (zs: KVariantZone[]) => zs.map((z) => [z.x, z.y, z.width, z.height, z.accordion]);
            if (!Bun.deepEquals(shape(variantZones(dev, "review")), shape(variantZones(dev, "Variant 1")))) problems.push("review's zones or marks differ from Variant 1's");
            if (ctx.rev5 === undefined || ctx.rev5.before === ctx.rev5.after) problems.push("the revision did not move (positive control)");
            problems.push(...framesHeld(ctx.frames5 ?? new Map(), await windowFrames(t), 1));
            return verdictOf(problems, { expected: 'prompt "Variant 2", selected "Variant 2"; variants [Variant 1, review], review active; review\'s zones and marks = Variant 1\'s; the revision moved; every window ±1 on both displays', ok: "review, a copy", seenBy: "kh windows controls, koko state, koko ping and kh windows list", facts: ctx.typing });
          },
        },
      ],
    },
    {
      text: "koko seat com.google.Chrome 2 --workspace <dev>",
      driver: "cli",
      why: "the PR page belongs in the review stack.",
      async run(t, ctx) {
        const { koko } = live(t);
        ctx.frames6 = await windowFrames(t);
        ctx.seats6 = variantZones(devOf(await stateNow(t), ctx), "Variant 1");
        const before = await revision(t);
        // No gesture seats an app with no window here; the CLI names its workspace (explicit-cli Issue 07).
        const r = await koko.seat(chromeBundle, 2, ctx.dev ?? 3);
        if (!r.reply.ok) throw new Error(`koko seat answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
        ctx.rev6 = { before, after: r.reply.revision };
        await koko.waitState((s) => (variantZones(devOf(s, ctx), "review").find((z) => z.number === 2)?.apps ?? []).includes(chromeBundle), "review zone 2 seating Chrome", 3_000);
      },
      checks: [
        {
          name: "presets01.c6 chrome-seated-in-review",
          expect: "review's stack seats Chrome last, Variant 1's seats are as they were; the reply's revision moved (the positive control) and no window moved",
          kind: "unchanged",
          handledBy: /^#\d+ seatApp\b/,
          async judge(t, ctx) {
            const dev = devOf(await stateNow(t), ctx);
            const problems: string[] = [];
            const apps = variantZones(dev, "review").find((z) => z.number === 2)?.apps ?? [];
            if (apps.at(-1) !== chromeBundle) problems.push(`review zone 2 seats [${apps.join(", ")}]`);
            const v1 = variantZones(dev, "Variant 1").map((z) => z.apps);
            if (!Bun.deepEquals(v1, (ctx.seats6 ?? []).map((z) => z.apps))) problems.push(`Variant 1 seats ${JSON.stringify(v1)}`);
            if (ctx.rev6 === undefined || ctx.rev6.after === undefined || ctx.rev6.after === ctx.rev6.before) problems.push("the reply's revision did not move (positive control)");
            problems.push(...framesHeld(ctx.frames6 ?? new Map(), await windowFrames(t), 1));
            return verdictOf(problems, { expected: `review zone 2 seats end with ${chromeBundle}; Variant 1's seats unchanged; the reply's revision moved; every window ±1`, ok: "Chrome seated in review only", seenBy: "koko seat's reply, koko state and kh windows list" });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘L on the AW",
      driver: "hotkey",
      why: "CI is still running: back to coding for now.",
      async run(t, ctx) {
        await cycleTo(t, ctx, "Variant 1");
      },
      checks: [
        {
          name: "presets01.c7 back-to-coding",
          expect: "Variant 1 is back with Herdr and the two-window stack where step 4 left them, and no Chrome came into Dev",
          kind: "unchanged",
          handledBy: /^hotkey cycleVariant\b/,
          async judge(t, ctx) {
            const dev = devOf(await stateNow(t), ctx);
            const problems = [...(activeName(dev) === "Variant 1" ? [] : [`${activeName(dev)} is active`]), ...(await backAtC4(t, ctx))];
            const chrome = dev.windows.filter((w) => w.bundleId === chromeBundle);
            if (chrome.length > 0) problems.push(`Dev holds Chrome windows ${chrome.map((w) => w.key).join(", ")}`);
            return verdictOf(problems, { expected: "Variant 1 active; Herdr and GitHub Desktop and VS Code at their c4 frames ±2/±4; no Chrome member in Dev; the hotkey cycleVariant line is the positive control for nothing gathered", ok: "back to coding, nothing gathered", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘L on the AW, then ⌃⌥⌘M, the panel's Gather, Done",
      driver: "panel",
      why: "CI is green: the review starts.",
      async run(t, ctx) {
        const { desktop, kh, koko } = live(t);
        await cycleTo(t, ctx, "review");
        const s = await stateNow(t);
        ctx.afterCycle8 = workspaceOf(s, ctx.keys?.chromeB ?? 0)?.number ?? null;
        const desk = await readDesk(t, s);
        // A variant change gathers nothing (explicit-seats decision 3): the review asks for it in the panel.
        // Read right before the panel's key: the cycle's own arming has settled, so what moves next is the panel and the gather.
        ctx.focus8 = { before: (await kh.focused()).window, afterGather: null, after: null };
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "AW" });
        await panelOpen(t);
        ctx.gatherShown = (await kokoWindow(t, "Build mode"))?.buttons.includes("Gather") ?? false;
        await desktop.press("Gather", "Build mode");
        await koko.waitState((x) => devOf(x, ctx).windows.some((w) => w.bundleId === chromeBundle), "a Chrome window in Dev", 3_000);
        ctx.focus8.afterGather = (await kh.focused()).window;
        await desktop.press("Done", "Build mode");
        await settledFrames(t, devOf(await stateNow(t), ctx).windows.map((w) => w.windowID), "electron");
        const chromeA = byKey(await stateNow(t), ctx.keys?.chromeA);
        if (chromeA !== undefined) ctx.chromeA8 = await axFrame(t, chromeA.windowID);
        ctx.focus8.after = (await kh.focused()).window;
      },
      checks: [
        {
          name: "presets01.c8 review-gathers-chrome",
          expect:
            "⌃⌥⌘L alone brings nothing; the Gather brings exactly one Chrome window, the PR page from the hidden Web workspace, into review's stack at the three-window ↕ frames, never Chrome-A from the workspace the laptop shows; the keyboard never goes to the gathered window, and Web keeps its Chrome seat",
          // A variant change gathers nothing and a gather touches no seat (explicit-seats decision 3).
          asBuilt: "docs/spec/build-mode-and-templates.md#Seats: which app goes in which zone",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const dev = devOf(s, ctx);
            const web = webOf(s, ctx);
            const problems: string[] = [];
            if (ctx.afterCycle8 !== ctx.web) problems.push(`after ⌃⌥⌘L alone Chrome-B was in workspace ${ctx.afterCycle8 ?? "none"}, not Web`);
            if (ctx.gatherShown !== true) problems.push("the panel showed no Gather button");
            const joined = dev.windows.filter((w) => w.bundleId === chromeBundle).map((w) => w.key);
            if (!Bun.deepEquals(joined, [ctx.pick])) problems.push(`Dev's Chrome windows are [${joined.join(", ")}], not [${ctx.pick ?? "no gatherPick"}]`);
            if (ctx.pick !== ctx.keys?.chromeB) problems.push(`gatherPick is window ${ctx.pick ?? "none"}, not Chrome-B (${ctx.keys?.chromeB})`);
            if (!inZone(s, byKey(s, ctx.pick), ctx.dev ?? 3, 2)) problems.push(`the gathered window is ${placeOf(s, byKey(s, ctx.pick))}, not in Dev zone 2`);
            problems.push(...(await stackProblems(t, ctx, 3, ctx.split ?? 0.47)));
            const chromeA = byKey(s, ctx.keys?.chromeA);
            if (workspaceOf(s, ctx.keys?.chromeA ?? 0)?.name !== "Ai") problems.push(`Chrome-A is ${placeOf(s, chromeA)}, not in Ai`);
            const aWas = chromeA === undefined ? undefined : ctx.aiFrames?.get(chromeA.windowID);
            if (aWas !== undefined) problems.push(...frameProblem(ctx.chromeA8, aWas, 2, "Chrome-A"));
            // The gather takes the keyboard nowhere: Chrome-B is never the focused window. The panel itself may move focus, which is only a fact.
            const chromeBId = byKey(s, ctx.keys?.chromeB)?.windowID;
            for (const [when, id] of [["after the Gather", ctx.focus8?.afterGather], ["after Done", ctx.focus8?.after]] as const) {
              if (id !== null && id !== undefined && id === chromeBId) problems.push(`the keyboard went to the gathered Chrome-B (window ${id}) ${when}`);
            }
            const facts = ctx.focus8?.after !== ctx.focus8?.before ? [`the keyboard moved from window ${ctx.focus8?.before ?? "none"} to ${ctx.focus8?.after ?? "none"} while the panel was open and closed`] : [];
            if (web.windows.some((w) => w.key === ctx.keys?.chromeB)) problems.push("Web still lists Chrome-B");
            problems.push(...seatProblem(web, 1, [chromeBundle]));
            const v = verdictOf(problems, {
              expected: `Chrome-B in Web after ⌃⌥⌘L; a Gather button; Dev's Chrome windows = [gatherPick] = [Chrome-B] in zone 2, the stack at A(Z(AW, zone 2), 3, i, ↕) by key; Chrome-A in Ai at its start frame ±2; kh focus never on Chrome-B; Web lists no Chrome-B and zone 1 still seats [${chromeBundle}]`,
              ok: "Chrome-B gathered, Chrome-A left alone",
              seenBy: "koko state, kh windows controls, kh windows frame and kh windows focused",
              tolerance: "±2/±4 pt",
              facts,
            });
            const lower = (ctx.keys?.chromeA ?? 0) < (ctx.keys?.chromeB ?? 0);
            return v.status === "PASS" && !lower ? info({ ...v, actual: `${v.actual}; "even with the lower key" not exercised: Chrome-A's key ${ctx.keys?.chromeA} is higher than Chrome-B's ${ctx.keys?.chromeB}` }) : v;
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘L on the AW",
      driver: "hotkey",
      why: "review done, back to coding.",
      async run(t, ctx) {
        await cycleTo(t, ctx, "Variant 1");
      },
      checks: [
        {
          name: "presets01.c9 gathered-chrome-stays",
          expect: "Variant 1 is back and the gathered Chrome stays in Dev's stack, which now holds three windows",
          // Variant 1 has no place and no seat for Chrome-B, and every zone is taken: it shares the zone that overlaps its own most.
          asBuilt: "docs/spec/build-mode-and-templates.md#Variants",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const dev = devOf(s, ctx);
            const problems = [...(activeName(dev) === "Variant 1" ? [] : [`${activeName(dev)} is active`])];
            if (!inZone(s, byKey(s, ctx.keys?.chromeB), ctx.dev ?? 3, 2)) problems.push(`Chrome-B is ${placeOf(s, byKey(s, ctx.keys?.chromeB))}, not in Dev zone 2`);
            problems.push(...(await stackProblems(t, ctx, 3, ctx.split ?? 0.47)));
            return verdictOf(problems, { expected: "Variant 1 active; Chrome-B a Dev member in zone 2; the three windows at A(Z(AW, zone 2), 3, i, ↕) by key", ok: "the gathered Chrome kept, as built", seenBy, tolerance: "±2/±4 pt" });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘⇧<web> on Chrome-B",
      driver: "hotkey",
      why: "the PR page goes back to the docs workspace.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const b = byKey(desk.state, ctx.keys?.chromeB);
        if (b === undefined) throw new Error("no Chrome-B window");
        await focusWindow(t, desk, b.windowID, "AW");
        ctx.preSend = await axFrame(t, b.windowID);
        await postKey(t, desk, `ctrl+alt+cmd+shift+${ctx.web}`, { side: "AW", window: b.windowID });
        await live(t).koko.waitState((s) => workspaceOf(s, b.key)?.number === ctx.web, "Chrome-B in Web", 3_000);
        await settledFrames(t, devOf(await stateNow(t), ctx).windows.map((w) => w.windowID), "electron");
      },
      checks: [
        {
          name: "presets01.c10 chrome-home",
          expect: "Chrome-B is back in Web, in its seat's zone and parked; Dev's stack is back to two where step 4 left it; review still seats Chrome and Variant 1's seats did not change",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const b = byKey(s, ctx.keys?.chromeB);
            // A send keeps every seat, and a seated app's window that joins by a send goes to its seat (owner decision on Issue 10).
            if (!inZone(s, b, ctx.web ?? 4, 1) || b === undefined) problems.push(`Chrome-B is ${placeOf(s, b)}, not in Web zone 1`);
            else problems.push(...(await parkedProblems(t, desk, [b.windowID], "Chrome-B")));
            problems.push(...(await backAtC4(t, ctx)));
            const dev = devOf(s, ctx);
            if (zoneMembers(dev, 2).length !== 2) problems.push(`Dev zone 2 holds ${zoneMembers(dev, 2).length} windows, not 2`);
            if ((variantZones(dev, "review").find((z) => z.number === 2)?.apps ?? []).at(-1) !== chromeBundle) problems.push("review zone 2 no longer seats Chrome last");
            const v1 = variantZones(dev, "Variant 1").map((z) => z.apps);
            if (!Bun.deepEquals(v1, (ctx.seats6 ?? []).map((z) => z.apps))) problems.push(`Variant 1 seats ${JSON.stringify(v1)}`);
            return verdictOf(problems, { expected: `Chrome-B a Web member in zone 1 (its seat), parked; Herdr and the 2-window stack at their c4 frames; review zone 2 seats end with ${chromeBundle}; Variant 1's seats as in c6`, ok: "Chrome-B home, seats kept", seenBy, tolerance: "±2/±4 pt" });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘<web> on the AW",
      driver: "hotkey",
      why: "I check the page landed in the docs workspace.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        await postKey(t, desk, `ctrl+alt+cmd+${ctx.web}`, { side: "AW" });
        await live(t).koko.waitState((s) => shownAt(s, desk, "AW")?.number === ctx.web, "Web shown on the AW", 3_000);
        const b = byKey(await stateNow(t), ctx.keys?.chromeB);
        if (b !== undefined) await settledFrames(t, [b.windowID], "native");
      },
      checks: [
        {
          name: "presets01.c11 chrome-free-in-web",
          expect: "the big screen shows Web, and Chrome-B fills it: its seat caught it when it was sent home",
          // The gather kept Web's seat, so the send home put Chrome-B in Web's Full zone, not free at its old frame.
          asBuilt: "docs/spec/build-mode-and-templates.md#Seats: which app goes in which zone",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            if (shownAt(s, desk, "AW")?.number !== ctx.web) problems.push(`the AW shows ${shownAt(s, desk, "AW")?.name ?? "nothing"}, not Web`);
            const b = byKey(s, ctx.keys?.chromeB);
            if (!inZone(s, b, ctx.web ?? 4, 1) || b === undefined) problems.push(`Chrome-B is ${placeOf(s, b)}, not in Web zone 1`);
            else problems.push(...frameProblem(await axFrame(t, b.windowID), V(desk.AW.d, desk.inset), 2, "Chrome-B"));
            return verdictOf(problems, { expected: `the AW shows Web; Chrome-B in Web zone 1 at V(AW) ±2 (its frame before the send was ${ctx.preSend === undefined ? "not read" : rectText(ctx.preSend)})`, ok: "Chrome-B full in Web, as built", seenBy, tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘F1 on Chrome-B",
      driver: "hotkey",
      why: "full again, as I keep the docs.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const b = byKey(desk.state, ctx.keys?.chromeB);
        if (b === undefined) throw new Error("no Chrome-B window");
        await focusWindow(t, desk, b.windowID, "AW");
        await postKey(t, desk, "ctrl+alt+cmd+f1", { side: "AW", window: b.windowID });
        await settledFrames(t, [b.windowID], "native");
      },
      checks: [
        {
          name: "presets01.c12 web-seat-back",
          expect: "Chrome-B is already in its zone, so nothing changes: it fills the big screen and Web's zone seats Chrome",
          kind: "unchanged",
          handledBy: /^#\d+ putFrontWindowInZone 1\b/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const b = byKey(s, ctx.keys?.chromeB);
            const problems = [...seatProblem(webOf(s, ctx), 1, [chromeBundle])];
            if (!inZone(s, b, ctx.web ?? 4, 1) || b === undefined) problems.push(`Chrome-B is ${placeOf(s, b)}, not in Web zone 1`);
            else problems.push(...frameProblem(await axFrame(t, b.windowID), V(desk.AW.d, desk.inset), 2, "Chrome-B"));
            return verdictOf(problems, { expected: `Chrome-B at V(AW) ±2; Web zone 1 seats [${chromeBundle}]`, ok: "full, seated", seenBy, tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘B on the AW",
      driver: "hotkey",
      why: "back to code.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "AW" });
        await live(t).koko.waitState((s) => shownAt(s, desk, "AW")?.number === ctx.dev, "Dev shown on the AW", 3_000);
        await settledFrames(t, devOf(await stateNow(t), ctx).windows.map((w) => w.windowID), "electron");
      },
      checks: [
        {
          name: "presets01.c13 dev-back",
          expect: "the big screen shows Dev on Variant 1 with Herdr and the stack where step 4 left them, Chrome-B is parked, and the laptop's Ai never moved",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const dev = devOf(s, ctx);
            const problems: string[] = [];
            if (shownAt(s, desk, "AW")?.number !== ctx.dev) problems.push("the AW does not show Dev");
            if (activeName(dev) !== "Variant 1") problems.push(`${activeName(dev)} is active`);
            problems.push(...(await backAtC4(t, ctx)));
            const b = byKey(s, ctx.keys?.chromeB);
            if (b !== undefined) problems.push(...(await parkedProblems(t, desk, [b.windowID], "Chrome-B")));
            problems.push(...framesHeld(ctx.aiFrames ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 1));
            return verdictOf(problems, { expected: "the AW shows Dev, Variant 1 active; Herdr and the stack at their c4 frames; Chrome-B parked; every MacBook window at its start frame ±1", ok: "back to code, Ai untouched", seenBy, tolerance: "±1/±2/±4 pt" });
          },
        },
      ],
    },
  ],
  never: [
    { name: "herdr-untouched", text: "no key, click or focus on Herdr: it moves only by koko" },
    { name: "github-desktop-kept", text: "GitHub Desktop is never quit" },
    { name: "ai-untouched", text: "no step moves Ai's windows on the laptop (c13 compares them with the start)" },
  ],
  leaves:
    'Dev on the AW on Variant 1 at the owner\'s 0.47 (when the drags ran), its stack ↕ seating [GitHub Desktop, VS Code]; the variant "review" (a copy, Chrome seated last in zone 2); Web hidden with Chrome-B full and seated; Ai untouched',
});
