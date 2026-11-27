import { readFileSync } from "node:fs";
import { join } from "node:path";
import { after, fail, info, scenario, unsure, type T, type Verdict } from "../../src/dsl/scenario";
import { catalog, spec } from "../../src/drivers/app-catalog";
import type { KhControls, KhDrag, KhFocused, KhRect, KhTexts } from "../../src/drivers/kh-types";
import type { OwnedWindow } from "../../src/drivers/registry";
import { isParked, rectText, type Fractions } from "../../src/oracles/frames";
import { workspaceByNumber, zoneByNumber, type KokoState, type KWindow, type KWorkspace, type Rect } from "../../src/oracles/state";
import { hudLine, placementMisses, statusLabel } from "../../src/oracles/ui";
import {
  A,
  announcedSince,
  axFrame,
  borderProblems,
  displayAt,
  focusWindow,
  frameProblem,
  framesHeld,
  framesOn,
  fresh,
  FULL,
  HALVES,
  K,
  kokoPid,
  kokoWindow,
  launchCapMs,
  live,
  morning,
  padding,
  pollFocus,
  postKey,
  probedFact,
  processedSince,
  readDesk,
  expectedLabel,
  reassert,
  rectOf,
  revision,
  roleWindow,
  settledFrames,
  shotOf,
  titlesOf,
  tracked,
  typeInto,
  V,
  verdictOf,
  waitFor,
  waitMs,
  windowFrames,
  workspaceOf,
  Z,
  type Desk,
  type Role,
  type Side,
} from "../fixtures";

type Ctx = {
  renameVia?: string;
  mbBefore?: Map<number, Rect>;
  ghBeforeStep2?: Rect;
  ws2Ids?: number[];
  mark2?: number;
  prompt?: KhControls;
  focused?: KhFocused;
  typing?: string | null;
  frontBefore?: string | null;
  herdrFrame?: Rect;
  vscodeOpenedOn?: Side | null;
  fallback7?: string;
  mark6?: number;
  mark7?: number;
  mark8?: number;
  markActivate?: number;
  stackFrames?: Map<number, Rect>;
  hud9?: KhTexts;
  mark9?: number;
  mark10?: number;
  revBeforeDone?: string;
  cycle?: { fronts: (number | null)[]; borders: string[]; rev: string; frames: Map<number, Rect> };
  dev2?: { owned: OwnedWindow; openedOn: Side | null };
  claudeFirst?: Rect;
  claudeHow?: string;
  mark16?: number;
  chromeA?: OwnedWindow;
  chromeFirst?: { frame: Rect; on: Side | null };
  chromeSet?: Rect;
  fallback18?: string;
  drag18?: KhDrag;
  claudeBefore?: Rect;
  allBefore?: Map<number, Rect>;
  revBefore?: string;
  skip21?: string;
  drag21?: KhDrag;
  mark21?: number;
  skip22?: string;
  chromeA2On?: Side | null;
};

const seenBy = "koko state and kh windows frame";
const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));
const vscodeBundle = catalog.vscode.bundleId;
const ghBundle = catalog["github-desktop"].bundleId;
const claudeBundle = catalog.claude.bundleId;
const chromeBundle = catalog.chrome.bundleId;
const herdrBundle = catalog.herdr.bundleId;

async function stateNow(t: T): Promise<KokoState> {
  return live(t).koko.state();
}
async function bind(t: T, role: Role): Promise<KWindow> {
  const w = roleWindow(await stateNow(t), role, await titlesOf(t));
  if (w === undefined) throw new Error(`no ${role} window in koko state`);
  return w;
}
const ws = (s: KokoState, n: number): KWorkspace => {
  const w = workspaceByNumber(s, n);
  if (w === undefined) throw new Error(`no workspace ${n}`);
  return w;
};
/** The zone number a window sits in, or "free". */
const placeOf = (s: KokoState, w: KWindow | undefined): string => {
  if (w === undefined) return "gone";
  const holder = workspaceOf(s, w.key);
  if (w.placement !== "zone") return `free in workspace ${holder?.number}`;
  return `workspace ${holder?.number} zone ${holder?.zones.find((z) => z.id === w.zone)?.number ?? "?"}`;
};
const seatsOf = (w: KWorkspace, zone: number): string[] => zoneByNumber(w, zone)?.apps ?? [];
const sameList = (a: readonly string[], b: readonly string[]) => a.length === b.length && a.every((x, i) => x === b[i]);
const seatProblem = (w: KWorkspace, zone: number, want: string[]): string[] =>
  sameList(seatsOf(w, zone), want) ? [] : [`workspace ${w.number} zone ${zone} seats [${seatsOf(w, zone).join(", ")}], not [${want.join(", ")}]`];
const inZone = (s: KokoState, w: KWindow | undefined, n: number, zone: number): boolean => {
  if (w === undefined) return false;
  const holder = workspaceOf(s, w.key);
  return holder?.number === n && w.placement === "zone" && w.zone === zoneByNumber(holder, zone)?.id;
};
/** The members of a zone, by ascending key (the accordion order, R2 B14). */
const stack = (w: KWorkspace, zone: number): KWindow[] => {
  const id = zoneByNumber(w, zone)?.id;
  return w.windows.filter((x) => x.zone === id).sort((a, b) => a.key - b.key);
};
const half = (i: 0 | 1): Fractions => HALVES[i] as Fractions;

/** Both stack windows at their `A` frames in Dev zone 2, ±4. */
async function stackProblems(t: T, desk: Desk, dir: "vertical" | "horizontal", only?: number[]): Promise<{ problems: string[]; frames: Map<number, Rect> }> {
  const s = await stateNow(t);
  const members = stack(ws(s, 3), 2);
  const zone = Z(desk.AW.d, desk.inset, half(1));
  const problems: string[] = [];
  const frames = new Map<number, Rect>();
  for (const [i, m] of members.entries()) {
    const f = await axFrame(t, m.windowID);
    frames.set(m.windowID, f);
    if (only !== undefined && !only.includes(m.windowID)) continue;
    problems.push(...frameProblem(f, A(zone, members.length, i, dir, padding(t)), 4, `${m.app ?? m.bundleId} (key ${m.key})`));
  }
  return { problems, frames };
}

/** No `announce` line from `mark` within 3 s. */
async function noAnnounce(t: T, mark: number): Promise<string[]> {
  await waitMs(t, 3_000);
  const screens = announcedSince(t, mark);
  return screens.length === 0 ? [] : [`koko announced on ${screens.join(", ")}`];
}

/** A judged verdict that becomes CHECK, with the reason, when the gesture took its fallback. */
const withFallback = (v: Verdict, reason: string | undefined): Verdict =>
  reason === undefined || v.status !== "PASS" ? v : unsure({ ...v, actual: `${v.actual}; ${reason}` });

/** A suite window of `app` opened by Issue 05's driver, once koko tracks it, with the display its centre was first seen on. */
async function openWindow(t: T, desk: Desk, app: "vscode" | "chrome", name: string): Promise<{ owned: OwnedWindow; k: KWindow; first: Rect; on: Side | null }> {
  const owned = await live(t).apps.newWindow(app, name);
  const k = await tracked(t, owned.cg, launchCapMs(app));
  if (k === null) throw new Error(`koko did not track the new ${catalog[app].name} window ${owned.cg} within ${launchCapMs(app) / 1000} s`);
  const first = await axFrame(t, owned.cg);
  return { owned, k, first, on: displayAt(desk, first) };
}

/** The window's workspace number, once it is `n`, within `capMs`. */
async function joins(t: T, cg: number, n: number, capMs: number): Promise<boolean> {
  return (await live(t).koko.waitState((s) => s.workspaces.some((w) => w.number === n && w.windows.some((x) => x.windowID === cg)), `window ${cg} in workspace ${n}`, capMs)).ok;
}

