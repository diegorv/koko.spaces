import { after, info, scenario, unsure, type T, type Verdict } from "../../src/dsl/scenario";
import { catalog, spec } from "../../src/drivers/app-catalog";
import type { KhControls } from "../../src/drivers/kh-types";
import type { OwnedWindow } from "../../src/drivers/registry";
import { isParked, rectText, type Fractions } from "../../src/oracles/frames";
import type { KokoState, KWorkspace, Rect } from "../../src/oracles/state";
import { placementMisses } from "../../src/oracles/ui";
import {
  A,
  announcedSince,
  axFrame,
  bindRole,
  borderProblems,
  displayAt,
  droppedFraction,
  edgeDrag,
  focusWindow,
  frameProblem,
  framesHeld,
  framesOn,
  FULL,
  HALVES,
  inZone,
  K,
  kokoPid,
  kokoWindow,
  launchCapMs,
  live,
  midday,
  morning,
  offPlan,
  padding,
  placeOf,
  pollFocus,
  postKey,
  processedSince,
  readDesk,
  expectedLabel,
  rectOf,
  revision,
  roleWindow,
  seatProblem,
  settledFrames,
  shotOf,
  stateNow,
  titlesOf,
  tracked,
  typeInto,
  V,
  verdictOf,
  waitFor,
  waitMs,
  windowFrames,
  wsNumber,
  Z,
  zoneWidthProblem,
  type Desk,
  type EdgeDrag,
  type Side,
} from "../fixtures";

/** What a step found while it ran, for a check judged after the whole run. */
type Found = { problems: string[]; facts: string[] };
type Ctx = {
  prefill?: string;
  typing1?: string | null;
  cycle?: { fronts: (number | null)[]; borders: string[]; frames: Map<number, Rect>; rev: string };
  awBefore?: Map<number, Rect>;
  mbBefore?: Map<number, Rect>;
  allBefore?: Map<number, Rect>;
  claudeSkip?: string;
  c4?: Found;
  d4?: EdgeDrag;
  f4?: number;
  c5?: Found;
  mark6?: number;
  claudeOpenedOn?: Side | null;
  d5?: EdgeDrag;
  aiIds?: number[];
  devIds?: number[];
  prompt6?: KhControls;
  typing8?: string | null;
  chromeB?: OwnedWindow;
  chromeBOn?: Side | null;
  stacked9?: string;
  c11?: Found;
  grab9?: string;
  fallback9?: string;
  mark?: number;
  keyboard10?: string;
  fallback11?: string;
  fallback13?: string;
  c16?: { into: "Chrome-A" | "Chrome-B" | "another window" | "no window"; found: Found };
  c17?: Found;
  skip15?: string;
  dockSide?: Side;
  dockPeerFrames?: Map<number, Rect>;
};

const seenBy = "koko state and kh windows frame";
const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));
const claudeBundle = catalog.claude.bundleId;
const chromeBundle = catalog.chrome.bundleId;
const ghBundle = catalog["github-desktop"].bundleId;
const half = (i: 0 | 1): Fractions => HALVES[i] as Fractions;
const full = FULL[0] as Fractions;
const sameFractions = (zones: { x: number; y: number; width: number; height: number }[], want: Fractions[]): boolean =>
  zones.length === want.length && [...zones].every((z, i) => Math.abs(z.x - (want[i] as Fractions).x) < 1e-6 && Math.abs(z.y - (want[i] as Fractions).y) < 1e-6 && Math.abs(z.width - (want[i] as Fractions).w) < 1e-6 && Math.abs(z.height - (want[i] as Fractions).h) < 1e-6);
const byNumber = <Z extends { number: number }>(zs: Z[]): Z[] => [...zs].sort((a, b) => a.number - b.number);

/** The workspace `side` shows. */
const shownOn = (s: KokoState, desk: Desk, side: Side): KWorkspace | undefined => s.workspaces.find((w) => w.id === s.displays.find((d) => d.id === desk[side].key)?.activeWorkspace);
const showsProblem = (s: KokoState, desk: Desk, side: Side, n: number): string[] => {
  const w = shownOn(s, desk, side);
  return w?.number === n ? [] : [`the ${side} shows ${w === undefined ? "no workspace" : `workspace ${w.number ?? `"${w.name}"`}`}, not ${n}`];
};
const hiddenProblem = (s: KokoState, n: number): string[] => (s.displays.some((d) => d.activeWorkspace === wsNumber(s, n).id) ? [`workspace ${n} is shown`] : []);

/** Claude at `Z(MB, Halves 1)` ±4 and Chrome-A at `Z(MB, Halves 2)` ±2: Ai at 50/50 (c3, c7, c9, c20). */
async function aiHalves(t: T, desk: Desk): Promise<string[]> {
  const s = await stateNow(t);
  const titles = await titlesOf(t);
  const problems: string[] = [];
  const claude = roleWindow(s, "claude");
  const chromeA = roleWindow(s, "chromeA", titles);
  if (claude === undefined) problems.push("no Claude window");
  else problems.push(...frameProblem(await axFrame(t, claude.windowID), Z(desk.MB.d, desk.inset, half(0)), 4, "Claude"));
  if (chromeA === undefined) problems.push("no Chrome-A window");
  else problems.push(...frameProblem(await axFrame(t, chromeA.windowID), Z(desk.MB.d, desk.inset, half(1)), 2, "Chrome-A"));
  return problems;
}

/** Dev at `morning`'s frames on `side`: Herdr in the left half ±2, the ↕ stack by key in the right half ±4 (c15, c21). */
async function devFrames(t: T, desk: Desk, side: Side): Promise<string[]> {
  const s = await stateNow(t);
  const dev = wsNumber(s, 3);
  const problems: string[] = [];
  const herdr = roleWindow(s, "herdr");
  if (!herdr) problems.push("no Herdr window in Dev");
  else problems.push(...frameProblem(await axFrame(t, herdr.windowID), Z(desk[side].d, desk.inset, half(0)), 2, "Herdr"));
  const z2 = dev.zones.find((z) => z.number === 2);
  const stack = dev.windows.filter((w) => w.zone === z2?.id).sort((a, b) => a.key - b.key);
  const zone = Z(desk[side].d, desk.inset, half(1));
  if (!stack.some(w => w.bundleId === ghBundle)) problems.push("GitHub Desktop missing from Dev's right stack");
  for (const [i, m] of stack.entries()) {
    const want = A(zone, stack.length, i, "vertical", padding(t));
    if (m.bundleId === ghBundle) want.width = Math.max(want.width, spec("github-desktop").minWidth ?? 0);
    problems.push(...frameProblem(await axFrame(t, m.windowID), want, 4, `${m.app ?? m.bundleId} (key ${m.key})`));
  }
  return problems;
}

/** Each of `ids` parked: off every display but 2 pt or less on one axis. */
async function parkedProblems(t: T, desk: Desk, ids: number[], what: string): Promise<string[]> {
  const macs = desk.displays.map((d) => ({ uuid: d.uuid ?? "", cgId: d.cgId ?? 0, main: d.main, name: d.name, frame: rectOf(d.frame), visible: rectOf(d.visible) }));
  const out: string[] = [];
  for (const id of ids) {
    const f = await axFrame(t, id);
    if (!isParked(f, macs)) out.push(`${what}'s window ${id} is visible at ${rectText(f)}`);
  }
  return out;
}

