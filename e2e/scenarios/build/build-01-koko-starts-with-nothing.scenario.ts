import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { fail, info, nothing, pass, scenario, unsure, type T, type Verdict } from "../../src/dsl/scenario";
import { catalog, rowOfBundle } from "../../src/drivers/app-catalog";
import type { KhDisplay, KhTexts } from "../../src/drivers/kh-types";
import { KokoDown } from "../../src/drivers/koko";
import { displayGeometry, rectText, type Fractions } from "../../src/oracles/frames";
import type { KokoState, Rect } from "../../src/oracles/state";
import { statusLabel } from "../../src/oracles/ui";
import { seedDrift } from "../../src/safety/seed";
import {
  announcedSince,
  fresh,
  framesHeld,
  HALVES,
  kokoPid,
  launchSettled,
  live,
  postKey,
  probedFact,
  processedSince,
  readDesk,
  reassert,
  rectOf,
  revision,
  seededInset,
  settledFrames,
  shownBorders,
  V,
  verdictOf,
  windowFrames,
  type Desk,
  type Side,
} from "../fixtures";

/** A window as it was before koko started (`F0`). */
type Before = { id: number; app: string; frame: Rect; side: Side | null; overBar: boolean };
type Ctx = {
  quit?: string;
  stateFileLeft?: boolean;
  settingsSha?: string;
  f0: Before[];
  readyMs?: number;
  unsettled?: string | null;
  ping?: { ready: boolean; trust: string };
  desk?: Desk;
  hud?: { skipped: string } | { texts: KhTexts; mark: number; rev: string; before: Map<number, Rect> };
};

const sha256 = (text: string): string => new Bun.CryptoHasher("sha256").update(text).digest("hex");
/** koko's own launch has no probed time (P12 measured apps); the cap is koko-life's ready wait. */
const readyCapMs = 15_000;
const sanityV: Record<Side, Record<Side, Rect>> = {
  AW: { MB: { x: -1470, y: 798, width: 1470, height: 869 }, AW: { x: 0, y: 84, width: 1920, height: 930 } },
  MB: { MB: { x: 0, y: 87, width: 1470, height: 803 }, AW: { x: -242, y: -996, width: 1920, height: 996 } },
};

/** Which display holds the centre of `r`, by macOS's frames: the built-in panel is the MacBook. */
function sideOf(displays: KhDisplay[], r: Rect): { side: Side; d: KhDisplay } | null {
  const cx = r.x + r.width / 2;
  const cy = r.y + r.height / 2;
  const d = displays.find((x) => cx >= x.frame.x && cx < x.frame.x + x.frame.w && cy >= x.frame.y && cy < x.frame.y + x.frame.h);
  return d === undefined ? null : { side: d.builtIn ? "MB" : "AW", d };
}
const appName = (bundle: string | null): string => (bundle === null ? "an app without a bundle id" : (rowOfBundle(bundle)?.name ?? bundle));
const sameFrac = (z: { x: number; y: number; width: number; height: number }, f: Fractions | undefined) =>
  f !== undefined && Math.abs(z.x - f.x) < 1e-6 && Math.abs(z.y - f.y) < 1e-6 && Math.abs(z.width - f.w) < 1e-6 && Math.abs(z.height - f.h) < 1e-6;

function hudReadable(): boolean | undefined {
  const fits = probedFact("P05", "doesNotFit") as { seenByAx?: unknown } | undefined;
  const zone = probedFact("P05", "noZone5") as { seenByAx?: unknown } | undefined;
  if (fits === undefined && zone === undefined) return undefined;
  return fits?.seenByAx === true || zone?.seenByAx === true;
}

async function stateOf(t: T): Promise<KokoState> {
  return live(t).koko.state();
}