/** `koko send <n> --window <key>`, or the step fails with koko's answer. */
async function sendTo(t: T, n: number, key: number): Promise<void> {
  const r = await live(t).koko.send(n, key);
  if (!r.reply.ok) throw new Error(`koko send ${n} --window ${key} answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
}

/** The front window once it is not `from`. */
async function frontAfter(t: T, from: number | null): Promise<number | null> {
  const r = await waitFor(t, async () => {
    const w = (await live(t).kh.focused()).window;
    return w !== null && w !== from ? w : undefined;
  }, 2_000, "the front window to change");
  return r.ok ? r.value : (await live(t).kh.focused()).window;
}

async function grabPoint(t: T, cg: number, kind: "titlebar" | "edge:left", electron: boolean): Promise<{ x: number; y: number } | null> {
  try {
    return (await live(t).kh.grab(cg, kind, electron)).point;
  } catch (e) {
    t.note(`kh windows grab ${cg} --kind ${kind}: ${message(e)}`);
    return null;
  }
}

/**
 * A free window whose top 40 pt (Chrome's tab strip) the build panel covers is AX-moved below the panel, its x and
 * width kept: kh's grab refuses a point on koko's panel, and a drag from under it would press the panel.
 */
async function belowPanel(t: T, cg: number, panel: KhRect | null, v: Rect): Promise<void> {
  if (panel === null) return;
  const f = await axFrame(t, cg);
  const covers = panel.x < f.x + f.width && f.x < panel.x + panel.w && panel.y < f.y + 40 && f.y < panel.y + panel.h;
  if (!covers) return;
  const y = panel.y + panel.h + 8;
  await live(t).kh.setFrame(cg, { x: f.x, y, w: f.width, h: v.y + v.height - y });
  t.note(`moved window ${cg} below the build panel (its bottom at ${panel.y + panel.h}) before the drag`);
}

/** The label the status item should read for the workspaces shown, main display first. */
async function labelProblems(t: T, desk: Desk, want: string): Promise<{ problems: string[]; fact?: string }> {
  const labels = (await live(t).desktop.menu()).labels;
  if (labels.length === 0) return { problems: [], fact: "the status item's label is not readable (P06)" };
  return { problems: labels[0] === want ? [] : [`the status item reads "${labels[0]}", not "${want}"`] };
}
const shownLabel = (s: KokoState, desk: Desk): string =>
  `koko.spaces, ${statusLabel(([desk.main, desk.main === "MB" ? "AW" : "MB"] as const).flatMap((side) => s.workspaces.filter((w) => w.id === s.displays.find((d) => d.id === desk[side].key)?.activeWorkspace)))}`;

export default scenario<Ctx>({
  id: "day-01",
  title: "Morning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50",
  story:
    "The owner's morning, from koko's first launch: name the laptop's workspace Ai, make Dev on the big screen with Herdr on the left and VS Code with GitHub Desktop stacked top to bottom on the right, then read with Claude alone on the laptop until Chrome joins it half and half. Every placement is seated, so a window that comes back finds its zone.",
  catches:
    "A rename or new-workspace prompt on the wrong screen or with the wrong text, a typed name appended to the suggested one, a zone key or drop that misses its zone, an accordion that does not stack or loops when an app is too wide, seats not kept without Save, a cycle that moves windows, an activation that switches, a divider that does not move or snap, a closed window left as a member, and a seat that does not catch a new Chrome window.",
  tags: ["day"],
  start: after("build-01", fresh),
  // ⌃⌥⌘N parks the AW’s initial workspace, and Herdr and GitHub Desktop move into Dev.
  mayMove: Object.values(catalog).map((r) => r.bundleId),
  context: () => ({}),
  steps: [
    {
      text: "Name the laptop's workspace Ai from the menu",
      driver: "menu",
      why: "Claude and ChatGPT live on the laptop; I name it so the menu bar says where I am.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        // An AXPress on the menu does not choose the display: the re-assert does (R2 §1b).
        await reassert(t, desk, "MB");
        ctx.mbBefore = framesOn(desk, await windowFrames(t), "MB");
        const reached = probedFact("P06", "renameReached");
        ctx.renameVia =
          reached === undefined
            ? "probe fact missing: P06.renameReached"
            : reached === true
              ? "rename prompt not exercised: the suite has no status-menu press; renamed by koko rename"
              : "rename prompt not exercised: the status item is off every display (P06); renamed by koko rename";
        t.note(ctx.renameVia);
        const r = await live(t).koko.rename(desk.ai, "Ai");
        if (!r.reply.ok) throw new Error(`koko rename ${desk.ai} Ai answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
      },
      checks: [
        {
          name: "day01.c1 rename-prompt-on-macbook",
          expect: 'the "Rename workspace" prompt sits a quarter down the MacBook, centred, pre-filled with the laptop workspace name',
          async judge(_t, ctx) {
            return unsure({ expected: 'the "Rename workspace" window at promptTop(K(MB)), centred, ±2, pre-filled with the laptop workspace name', actual: ctx.renameVia ?? "not run", seenBy: "e2e/probed.md P06" });
          },
        },
        {
          name: "day01.c2 named-ai",
          expect: 'the built-in workspace is "Ai", nothing on the MacBook moved, and the label still reads "koko.spaces, 1 | 2"',
          kind: "unchanged",
          handledBy: /^#\d+ rename\b/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const w1 = ws(s, desk.ai);
            if (w1.name !== "Ai") problems.push(`workspace ${desk.ai} is "${w1.name}"`);
            problems.push(...framesHeld(ctx.mbBefore ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 1));
            const label = await labelProblems(t, desk, "koko.spaces, 1 | 2");
            problems.push(...label.problems);
            return verdictOf(problems, { expected: 'the built-in workspace "Ai"; MacBook frames ±1; "koko.spaces, 1 | 2" (long labels fall back to numbers)', ok: "renamed, nothing moved", seenBy: "koko state, kh windows list and the status item", tolerance: "±1 pt", facts: label.fact === undefined ? [] : [label.fact] });
          },
        },
      ],
    },
    {
      text: "Create a workspace on the big screen",
      driver: "hotkey",
      why: "My coding desk lives on the big screen, so I create it there.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const { events, kh } = live(t);
        const gh = await bind(t, "gh");
        if (workspaceOf(await stateNow(t), gh.key)?.number !== desk.spare) {
          // Where the owner left GitHub Desktop decides its first workspace; step 6 needs it in the one ⌃⌥⌘N parks.
          await sendTo(t, desk.spare, gh.key);
          if (!(await joins(t, gh.windowID, desk.spare, 3_000))) throw new Error("GitHub Desktop did not join the AW’s initial workspace after koko send");
          t.note("GitHub Desktop was not in the AW’s initial workspace; sent there by koko send (setup)");
        }
        const s = await stateNow(t);
        ctx.ghBeforeStep2 = (await settledFrames(t, [gh.windowID], "electron")).frames.get(gh.windowID) ?? (await axFrame(t, gh.windowID));
        ctx.ws2Ids = ws(s, desk.spare).windows.map((w) => w.windowID);
        await reassert(t, desk, "AW");
        ctx.mbBefore = framesOn(desk, await windowFrames(t), "MB");
        ctx.mark2 = events.mark();
        await postKey(t, desk, "ctrl+alt+cmd+n", { side: "AW" });
        const prompt = await waitFor(t, () => kokoWindow(t, "New workspace"), 3_000, "the New workspace prompt");
        if (prompt.ok) ctx.prompt = prompt.value;
        ctx.focused = await kh.focused(await kokoPid(t));
      },
      checks: [
        {
          name: "day01.c3 new-on-aw",
          expect: 'workspace 3 "Workspace 3" shows on the AW with Halves and no windows; the AW’s initial workspace is parked; the MacBook is untouched',
          asBuilt: "docs/spec/eligibility-and-first-launch.md#First launch with a second display: it shows a workspace of its own, with its windows",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const line = processedSince(t, ctx.mark2 ?? 0, /^#\d+ newWorkspace\b/)[0];
            if (line?.event.type !== "processed") problems.push("no #n newWorkspace line");
            else {
              const before = line.event.shownBefore ?? {};
              const after_ = line.event.shownAfter ?? {};
              const changed = [...new Set([...Object.keys(before), ...Object.keys(after_)])].filter((k) => before[k] !== after_[k]);
              if (!sameList(changed, [desk.AW.key])) problems.push(`the newWorkspace line changed shown on ${changed.join(", ") || "no display"}`);
            }
            const w3 = workspaceByNumber(s, 3);
            if (w3 === undefined) problems.push("no workspace 3");
            else {
              if (w3.name !== "Workspace 3") problems.push(`workspace 3 is "${w3.name}"`);
              if (s.displays.find((d) => d.id === desk.AW.key)?.activeWorkspace !== w3.id) problems.push("workspace 3 is not shown on the AW");
              const zones = [...w3.zones].sort((a, b) => a.number - b.number);
              if (zones.length !== 2 || zones.some((z, i) => Math.abs(z.x - half(i as 0 | 1).x) > 1e-6 || Math.abs(z.width - 0.5) > 1e-6)) problems.push("workspace 3's zones are not Halves");
              if (w3.windows.length > 0) problems.push(`workspace 3 has ${w3.windows.length} members`);
            }
            const macs = desk.displays.map((d) => ({ uuid: d.uuid ?? "", cgId: d.cgId ?? 0, main: d.main, name: d.name, frame: rectOf(d.frame), visible: rectOf(d.visible) }));
            for (const id of ctx.ws2Ids ?? []) {
              const f = await axFrame(t, id);
              if (!isParked(f, macs)) problems.push(`the AW’s initial workspace's window ${id} is visible at ${rectText(f)}`);
            }
            problems.push(...framesHeld(ctx.mbBefore ?? new Map(), framesOn(desk, await windowFrames(t), "MB"), 1));
            return verdictOf(problems, { expected: 'shown changes on the AW only; 3 "Workspace 3" on the AW, Halves, no members; the AW’s initial workspace parked; MacBook frames ±1', ok: "Dev's workspace is number 3 on the AW", seenBy: "koko's events log, koko state and kh windows frame" });
          },
        },
        {
          name: "day01.c4 prompt-on-aw-selected",
          expect: 'the "New workspace" prompt sits a quarter down the AW, centred, its field "Workspace 3" all selected and focused, with another app in front',
          async judge(t, ctx) {
            const desk = await readDesk(t);
            const pid = await kokoPid(t);
            const p = ctx.prompt;
            const f = ctx.focused;
            const problems: string[] = [];
            if (p === undefined || p.frame === null) problems.push("no New workspace window of koko's pid with a frame");
            else problems.push(...placementMisses(rectOf(p.frame), K(desk.AW.d), "prompt"));
            const field = p?.fields[0];
            if (field?.value !== "Workspace 3" || field.selected !== "Workspace 3") problems.push(`the field reads "${field?.value}" with "${field?.selected}" selected`);
            const el = f?.appElement ?? null;
            if (el?.pid !== pid || el.role !== "AXTextField" || el.windowTitle !== "New workspace") problems.push(`koko's focused element is ${el === null ? "none" : `${el.role} in "${el.windowTitle}"`}`);
            if (f?.pid === pid) problems.push("koko is the front app");
            return verdictOf(problems, {
              expected: "the prompt at promptTop(K(AW)) centred ±2; field \"Workspace 3\", AXSelectedTextRange {0, 11}; the field holds the focus; the front app is not koko",
              ok: "placed, selected and focused",
              seenBy: "kh windows controls and kh windows focused --pid",
              tolerance: "±2 pt",
              // R2 F5 asked for the system-wide focused element; P13 found it empty, so koko's own app focus is read.
              facts: [`system-wide focused element: ${f?.element === null || f?.element === undefined ? "none" : `${f.element.role} of pid ${f.element.pid}`}`],
            });
          },
        },
      ],
    },
    {
      text: "Name it Dev",
      driver: "panel",
      why: "Typing a name must replace the suggested one.",
      async run(t, ctx) {
        ctx.typing = await typeInto(t, "Dev", "New workspace");
        await live(t).kh.pressButton(await kokoPid(t), "New workspace", "Create");
      },
      checks: [
        {
          name: "day01.c5 named-dev-panel",
          expect: 'within 1 s workspace 3 is "Dev", the prompt is gone, the build panel sits at the AW\'s top, and the label lists Ai and Dev in display order',
          async judge(t, ctx) {
            const { koko } = live(t);
            const named = await koko.waitState((s) => workspaceByNumber(s, 3)?.name === "Dev", 'workspace 3 named "Dev"', 1_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            if (!named.ok) problems.push(`workspace 3 is "${workspaceByNumber(s, 3)?.name}" after 1 s`);
            const gone = await waitFor(t, async () => ((await kokoWindow(t, "New workspace")) === undefined ? true : undefined), 1_000, "the prompt to close");
            if (!gone.ok) problems.push("the New workspace prompt is still open");
            const panel = await kokoWindow(t, "Build mode");
            if (panel?.frame === null || panel === undefined) problems.push("no Build mode window");
            else problems.push(...placementMisses(rectOf(panel.frame), K(desk.AW.d), "panel"));
            const label = await labelProblems(t, desk, expectedLabel(desk, [desk.ai, "Ai"], [3, "Dev"]));
            problems.push(...label.problems);
            const facts = [ctx.typing, label.fact].filter((x): x is string => typeof x === "string");
            return verdictOf(problems, { expected: '3 "Dev" ("Workspace 3Dev" is bug #5); no prompt; "Build mode" at panelTop(K(AW)) centred; the main-first status label', ok: "named Dev, the panel open", seenBy: "koko state, kh windows controls and the status item", facts, shot: await shotOf(t, "day01-c5-aw", desk, "AW") });
          },
        },
      ],
    },
    {
      text: "Herdr goes to the left half",
      driver: "cli",
      why: "Herdr is where I talk to Claude Code; it sits on the left of my coding desk.",
      async run(t, ctx) {
        const { koko, kh } = live(t);
        ctx.frontBefore = (await kh.focused()).bundle;
        const herdr = await bind(t, "herdr");
        for (const r of [await koko.send(3, herdr.key), await koko.zone(1, herdr.key)]) {
          if (!r.reply.ok) throw new Error(`koko ${r.argv.slice(1).join(" ")} answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
        }
      },
      checks: [
        {
          name: "day01.c6 herdr-left-half",
          expect: "Herdr is in Dev's left half and seated there, and the front app did not change",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const herdr = roleWindow(s, "herdr");
            const problems: string[] = [];
            if (!inZone(s, herdr, 3, 1)) problems.push(`Herdr is ${placeOf(s, herdr)}`);
            problems.push(...seatProblem(ws(s, 3), 1, [herdrBundle]));
            const facts: string[] = [];
            if (herdr !== undefined) {
              const zone = Z(desk.AW.d, desk.inset, half(0));
              const f = await axFrame(t, herdr.windowID);
              ctx.herdrFrame = f;
              const minW = spec("herdr").minWidth;
              if (minW !== null && minW > zone.width + 4) {
                facts.push(`Herdr's minimum width ${minW} exceeds the zone's ${zone.width}`);
                problems.push(...frameProblem(f, { ...zone, width: minW }, 2, "Herdr"));
              } else problems.push(...frameProblem(f, zone, 2, "Herdr"));
            }
            const front = (await live(t).kh.focused()).bundle;
            if (front !== ctx.frontBefore) problems.push(`the front app changed from ${ctx.frontBefore ?? "none"} to ${front ?? "none"}`);
            return verdictOf(problems, { expected: `Herdr in Dev zone 1 at Z(AW, Halves 1) ±2, zone 1 seats [${herdrBundle}], the front app unchanged`, ok: "Herdr on the left, seated", seenBy, tolerance: "±2 pt", facts });
          },
        },
      ],
    },
    {
      text: "Open the repo in VS Code and snap it right",
      driver: "hotkey",
      why: "The right half is for my code tools; I put the editor there with the zone key. If it opens on the laptop, I send it to Dev with koko send first.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const vs = await openWindow(t, desk, "vscode", "koko-e2e-dev");
        ctx.vscodeOpenedOn = vs.on;
        if (vs.on !== "AW") {
          // Only the owner's own drag moves a window to another display's workspace; an AX move alone is put
          // back (docs/spec/displays.md, "A window moved to another display"). The story is the zone key, so the CLI.
          await sendTo(t, 3, vs.k.key);
          if (!(await joins(t, vs.owned.cg, 3, 3_000))) throw new Error("VS Code did not join Dev after koko send");
        }
        await focusWindow(t, desk, vs.owned.cg, "AW");
        await postKey(t, desk, "ctrl+alt+cmd+f2", { side: "AW", window: vs.owned.cg });
      },
      checks: [
        {
          name: "day01.c7 vscode-right-half",
          expect: "VS Code is in Dev's right half and seated there",
          async judge(t, ctx) {
            await live(t).koko.waitState((s) => inZone(s, roleWindow(s, "vscode", new Map()), 3, 2), "VS Code in Dev zone 2", 3_000);
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const vs = roleWindow(s, "vscode", await titlesOf(t));
            const problems: string[] = [];
            if (!inZone(s, vs, 3, 2)) problems.push(`VS Code is ${placeOf(s, vs)}`);
            problems.push(...seatProblem(ws(s, 3), 2, [vscodeBundle]));
            if (vs !== undefined) problems.push(...frameProblem(await axFrame(t, vs.windowID), Z(desk.AW.d, desk.inset, half(1)), 4, "VS Code"));
            return verdictOf(problems, { expected: `VS Code in Dev zone 2 at Z(AW, Halves 2) ±4, zone 2 seats [${vscodeBundle}]`, ok: "VS Code on the right, seated", seenBy, tolerance: "±4 pt", facts: [`VS Code opened on ${ctx.vscodeOpenedOn ?? "no display"}${ctx.vscodeOpenedOn === "AW" ? "" : "; sent to Dev by koko send"}`] });
          },
        },
      ],
    },
    {
      text: "Bring GitHub Desktop in while building",
      driver: "app",
      why: "GitHub Desktop waits in the other workspace; switching to it while I build brings it here.",
      async run(t, ctx) {
        ctx.mark6 = live(t).events.mark();
        t.note(await live(t).apps.activate("github-desktop"));
      },
      checks: [
        {
          name: "day01.c8 gh-brought-in",
          expect: "GitHub Desktop joins Dev free at the frame it had, the AW’s initial workspace no longer lists it, and nothing switched",
          kind: "unchanged",
          handledBy: /^#\d+ activated\b/,
          async judge(t, ctx) {
            const desk = await readDesk(t);
            const s = await stateNow(t);
            const gh = roleWindow(s, "gh");
            const problems: string[] = [];
            const line = processedSince(t, ctx.mark6 ?? 0, /^#\d+ activated\b/)[0];
            if (line?.event.type === "processed" && line.event.shownBefore !== undefined) problems.push(`the activated line switched: ${line.message}`);
            const holder = gh === undefined ? undefined : workspaceOf(s, gh.key);
            if (holder?.number !== 3 || gh?.placement !== "free") problems.push(`GitHub Desktop is ${placeOf(s, gh)}`);
            if (ws(s, desk.spare).windows.some((w) => w.bundleId === ghBundle)) problems.push("the AW’s initial workspace still lists GitHub Desktop");
            if (gh !== undefined && ctx.ghBeforeStep2 !== undefined) problems.push(...frameProblem(await axFrame(t, gh.windowID), ctx.ghBeforeStep2, 4, "GitHub Desktop"));
            return verdictOf(problems, { expected: "no shown part on the activated line; GitHub Desktop free in Dev at its frame from before step 2 ±4; not in the AW’s initial workspace", ok: "brought in where it was", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "Drag GitHub Desktop onto the right half",
      driver: "drag",
      why: "Dropping it on the right half stacks it with the editor.",
      async run(t, ctx) {
        const { kh, events } = live(t);
        const desk = await readDesk(t);
        const gh = await bind(t, "gh");
        const v = V(desk.AW.d, desk.inset);
        ctx.mark7 = events.mark();
        const point = await grabPoint(t, gh.windowID, "titlebar", true);
        if (point === null) ctx.fallback7 = "drag not exercised: no safe title-bar point (P07)";
        else {
          try {
            await kh.drag({ window: gh.windowID, from: point, to: { x: v.x + 0.75 * v.width, y: v.y + 0.55 * v.height }, kind: "move" });
          } catch (e) {
            ctx.fallback7 = `drag not exercised: ${message(e)}`;
          }
        }
        if (ctx.fallback7 !== undefined) {
          t.note(ctx.fallback7);
          await focusWindow(t, desk, gh.windowID, "AW");
          await postKey(t, desk, "ctrl+alt+cmd+f2", { side: "AW", window: gh.windowID });
        }
      },
      checks: [
        {
          name: "day01.c9 gh-stacked",
          expect: "GitHub Desktop and VS Code both fill Dev's right half, seated in snap order, and nothing is reported",
          kind: "unchanged",
          // The drop's last pointer line after mouse-up (R2 B15), or the zone key of the fallback.
          handledBy: /^#\d+ (pointer|putFrontWindowInZone 2)\b/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const zone = Z(desk.AW.d, desk.inset, half(1));
            const problems: string[] = [];
            for (const role of ["gh", "vscode"] as const) {
              const w = roleWindow(s, role, await titlesOf(t));
              if (!inZone(s, w, 3, 2)) problems.push(`${role} is ${placeOf(s, w)}`);
              else problems.push(...frameProblem(await axFrame(t, (w as KWindow).windowID), zone, 4, role));
            }
            problems.push(...seatProblem(ws(s, 3), 2, [vscodeBundle, ghBundle]));
            problems.push(...(await noAnnounce(t, ctx.mark7 ?? 0)));
            const v = verdictOf(problems, { expected: `both at Z(AW, Halves 2) ±4 (GitHub Desktop's 960 minimum fits 960); zone 2 seats [${vscodeBundle}, ${ghBundle}]; no announce within 3 s`, ok: "stacked in the right half", seenBy, tolerance: "±4 pt" });
            return withFallback(v, ctx.fallback7);
          },
        },
      ],
    },
    {
      text: "Stack them with the edges showing: ↕",
      driver: "panel",
      why: "The edge of the window behind shows, so both stay one click away.",
      async run(t, ctx) {
        ctx.mark8 = live(t).events.mark();
        await live(t).desktop.press("↕", "Build mode", "Zone 2");
      },
      checks: [
        {
          name: "day01.c10 accordion-vertical",
          expect: "Dev's right half stacks top to bottom with each edge showing, Herdr stays, and nothing is reported",
          kind: "unchanged",
          handledBy: /^#\d+ setAccordion\b/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const z2 = zoneByNumber(ws(s, 3), 2);
            if (z2?.accordion !== "vertical") problems.push(`zone 2 accordion ${z2?.accordion ?? "none"}`);
            const st = await stackProblems(t, desk, "vertical");
            ctx.stackFrames = st.frames;
            problems.push(...st.problems);
            const herdr = roleWindow(s, "herdr");
            if (herdr !== undefined && ctx.herdrFrame !== undefined) problems.push(...frameProblem(await axFrame(t, herdr.windowID), ctx.herdrFrame, 1, "Herdr"));
            problems.push(...(await noAnnounce(t, ctx.mark8 ?? 0)));
            return verdictOf(problems, { expected: "zone 2 vertical; each stack window at A(Z(AW, Halves 2), 2, i, ↕) ±4 by key; Herdr ±1; no announce within 3 s", ok: "stacked ↕", seenBy, tolerance: "±4 pt", shot: await shotOf(t, "day01-c10-aw", desk, "AW") });
          },
        },
      ],
    },
    {
      text: "Try side by side once: ↔",
      driver: "panel",
      why: "I try the stack side by side once; GitHub Desktop cannot be that narrow.",
      async run(t, ctx) {
        const { kh, desktop, events } = live(t);
        const desk = await readDesk(t);
        const v = V(desk.AW.d, desk.inset);
        await kh.movePointer({ x: v.x + v.width / 2, y: v.y + v.height / 2 });
        ctx.mark9 = events.mark();
        const watch = kh.texts(await kokoPid(t), 3_000);
        await desktop.press("↔", "Build mode", "Zone 2");
        ctx.hud9 = await watch;
      },
      checks: [
        {
          name: "day01.c11 sideways-does-not-fit",
          expect: "the stack goes side by side, GitHub Desktop keeps its minimum width, the AW's HUD says it does not fit, and its frame then holds",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const w3 = ws(s, 3);
            if (zoneByNumber(w3, 2)?.accordion !== "horizontal") problems.push(`zone 2 accordion ${zoneByNumber(w3, 2)?.accordion ?? "none"}`);
            const members = stack(w3, 2);
            const zone = Z(desk.AW.d, desk.inset, half(1));
            const asked = (key: number) => A(zone, members.length, members.findIndex((m) => m.key === key), "horizontal", padding(t));
            const vs = roleWindow(s, "vscode", await titlesOf(t));
            const gh = roleWindow(s, "gh");
            if (vs !== undefined) problems.push(...frameProblem(await axFrame(t, vs.windowID), asked(vs.key), 4, "VS Code"));
            const minW = spec("github-desktop").minWidth;
            let hudText = "";
            if (gh !== undefined && minW !== null) {
              const want = asked(gh.key);
              const kept = await axFrame(t, gh.windowID);
              if (Math.abs(kept.x - want.x) > 4) problems.push(`GitHub Desktop x ${kept.x}, asked ${want.x}`);
              if (Math.abs(kept.width - minW) > 4) problems.push(`GitHub Desktop width ${kept.width}, its minimum ${minW}`);
              hudText = hudLine(catalog["github-desktop"].name, kept, want);
              const texts = [...(ctx.hud9?.seen ?? []).map((x) => x.text), ...(ctx.hud9?.windows ?? []).flatMap((w) => w.texts)];
              if (!texts.some((x) => x.split("\n").includes(hudText) || x.includes(hudText))) problems.push(`the HUD read ${texts.map((x) => JSON.stringify(x)).join(", ") || "nothing"}`);
              await waitMs(t, 3_000);
              problems.push(...frameProblem(await axFrame(t, gh.windowID), kept, 1, "GitHub Desktop 3 s later (a move loop)"));
            }
            const screens = announcedSince(t, ctx.mark9 ?? 0);
            if (!screens.includes(desk.AW.d.name)) problems.push(`announce on ${screens.join(", ") || "no screen"}, not ${desk.AW.d.name}`);
            return verdictOf(problems, { expected: `horizontal; VS Code at its A(…, ↔) ±4; GitHub Desktop at its asked x, ${minW ?? "?"} wide ±4; announce on ${desk.AW.d.name} with "${hudText}"; the frame holds 3 s`, ok: "reported once, no loop", seenBy: "koko state, kh windows frame, kh windows texts and koko's events log", tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "Back to ↕, then Done",
      driver: "panel",
      why: "Top to bottom is how I keep it.",
      async run(t, ctx) {
        const { desktop, events } = live(t);
        ctx.mark10 = events.mark();
        await desktop.press("↕", "Build mode", "Zone 2");
        if (!(await events.waitFor(/^#\d+ setAccordion\b/, { after: ctx.mark10, capMs: 3_000 }))) throw new Error("koko logged no setAccordion line for ↕");
        ctx.revBeforeDone = await revision(t);
        await desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "day01.c12 back-to-vertical-done",
          expect: "the stack is back as in step 8, no HUD came, the panel is closed, and Done changed nothing",
          kind: "unchanged",
          handledBy: /^#\d+ (setBuildMode false|toggleBuildMode)\b/,
          async judge(t, ctx) {
            const desk = await readDesk(t);
            const problems: string[] = [];
            const st = await stackProblems(t, desk, "vertical");
            problems.push(...st.problems, ...framesHeld(ctx.stackFrames ?? new Map(), st.frames, 4));
            problems.push(...(await noAnnounce(t, ctx.mark10 ?? 0)));
            if ((await kokoWindow(t, "Build mode")) !== undefined) problems.push("the Build mode window is still open");
            const rev = await revision(t);
            if (rev !== ctx.revBeforeDone) problems.push(`Done moved the revision from ${ctx.revBeforeDone} to ${rev}`);
            return verdictOf(problems, { expected: "c10's frames ±4; no announce after the second setAccordion; no Build mode window; the revision unchanged by Done", ok: "back to ↕, done", seenBy, tolerance: "±4 pt" });
          },
        },
        {
          name: "day01.c13 seats-without-save",
          expect: "Dev's seats and ↕ are kept in koko state, its variant and settings.json without pressing Save",
          async judge(t) {
            const { safety } = live(t);
            const s = await stateNow(t);
            const w3 = ws(s, 3);
            const problems: string[] = [...seatProblem(w3, 1, [herdrBundle]), ...seatProblem(w3, 2, [vscodeBundle, ghBundle])];
            if (zoneByNumber(w3, 2)?.accordion !== "vertical") problems.push("zone 2 is not vertical");
            const v0 = w3.variants[0];
            const vz = (n: number) => v0?.zones.find((z) => z.number === n);
            if (!sameList(vz(1)?.apps ?? [], [herdrBundle]) || !sameList(vz(2)?.apps ?? [], [vscodeBundle, ghBundle]) || vz(2)?.accordion !== "vertical") problems.push("variants[0] has other seats or marks");
            const path = join(safety.paths.kokoFolder, "settings.json");
            type Saved = { seats?: { zone: number; apps: string[] }[]; accordions?: { zone: number; direction: string }[] };
            const saved = await waitFor(
              t,
              async () => {
                const v = (JSON.parse(readFileSync(path, "utf8")) as { variants?: Record<string, Saved[]> }).variants?.["3"]?.[0];
                const seats = (z: number) => v?.seats?.find((x) => x.zone === z)?.apps ?? [];
                const ok = sameList(seats(1), [herdrBundle]) && sameList(seats(2), [vscodeBundle, ghBundle]) && Bun.deepEquals(v?.accordions ?? [], [{ zone: 2, direction: "vertical" }]);
                return ok ? true : undefined;
              },
              2_000,
              "settings.json's variants for workspace 3",
              200,
            );
            if (!saved.ok) problems.push("settings.json's variants for workspace 3 do not hold the seats and accordions [{zone 2, vertical}] within 2 s");
            return verdictOf(problems, { expected: `Dev zone 1 seats [${herdrBundle}], zone 2 [${vscodeBundle}, ${ghBundle}] vertical, in state, variants[0] and settings.json within 2 s; no Save`, ok: "kept without Save", seenBy: `koko state and ${path}` });
          },
        },
      ],
    },
    {
      text: "Flip between the editor and GitHub Desktop: ⌃⌥⌘C twice",
      driver: "hotkey",
      why: "I flip between them without leaving the keyboard.",
      async run(t, ctx) {
        const { events } = live(t);
        const desk = await readDesk(t);
        const vs = await bind(t, "vscode");
        await focusWindow(t, desk, vs.windowID, "AW");
        const devIds = ws(desk.state, 3).windows.map((w) => w.windowID);
        const frames = new Map<number, Rect>();
        for (const id of devIds) frames.set(id, await axFrame(t, id));
        ctx.cycle = { fronts: [vs.windowID], borders: [], rev: await revision(t), frames };
        for (let i = 0; i < 2; i++) {
          const front = ctx.cycle.fronts.at(-1) ?? null;
          const mark = events.mark();
          await postKey(t, desk, "ctrl+alt+cmd+c", { side: "AW", window: front ?? undefined });
          if (!(await events.waitFor(/^#\d+ cycleZone\b/, { after: mark, capMs: 3_000 }))) throw new Error(`koko logged no cycleZone line after press ${i + 1}`);
          const next = await frontAfter(t, front);
          ctx.cycle.fronts.push(next);
          if (next !== null) ctx.cycle.borders.push(...(await borderProblems(t, next, `window ${next}`)));
        }
      },
      checks: [
        {
          name: "day01.c14 cycle-raises-only",
          expect: "the front window goes VS Code, GitHub Desktop, VS Code, with its border each time, and nothing moves",
          kind: "unchanged",
          handledBy: /^#\d+ cycleZone\b/,
          async judge(t, ctx) {
            const c = ctx.cycle;
            const s = await stateNow(t);
            if (c === undefined) return info({ expected: "", actual: "not run", seenBy });
            const members = stack(ws(s, 3), 2);
            const next = (id: number | null) => {
              const at = members.find((m) => m.windowID === id);
              const higher = members.find((m) => at !== undefined && m.key > at.key);
              return (higher ?? members[0])?.windowID ?? null;
            };
            const want = [c.fronts[0] ?? null, next(c.fronts[0] ?? null), next(next(c.fronts[0] ?? null))];
            const problems: string[] = [];
            if (!Bun.deepEquals(c.fronts, want)) problems.push(`the front windows were ${c.fronts.join(" → ")}, not ${want.join(" → ")}`);
            const now = new Map<number, Rect>();
            for (const id of c.frames.keys()) now.set(id, await axFrame(t, id));
            problems.push(...framesHeld(c.frames, now, 1), ...c.borders);
            const rev = await revision(t);
            if (rev !== c.rev) problems.push(`the revision moved from ${c.rev} to ${rev}`);
            return verdictOf(problems, { expected: `fronts ${want.join(" → ")} (next higher key, wrapping); Dev frames ±1; revision unchanged; border(front) after each press`, ok: "raised in turn, nothing moved", seenBy: "kh windows focused, kh windows frame, koko ping and kh windows list", tolerance: "±1 pt" });
          },
        },
      ],
    },
    {
      text: "Open a second project",
      driver: "app",
      why: "Another repo should land in the stack without me dragging it.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        // Focusing VS Code on the AW first makes VS Code open the new window there (P10).
        await focusWindow(t, desk, (await bind(t, "vscode")).windowID, "AW");
        const w = await openWindow(t, desk, "vscode", "koko-e2e-dev2");
        ctx.dev2 = { owned: w.owned, openedOn: w.on };
        if (w.on === "AW") await live(t).koko.waitState((s) => inZone(s, s.workspaces.flatMap((x) => x.windows).find((x) => x.windowID === w.owned.cg), 3, 2), "the second VS Code window in Dev zone 2", 10_000);
      },
      checks: [
        {
          name: "day01.c15 second-project-seated",
          expect: "the second VS Code window takes its seat in Dev's stack by itself, and the stack makes room",
          async judge(t, ctx) {
            const d2 = ctx.dev2;
            if (d2 === undefined) return info({ expected: "", actual: "not run", seenBy });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const w = s.workspaces.flatMap((x) => x.windows).find((x) => x.windowID === d2.owned.cg);
            const facts = [`the second VS Code window first appeared on ${d2.openedOn ?? "no display"}`];
            if (d2.openedOn === null) return fail({ expected: "the window opens on the AW and is seated in Dev zone 2", actual: `VS Code opened on no display; it is ${placeOf(s, w)}`, seenBy, facts });
            if (d2.openedOn === "MB") {
              const holder = w === undefined ? undefined : workspaceOf(s, w.key);
              const v = { expected: "the window opens on the AW and is seated in Dev zone 2", actual: `VS Code opened on the MacBook; the seat path was not exercised; it is ${placeOf(s, w)}`, seenBy, facts };
              return holder?.number === desk.ai && w?.placement === "free" ? unsure(v) : verdictOf([v.actual], { ...v, ok: "" });
            }
            const problems: string[] = [];
            if (!inZone(s, w, 3, 2)) problems.push(`it is ${placeOf(s, w)} after 10 s`);
            const st = await stackProblems(t, desk, "vertical");
            problems.push(...st.problems);
            if (stack(ws(s, 3), 2).length !== 3) problems.push(`the stack has ${stack(ws(s, 3), 2).length} windows`);
            const herdr = roleWindow(s, "herdr");
            if (herdr !== undefined && ctx.herdrFrame !== undefined) problems.push(...frameProblem(await axFrame(t, herdr.windowID), ctx.herdrFrame, 1, "Herdr"));
            return verdictOf(problems, { expected: "in Dev zone 2 by its seat within 10 s; the three at A(Z, 3, i, ↕) ±4; Herdr ±1", ok: "seated in the stack", seenBy, tolerance: "±4 pt", facts });
          },
        },
      ],
    },
    {
      text: "Close that project again",
      driver: "ax",
      why: "Done with it; the stack closes up.",
      async run(t, ctx) {
        if (ctx.dev2 === undefined) throw new Error("no second VS Code window to close");
        t.note(`close: ${await live(t).apps.closeWindow(ctx.dev2.owned)}`);
      },
      checks: [
        {
          name: "day01.c16 stack-closes-up",
          expect: "the window leaves koko, the stack goes back to two, and VS Code keeps its seat",
          async judge(t, ctx) {
            const cg = ctx.dev2?.owned.cg;
            const gone = await live(t).koko.waitState((s) => !s.workspaces.some((w) => w.windows.some((x) => x.windowID === cg)), `window ${cg} gone from koko state`, 3_000);
            const desk = await readDesk(t);
            const problems: string[] = [];
            if (!gone.ok) problems.push(`window ${cg} is still in koko state after 3 s`);
            const st = await stackProblems(t, desk, "vertical");
            problems.push(...st.problems, ...framesHeld(ctx.stackFrames ?? new Map(), st.frames, 4));
            if (!seatsOf(ws(desk.state, 3), 2).includes(vscodeBundle)) problems.push("Dev zone 2 no longer seats VS Code");
            return verdictOf(problems, { expected: "gone from state within 3 s; GitHub Desktop and VS Code at c12's frames ±4; zone 2 still seats VS Code", ok: "closed up", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "Claude opens on the laptop",
      driver: "app",
      why: "On the laptop I read with Claude. If it is on the big screen, I send it to Ai with koko send.",
      async run(t, ctx) {
        const { koko, kh, apps, events } = live(t);
        const desk = await readDesk(t);
        let w = roleWindow(desk.state, "claude");
        if (w === undefined) {
          const running = (await kh.appList()).some((a) => a.bundle === claudeBundle);
          if (!running) await apps.launch("claude");
          const r = await koko.waitState((s) => roleWindow(s, "claude") !== undefined, "koko to track a Claude window", launchCapMs("claude"));
          w = r.ok ? roleWindow(r.value, "claude") : undefined;
          ctx.claudeHow = running ? "the owner's Claude window was bound" : "Claude was launched";
        } else ctx.claudeHow = "the owner's Claude window was bound";
        if (w === undefined) throw new Error("no Claude window in koko state");
        ctx.claudeFirst = await axFrame(t, w.windowID);
        const s = await koko.state();
        const holder = workspaceOf(s, w.key);
        const shown = s.displays.some((d) => d.activeWorkspace === holder?.id);
        const mark = events.mark();
        if (!shown) {
          // A parked window has no display to move it from; setup only, by CLI.
          await sendTo(t, desk.ai, w.key);
          ctx.claudeHow += `; it was in hidden workspace ${holder?.number ?? holder?.name}, sent to Ai by koko send`;
        } else if (displayAt(desk, ctx.claudeFirst) === "AW") {
          // An AX move onto the MacBook would be put back (docs/spec/displays.md, "A window moved to another display").
          await sendTo(t, desk.ai, w.key);
          if (!(await joins(t, w.windowID, desk.ai, 3_000))) throw new Error("Claude did not join Ai after koko send");
          ctx.claudeHow += "; it was on the AW and was sent to Ai by koko send";
        }
        await events.waitFor(/^#\d+ observed\b/, { after: mark, capMs: 3_000 });
      },
      checks: [
        {
          name: "day01.c17 claude-below-bar",
          expect: "Claude is a free window of Ai, below the MacBook's bar",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const w = roleWindow(s, "claude");
            const problems: string[] = [];
            const holder = w === undefined ? undefined : workspaceOf(s, w.key);
            if (holder?.number !== desk.ai || w?.placement !== "free") problems.push(`Claude is ${placeOf(s, w)}`);
            const now = w === undefined ? undefined : await axFrame(t, w.windowID);
            const top = V(desk.MB.d, desk.inset).y;
            if (now !== undefined && now.y < top - 1) problems.push(`Claude's top is ${now.y}, above ${top}`);
            const first = ctx.claudeFirst;
            const facts = [ctx.claudeHow ?? "", first === undefined ? "" : `first seen at ${rectText(first)}`, now !== undefined && first !== undefined && rectText(now) !== rectText(first) ? `now at ${rectText(now)}` : "not moved by koko"].filter((x) => x !== "");
            return verdictOf(problems, { expected: `Claude free in Ai, its top at least ${top - 1}`, ok: "free below the bar", seenBy, facts });
          },
        },
      ],
    },
    {
      text: "Claude alone, full width",
      driver: "panel",
      why: "I read with Claude alone, full width.",
      async run(t) {
        const { apps, desktop } = live(t);
        const desk = await readDesk(t);
        t.note(await apps.activate("claude"));
        if (!(await pollFocus(t, desk, "MB"))) throw new Error("focus did not move to the MacBook after activating Claude");
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "MB" });
        if (!(await waitFor(t, () => kokoWindow(t, "Build mode"), 3_000, "the build panel")).ok) throw new Error("no Build mode window after ⌃⌥⌘M");
        await desktop.press("Full", "Build mode");
        // Only a snap in build mode seats the app (docs/spec/build-mode-and-templates.md, Seats).
        await postKey(t, desk, "ctrl+alt+cmd+f1", { side: "MB", window: (await bind(t, "claude")).windowID });
        await desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "day01.c18 claude-full",
          expect: "Ai is one full zone and Claude fills it, seated",
          async judge(t) {
            const desk = await readDesk(t);
            await live(t).koko.waitState((s) => inZone(s, roleWindow(s, "claude"), desk.ai, 1), "Claude in Ai zone 1", 3_000);
            const s = await stateNow(t);
            const w1 = ws(s, desk.ai);
            const problems: string[] = [];
            const z = w1.zones[0];
            const full = FULL[0] as Fractions;
            const isFull = z !== undefined && Math.abs(z.x - full.x) < 1e-6 && Math.abs(z.y - full.y) < 1e-6 && Math.abs(z.width - full.w) < 1e-6 && Math.abs(z.height - full.h) < 1e-6;
            if (w1.zones.length !== 1 || !isFull) problems.push(`Ai zones ${w1.zones.map((x) => `(${x.x}, ${x.y}, ${x.width}, ${x.height})`).join(" ") || "none"}, not Full`);
            const claude = roleWindow(s, "claude");
            if (!inZone(s, claude, desk.ai, 1)) problems.push(`Claude is ${placeOf(s, claude)}`);
            else problems.push(...frameProblem(await axFrame(t, (claude as KWindow).windowID), Z(desk.MB.d, desk.inset, FULL[0] as Fractions), 4, "Claude"));
            problems.push(...seatProblem(w1, 1, [claudeBundle]));
            return verdictOf(problems, { expected: `Ai zones Full; Claude at Z(MB, Full) ±4; zone 1 seats [${claudeBundle}]`, ok: "Claude alone, full width", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "Back to halves when I need the docs",
      driver: "panel",
      why: "Docs go beside Claude.",
      async run(t, ctx) {
        const { desktop, events } = live(t);
        const desk = await readDesk(t);
        ctx.mark16 = events.mark();
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "MB" });
        if (!(await waitFor(t, () => kokoWindow(t, "Build mode"), 3_000, "the build panel")).ok) throw new Error("no Build mode window after ⌃⌥⌘M");
        await desktop.press("Halves", "Build mode");
        await desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "day01.c19 halves-claude-left",
          expect: "Claude takes the left half, the right half seats nothing yet, and nothing is reported",
          kind: "unchanged",
          handledBy: /^#\d+ chooseTemplate\b/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const w1 = ws(s, desk.ai);
            const claude = roleWindow(s, "claude");
            const zone = Z(desk.MB.d, desk.inset, half(0));
            const problems: string[] = [];
            if (!inZone(s, claude, desk.ai, 1)) problems.push(`Claude is ${placeOf(s, claude)}`);
            else problems.push(...frameProblem(await axFrame(t, (claude as KWindow).windowID), zone, 4, "Claude"));
            problems.push(...seatProblem(w1, 1, [claudeBundle]), ...seatProblem(w1, 2, []));
            const minW = spec("claude").minWidth;
            if (minW !== null && minW <= zone.width + 4) problems.push(...(await noAnnounce(t, ctx.mark16 ?? 0)));
            return verdictOf(problems, { expected: `Claude in zone 1 (the tie goes to the first zone, DWG-11) at Z(MB, Halves 1) ±4; zone 1 seats [${claudeBundle}], zone 2 none; no announce`, ok: "Claude on the left", seenBy, tolerance: "±4 pt" });
          },
        },
      ],
    },
    {
      text: "A Chrome window opens for the docs",
      driver: "app",
      why: "I open the docs in Chrome. If it opens on the big screen, I send it to Ai with koko send.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const w = await openWindow(t, desk, "chrome", "A");
        ctx.chromeA = w.owned;
        ctx.chromeFirst = { frame: w.first, on: w.on };
        if (w.on !== "MB") {
          // An AX move onto the MacBook would be put back (docs/spec/displays.md, "A window moved to another display").
          await sendTo(t, desk.ai, w.k.key);
          if (!(await joins(t, w.owned.cg, desk.ai, 3_000))) throw new Error("Chrome did not join Ai after koko send");
        }
        // A stand-in for how it opened: unmaximized, so its tab strip has room (D3-01).
        const v = V(desk.MB.d, desk.inset);
        ctx.chromeSet = { x: v.x + 200, y: v.y + 120, width: 900, height: 600 };
        await live(t).kh.setFrame(w.owned.cg, { x: ctx.chromeSet.x, y: ctx.chromeSet.y, w: 900, h: 600 });
      },
      checks: [
        {
          name: "day01.c20 chrome-free-below-bar",
          expect: "Chrome is a free window of Ai, it opened below the bar, and it stays where it was set",
          kind: "unchanged",
          handledBy: /^#\d+ observed/,
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const cg = ctx.chromeA?.cg;
            const w = s.workspaces.flatMap((x) => x.windows).find((x) => x.windowID === cg);
            const problems: string[] = [];
            const holder = w === undefined ? undefined : workspaceOf(s, w.key);
            if (holder?.number !== desk.ai || w?.placement !== "free") problems.push(`Chrome-A is ${placeOf(s, w)}`);
            const top = V(desk.MB.d, desk.inset).y;
            const facts: string[] = [];
            const first = ctx.chromeFirst;
            if (first !== undefined) {
              facts.push(`first seen on ${first.on ?? "no display"} at ${rectText(first.frame)}`);
              if (first.on === "MB" && first.frame.y < top - 1) problems.push(`its first-seen top ${first.frame.y} is above ${top}`);
              if (first.on !== "MB") facts.push("sent to Ai by koko send");
            }
            await waitMs(t, 2_000);
            if (cg !== undefined && ctx.chromeSet !== undefined) problems.push(...frameProblem(await axFrame(t, cg), ctx.chromeSet, 2, "Chrome-A 2 s after the set"));
            return verdictOf(problems, { expected: `Chrome-A free in Ai, first seen with its top at least ${top - 1}, at its set frame ±2 two seconds later`, ok: "free and still", seenBy, tolerance: "±2 pt", facts });
          },
        },
      ],
    },
    {
      text: "Drag Chrome into the right half",
      driver: "drag",
      why: "Chrome goes beside Claude, 50/50.",
      async run(t, ctx) {
        const { kh, desktop } = live(t);
        const desk = await readDesk(t);
        const cg = ctx.chromeA?.cg;
        if (cg === undefined) throw new Error("no Chrome-A window");
        ctx.claudeBefore = await axFrame(t, (await bind(t, "claude")).windowID);
        const v = V(desk.MB.d, desk.inset);
        // Only a drop in build mode seats Chrome (docs/spec/build-mode-and-templates.md, Seats).
        await reassert(t, desk, "MB");
        await postKey(t, desk, "ctrl+alt+cmd+m", { side: "MB" });
        const panel = await waitFor(t, () => kokoWindow(t, "Build mode"), 3_000, "the build panel");
        if (!panel.ok) throw new Error("no Build mode window after ⌃⌥⌘M");
        await belowPanel(t, cg, panel.value.frame, v);
        // The tab strip: kh's title-bar grab refuses a tab (P07).
        const point = await grabPoint(t, cg, "titlebar", false);
        if (point === null) ctx.fallback18 = "drag not exercised: no safe title-bar point (P07)";
        else {
          try {
            ctx.drag18 = await kh.drag({ window: cg, from: point, to: { x: v.x + 0.75 * v.width, y: v.y + 0.35 * v.height }, kind: "move", watchPid: await kokoPid(t) });
          } catch (e) {
            ctx.fallback18 = `drag not exercised: ${message(e)}`;
          }
        }
        if (ctx.fallback18 !== undefined) {
          t.note(ctx.fallback18);
          await focusWindow(t, desk, cg, "MB");
          await postKey(t, desk, "ctrl+alt+cmd+f2", { side: "MB", window: cg });
        }
        await desktop.press("Done", "Build mode");
      },
      checks: [
        {
          name: "day01.c21 overlay-on-macbook",
          // The zones stay drawn while building (build-mode spec, "Zones stay drawn during build mode"): gone after Done.
          expect: "while dragging, koko's overlay covers the MacBook's zone area only, and it is gone after Done",
          async judge(t, ctx) {
            const desk = await readDesk(t);
            const want = V(desk.MB.d, desk.inset);
            const expected = `a koko layer-1000 window at ${rectText(want)} ±1 during the drag, never on the AW, none on screen 300 ms after Done`;
            if (ctx.drag18 === undefined) return unsure({ expected, actual: ctx.fallback18 ?? "no drag", seenBy: "kh mouse drag --watch-pid" });
            const overlays = ctx.drag18.timeline.flatMap((x) => x.koko ?? []).filter((k) => k.layer === 1000).map((k) => rectOf(k.frame));
            const problems: string[] = [];
            if (!overlays.some((r) => frameProblem(r, want, 1, "overlay").length === 0)) problems.push(`no overlay at the MacBook's zone area (seen: ${[...new Set(overlays.map(rectText))].join("; ") || "none"})`);
            const onAw = overlays.filter((r) => displayAt(desk, r) === "AW");
            if (onAw.length > 0) problems.push(`an overlay on the AW at ${rectText(onAw[0] as Rect)}`);
            await waitMs(t, 300);
            // `kh windows list` lists every window: the overlay and the HUD panels stay in it after orderOut.
            const left = (await live(t).kh.windows({ pid: await kokoPid(t) })).filter((w) => w.layer === 1000 && w.onscreen);
            if (left.length > 0) problems.push(`${left.length} overlay window(s) on screen 300 ms after Done`);
            return verdictOf(problems, { expected, ok: "the overlay showed on the MacBook only", seenBy: "kh mouse drag --watch-pid and kh windows list" });
          },
        },
        {
          name: "day01.c22 chrome-right-half",
          expect: "Chrome fills Ai's right half, seated, Claude stays, and Chrome has the border",
          async judge(t, ctx) {
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const cg = ctx.chromeA?.cg;
            const w = s.workspaces.flatMap((x) => x.windows).find((x) => x.windowID === cg);
            const problems: string[] = [];
            if (!inZone(s, w, desk.ai, 2) || cg === undefined) problems.push(`Chrome-A is ${placeOf(s, w)}`);
            else {
              problems.push(...frameProblem(await axFrame(t, cg), Z(desk.MB.d, desk.inset, half(1)), 2, "Chrome-A"));
              problems.push(...(await borderProblems(t, cg, "Chrome-A")));
            }
            problems.push(...seatProblem(ws(s, desk.ai), 2, [chromeBundle]));
            const claude = roleWindow(s, "claude");
            if (claude !== undefined && ctx.claudeBefore !== undefined) problems.push(...frameProblem(await axFrame(t, claude.windowID), ctx.claudeBefore, 1, "Claude"));
            const v = verdictOf(problems, { expected: `Chrome-A at Z(MB, Halves 2) ±2; Ai zone 2 seats [${chromeBundle}]; Claude ±1; border(Chrome-A) on the MacBook`, ok: "50/50", seenBy, tolerance: "±2 pt", shot: await shotOf(t, "day01-c22-mb", desk, "MB") });
            return withFallback(v, ctx.fallback18);
          },
        },
      ],
    },
    {
      text: "Back to Claude",
      driver: "app",
      why: "I go back and forth between Claude and the editor; nothing may move.",
      async run(t, ctx) {
        // The quick profile ends day-01 once Chrome joins 50/50 (day01.c22; R1 §2b day-01 step 8).
        t.cut("quick");
        ctx.allBefore = await windowFrames(t);
        ctx.revBefore = await revision(t);
        ctx.markActivate = live(t).events.mark();
        t.note(await live(t).apps.activate("claude"));
      },
      checks: [activateCheck("day01.c23 activate-claude-nothing-moves", "claude", "MB")],
    },
    {
      text: "Over to the editor",
      driver: "app",
      why: "I go back and forth between Claude and the editor; nothing may move.",
      async run(t, ctx) {
        ctx.allBefore = await windowFrames(t);
        ctx.revBefore = await revision(t);
        ctx.markActivate = live(t).events.mark();
        t.note(await live(t).apps.activate("vscode"));
      },
      checks: [activateCheck("day01.c24 activate-editor-nothing-moves", "vscode", "AW")],
    },
    {
      text: "Give Chrome more room",
      driver: "drag",
      why: "The docs page is cramped.",
      async run(t, ctx) {
        const r = await dragDivider(t, ctx, 0.42);
        ctx.skip21 = r.skip;
        ctx.drag21 = r.drag;
        ctx.mark21 = r.mark;
      },
      checks: [
        {
          name: "day01.c25 divider-moves",
          expect: "the divider lands where Chrome's left edge was dropped, both windows follow, Claude moved only on mouse-up, and the seats stay",
          async judge(t, ctx) {
            const expected = "zone 1 width f ±0.003; Claude at Z(MB, (0, 0, f, 1)) ±4, Chrome-A at Z(MB, (f, 0, 1−f, 1)) ±2; Claude still before mouse-up; seats unchanged";
            if (ctx.drag21?.droppedFrame === null || ctx.drag21 === undefined) return unsure({ expected, actual: ctx.skip21 ?? "the drag reported no dropped frame", seenBy: "kh mouse drag" });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const v = V(desk.MB.d, desk.inset);
            const f = (ctx.drag21.droppedFrame.x - v.x) / v.width;
            const w1 = ws(s, desk.ai);
            const problems: string[] = [];
            const z1 = zoneByNumber(w1, 1);
            if (z1 === undefined || Math.abs(z1.width - f) > 0.003) problems.push(`zone 1 width ${z1?.width}, the drop ${f.toFixed(4)}`);
            const claude = roleWindow(s, "claude");
            const cg = ctx.chromeA?.cg;
            if (claude !== undefined) problems.push(...frameProblem(await axFrame(t, claude.windowID), Z(desk.MB.d, desk.inset, { x: 0, y: 0, w: f, h: 1 }), 4, "Claude"));
            if (cg !== undefined) problems.push(...frameProblem(await axFrame(t, cg), Z(desk.MB.d, desk.inset, { x: f, y: 0, w: 1 - f, h: 1 }), 2, "Chrome-A"));
            const near = ctx.drag21.timeline.flatMap((x) => x.near ?? []).filter((n) => n.id === claude?.windowID);
            if (ctx.claudeBefore !== undefined && near.some((n) => frameProblem(rectOf(n.frame), ctx.claudeBefore as Rect, 1, "").length > 0)) problems.push("Claude moved before mouse-up");
            problems.push(...seatProblem(w1, 1, [claudeBundle]), ...seatProblem(w1, 2, [chromeBundle]));
            const minW = spec("claude").minWidth;
            const screens = (await noAnnounce(t, ctx.mark21 ?? 0)).length > 0;
            const hudDue = minW !== null && Math.round(f * v.width) < minW - 4;
            if (screens !== hudDue) problems.push(hudDue ? "no Claude HUD although Claude does not fit" : "a HUD came although Claude fits");
            const verdict = verdictOf(problems, { expected, ok: `the divider at ${f.toFixed(4)}`, seenBy: "kh mouse drag, koko state and kh windows frame", tolerance: "±0.003 of the dropped edge" });
            return Math.abs(f - 0.42) > 0.005 && verdict.status === "PASS" ? unsure({ ...verdict, actual: `drop landed at ${f.toFixed(4)}` }) : verdict;
          },
        },
      ],
    },
    {
      text: "About half again",
      driver: "drag",
      why: "I put it back about half and expect it exact.",
      async run(t, ctx) {
        const r = await dragDivider(t, ctx, 0.49);
        ctx.skip22 = r.skip;
      },
      checks: [
        {
          name: "day01.c26 magnet-half",
          expect: "the divider snaps to exactly half, and both windows are back at their halves",
          async judge(t, ctx) {
            const expected = "zone 1 width exactly 0.5; Claude at Z(MB, Halves 1) ±4, Chrome-A at Z(MB, Halves 2) ±2";
            if (ctx.skip22 !== undefined) return unsure({ expected, actual: ctx.skip22, seenBy: "kh windows grab" });
            const s = await stateNow(t);
            const desk = await readDesk(t, s);
            const problems: string[] = [];
            const z1 = zoneByNumber(ws(s, desk.ai), 1);
            if (z1 === undefined || Math.abs(z1.width - 0.5) >= 1e-6) problems.push(`zone 1 width ${z1?.width}`);
            const claude = roleWindow(s, "claude");
            const cg = ctx.chromeA?.cg;
            if (claude !== undefined) problems.push(...frameProblem(await axFrame(t, claude.windowID), Z(desk.MB.d, desk.inset, half(0)), 4, "Claude"));
            if (cg !== undefined) problems.push(...frameProblem(await axFrame(t, cg), Z(desk.MB.d, desk.inset, half(1)), 2, "Chrome-A"));
            return verdictOf(problems, { expected, ok: "exactly half", seenBy, tolerance: "|Δ| < 1e-6 for the magnet" });
          },
        },
      ],
    },
    {
      text: "Close Chrome by mistake",
      driver: "ax",
      why: "I closed the docs window by mistake.",
      async run(t, ctx) {
        if (ctx.chromeA === undefined) throw new Error("no Chrome-A window");
        ctx.claudeBefore = await axFrame(t, (await bind(t, "claude")).windowID);
        t.note(`close: ${await live(t).apps.closeWindow(ctx.chromeA)}`);
      },
      checks: [
        {
          name: "day01.c27 chrome-forgotten",
          expect: "Chrome-A leaves koko, Ai's right half still seats Chrome, and Claude stays",
          async judge(t, ctx) {
            const desk = await readDesk(t);
            const cg = ctx.chromeA?.cg;
            const gone = await live(t).koko.waitState((s) => !s.workspaces.some((w) => w.windows.some((x) => x.windowID === cg)), `window ${cg} gone from koko state`, 3_000);
            const s = await stateNow(t);
            const problems: string[] = [];
            if (!gone.ok) problems.push(`Chrome-A is still in koko state after 3 s (bug #15: a zombie member)`);
            problems.push(...seatProblem(ws(s, desk.ai), 2, [chromeBundle]));
            const claude = roleWindow(s, "claude");
            if (claude !== undefined && ctx.claudeBefore !== undefined) problems.push(...frameProblem(await axFrame(t, claude.windowID), ctx.claudeBefore, 1, "Claude"));
            return verdictOf(problems, { expected: `gone from state within 3 s; Ai zone 2 seats [${chromeBundle}]; Claude ±1`, ok: "forgotten, the seat kept", seenBy });
          },
        },
      ],
    },
    {
      text: "Open a new Chrome window",
      driver: "app",
      why: "It should go back to its half by itself.",
      async run(t, ctx) {
        const desk = await readDesk(t);
        const owned = await live(t).apps.newWindow("chrome", "A2");
        // This window is chromeA from here on.
        ctx.chromeA = owned;
        const k = await tracked(t, owned.cg, launchCapMs("chrome"));
        ctx.chromeA2On = k === null ? null : displayAt(desk, await axFrame(t, owned.cg));
      },
      checks: [
        {
          name: "day01.c28 seat-catches-chrome",
          expect: "within 10 s, with no gesture, the new Chrome window is in Ai's right half",
          async judge(t, ctx) {
            const desk = await readDesk(t);
            const cg = ctx.chromeA?.cg;
            const { koko, kh } = live(t);
            const seated = await koko.waitState((s) => inZone(s, s.workspaces.flatMap((w) => w.windows).find((x) => x.windowID === cg), desk.ai, 2), "the new Chrome window in Ai zone 2", 10_000);
            const s = await stateNow(t);
            const w = s.workspaces.flatMap((x) => x.windows).find((x) => x.windowID === cg);
            const problems: string[] = [];
            if (!seated.ok || cg === undefined) problems.push(`it is ${placeOf(s, w)} after 10 s`);
            else problems.push(...frameProblem(await axFrame(t, cg), Z(desk.MB.d, desk.inset, half(1)), 2, "Chrome-A"));
            const facts = [`it opened on ${ctx.chromeA2On ?? "no display"}: ${ctx.chromeA2On === "MB" ? "a seated newcomer" : "the daily-workflow-gaps Issue 18 path"}`];
            if (ctx.chromeA2On === "AW") {
              if (s.focusedDisplay !== desk.MB.key) problems.push(`focusedDisplay ${s.focusedDisplay}, not the MacBook`);
              if ((await kh.focused()).window !== cg) problems.push("the focused window is not Chrome-A");
            }
            return verdictOf(problems, { expected: "in Ai zone 2 within 10 s at Z(MB, Halves 2) ±2; from the AW also the MacBook focused with Chrome-A in front", ok: "caught by its seat", seenBy, tolerance: "±2 pt", facts });
          },
        },
      ],
    },
  ],
  never: [
    { name: "herdr-untouched", text: "Herdr is never activated, focused or typed into" },
    { name: "no-content-clicks", text: "no click inside GitHub Desktop's or VS Code's content, VS Code's command centre included" },
    { name: "never-quit", text: "GitHub Desktop, T3 Code and Herdr are never quit" },
  ],
  leaves: `the ${morning.name} desk: Ai on the MacBook (Claude | Chrome, seated), the initial AW workspace hidden, 3 "Dev" on the AW (Herdr | VS Code and GitHub Desktop ↕, seated)`,
});

/** c23 and c24: an activation is a ⌘Tab stand-in that switches nothing and moves nothing. */
function activateCheck(name: string, role: "claude" | "vscode", side: Side) {
  return {
    name,
    expect: `activating ${role === "claude" ? "Claude" : "VS Code"} moves nothing on either display, and the ${side === "MB" ? "MacBook" : "AW"} gets the focus and the border`,
    kind: "unchanged" as const,
    handledBy: /^#\d+ activated\b/,
    async judge(t: T, ctx: Ctx): Promise<Verdict> {
      const s = await stateNow(t);
      const desk = await readDesk(t, s);
      const problems: string[] = [];
      const line = processedSince(t, ctx.markActivate ?? 0, /^#\d+ activated\b/)[0];
      if (line?.event.type === "processed" && line.event.shownBefore !== undefined) problems.push(`the activated line switched: ${line.message}`);
      problems.push(...framesHeld(ctx.allBefore ?? new Map(), await windowFrames(t), 1));
      const rev = await revision(t);
      if (rev !== ctx.revBefore) problems.push(`the revision moved from ${ctx.revBefore} to ${rev}`);
      if (s.focusedDisplay !== desk[side].key) problems.push(`focusedDisplay ${s.focusedDisplay}`);
      const w = roleWindow(s, role, await titlesOf(t));
      if (w === undefined) problems.push(`no ${role} window`);
      else {
        problems.push(...(await borderProblems(t, w.windowID, role)));
        if (role === "vscode") {
          const st = await stackProblems(t, desk, "vertical", [w.windowID]);
          problems.push(...st.problems);
        }
      }
      return verdictOf(problems, { expected: `no shown part; every frame on both displays ±1; revision unchanged; focusedDisplay ${desk[side].key}; border(${role})${role === "vscode" ? " at its accordion frame" : ""}`, ok: "focus moved, nothing else", seenBy: "koko's events log, kh windows list and koko ping", tolerance: "±1 pt" });
    },
  };
}

/** Steps 21 and 22: Chrome-A's left edge, 2 pt inside at mid-height, dragged to `x = V.x + frac·V.w` (D3-02). */
async function dragDivider(t: T, ctx: Ctx, frac: number): Promise<{ skip?: string; drag?: KhDrag; mark: number }> {
  const { kh, events } = live(t);
  const desk = await readDesk(t);
  const cg = ctx.chromeA?.cg;
  if (cg === undefined) throw new Error("no Chrome-A window");
  ctx.claudeBefore = await axFrame(t, (await bind(t, "claude")).windowID);
  const point = await grabPoint(t, cg, "edge:left", false);
  const mark = events.mark();
  if (point === null) {
    const skip = "divider drag not exercised: no grab point on Chrome's left edge (P07)";
    t.note(skip);
    return { skip, mark };
  }
  const v = V(desk.MB.d, desk.inset);
  try {
    return { drag: await kh.drag({ window: cg, from: point, to: { x: v.x + frac * v.width, y: point.y }, kind: "edge" }), mark };
  } catch (e) {
    const skip = `divider drag not exercised: ${message(e)}`;
    t.note(skip);
    return { skip, mark };
  }
}