/** The `#n activated` lines from `mark` that changed what a display shows. */
const switchesSince = (t: T, mark: number): string[] =>
  processedSince(t, mark, /^#\d+ activated\b/).flatMap((l) => (l.event.type === "processed" && l.event.shownBefore !== undefined && !Bun.deepEquals(l.event.shownBefore, l.event.shownAfter) ? [l.message] : []));

/** The status item's label for the workspaces shown, main display first, against koko's (P06 may hide it). */
async function labelProblems(t: T, want: string): Promise<{ problems: string[]; fact?: string }> {
  const labels = (await live(t).desktop.menu()).labels;
  if (labels.length === 0) return { problems: [], fact: "the status item's label is not readable (P06)" };
  return { problems: labels[0] === want ? [] : [`the status item reads "${labels[0]}", not "${want}"`] };
}

/** A judged verdict that becomes CHECK, with the reason, when the gesture took its fallback. */
const withFallback = (v: Verdict, reason: string | undefined): Verdict => (reason === undefined || v.status !== "PASS" ? v : unsure({ ...v, actual: `${v.actual}; ${reason}` }));

/** The window in front once it is not `from`, within `capMs`, else null. */
async function frontLeaves(t: T, from: number | null, capMs: number): Promise<number | null> {
  const r = await waitFor(t, async () => {
    const w = (await live(t).kh.focused()).window;
    return w !== null && w !== from ? w : undefined;
  }, capMs, "the front window to change");
  return r.ok ? r.value : null;
}

/** ⌘` posted to Chrome's pid only, with kh checking that `from` is the window in front. No other app gets ⌘`. */
async function cmdGrave(t: T, from: number, chromePid: number): Promise<void> {
  await live(t).kh.press("cmd+grave", { pid: chromePid, window: { id: from } });
}

/** The build panel, after ⌃⌥⌘M or a new workspace's Create. */
async function panelOpen(t: T, after: string): Promise<void> {
  if (!(await waitFor(t, () => kokoWindow(t, "Build mode"), 3_000, "the build panel")).ok) throw new Error(`no Build mode window after ${after}`);
}

export default scenario<Ctx>({
  id: "day-02",
  title: "A focus hour with Claude alone, back to 50/50; docs in a second Chrome window on the big screen",
  story:
    "After the morning desk: an hour with Claude alone on the laptop in a Focus variant, then back to 50/50; Claude hangs and restarts while Chrome gets more room; a ⌃⌥⌘N by mistake is cancelled; the docs get a Web workspace on the big screen with a second, maximized Chrome; then the owner moves between the two Chrome windows, GitHub Desktop, a link from Claude and the Dock, and ends with Dev back on the big screen.",
  catches:
    "A variant that is not kept or not restored, a cycle that moves windows, a restarted app that takes its old size instead of what is left of its zone, a cancelled workspace that leaves its number taken, a maximized window over the bar, a second Chrome window that moves the first, ⌘` or a link that switches a desk while a window of the app is shown, an activation with the big screen focused that does not bring the code back, and a Dock click that shows its workspace on the wrong screen.",
  tags: ["day", "full"],
  start: after("day-01", morning),
  // The Dock click shows Dev on the display containing the clicked tile; the final hotkey returns Dev to the AW.
  mayMove: Object.values(catalog).map((r) => r.bundleId),
  context: () => ({}),
  steps: [
    {
      text: "A focus hour: a Focus variant with Claude alone",
      driver: "panel",
      why: "For a deep-work hour I want Claude filling the laptop, and the 50/50 back afterwards.",
      async run(t, ctx) {
        const { apps, desktop, kh, koko } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("claude"));
        if (!(await pollFocus(t, desk, "MB"))) throw new Error("focus did not move to the MacBook after activating Claude");
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "MB" });
        await panelOpen(t, "⌃⌥⌘M");
        await desktop.press("New variant…", "Build mode");
        const prompt = await waitFor(t, () => kokoWindow(t, "New variant"), 3_000, "the New variant prompt");
        if (!prompt.ok) throw new Error('no "New variant" prompt after New variant…');
        ctx.prefill = prompt.value.fields[0]?.value;
        ctx.typing1 = await typeInto(t, "Focus", "New variant");
        await kh.pressButton(await kokoPid(t), "New variant", "Add");
        if (!(await koko.waitState((s) => wsNumber(s, desk.ai).variants.some((v) => v.name === "Focus" && v.active), "the Focus variant active", 3_000)).ok) throw new Error("no active Focus variant after Add");
        await desktop.press("Full", "Build mode");
        await desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "day02.c1 focus-variant-full",
          expect: "Ai has a second variant, Focus, active and Full, Claude and Chrome both fill the laptop and are seated there, and Variant 1 still holds the 50/50",
          async judge(t, ctx) {
            const desk = await readDesk(t);
            await live(t).koko.waitState((s) => wsNumber(s, desk.ai).zones.length === 1, "Ai at one zone", 3_000);
            const s = await stateNow(t);
            const ai = wsNumber(s, desk.ai);
            const problems: string[] = [];
            const names = ai.variants.map((v) => v.name);
            if (!Bun.deepEquals(names, ["Variant 1", "Focus"])) problems.push(`Ai's variants are [${names.join(", ")}]`);
            if (ai.variants.find((v) => v.active)?.name !== "Focus") problems.push("Focus is not the active variant");
            if (!sameFractions(byNumber(ai.zones), FULL)) problems.push("Ai's zones are not Full");
            const titles = await titlesOf(t);
            const claude = roleWindow(s, "claude");
            const chromeA = roleWindow(s, "chromeA", titles);
            const zone = Z(desk.MB.d, desk.inset, full);
            if (claude !== undefined) problems.push(...frameProblem(await axFrame(t, claude.windowID), zone, 4, "Claude"));
            if (chromeA !== undefined) problems.push(...frameProblem(await axFrame(t, chromeA.windowID), zone, 2, "Chrome-A"));
            problems.push(...seatProblem(ai, 1, [claudeBundle, chromeBundle]));
            const v1 = ai.variants.find((v) => v.name === "Variant 1");
            const v1z = byNumber(v1?.zones ?? []);
            if (!sameFractions(v1z, HALVES)) problems.push("Variant 1 is not Halves");
            if (!Bun.deepEquals(v1z.map((z) => z.apps), [[claudeBundle], [chromeBundle]])) problems.push(`Variant 1 seats ${JSON.stringify(v1z.map((z) => z.apps))}`);
            const front = (await live(t).kh.focused()).window;
            const facts = [
              `in front: ${front === claude?.windowID ? "Claude" : front === chromeA?.windowID ? "Chrome-A" : `window ${front ?? "none"}`}`,
              `the prompt was pre-filled "${ctx.prefill ?? "?"}"`,
              ...(ctx.typing1 === null || ctx.typing1 === undefined ? [] : [ctx.typing1]),
            ];
            return verdictOf(problems, {
              expected: `variants [Variant 1, Focus], Focus active with Full; Claude at Z(MB, Full) ±4, Chrome-A ±2; Focus zone 1 seats [${claudeBundle}, ${chromeBundle}]; Variant 1 Halves seating Claude | Chrome`,
              ok: "Claude alone, the 50/50 kept",
              seenBy,
              tolerance: "±4 pt",
              facts,
              shot: await shotOf(t, "day02-c1-claude-alone", desk, "MB"),
            });
          },
        },
      ],
    },
    {
      text: "Peek at the docs and back",
      driver: "hotkey",
      why: "I peek at the docs without leaving the focus layout.",
      async run(t, ctx) {
        const { events } = live(t);
        const desk = await readDesk(t);
        const claude = await bindRole(t, "claude");
        const chromeA = await bindRole(t, "chromeA");
        await focusWindow(t, desk, claude.windowID, "MB");
        const frames = new Map<number, Rect>();
        for (const id of [claude.windowID, chromeA.windowID]) frames.set(id, await axFrame(t, id));
        ctx.cycle = { fronts: [claude.windowID], borders: [], frames, rev: await revision(t) };
        for (let i = 0; i < 2; i++) {
          const front = ctx.cycle.fronts.at(-1) ?? null;
          const mark = events.mark();
          await postKey(t, desk, "ctrl+alt+cmd+c", { side: "MB", window: front ?? undefined });
          if (!(await events.waitFor(/^#\d+ cycleZone\b/, { after: mark, capMs: 3_000 }))) throw new Error(`koko logged no cycleZone line after press ${i + 1}`);
          const next = await frontLeaves(t, front, 2_000);
          ctx.cycle.fronts.push(next);
          if (next !== null) ctx.cycle.borders.push(...(await borderProblems(t, next, `window ${next}`)));
        }
      },
      checks: [
        {
          name: "day02.c2 peek-raises-only",
          expect: "the front window goes Chrome, then Claude, with its border each time, and nothing moves",
          kind: "unchanged",
          handledBy: /^#\d+ cycleZone\b/,
          async judge(t, ctx) {
            const c = ctx.cycle;
            if (c === undefined) return info({ expected: "", actual: "not run", seenBy });
            const s = await stateNow(t);
            const claude = roleWindow(s, "claude")?.windowID ?? null;
            const chromeA = roleWindow(s, "chromeA", await titlesOf(t))?.windowID ?? null;
            const want = [claude, chromeA, claude];
            const problems: string[] = [];
            if (!Bun.deepEquals(c.fronts, want)) problems.push(`the front windows were ${c.fronts.join(" → ")}, not ${want.join(" → ")}`);
            const now = new Map<number, Rect>();
            for (const id of c.frames.keys()) now.set(id, await axFrame(t, id));
            problems.push(...framesHeld(c.frames, now, 1), ...c.borders);
            return verdictOf(problems, { expected: `fronts Claude → Chrome-A → Claude (${want.join(" → ")}); frames ±1; border(front) after each press`, ok: "raised in turn, nothing moved", seenBy: "kh windows focused, kh windows frame and kh windows list", tolerance: "±1 pt" });
          },
        },
      ],
    },
    {
      text: "Back to 50/50",
      driver: "hotkey",
      why: "The focus hour is over.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.awBefore = framesOn(desk, await windowFrames(t), "AW");
        await postKey(t, desk, "ctrl+alt+cmd+l", { side: "MB" });
      },
      checks: [
        {
          name: "day02.c3 back-to-halves",
          expect: "Variant 1 is active again and Claude and Chrome are each back on their own side; the big screen does not move",
          async judge(t, ctx) {
            const desk = await readDesk(t);
            await live(t).koko.waitState((s) => wsNumber(s, desk.ai).variants.find((v) => v.active)?.name === "Variant 1", "Variant 1 active", 3_000);
            const s = await stateNow(t);
            const problems: string[] = [];
            const active = wsNumber(s, desk.ai).variants.find((v) => v.active)?.name;
            if (active !== "Variant 1") problems.push(`the active variant is ${active ?? "none"}`);
            const settled = await settledFrames(t, wsNumber(s, desk.ai).windows.map((w) => w.windowID), "electron");
            if (!settled.still) problems.push(`Ai's windows still moving after ${settled.ms} ms`);
            problems.push(...(await aiHalves(t, desk)));
            problems.push(...framesHeld(ctx.awBefore ?? new Map(), framesOn(desk, await windowFrames(t), "AW"), 1));
            return verdictOf(problems, { expected: "active Variant 1; Claude at Z(MB, Halves 1) ±4, Chrome-A at Z(MB, Halves 2) ±2, each on its own side (bug #12); AW frames ±1", ok: "50/50 again", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "Claude hangs: I quit it, widen Chrome meanwhile, and open Claude again",
      driver: "app",
      why: "Claude hung; while it restarts I give the docs more room, and Claude should fill what is left of its half, not its old size.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const { apps, koko, kh, events } = live(t);
        const ran = (await kh.appList()).some((a) => a.bundle === claudeBundle);
        // Owner decision 2: an owner Claude cannot pass its unsaved-work check, so nothing is quit. A Claude the
        // suite launched is quit, and the driver then answers that none runs.
        const out = await apps.ensureNotRunning("claude");
        if (!("quit" in out) || (!out.quit && !ran)) {
          ctx.claudeSkip = "check" in out || "skipped" in out ? `not run: Claude is yours (owner decision 2); ${"check" in out ? out.check : out.skipped}` : "not run: Claude was not running";
          t.note(ctx.claudeSkip);
          return;
        }
        const gone = await koko.waitState((s) => roleWindow(s, "claude") === undefined, "no Claude window in koko state", 3_000);
        const s = await stateNow(t);
        ctx.c4 = { problems: [...(gone.ok ? [] : ["a Claude window is still in koko state 3 s after the quit"]), ...seatProblem(wsNumber(s, desk.ai), 1, [claudeBundle])], facts: [] };

        const chromeA = await bindRole(t, "chromeA");
        ctx.d4 = await edgeDrag(t, desk, "MB", chromeA.windowID, "left", 0.45);
        const f = droppedFraction(desk, "MB", ctx.d4);
        if (f !== null) {
          ctx.f4 = f;
          await events.waitFor(/^#\d+ pointer\b/, { after: ctx.d4.mark, capMs: 3_000 });
          await settledFrames(t, [chromeA.windowID], "native");
          const now = await stateNow(t);
          const ai = wsNumber(now, desk.ai);
          const problems: string[] = [];
          const z1 = ai.zones.find((z) => z.number === 1);
          if (z1 === undefined || Math.abs(z1.width - f) > 0.003) problems.push(`zone 1 width ${z1?.width}, the drop ${f.toFixed(4)}`);
          problems.push(...frameProblem(await axFrame(t, chromeA.windowID), Z(desk.MB.d, desk.inset, { x: f, y: 0, w: 1 - f, h: 1 }), 2, "Chrome-A"));
          const focus = ai.variants.find((v) => v.name === "Focus");
          if (focus === undefined || !sameFractions(byNumber(focus.zones), FULL)) problems.push("the Focus variant is not Full");
          ctx.c5 = { problems, facts: [] };
        }

        ctx.mark6 = events.mark();
        t.note(await apps.reopen("claude"));
        // The first frame the new window shows, read before koko tracks and reseats it. No Claude ran since the
        // quit, so any Claude window is the new one.
        const first = await waitFor(t, async () => (await kh.windows()).find((x) => x.bundle === claudeBundle && x.layer === 0 && x.onscreen), launchCapMs("claude"), "a new Claude window");
        if (first.ok) ctx.claudeOpenedOn = displayAt(desk, rectOf(first.value.frame));
        await koko.waitState((x) => roleWindow(x, "claude") !== undefined, "a new Claude window in koko state", launchCapMs("claude"));
      },
      checks: [
        {
          name: "day02.c4 claude-forgotten",
          expect: "within 3 s of the quit no Claude window is left in koko, and Ai's left half still seats Claude",
          asBuilt: "docs/spec/windows-come-and-go.md#An app that quits: every window is forgotten",
          async judge(_t, ctx) {
            const expected = `no Claude window in state within 3 s; Ai zone 1 seats [${claudeBundle}]`;
            if (ctx.claudeSkip !== undefined) return info({ expected, actual: ctx.claudeSkip, seenBy: "the unsaved-work check" });
            return verdictOf(ctx.c4?.problems ?? ["not run"], { expected, ok: "forgotten, the seat kept", seenBy });
          },
        },
        {
          name: "day02.c5 split-while-closed",
          expect: "with Claude closed, the line lands where Chrome's edge was dropped and Chrome fills the rest; the Focus variant stays Full",
          async judge(_t, ctx) {
            const expected = "zone 1 width f ±0.003 (f from the dropped edge); Chrome-A at Z(MB, (f, 0, 1−f, 1)) ±2; Focus still Full";
            if (ctx.claudeSkip !== undefined) return info({ expected, actual: ctx.claudeSkip, seenBy: "the unsaved-work check" });
            if (ctx.f4 === undefined) return unsure({ expected, actual: ctx.d4?.skip ?? "the drag reported no dropped frame", seenBy: "kh mouse drag" });
            const v = verdictOf(ctx.c5?.problems ?? ["not measured"], { expected, ok: `the line at ${ctx.f4.toFixed(4)}`, seenBy: "kh mouse drag, koko state and kh windows frame", tolerance: "±0.003 of the dropped edge" });
            return offPlan(v, ctx.f4, 0.45);
          },
        },
        {
          name: "day02.c6 claude-reseated",
          expect: "the new Claude window goes to Ai's left half by itself and fills what is left of it, not its old half",
          async judge(t, ctx) {
            const desk = await readDesk(t);
            const expected = "within the P12 cap, Claude in Ai zone 1 at Z(MB, (0, 0, f, 1)) ±4; from the AW also focusedDisplay MB; a Claude HUD only when round(f·V.w) < minW(claude) − 4";
            if (ctx.claudeSkip !== undefined) return info({ expected, actual: ctx.claudeSkip, seenBy: "the unsaved-work check" });
            const f = ctx.f4;
            if (f === undefined) return unsure({ expected, actual: ctx.d4?.skip ?? "no split to judge against", seenBy: "kh mouse drag" });
            const seated = await live(t).koko.waitState((s) => inZone(s, roleWindow(s, "claude"), desk.ai, 1), "Claude in Ai zone 1", launchCapMs("claude"));
            const s = await stateNow(t);
            const claude = roleWindow(s, "claude");
            const problems: string[] = [];
            if (!seated.ok || claude === undefined) problems.push(`Claude is ${placeOf(s, claude)}`);
            else problems.push(...frameProblem(await axFrame(t, claude.windowID), Z(desk.MB.d, desk.inset, { x: 0, y: 0, w: f, h: 1 }), 4, "Claude"));
            if (ctx.claudeOpenedOn === "AW" && s.focusedDisplay !== desk.MB.key) problems.push(`focusedDisplay ${s.focusedDisplay}, not the MacBook`);
            const v = V(desk.MB.d, desk.inset);
            const minW = spec("claude").minWidth;
            const due = minW !== null && Math.round(f * v.width) < minW - 4;
            const announced = announcedSince(t, ctx.mark6 ?? 0).includes(desk.MB.d.name);
            if (announced !== due) problems.push(due ? "no Claude HUD although Claude does not fit" : "a HUD came although Claude fits");
            const facts = [`Claude first appeared on ${ctx.claudeOpenedOn ?? "no display"}${ctx.claudeOpenedOn === "AW" ? ": the daily-workflow-gaps Issue 18 path" : ""}`];
            return verdictOf(problems, { expected, ok: `Claude seated at ${Math.round(f * v.width)} pt wide`, seenBy, tolerance: "±4 pt", facts });
          },
        },
      ],
    },
    {
      text: "Claude is back, so it gets its half again",
      driver: "drag",
      why: "With Claude back I want the even split again.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        ctx.d5 = await edgeDrag(t, desk, "MB", (await bindRole(t, "chromeA")).windowID, "left", 0.49);
        if (ctx.d5.drag !== undefined) await live(t).events.waitFor(/^#\d+ pointer\b/, { after: ctx.d5.mark, capMs: 3_000 });
      },
      checks: [
        {
          name: "day02.c7 half-again",
          expect: "the line snaps to exactly half and both windows are back at their 50/50 frames",
          async judge(t, ctx) {
            const expected = "zone 1 width exactly 0.5; Claude at Z(MB, Halves 1) ±4, Chrome-A at Z(MB, Halves 2) ±2 (c3's frames)";
            if (ctx.d5?.drag === undefined) return unsure({ expected, actual: ctx.d5?.skip ?? "no drag", seenBy: "kh mouse drag" });
            const desk = await readDesk(t);
            await settledFrames(t, wsNumber(desk.state, desk.ai).windows.map((w) => w.windowID), "electron");
            const problems = [...zoneWidthProblem(wsNumber(desk.state, desk.ai), 1, 0.5), ...(await aiHalves(t, desk))];
            return verdictOf(problems, { expected, ok: "exactly half", seenBy, tolerance: "|Δ| < 1e-6 for the magnet" });
          },
        },
      ],
    },
    {
      text: "⌃⌥⌘N by mistake on the laptop",
      driver: "hotkey",
      why: "I hit ⌃⌥⌘N by mistake.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        await focusWindow(t, desk, (await bindRole(t, "claude")).windowID, "MB");
        ctx.awBefore = framesOn(desk, await windowFrames(t), "AW");
        ctx.aiIds = wsNumber(desk.state, desk.ai).windows.map((w) => w.windowID);
        await postKey(t, desk, "ctrl+alt+cmd+n", { side: "MB" });
        const prompt = await waitFor(t, () => kokoWindow(t, "New workspace"), 3_000, "the New workspace prompt");
        if (prompt.ok) ctx.prompt6 = prompt.value;
      },
      checks: [
        {
          name: "day02.c8 accidental-new",
          expect: 'workspace 4 "Workspace 4" shows on the laptop with Ai parked, its name prompt a quarter down the laptop, and the big screen untouched',
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const w4 = s.workspaces.find((w) => w.number === 4);
            if (w4 === undefined) problems.push("no workspace 4");
            else {
              if (w4.name !== "Workspace 4") problems.push(`workspace 4 is "${w4.name}"`);
              problems.push(...showsProblem(s, desk, "MB", 4));
            }
            problems.push(...(await parkedProblems(t, desk, ctx.aiIds ?? [], "Ai")));
            const p = ctx.prompt6;
            if (p?.frame === null || p === undefined) problems.push("no New workspace window of koko's pid with a frame");
            else problems.push(...placementMisses(rectOf(p.frame), K(desk.MB.d), "prompt"));
            problems.push(...framesHeld(ctx.awBefore ?? new Map(), framesOn(desk, await windowFrames(t), "AW"), 1));
            return verdictOf(problems, { expected: '4 "Workspace 4" shown on MB; Ai\'s windows parked; the prompt at promptTop(K(MB)) centred ±2; AW frames ±1', ok: "a new workspace on the laptop", seenBy: "koko state, kh windows controls and kh windows frame", tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "Back out with Cancel",
      driver: "panel",
      why: "I back out.",
      async run(t) {
        // Cancel stands in for Esc, which is never posted (spec, implementer decisions).
        await live(t).kh.pressButton(await kokoPid(t), "New workspace", "Cancel");
      },
      checks: [
        {
          name: "day02.c9 cancelled",
          expect: "workspace 4 is gone, the laptop shows Ai at 50/50 again, and the big screen did not move",
          kind: "unchanged",
          handledBy: /^#\d+ cancelNewWorkspace\b/,
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => !s.workspaces.some((w) => w.number === 4), "workspace 4 gone", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            if (s.workspaces.some((w) => w.number === 4)) problems.push("workspace 4 is still there");
            problems.push(...showsProblem(s, desk, "MB", desk.ai));
            await settledFrames(t, ctx.aiIds ?? [], "electron");
            problems.push(...(await aiHalves(t, desk)));
            problems.push(...framesHeld(ctx.awBefore ?? new Map(), framesOn(desk, await windowFrames(t), "AW"), 1));
            return verdictOf(problems, { expected: "no workspace 4; MB shows Ai with c7's frames ±2/±4; AW frames ±1", ok: "backed out", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "The docs get their own workspace on the big screen",
      driver: "hotkey",
      why: "I read the docs on the big screen, next to my code.",
      async run(t, ctx) {
        const { apps, desktop, kh } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("vscode"));
        if (!(await pollFocus(t, desk, "AW"))) await focusWindow(t, desk, (await bindRole(t, "vscode")).windowID, "AW");
        ctx.mbBefore = framesOn(desk, await windowFrames(t), "MB");
        ctx.devIds = wsNumber(desk.state, 3).windows.map((w) => w.windowID);
        await postKey(t, desk, "ctrl+alt+cmd+n", { side: "AW" });
        if (!(await waitFor(t, () => kokoWindow(t, "New workspace"), 3_000, "the New workspace prompt")).ok) throw new Error("no New workspace prompt after ⌃⌥⌘N");
        ctx.typing8 = await typeInto(t, "Web", "New workspace");
        await kh.pressButton(await kokoPid(t), "New workspace", "Create");
        await panelOpen(t, "Create");
        // Build mode stays on: step 9 places Chrome-B while building, so it seats, and presses Done after.
        await desktop.press("Full", "Build mode");
      },
      checks: [
        {
          name: "day02.c10 web-on-aw",
          expect: 'workspace 4 "Web" (the cancelled number, reused) shows on the big screen with one full zone, Dev is parked, and the laptop does not move',
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => s.workspaces.some((w) => w.number === 4 && w.name === "Web" && w.zones.length === 1), 'workspace 4 "Web" with one zone', 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const web = s.workspaces.find((w) => w.number === 4);
            if (web?.name !== "Web") problems.push(`workspace 4 is ${web === undefined ? "missing" : `"${web.name}"`}`);
            else if (!sameFractions(byNumber(web.zones), FULL)) problems.push("Web's zones are not Full");
            problems.push(...showsProblem(s, desk, "AW", 4));
            problems.push(...(await parkedProblems(t, desk, ctx.devIds ?? [], "Dev")));
            problems.push(...framesHeld(ctx.mbBefore ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 1));
            const label = await labelProblems(t, expectedLabel(desk, [desk.ai, "Ai"], [4, "Web"]));
            problems.push(...label.problems);
            const facts = [ctx.typing8, label.fact].filter((x): x is string => typeof x === "string");
            return verdictOf(problems, { expected: '4 "Web" on the AW, Full; Dev\'s windows parked; MB frames ±1; the main-first status label', ok: "Web on the big screen", seenBy: "koko state, kh windows frame and the status item", tolerance: "±1 pt", facts });
          },
        },
      ],
    },
    {
      text: "Chrome for the docs, maximized with many tabs",
      driver: "app",
      why: "My docs Chrome is usually maximized with a full tab strip, so I snap it with the key.",
      async run(t, ctx) {
        const { apps, kh, desktop } = live(t);
        const desk = await readDesk(t);
        const owned = await apps.newWindow("chrome", "B");
        ctx.chromeB = owned;
        const k = await tracked(t, owned.cg, launchCapMs("chrome"));
        if (k === null) throw new Error(`koko did not track Chrome-B (window ${owned.cg})`);
        ctx.chromeBOn = displayAt(desk, await axFrame(t, owned.cg));
        if (ctx.chromeBOn === "AW") {
          await apps.chromeTabs("B", 24);
          // The frame the zoom button gives: macOS's visible frame, which runs under koko's bar inset.
          const kAw = K(desk.AW.d);
          await kh.setFrame(owned.cg, { x: kAw.x, y: kAw.y, w: kAw.width, h: kAw.height });
          const set = (await settledFrames(t, [owned.cg], "native")).frames.get(owned.cg);
          const v = V(desk.AW.d, desk.inset);
          const problems: string[] = [];
          if (set === undefined) problems.push("Chrome-B has no AX frame after the set");
          else {
            if (Math.abs(set.y - v.y) > 2) problems.push(`Chrome-B's top is ${set.y}, not ${v.y} ±2`);
            if (Math.abs(set.x - kAw.x) > 2 || Math.abs(set.width - kAw.width) > 2) problems.push(`Chrome-B's x and width are ${set.x}, ${set.width}, not ${kAw.x}, ${kAw.width} ±2`);
            if (set.height > v.height + 2) problems.push(`Chrome-B is ${set.height} tall, over ${v.height}`);
          }
          ctx.c11 = { problems, facts: set === undefined ? [] : [`after the set: ${rectText(set)}`] };
          // A diagnostic only: nothing is pressed (R1 §0.6).
          try {
            const g = await kh.grab(owned.cg, "titlebar");
            ctx.grab9 = g.point === null ? "kh found no safe title-bar point" : `kh's title-bar point (${g.point.x}, ${g.point.y}) on ${g.role ?? "?"}`;
          } catch (e) {
            ctx.grab9 = `kh windows grab: ${message(e)}`;
          }
          await focusWindow(t, desk, owned.cg, "AW");
          await postKey(t, desk, "ctrl+alt+cmd+f1", { side: "AW", window: owned.cg });
        } else {
          // Ai seats Chrome, so the window opened on the MacBook is stacked on Chrome-A (R2 B4).
          const s = await stateNow(t);
          ctx.stacked9 = inZone(s, s.workspaces.flatMap((w) => w.windows).find((w) => w.windowID === owned.cg), desk.ai, 2) ? "stacked on Chrome-A in Ai zone 2" : placeOf(s, s.workspaces.flatMap((w) => w.windows).find((w) => w.windowID === owned.cg));
          let from: { x: number; y: number } | null = null;
          try {
            from = (await kh.grab(owned.cg, "titlebar")).point;
          } catch (e) {
            t.note(`kh windows grab ${owned.cg} --kind titlebar: ${message(e)}`);
          }
          const v = V(desk.AW.d, desk.inset);
          if (from === null) ctx.fallback9 = "drag not exercised: no safe point on Chrome's tab strip (P07)";
          else {
            try {
              // A crossing onto the AW while Web is being built: the drop seats Chrome in Web zone 1.
              await kh.drag({ window: owned.cg, from, to: { x: v.x + v.width / 2, y: v.y + v.height / 2 }, kind: "move", watchPid: await kokoPid(t) });
            } catch (e) {
              ctx.fallback9 = `drag not exercised: ${message(e)}`;
            }
          }
          if (ctx.fallback9 !== undefined) {
            t.note(ctx.fallback9);
            const r = await live(t).koko.send(4, k.key);
            if (!r.reply.ok) throw new Error(`koko send 4 --window ${k.key} answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
            await focusWindow(t, desk, owned.cg, "AW");
            await postKey(t, desk, "ctrl+alt+cmd+f1", { side: "AW", window: owned.cg });
          }
          await apps.chromeTabs("B", 24);
        }
        await desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "day02.c11 below-the-bar",
          expect: "a maximized Chrome window on the big screen ends with its top at the bar's edge, its x and width kept",
          kind: "unchanged",
          handledBy: /^#\d+ observed/,
          async judge(_t, ctx) {
            const expected = "after the AX set to K(AW): top at V(AW).y ±2, x and width kept, height at most V(AW).h";
            if (ctx.chromeBOn !== "AW") return info({ expected, actual: "not exercised: Chrome opened on the MacBook", seenBy: "kh windows frame" });
            return verdictOf(ctx.c11?.problems ?? ["not measured"], { expected, ok: "below the bar", seenBy: "kh windows frame", tolerance: "±2 pt", facts: ctx.c11?.facts });
          },
        },
        {
          name: "day02.c12 chrome-b-full",
          expect: "Chrome-B fills Web and is seated there, while Chrome-A stays in Ai's right half with its seat",
          async judge(t, ctx) {
            const cg = ctx.chromeB?.cg;
            await live(t).koko.waitState((s) => inZone(s, s.workspaces.flatMap((w) => w.windows).find((w) => w.windowID === cg), 4, 1), "Chrome-B in Web zone 1", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const b = s.workspaces.flatMap((w) => w.windows).find((w) => w.windowID === cg);
            const problems: string[] = [];
            if (!inZone(s, b, 4, 1) || cg === undefined) problems.push(`Chrome-B is ${placeOf(s, b)}`);
            else problems.push(...frameProblem(await axFrame(t, cg), Z(desk.AW.d, desk.inset, full), 2, "Chrome-B"));
            problems.push(...seatProblem(wsNumber(s, 4), 1, [chromeBundle]));
            const a = roleWindow(s, "chromeA", await titlesOf(t));
            if (!inZone(s, a, desk.ai, 2) || a === undefined) problems.push(`Chrome-A is ${placeOf(s, a)}`);
            else problems.push(...frameProblem(await axFrame(t, a.windowID), Z(desk.MB.d, desk.inset, half(1)), 2, "Chrome-A"));
            problems.push(...seatProblem(wsNumber(s, desk.ai), 2, [chromeBundle]));
            const facts = [`Chrome-B opened on ${ctx.chromeBOn ?? "no display"}`, ...(ctx.stacked9 === undefined ? [] : [`on the MacBook it was ${ctx.stacked9}`]), ...(ctx.grab9 === undefined ? [] : [`grab diagnostic: ${ctx.grab9}`])];
            const v = verdictOf(problems, { expected: `Chrome-B in Web zone 1 at Z(AW, Full) ±2, Web zone 1 seats [${chromeBundle}]; Chrome-A in Ai zone 2 ±2, Ai zone 2 seats [${chromeBundle}]`, ok: "the docs Chrome fills Web", seenBy, tolerance: "±2 pt", facts });
            return withFallback(v, ctx.fallback9);
          },
        },
      ],
    },
    {
      text: "Two Chrome windows, one app",
      driver: "app",
      why: "I switch to Chrome; with a window on each screen nothing should move.",
      async run(t, ctx) {
        const { apps, kh, events } = live(t);
        ctx.allBefore = await windowFrames(t);
        ctx.mark = events.mark();
        t.note(await apps.activate("claude"));
        t.note(await apps.activate("chrome"));
        await waitMs(t, 500);
        const s = await stateNow(t);
        const front = (await kh.focused()).window;
        const titles = await titlesOf(t);
        ctx.keyboard10 = front === roleWindow(s, "chromeA", titles)?.windowID ? "Chrome-A" : front === roleWindow(s, "chromeB", titles)?.windowID ? "Chrome-B" : `window ${front ?? "none"}`;
      },
      checks: [
        {
          name: "day02.c13 two-chromes-nothing-moves",
          expect: "activating Claude and then Chrome switches nothing and moves nothing on either screen",
          kind: "unchanged",
          handledBy: /^#\d+ activated\b/,
          async judge(t, ctx) {
            const problems = switchesSince(t, ctx.mark ?? 0).map((l) => `an activated line switched: ${l}`);
            problems.push(...framesHeld(ctx.allBefore ?? new Map(), await windowFrames(t), 1));
            return verdictOf(problems, { expected: "no activated line has a shown part; every frame on both displays ±1 (D6-01)", ok: "nothing moved", seenBy: "koko's events log and kh windows list", tolerance: "±1 pt", facts: [`${ctx.keyboard10 ?? "no window"} got the keyboard`] });
          },
        },
      ],
    },
    {
      text: "⌘` to the Chrome window on the other screen",
      driver: "hotkey",
      why: "I flip to my other Chrome window with ⌘`.",
      async run(t, ctx) {
        const { kh, events } = live(t);
        const desk = await readDesk(t);
        const a = await bindRole(t, "chromeA");
        const b = await bindRole(t, "chromeB");
        await focusWindow(t, desk, a.windowID, "MB");
        ctx.allBefore = await windowFrames(t);
        ctx.mark = events.mark();
        await cmdGrave(t, a.windowID, a.pid);
        if ((await frontLeaves(t, a.windowID, 2_000)) === null) {
          ctx.fallback11 = "⌘` not exercised: Chrome ignored the pid-posted key";
          t.note(ctx.fallback11);
          await kh.focus(b.windowID);
        }
        await pollFocus(t, desk, "AW");
      },
      checks: [
        {
          name: "day02.c14 cmd-grave-shown-sibling",
          expect: "Chrome-B on the big screen takes the keyboard and the big screen the focus, and nothing switches or moves",
          kind: "unchanged",
          handledBy: /^#\d+ activated\b/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const b = roleWindow(s, "chromeB", await titlesOf(t));
            const front = (await live(t).kh.focused()).window;
            if (front !== b?.windowID) problems.push(`window ${front ?? "none"} has the keyboard, not Chrome-B`);
            if (s.focusedDisplay !== desk.AW.key) problems.push(`focusedDisplay ${s.focusedDisplay}, not the AW`);
            problems.push(...switchesSince(t, ctx.mark ?? 0).map((l) => `an activated line switched: ${l}`));
            problems.push(...framesHeld(ctx.allBefore ?? new Map(), await windowFrames(t), 1));
            const v = verdictOf(problems, { expected: "Chrome-B has the keyboard; focusedDisplay the AW; no shown change; frames ±1 (R1 §3.2, a shown sibling)", ok: "over to the other Chrome", seenBy: "kh windows focused, koko state and koko's events log", tolerance: "±1 pt" });
            return withFallback(v, ctx.fallback11);
          },
        },
      ],
    },
    {
      text: "GitHub Desktop, from the big screen",
      driver: "app",
      why: "From the docs I switch to GitHub Desktop; the big screen should show my code.",
      async run(t, ctx) {
        const { apps, events } = live(t);
        const desk = await readDesk(t);
        if (!(await pollFocus(t, desk, "AW", 500))) await focusWindow(t, desk, (await bindRole(t, "chromeB")).windowID, "AW");
        ctx.mbBefore = framesOn(desk, await windowFrames(t), "MB");
        ctx.mark = events.mark();
        t.note(await apps.activate("github-desktop"));
      },
      checks: [
        {
          name: "day02.c15 desk-follows-on-aw",
          expect: "the big screen shows Dev again with Herdr and the stack where they were this morning, Chrome-B is parked, the laptop does not move, and GitHub Desktop has the keyboard",
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, 3).id), "Dev shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "AW", 3)];
            await settledFrames(t, wsNumber(s, 3).windows.map((w) => w.windowID), "electron");
            problems.push(...(await devFrames(t, desk, "AW")));
            const b = roleWindow(s, "chromeB", await titlesOf(t));
            if (b !== undefined) problems.push(...(await parkedProblems(t, desk, [b.windowID], "Web")));
            problems.push(...framesHeld(ctx.mbBefore ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 1));
            const front = (await live(t).kh.focused()).bundle;
            if (front !== ghBundle) problems.push(`${front ?? "nothing"} has the keyboard, not GitHub Desktop`);
            const label = await labelProblems(t, expectedLabel(desk, [desk.ai, "Ai"], [3, "Dev"]));
            problems.push(...label.problems);
            return verdictOf(problems, { expected: 'AW shows Dev at morning\'s frames ±2/±4; Chrome-B parked; MB frames ±1; GitHub Desktop has the keyboard; the main-first status label (bug #7; D4-07)', ok: "the code came back on the big screen", seenBy: "koko state, kh windows frame, kh windows focused and the status item", tolerance: "±4 pt", facts: label.fact === undefined ? [] : [label.fact] });
          },
        },
      ],
    },
    {
      text: "A link from Claude, and ⌘` to the hidden Chrome window",
      driver: "app",
      why: "I click a link in Claude, then flip Chrome windows with ⌘`.",
      async run(t, ctx) {
        const { apps, kh, events } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("claude"));
        if (!(await pollFocus(t, desk, "MB"))) throw new Error("focus did not move to the MacBook after activating Claude");
        const a = await bindRole(t, "chromeA");
        const b = await bindRole(t, "chromeB");
        ctx.allBefore = await windowFrames(t);
        const mark = events.mark();
        t.note(`opened ${await apps.openLink()} in Chrome through LaunchServices, as a clicked link`);
        await events.waitFor(/^#\d+ activated\b/, { after: mark, capMs: 5_000 });
        // Which window Chrome put the link in: the one whose active tab is the link page.
        const seen = await waitFor(t, async () => (await kh.windows({ titles: true })).find((w) => w.bundle === chromeBundle && (w.title ?? "").includes("koko-e2e-link"))?.id, 3_000, "a Chrome window showing the link");
        const into = !seen.ok ? "no window" : seen.value === a.windowID ? "Chrome-A" : seen.value === b.windowID ? "Chrome-B" : "another window";
        await waitMs(t, 1_000);
        const problems: string[] = [];
        const front = (await kh.focused()).window;
        if (front !== a.windowID) problems.push(`window ${front ?? "none"} has the keyboard, not Chrome-A`);
        problems.push(...switchesSince(t, mark).map((l) => `koko switched: ${l}`));
        problems.push(...framesHeld(ctx.allBefore, await windowFrames(t), 1));
        ctx.c16 = { into, found: { problems, facts: [`Chrome put the link in ${into}`] } };

        // ⌘` from Chrome-A: Chrome raises parked Chrome-B, and koko gives the keyboard back to Chrome-A.
        await focusWindow(t, desk, a.windowID, "MB");
        const before = await windowFrames(t);
        const mark2 = events.mark();
        await cmdGrave(t, a.windowID, a.pid);
        // Evidence the key did something: Chrome-B came to the front, or koko logged a line for it.
        const left = await frontLeaves(t, a.windowID, 1_500);
        await waitMs(t, 1_500);
        if (left === null && processedSince(t, mark2, /^#\d+ /).length === 0) {
          ctx.fallback13 = "⌘` not exercised: no window came to the front and koko logged nothing after the key";
          t.note(ctx.fallback13);
        }
        const after17: string[] = [];
        const now = (await kh.focused()).window;
        if (now !== a.windowID) after17.push(`window ${now ?? "none"} has the keyboard, not Chrome-A`);
        after17.push(...switchesSince(t, mark2).map((l) => `koko switched: ${l}`));
        after17.push(...framesHeld(before, await windowFrames(t), 1));
        ctx.c17 = { problems: after17, facts: [`koko's lines: ${processedSince(t, mark2, /^#\d+ /).map((l) => l.message).join("; ") || "none"}`] };
        // The roles bind by title: the link's tab goes, so each window shows its own page again.
        await apps.closeLink();
      },
      checks: [
        {
          name: "day02.c16 link-into-parked-chrome",
          expect: "a link Chrome puts into the parked Chrome window switches nothing, and Chrome-A keeps the keyboard",
          kind: "unchanged",
          handledBy: /^#\d+ activated\b/,
          asBuilt: "docs/spec/switching-and-show-all.md#⌘-Tab to an app that also has a window here",
          async judge(_t, ctx) {
            const expected = "with the link in parked Chrome-B: no switch, Chrome-A has the keyboard, frames ±1 (R1 §3.1)";
            const c = ctx.c16;
            if (c === undefined) return info({ expected, actual: "not run", seenBy });
            if (c.into === "Chrome-A") return unsure({ expected, actual: "not exercised: the link opened in the shown window", seenBy: "kh windows list (titles)", facts: c.found.facts });
            if (c.into !== "Chrome-B") return unsure({ expected, actual: `not exercised: the link opened in ${c.into}`, seenBy: "kh windows list (titles)", facts: c.found.facts });
            return verdictOf(c.found.problems, { expected, ok: "the desk stayed, as built", seenBy: "koko's events log, kh windows focused and kh windows list", tolerance: "±1 pt", facts: c.found.facts });
          },
        },
        {
          name: "day02.c17 cmd-grave-parked-sibling",
          expect: "⌘` to the parked Chrome window switches nothing, and koko gives the keyboard back to Chrome-A",
          asBuilt: "docs/spec/switching-and-show-all.md#⌘-Tab to an app that also has a window here",
          async judge(_t, ctx) {
            const v = verdictOf(ctx.c17?.problems ?? ["not run"], { expected: "after ⌘` from Chrome-A: Chrome-A has the keyboard; no shown change; frames ±1 (R1 §3.2, a parked sibling)", ok: "Chrome-A kept the keyboard, as built", seenBy: "kh windows focused and koko's events log", tolerance: "±1 pt", facts: ctx.c17?.facts });
            // With no sign of the key, nothing switching proves nothing.
            return withFallback(v, ctx.fallback13);
          },
        },
      ],
    },
    {
      text: "Back to the docs",
      driver: "hotkey",
      why: "Back to the docs on the big screen.",
      async run(t, ctx) {
        const { apps } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("vscode"));
        if (!(await pollFocus(t, desk, "AW"))) await focusWindow(t, desk, (await bindRole(t, "vscode")).windowID, "AW");
        ctx.mbBefore = framesOn(desk, await windowFrames(t), "MB");
        ctx.devIds = wsNumber(desk.state, 3).windows.map((w) => w.windowID);
        await postKey(t, desk, "ctrl+alt+cmd+b", { side: "AW" });
      },
      checks: [
        {
          name: "day02.c18 back-to-docs",
          expect: "the big screen shows Web again with Chrome-B full, Dev is parked, and the laptop does not move",
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, 4).id), "Web shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems = [...showsProblem(s, desk, "AW", 4)];
            const b = roleWindow(s, "chromeB", await titlesOf(t));
            if (b === undefined) problems.push("no Chrome-B window");
            else problems.push(...frameProblem((await settledFrames(t, [b.windowID], "native")).frames.get(b.windowID), Z(desk.AW.d, desk.inset, full), 2, "Chrome-B"));
            problems.push(...(await parkedProblems(t, desk, ctx.devIds ?? [], "Dev")));
            problems.push(...framesHeld(ctx.mbBefore ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 1));
            return verdictOf(problems, { expected: "AW shows Web, Chrome-B at Z(AW, Full) ±2; Dev's windows parked; MB frames ±1", ok: "the docs are back", seenBy, tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "GitHub Desktop from the Dock, with the big screen focused",
      driver: "click",
      why: "While reading the docs I click GitHub Desktop in the Dock.",
      async run(t, ctx) {
        const { desktop, kh, events } = live(t);
        const desk = await readDesk(t);
        const skip = (why: string): void => {
          ctx.skip15 = `Dock click not exercised: ${why}`;
          t.note(ctx.skip15);
        };
        // The pointer chooses the display containing the Dock tile, even when focus was on the AW.
        if (!(await pollFocus(t, desk, "AW", 500))) {
          await kh.focus((await bindRole(t, "chromeB")).windowID);
          if (!(await pollFocus(t, desk, "AW"))) return skip("the big screen did not have the focus before the click");
        }
        const before = await windowFrames(t);
        // Read right before the click: the Dock's items move as apps come and go.
        const name = catalog["github-desktop"].name;
        const item = await desktop.dockItem(name);
        if (item === null) return skip("the Dock shows no GitHub Desktop item with bounds");
        const at = { x: item.x + item.w / 2, y: item.y + item.h / 2 };
        const side = displayAt(desk, { ...at, width: 0, height: 0 });
        if (!side) return skip("the GitHub Desktop Dock item is outside both known displays");
        ctx.dockSide = side;
        ctx.dockPeerFrames = framesOn(desk, before, side === "MB" ? "AW" : "MB");
        ctx.mark = events.mark();
        await kh.clickDock(at, name);
      },
      checks: [
        {
          name: "day02.c19 dock-click-shows-dev",
          expect: "the display under the Dock click takes focus and shows Dev, while the other display keeps its workspace and frames",
          asBuilt: ".scratch/archived/real-e2e/spec.md#Owner decisions",
          async judge(t, ctx) {
            if (!ctx.dockSide || ctx.skip15) return unsure({ expected: "click the GitHub Desktop Dock item", actual: ctx.skip15 ?? "no click recorded", seenBy: "agent-desktop snapshot --surface dock" });
            const side = ctx.dockSide, peer = side === "AW" ? "MB" : "AW";
            await live(t).koko.waitState((s) => s.displays.some((d) => d.activeWorkspace === wsNumber(s, 3).id), "Dev shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const pointer = processedSince(t, ctx.mark ?? 0, /^#\d+ pointer\b/)[0];
            const activated = processedSince(t, ctx.mark ?? 0, /^#\d+ activated\b/).find((l) => l.event.type === "processed" && l.event.shownAfter?.[desk[side].key] !== l.event.shownBefore?.[desk[side].key]);
            if (!pointer) problems.push("no pointer line after the click");
            if (!activated) problems.push(`no activation switched ${side}`);
            else if (pointer && pointer.at > activated.at) problems.push("the activation preceded the pointer");
            if (s.focusedDisplay !== desk[side].key) problems.push(`the ${side} did not take focus`);
            problems.push(...showsProblem(s, desk, side, 3), ...showsProblem(s, desk, peer, peer === "AW" ? 4 : desk.ai));
            await settledFrames(t, wsNumber(s, 3).windows.map(w => w.windowID), "electron");
            problems.push(...await devFrames(t, desk, side));
            problems.push(...framesHeld(ctx.dockPeerFrames!, framesOn(desk, await windowFrames(t), peer), 1));
            return verdictOf(problems, { expected: `pointer then activation on ${side}; Dev and Herdr there, ${peer} unchanged`, ok: `the ${side} Dock click selected Dev`, seenBy: "koko events and state, kh frames", tolerance: "±2 pt" });
          },
        },
      ],
    },
    {
      text: "Back on the screen where I clicked the Dock",
      driver: "hotkey",
      why: "I want the workspace I was using before I clicked GitHub Desktop.",
      async run(t, ctx) {
        if (ctx.dockSide) await postKey(t, await readDesk(t), "ctrl+alt+cmd+b", { side: ctx.dockSide });
      },
      checks: [
        {
          name: "day02.c20 back-after-dock",
          expect: "Back on the clicked screen restores Ai on the laptop and Web on the big screen, with Dev hidden",
          async judge(t, ctx) {
            if (!ctx.dockSide) return unsure({ expected: "Back after the Dock click", actual: ctx.skip15 ?? "no click recorded", seenBy: "the Dock step" });
            const desk = await readDesk(t);
            await live(t).koko.waitState((s) => shownOn(s, desk, "MB")?.number === desk.ai && shownOn(s, desk, "AW")?.number === 4, "Ai and Web shown", 3_000);
            const s = await stateNow(t);
            await settledFrames(t, wsNumber(s, desk.ai).windows.map((w) => w.windowID), "electron");
            const problems = [...showsProblem(s, desk, "MB", desk.ai), ...showsProblem(s, desk, "AW", 4), ...hiddenProblem(s, 3), ...(await aiHalves(t, desk))];
            return verdictOf(problems, { expected: `Back on ${ctx.dockSide}: Ai at 50/50 on MB, Web on AW, Dev hidden`, ok: "the previous workspace returned", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "My code back on the big screen",
      driver: "hotkey",
      why: "Code goes back where it lives.",
      async run(t) {
        const { apps } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("chrome"));
        // Chrome-B is shown, so activating Chrome focuses the AW; when Chrome raised Chrome-A instead, Chrome-B is focused.
        if (!(await pollFocus(t, desk, "AW"))) await focusWindow(t, desk, (await bindRole(t, "chromeB")).windowID, "AW");
        await postKey(t, desk, "ctrl+alt+cmd+3", { side: "AW" });
      },
      checks: [
        {
          name: "day02.c21 dev-back-on-aw",
          expect: "the big screen shows Dev with every window where it was this morning, back at their AW placements, and Web is hidden",
          async judge(t) {
            await live(t).koko.waitState((s) => s.displays.find((d) => d.activeWorkspace === wsNumber(s, 3).id) !== undefined, "Dev shown", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            await settledFrames(t, wsNumber(s, 3).windows.map((w) => w.windowID), "electron");
            const problems = [...showsProblem(s, desk, "AW", 3), ...hiddenProblem(s, 4), ...(await devFrames(t, desk, "AW"))];
            return verdictOf(problems, { expected: "AW shows Dev at morning's frames ±2/±4, zones resolved in V(AW) with no widening (bugs #18, #19); Web hidden", ok: "the code is home", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
  ],
  never: [
    { name: "herdr-untouched", text: "Herdr is never activated, focused or typed into" },
    { name: "no-content-clicks", text: "no click inside Claude, GitHub Desktop or VS Code" },
    { name: "cmd-grave-chrome-only", text: "only Chrome gets ⌘`, posted to its pid" },
    { name: "never-quit", text: "GitHub Desktop, T3 Code and Herdr are never quit" },
  ],
  leaves: `the ${midday.name} desk: Ai on the MacBook at 50/50 with its Focus variant, the initial AW workspace hidden, Dev on the AW, 4 "Web" hidden with Chrome-B seated`,
});