export default scenario<Ctx>({
  id: "build-01",
  title: "koko starts with nothing: two screens, nothing moves",
  story: "Day zero: koko has no saved desk at all. The owner's windows are already open on the MacBook and the AW when koko starts; it makes one workspace per screen, takes every window in where it sits, and moves only a window that sits over the bar.",
  catches: "A first launch that moves windows, snaps them into zones, puts a window in the other screen's workspace, makes one workspace instead of two, cuts the wrong inset, or rewrites the seeded settings.",
  tags: ["build"],
  // It starts from nothing and runs the reset and the launch as its own steps, so the session must back up and seed first.
  needs: { backup: true },
  start: nothing(),
  // Every catalog bundle: c7 is the stricter check of what moved.
  mayMove: Object.values(catalog).map((r) => r.bundleId),
  deskOff: "koko is quit on purpose after step 1, so there is no koko state to judge; c7 checks what moved",
  context: () => ({ f0: [] }),
  steps: [
    {
      text: "koko is quit and starts from nothing",
      driver: "app",
      why: "Day zero: I start koko with no saved desk at all.",
      async run(t, ctx) {
        const { safety, koko, kh } = live(t);
        await safety.freshStart({ launch: false });
        ctx.quit = await koko.ping().then(
          (p) => `running, pid ${p.pid}`,
          (e: unknown) => {
            if (e instanceof KokoDown) return "not_running";
            throw e;
          },
        );
        ctx.stateFileLeft = existsSync(join(safety.paths.kokoFolder, "state.json"));
        const settings = join(safety.paths.kokoFolder, "settings.json");
        ctx.settingsSha = existsSync(settings) ? sha256(readFileSync(settings, "utf8")) : "no file";
        const displays = await kh.displays();
        const listed = (await kh.windows()).filter((w) => w.layer === 0 && w.onscreen);
        const settled = await settledFrames(t, listed.map((w) => w.id), "electron");
        const inset = seededInset(t);
        ctx.f0 = listed.map((w) => {
          const frame = settled.frames.get(w.id) ?? rectOf(w.frame);
          const at = sideOf(displays, frame);
          return { id: w.id, app: appName(w.bundle), frame, side: at?.side ?? null, overBar: at !== null && frame.y < V(at.d, inset).y - 1 };
        });
      },
      checks: [
        {
          name: "build01.c1 empty-and-quit",
          expect: "koko is not running, there is no state.json, and settings.json is the seed byte for byte",
          gate: true,
          async judge(t, ctx) {
            const seeded = live(t).safety.seeded();
            const want = seeded === null ? "no seed" : sha256(JSON.stringify(seeded, null, 2));
            const problems: string[] = [];
            if (ctx.quit !== "not_running") problems.push(`koko ping: ${ctx.quit}`);
            if (ctx.stateFileLeft) problems.push("state.json is still there");
            if (ctx.settingsSha !== want) problems.push(`settings.json sha256 ${ctx.settingsSha}, the seed's ${want}`);
            const over = ctx.f0.filter((w) => w.overBar).map((w) => w.app);
            return verdictOf(problems, {
              expected: "koko ping not_running, no state.json, settings.json sha256 equal to the seed's",
              ok: "koko is quit on an empty state with the seed",
              seenBy: "koko ping, the koko folder and the seed",
              facts: [`${ctx.f0.length} on-screen windows before the launch`, `over the bar: ${over.length === 0 ? "none" : over.join(", ")}`],
            });
          },
        },
      ],
    },
    {
      text: "Launch koko",
      driver: "app",
      why: "My windows are already open on both screens, and nothing may jump.",
      async run(t, ctx) {
        const { safety, koko, events } = live(t);
        const mark = events.mark();
        const started = t.clock.now();
        let why: string | null = null;
        try {
          await safety.launch();
        } catch (e) {
          why = e instanceof Error ? e.message : String(e);
        }
        ctx.readyMs = t.clock.now() - started;
        ctx.unsettled = why ?? (await launchSettled(t, mark, readyCapMs));
        t.settled({ kind: "log", ms: t.clock.now() - started, capped: ctx.unsettled !== null });
        const p = await koko.ping();
        ctx.ping = { ready: p.ready, trust: p.trust };
        ctx.desk = await readDesk(t);
      },
      checks: [
        {
          name: "build01.c2 ready",
          expect: "koko says ready and trusted within the cap, and koko state is live at schema 10",
          gate: true,
          async judge(t, ctx) {
            const s = await stateOf(t);
            const problems: string[] = [];
            if (ctx.ping?.ready !== true || ctx.ping.trust !== "trusted") problems.push(`ping ready ${String(ctx.ping?.ready)}, trust ${ctx.ping?.trust}`);
            if (ctx.unsettled !== null && ctx.unsettled !== undefined) problems.push(ctx.unsettled);
            if ((ctx.readyMs ?? Infinity) > readyCapMs) problems.push(`ready after ${ctx.readyMs} ms`);
            if (s.source !== "live" || s.schemaVersion !== 10) problems.push(`state source ${s.source}, schema ${s.schemaVersion}`);
            return verdictOf(problems, { expected: `ready and trusted within ${readyCapMs / 1000} s, then a launched and an observed line; state live, schema 10`, ok: `ready in ${ctx.readyMs} ms`, seenBy: "koko ping, koko state and koko's events log" });
          },
        },
        {
          name: "build01.c3 display-geometry",
          expect: "koko's visible frame of each display is macOS's minus the seeded inset, ±1 pt",
          async judge(t, ctx) {
            const desk = ctx.desk as Desk;
            const s = await stateOf(t);
            const macs = desk.displays.map((d) => ({ uuid: d.uuid ?? "", cgId: d.cgId ?? 0, main: d.main, name: d.name, frame: rectOf(d.frame), visible: rectOf(d.visible) }));
            const v = displayGeometry(s, macs, desk.inset);
            if (v.status !== "PASS") return v;
            const drift = (["MB", "AW"] as const).filter((side) => rectText(V(desk[side].d, desk.inset)) !== rectText(sanityV[desk.main][side]));
            if (drift.length === 0) return v;
            return unsure({ ...v, actual: `${v.actual}; desk changed: ${drift.map((side) => `${side} V is ${rectText(V(desk[side].d, desk.inset))}, the sanity table ${rectText(sanityV[desk.main][side])}`).join("; ")}` });
          },
        },
        {
          name: "build01.c4 two-workspaces",
          expect: "exactly the two default workspaces, numbered from the main screen",
          async judge(t, ctx) {
            const desk = ctx.desk as Desk;
            const s = await stateOf(t);
            const shown = (side: Side) => s.workspaces.find((w) => w.id === s.displays.find((d) => d.id === desk[side].key)?.activeWorkspace);
            const text = (w: KokoState["workspaces"][number] | undefined) => (w === undefined ? "nothing" : `${w.number} "${w.name}"`);
            const problems: string[] = [];
            if (s.workspaces.length !== 2) problems.push(`${s.workspaces.length} workspaces`);
            if (text(shown("MB")) !== `${desk.ai} "Workspace ${desk.ai}"`) problems.push(`the MacBook shows ${text(shown("MB"))}`);
            if (text(shown("AW")) !== `${desk.spare} "Workspace ${desk.spare}"`) problems.push(`the AW shows ${text(shown("AW"))}`);
            return verdictOf(problems, { expected: `MacBook: ${desk.ai} "Workspace ${desk.ai}"; AW: ${desk.spare} "Workspace ${desk.spare}"`, ok: "as expected", seenBy: "koko state" });
          },
        },
        {
          name: "build01.c5 halves-both",
          expect: "each workspace has Halves, no accordion and no seats, and one active variant Variant 1 with the same zones",
          async judge(t) {
            const s = await stateOf(t);
            const problems: string[] = [];
            for (const ws of s.workspaces) {
              const zones = [...ws.zones].sort((a, b) => a.number - b.number);
              if (zones.length !== 2 || zones.some((z, i) => !sameFrac(z, HALVES[i]))) problems.push(`workspace ${ws.number} zones are not Halves`);
              for (const z of zones) {
                if (z.accordion !== null) problems.push(`workspace ${ws.number} zone ${z.number} accordion ${z.accordion}`);
                if (z.apps.length > 0) problems.push(`workspace ${ws.number} zone ${z.number} seats ${z.apps.join(", ")}`);
              }
              const v = ws.variants;
              if (v.length !== 1 || v[0]?.name !== "Variant 1" || v[0].active !== true) problems.push(`workspace ${ws.number} variants ${v.map((x) => `${x.name}${x.active ? " (active)" : ""}`).join(", ") || "none"}`);
              const vz = [...(v[0]?.zones ?? [])].sort((a, b) => a.number - b.number);
              if (vz.length !== zones.length || vz.some((z, i) => !sameFrac(z, HALVES[i]) || z.accordion !== null || z.apps.length > 0)) problems.push(`workspace ${ws.number}'s variant has other zones`);
            }
            return verdictOf(problems, { expected: "Halves, accordion null, seats [] in both, one variant {Variant 1, active} with the same zones", ok: "as expected", seenBy: "koko state" });
          },
        },
        {
          name: "build01.c6 members-by-centre",
          expect: "every window koko tracks is a free member of the workspace shown on the display that held its centre before the launch",
          async judge(t, ctx) {
            const desk = ctx.desk as Desk;
            const s = await stateOf(t);
            const problems: string[] = [];
            let tracked = 0;
            for (const w of ctx.f0) {
              const holder = s.workspaces.find((ws) => ws.windows.some((x) => x.windowID === w.id));
              const k = holder?.windows.find((x) => x.windowID === w.id);
              if (holder === undefined || k === undefined) continue;
              tracked++;
              const want = w.side === null ? undefined : s.displays.find((d) => d.id === desk[w.side as Side].key)?.activeWorkspace;
              if (holder.id !== want) problems.push(`${w.app} window ${w.id} (centre on ${w.side ?? "no display"}) is in workspace ${holder.number}`);
              if (k.placement !== "free") problems.push(`${w.app} window ${w.id} is ${k.placement ?? "unplaced"}, not free`);
            }
            return verdictOf(problems, { expected: "each tracked window free in the workspace of the display holding its centre", ok: `${tracked} of ${ctx.f0.length} windows tracked, each where its centre was`, seenBy: "koko state joined to the frames before the launch by windowID" });
          },
        },
        {
          name: "build01.c7 nothing-moved",
          expect: "every window is where it was, ±1 pt, except a window over the bar, whose top is now the zone area's top",
          kind: "unchanged",
          handledBy: /^#\d+ observed/,
          async judge(t, ctx) {
            const desk = ctx.desk as Desk;
            const after = (await settledFrames(t, ctx.f0.map((w) => w.id), "electron")).frames;
            const problems: string[] = [];
            for (const w of ctx.f0) {
              const now = after.get(w.id);
              if (now === undefined) {
                problems.push(`${w.app} window ${w.id} is gone`);
                continue;
              }
              let want = w.frame;
              if (w.overBar && w.side !== null) {
                const v = V(desk[w.side].d, desk.inset);
                want = { x: w.frame.x, y: v.y, width: w.frame.width, height: Math.min(w.frame.height, v.height) };
              }
              const off = (["x", "y", "width", "height"] as const).filter((k) => Math.abs(now[k] - want[k]) > 1);
              if (off.length > 0) problems.push(`${w.app} window ${w.id} at ${rectText(now)}, expected ${rectText(want)}${w.overBar ? " (over the bar)" : ""}`);
            }
            return verdictOf(problems, { expected: "every frame as before ±1; over-the-bar windows moved down to the zone area's top", ok: `${ctx.f0.length} windows checked`, seenBy: "kh windows frame after a stable wait", tolerance: "±1 pt" });
          },
        },
        {
          name: "build01.c8 no-border-yet",
          expect: "koko shows no focus border yet, and the focused display is the main screen",
          async judge(t, ctx) {
            const desk = ctx.desk as Desk;
            const mine = await live(t).kh.windows({ pid: await kokoPid(t) });
            const s = await stateOf(t);
            const problems: string[] = [];
            const borders = shownBorders(desk, mine);
            if (borders.length > 0) problems.push(`koko has ${borders.length} layer-3 window(s) with a size on a display: ${borders.map((w) => rectText(rectOf(w.frame))).join("; ")}`);
            if (s.focusedDisplay !== desk[desk.main].key) problems.push(`focusedDisplay ${s.focusedDisplay ?? "null"}`);
            return verdictOf(problems, { expected: `no koko layer-3 window over 1 × 1 pt on a display; focusedDisplay ${desk[desk.main].key}`, ok: "no border, main screen focused", seenBy: "kh windows list and koko state" });
          },
        },
        {
          name: "build01.c9 label",
          expect: 'the status item reads "koko.spaces, 1 | 2"',
          async judge(t) {
            const s = await stateOf(t);
            const desk = await readDesk(t, s);
            const shown = ([desk.main, desk.main === "MB" ? "AW" : "MB"] as const).flatMap((side) => s.workspaces.filter((w) => w.id === s.displays.find((d) => d.id === desk[side].key)?.activeWorkspace));
            const want = `koko.spaces, ${statusLabel(shown)}`;
            const labels = (await live(t).desktop.menu()).labels;
            const seenBy = "agent-desktop menu-bar-extras snapshot";
            if (labels.length === 0) return unsure({ expected: want, actual: "no readable status item (P06)", seenBy });
            return labels[0] === want ? pass({ expected: want, actual: labels[0], seenBy }) : fail({ expected: want, actual: labels.join("; "), seenBy });
          },
        },
        {
          name: "build01.c10 menu-rows",
          expect: 'the menu lists each workspace as "<name> · n windows" or "<name> · empty", a shown one ending with its display, then a section headed by the focused display\'s workspace that holds Delete…, and no Delete Workspace submenu',
          async judge(t) {
            const s = await stateOf(t);
            const menu = await live(t).desktop.menu();
            const seenBy = "agent-desktop menu-bar-extras snapshot and koko state";
            const count = (n: number) => (n === 0 ? "empty" : `${n} ${n === 1 ? "window" : "windows"}`);
            const shown = new Set(s.displays.map((d) => d.activeWorkspace));
            const want = s.workspaces.map((w) => `${w.name} · ${count(w.windows.length)}${shown.has(w.id) ? " on a display" : ""}`);
            const focused = s.workspaces.find((w) => w.id === s.displays.find((d) => d.id === s.focusedDisplay)?.activeWorkspace)?.name ?? "none";
            const expected = `${want.join(", ")}; a section for ${focused} with Delete…; no Delete Workspace submenu`;
            if (menu.workspaces.length === 0) return unsure({ expected, actual: "the snapshot shows no workspace rows (P06)", seenBy });
            const got = menu.workspaces.map((r) => `${r.name} · ${count(r.windows)}${r.display === null ? "" : " on a display"}`);
            const problems = want.filter((w) => !got.includes(w)).map((w) => `no row "${w}"`);
            if (menu.deleteSubmenu) problems.push("a Delete Workspace submenu");
            if (menu.section !== null && menu.section.workspace !== focused) problems.push(`the section is for ${menu.section.workspace}`);
            if (menu.section !== null && !menu.section.rows.includes("Delete…")) problems.push(`the section holds ${menu.section.rows.join(", ") || "no row"}`);
            // A disabled header may be left out of an interactive snapshot.
            if (problems.length === 0 && menu.section === null) return unsure({ expected, actual: `${got.join(", ")}; the snapshot shows no section header`, seenBy });
            return verdictOf(problems, { expected, ok: `${got.join(", ")}; section for ${focused}`, seenBy });
          },
        },
        {
          name: "build01.c11 seed-kept",
          expect: "every seeded settings.json key keeps its value, and additions are variants, a valid mirror receipt or built-in defaults",
          async judge(t) {
            const { safety } = live(t);
            const seeded = safety.seeded() ?? {};
            const path = join(safety.paths.kokoFolder, "settings.json");
            const now = JSON.parse(readFileSync(path, "utf8")) as Record<string, unknown>;
            return verdictOf(seedDrift(seeded, now), { expected: `${Object.keys(seeded).join(", ")} as seeded; additions limited to variants, a valid mirror receipt and built-in defaults`, ok: "as seeded", seenBy: path });
          },
        },
      ],
    },
    {
      text: "Press ⌃⌥⌘4",
      driver: "hotkey",
      why: "I press a workspace number that does not exist yet; koko says so and nothing moves.",
      async run(t, ctx) {
        const readable = hudReadable();
        if (readable !== true) {
          ctx.hud = { skipped: readable === undefined ? "probe fact missing: P05.doesNotFit" : "not run: HUD text is not readable by AX (P05)" };
          t.note(ctx.hud.skipped);
          return;
        }
        const { kh, events } = live(t);
        const desk = await readDesk(t);
        const v = V(desk.MB.d, desk.inset);
        await kh.movePointer({ x: v.x + v.width / 2, y: v.y + v.height / 2 });
        // The focus goes to the MacBook without a key, then a re-assert key of the workspace it shows arms the
        // hotkeys, so the canary's sink and posts fall before the 3 s HUD watch below, which then sees only ⌃⌥⌘4.
        await reassert(t, desk, "MB");
        const shown = desk.state.workspaces.find((w) => w.id === desk.MB.k.activeWorkspace)?.number;
        if (shown === null || shown === undefined) throw new Error("the MacBook shows no numbered workspace to re-assert");
        await kh.press(`ctrl+alt+cmd+${shown}`, { global: true, expectLine: new RegExp(`^hotkey switchToNumber ${shown}\\b`) });
        // Arming closes its sink, and macOS may then focus the AW, where the key would be a switch: it must have moved nothing.
        const shownNow = (await stateOf(t)).displays.map((d) => `${d.id}=${d.activeWorkspace}`).join(", ");
        const shownBefore = desk.state.displays.map((d) => `${d.id}=${d.activeWorkspace}`).join(", ");
        if (shownNow !== shownBefore) throw new Error(`the re-assert key switched a display: shown ${shownBefore} -> ${shownNow}`);
        await reassert(t, desk, "MB");
        const before = await windowFrames(t);
        const rev = await revision(t);
        const mark = events.mark();
        const watch = kh.texts(await kokoPid(t), 3_000);
        await postKey(t, desk, "ctrl+alt+cmd+4", { side: "MB" });
        ctx.hud = { texts: await watch, mark, rev, before };
      },
      checks: [
        {
          name: "build01.c12 no-workspace-4",
          expect: 'the HUD on the MacBook reads "No workspace 4", and nothing is switched or moved',
          kind: "unchanged",
          handledBy: /^#\d+ switchToNumber 4\b/,
          async judge(t, ctx): Promise<Verdict> {
            const hud = ctx.hud;
            const seenBy = "kh windows texts, koko's events log, koko ping and kh windows list";
            if (hud === undefined || "skipped" in hud) return info({ expected: '"No workspace 4" on the MacBook', actual: hud?.skipped ?? "not run", seenBy });
            const desk = await readDesk(t);
            const problems: string[] = [];
            const texts = [...(hud.texts.seen ?? []).map((x) => x.text), ...hud.texts.windows.flatMap((w) => w.texts)];
            if (!texts.some((x) => x.split("\n").includes("No workspace 4") || x === "No workspace 4")) problems.push(`the HUD texts were ${texts.length === 0 ? "none" : texts.map((x) => JSON.stringify(x)).join(", ")}`);
            const screens = announcedSince(t, hud.mark);
            if (!screens.includes(desk.MB.d.name)) problems.push(`announce on ${screens.join(", ") || "no screen"}, not ${desk.MB.d.name}`);
            const line = processedSince(t, hud.mark, /^#\d+ switchToNumber 4\b/)[0];
            const e = line?.event;
            if (e?.type === "processed" && !Bun.deepEquals(e.shownBefore ?? {}, e.shownAfter ?? {})) problems.push(`the switch changed shown: ${line?.message}`);
            const rev = await revision(t);
            if (rev !== hud.rev) problems.push(`the revision moved from ${hud.rev} to ${rev}`);
            problems.push(...framesHeld(hud.before, await windowFrames(t), 1));
            return verdictOf(problems, { expected: `"No workspace 4" with announce on ${desk.MB.d.name}; shown, revision and every frame unchanged ±1`, ok: "koko said so and nothing moved", seenBy, tolerance: "±1 pt" });
          },
        },
      ],
    },
  ],
  never: [
    { name: "no-key-to-herdr", text: "no key reaches Herdr" },
    { name: "no-window-gesture", text: "no click or drag on any window" },
    { name: "no-app-launch-or-quit", text: "no app is launched or quit other than koko" },
  ],
  leaves: `the ${fresh.name} desk: koko on its first launch, one numbered workspace on each physical screen, every window free where it was`,
});
