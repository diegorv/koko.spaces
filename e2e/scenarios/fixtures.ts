import { statusLabel } from "../src/oracles/ui";
// The named desks every scenario starts from or leaves (spec §Scenario DSL; R3 §2.5), the template table
// the harness computes zones from, and the step kit the scenarios share. Issues 10–15 add their desks here.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { stable, until } from "../src/core/poll";
import { fail, pass, unsure, type T, type Verdict } from "../src/dsl/scenario";
import { catalog, spec, type AppKey } from "../src/drivers/app-catalog";
import type { KhDisplay, KhDrag, KhRect, KhTexts, KhWindow } from "../src/drivers/kh-types";
import { KokoDown, type DisplaySel, type KokoResult } from "../src/drivers/koko";
import type { OwnedWindow } from "../src/drivers/registry";
import { accordionRect, cutInset, expectFrame, isParked, misses, rectText, stableFrames, zoneRect, type Fractions, type Frames, type MacDisplay } from "../src/oracles/frames";
import { activeVariant, workspaceByName, workspaceByNumber, type Accordion, type KDisplay, type KokoState, type KWindow, type KWorkspace, type Rect } from "../src/oracles/state";
import { catalogueDisplays, type CatalogueDisplays } from "../src/safety/preflight";
import type { SeedTemplate } from "../src/safety/seed";

/** Zone fractions of koko's built-in templates (`BuiltInTemplates.all`). */
export const HALVES: Fractions[] = [
  { x: 0, y: 0, w: 0.5, h: 1 },
  { x: 0.5, y: 0, w: 0.5, h: 1 },
];
export const FULL: Fractions[] = [{ x: 0, y: 0, w: 1, h: 1 }];
export const THIRDS: Fractions[] = [
  { x: 0, y: 0, w: 1 / 3, h: 1 },
  { x: 1 / 3, y: 0, w: 1 / 3, h: 1 },
  { x: 2 / 3, y: 0, w: 1 / 3, h: 1 },
];
export const SIXTY_FORTY: Fractions[] = [
  { x: 0, y: 0, w: 0.6, h: 1 },
  { x: 0.6, y: 0, w: 0.4, h: 1 },
];
export const PRIORITY: Fractions[] = [
  { x: 0, y: 0, w: 0.6, h: 1 },
  { x: 0.6, y: 0, w: 0.4, h: 0.5 },
  { x: 0.6, y: 0.5, w: 0.4, h: 0.5 },
];
/** Priority with the right column's line dragged to the 1/3 magnet (day-04), as `e2e Writing` and the owner's "Writing". */
export const WRITING: Fractions[] = [
  { x: 0, y: 0, w: 0.6, h: 1 },
  { x: 0.6, y: 0, w: 0.4, h: 1 / 3 },
  { x: 0.6, y: 1 / 3, w: 0.4, h: 2 / 3 },
];

/**
 * The user templates a fresh start seeds, in `settings.json`'s template shape (`Sources/KokoCore/Zones/Template.swift`).
 * They exist because the CLI cannot mark accordion zones (R2 C7), so a `--only` rebuild applies one by name.
 */
export const SEED_TEMPLATES: SeedTemplate[] = [
  { name: "e2e Dev ↕", zones: HALVES, accordions: [{ zone: 2, direction: "vertical" }] },
  { name: "e2e Full ↔", zones: FULL, accordions: [{ zone: 1, direction: "horizontal" }] },
  {
    name: "e2e Priority 1↔",
    zones: [
      { x: 0, y: 0, w: 0.6, h: 1 },
      { x: 0.6, y: 0, w: 0.4, h: 0.5 },
      { x: 0.6, y: 0.5, w: 0.4, h: 0.5 },
    ],
    accordions: [{ zone: 1, direction: "horizontal" }],
  },
  { name: "e2e Writing", zones: WRITING, accordions: [{ zone: 1, direction: "horizontal" }] },
  // The owner's split, where GitHub Desktop just fits (R1 §3.7), which presets-01 leaves and presets-02 starts from.
  {
    name: "e2e Dev 47",
    zones: [
      { x: 0, y: 0, w: 0.47, h: 1 },
      { x: 0.47, y: 0, w: 0.53, h: 1 },
    ],
    accordions: [{ zone: 2, direction: "vertical" }],
  },
];

// ---- Ports and the desk as both sides see it ----

const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));
export const passed = (v: Verdict): boolean => v.status === "PASS" || v.status === "INFO";

/** Every port a desk step uses; a self-test passes fakes for each. */
export function live(t: T) {
  const { koko, kh, apps, desktop, events, safety } = t.ports;
  if (koko === undefined || kh === undefined || apps === undefined || desktop === undefined || events === undefined || safety === undefined) {
    throw new Error("this step runs only in a live session (bun run e2e with E2E_LIVE=1)");
  }
  return { koko, kh, apps, desktop, events, safety };
}

/** The `barTopInset` this run seeded: the geometry oracle subtracts it, never koko's own (R3 §2.1). */
export function seededInset(t: T): number {
  const seed = live(t).safety.seed();
  if (seed === null) throw new Error("no seed: the fresh start has not run");
  return seed.barTopInset;
}
const seededNumber = (t: T, key: string, fallback: number): number => {
  const v = live(t).safety.seeded()?.[key];
  return typeof v === "number" ? v : fallback;
};
/** `p`: `accordionPadding` from the seed, else koko's 30. */
export const padding = (t: T): number => seededNumber(t, "accordionPadding", 30);
/** `bw`: `focusBorderWidth` from the seed, else koko's 3. */
export const borderWidth = (t: T): number => seededNumber(t, "focusBorderWidth", 3);

export const rectOf = (r: KhRect): Rect => ({ x: r.x, y: r.y, width: r.w, height: r.h });
const macOf = (d: KhDisplay): MacDisplay => ({ uuid: d.uuid ?? "", cgId: d.cgId ?? 0, main: d.main, name: d.name, frame: rectOf(d.frame), visible: rectOf(d.visible) });
/** `K(D)`: macOS's visible frame, without koko's inset. */
export const K = (d: KhDisplay): Rect => rectOf(d.visible);
/** `V(D)`: the zone area, K less the seeded inset. */
export const V = (d: KhDisplay, inset: number): Rect => cutInset(K(d), inset);
/** `Z(D, f)`. */
export const Z = (d: KhDisplay, inset: number, f: Fractions): Rect => zoneRect(macOf(d), inset, f);
/** `A(Z, n, i, dir)`, Issue 03's accordion frame. */
export const A = (zone: Rect, n: number, i: number, dir: Accordion, p: number): Rect => accordionRect(zone, i, n, dir, p);

export type Side = "MB" | "AW";
/** `key` is koko's stable `<uuid>#<index>` display key. */
export type Screen = { key: DisplaySel; k: KDisplay; d: KhDisplay };
export type Desk = CatalogueDisplays & { state: KokoState; displays: KhDisplay[]; inset: number };

/** koko's and kh's view of the built-in MacBook screen and external AW, read together. */
export async function readDesk(t: T, state?: KokoState): Promise<Desk> {
  const { koko, kh } = live(t);
  const [s, displays] = await Promise.all([state ?? koko.state(), kh.displays()]);
  try {
    const roles = catalogueDisplays(s.displays, displays);
    const prepared = t.ports.catalogueDisplays;
    if (prepared && (prepared.main !== roles.main || (["MB", "AW"] as const).some(side =>
      prepared[side].key !== roles[side].key || !Bun.deepEquals(prepared[side].d.frame, roles[side].d.frame)))) {
      throw new Error("Catalogue display roles or frames changed after preflight");
    }
    return { state: s, displays, ...roles, inset: seededInset(t) };
  } catch (e) {
    t.ports.onDisplayMismatch?.(message(e));
    throw e;
  }
}

/** Expected status item from the story's two workspace targets, in main-first order. */
export function expectedLabel(desk: Desk, mb: [number, string], aw: [number, string]): string {
  const ordered = desk.main === "MB" ? [mb, aw] : [aw, mb];
  return `koko.spaces, ${statusLabel(ordered.map(([number, name]) => ({ number, name })))}`;
}

export const sideOf = (desk: Desk, displayKey: string | null): Side | null => (displayKey === desk.MB.key ? "MB" : displayKey === desk.AW.key ? "AW" : null);

/** kh as Issue 03's `Frames` port. */
export const framesOf = (kh: ReturnType<typeof live>["kh"]): Frames => ({
  displays: async () => (await kh.displays()).map(macOf),
  windows: async () => (await kh.windows()).map((w) => ({ id: w.id, pid: w.pid, bundle: w.bundle, layer: w.layer, onscreen: w.onscreen, frame: rectOf(w.frame) })),
  frame: async (id) => {
    const f = await kh.frame(id);
    return { frame: rectOf(f.frame), minimized: f.minimized === true };
  },
});

// ---- Roles ----

/** The windows later scenarios name, bound in live `koko state` by bundle id and, where two can exist, by title. */
export const ROLES = {
  herdr: { app: "herdr" },
  gh: { app: "github-desktop" },
  vscode: { app: "vscode", title: /koko-e2e-dev\b/ },
  claude: { app: "claude" },
  chromeA: { app: "chrome", title: /koko-e2e-A/ },
  /** The docs window of Web (day-02); its 24 tabs keep `koko-e2e-B` in front of their titles. */
  chromeB: { app: "chrome", title: /koko-e2e-B/ },
  /** The second docs window of Web (displays-01). */
  chromeC: { app: "chrome", title: /koko-e2e-C/ },
  whatsapp: { app: "whatsapp" },
  kokobrain: { app: "kokobrain" },
  todoist: { app: "todoist" },
} as const satisfies Record<string, { app: AppKey; title?: RegExp }>;
export type Role = keyof typeof ROLES;

const allWindows = (s: KokoState): KWindow[] => s.workspaces.flatMap((w) => w.windows);
export const workspaceOf = (s: KokoState, key: number): KWorkspace | undefined => s.workspaces.find((w) => w.windows.some((x) => x.key === key));

/** The window of `role` (the lowest key when several match), its title from koko or else from `titles`. */
export function roleWindow(s: KokoState, role: Role, titles: ReadonlyMap<number, string> = new Map()): KWindow | undefined {
  const r: { app: AppKey; title?: RegExp } = ROLES[role];
  const bundle = catalog[r.app].bundleId;
  return allWindows(s)
    .filter((w) => w.bundleId === bundle && (r.title === undefined || r.title.test(w.title ?? titles.get(w.windowID) ?? "")))
    .sort((a, b) => a.key - b.key)[0];
}

/** Window titles by CG id, from `kh windows list --titles`; used only to bind roles, never reported. */
export async function titlesOf(t: T): Promise<Map<number, string>> {
  return new Map((await live(t).kh.windows({ titles: true })).map((w) => [w.id, w.title ?? ""]));
}

export const techOf = (app: AppKey): "native" | "electron" => catalog[app].tech;

// ---- Desk facts ----

export type WorkspaceFacts = {
  number: number | "ai" | "spare";
  name: string;
  /** `any`: where it is shown is not checked, and neither are its windows' frames. */
  shownOn: Side | "hidden" | "any";
  zones: Fractions[];
  /** Zone number → its mark; a zone not listed has none. */
  accordions?: Partial<Record<number, Accordion>>;
  /** Zone number → its seats (bundle ids, in order); a zone not listed seats nothing, unless `onlyListedSeats`. */
  seats?: Partial<Record<number, string[]>>;
  /** The seats of a zone `seats` does not list are not checked. */
  onlyListedSeats?: true;
  /** Zones no window is placed in. */
  emptyZones?: number[];
  /** The variant names and the active one; not checked when left out. */
  variants?: string[];
  activeVariant?: string;
  /** Variant name → that variant's own zones and seats, for a variant that is not the active one. */
  variantShapes?: Record<string, { zones: Fractions[]; seats?: Partial<Record<number, string[]>> }>;
  /** Role → the zone number it is placed in, or free. */
  members?: Partial<Record<Role, number | "free">>;
  /**
   * How far koko's zones may sit from `zones` (a divider dragged near a planned split lands near it, not on it).
   * Frames still come from `zones`, the plan; each frame may then be off by the points koko's zone is.
   */
  zoneTolerance?: number;
};
export type DeskFacts = {
  workspaces: WorkspaceFacts[];
  /** Only the declared workspaces exist; otherwise undeclared ones are ignored, so later desks can add theirs. */
  onlyThese?: true;
  everyWindowFree?: true;
};
export type DeskFixture = {
  name: string;
  facts: DeskFacts;
  holds(t: T): Promise<Verdict>;
  build(t: T): Promise<void>;
};

const eps = 1e-6;
const fracText = (f: Fractions): string => `(${+f.x.toFixed(4)}, ${+f.y.toFixed(4)}, ${+f.w.toFixed(4)}, ${+f.h.toFixed(4)})`;
const sameFrac = (z: { x: number; y: number; width: number; height: number }, f: Fractions, tol = eps): boolean =>
  Math.abs(z.x - f.x) <= tol && Math.abs(z.y - f.y) <= tol && Math.abs(z.width - f.w) <= tol && Math.abs(z.height - f.h) <= tol;
const list = (xs: readonly string[]): string => `[${xs.join(", ")}]`;
const sameList = (a: readonly string[], b: readonly string[]): boolean => a.length === b.length && a.every((x, i) => x === b[i]);

const factsText = (name: string, f: DeskFacts): string =>
  `${name}: ${f.workspaces.map((w) => `${w.number} "${w.name}" ${w.shownOn === "hidden" ? "hidden" : w.shownOn === "any" ? "shown anywhere" : `on ${w.shownOn}`}`).join(", ")}${f.onlyThese ? " and no other workspace" : ""}${f.everyWindowFree ? ", every window free" : ""}; each role window at its zone frame`;

/** The facts against live `koko state`, and each role window's AX frame against `Z`/`A`: one Verdict that lists every mismatch. */
export async function checkFacts(t: T, name: string, facts: DeskFacts): Promise<Verdict> {
  const seenBy = "koko state, kh displays and kh windows frame";
  let expected = factsText(name, facts);
  let desk: Desk;
  try {
    desk = await readDesk(t);
  } catch (e) {
    // The koko driver throws KokoDown for a state that fell back to state.json, as for a koko that stopped answering.
    return fail({ expected, actual: `${e instanceof KokoDown ? "source is not live" : "could not read the desk"}: ${message(e)}`, seenBy });
  }
  const workspaces = facts.workspaces.map(wf => {
    const number = typeof wf.number === "number" ? wf.number : desk[wf.number];
    return { ...wf, number, name: wf.name === "initial" ? `Workspace ${number}` : wf.name };
  });
  expected = factsText(name, { ...facts, workspaces });
  const s = desk.state;
  const problems: string[] = [];
  if (s.source !== "live") problems.push(`source ${s.source}`);
  if (s.showingAll) problems.push("show all is on");
  if (facts.onlyThese && s.workspaces.length !== facts.workspaces.length) {
    problems.push(`${s.workspaces.length} workspaces (${s.workspaces.map((w) => w.number ?? `"${w.name}"`).join(", ")}), not ${facts.workspaces.length}`);
  }
  if (facts.everyWindowFree) {
    for (const w of allWindows(s).filter((x) => x.placement === "zone")) problems.push(`window ${w.key} (${w.app ?? w.bundleId}) is in a zone`);
  }
  const titles = await titlesOf(t);
  /** `slack`: the points koko's zone sits off the plan, within the workspace's `zoneTolerance`. */
  const frameChecks: { role: Role; w: KWindow; want: Rect; app: AppKey; where: string; slack: number }[] = [];
  for (const wf of workspaces) {
    const ws = workspaceByNumber(s, wf.number);
    if (ws === undefined) {
      problems.push(`no workspace ${wf.number}`);
      continue;
    }
    const n = wf.number;
    if (ws.name !== wf.name) problems.push(`workspace ${n} is named "${ws.name}", not "${wf.name}"`);
    const showing = s.displays.find((d) => d.activeWorkspace === ws.id);
    const shownOn = showing === undefined ? "hidden" : (sideOf(desk, showing.id) ?? showing.id);
    if (wf.shownOn !== "any" && shownOn !== wf.shownOn) problems.push(`workspace ${n} is ${shownOn === "hidden" ? "hidden" : `shown on ${shownOn}`}, not ${wf.shownOn === "hidden" ? "hidden" : `shown on ${wf.shownOn}`}`);
    const zones = [...ws.zones].sort((a, b) => a.number - b.number);
    if (zones.length !== wf.zones.length || zones.some((z, i) => !sameFrac(z, wf.zones[i] as Fractions, wf.zoneTolerance ?? eps))) {
      problems.push(`workspace ${n} zones ${zones.map((z) => fracText({ x: z.x, y: z.y, w: z.width, h: z.height })).join(" ")}, not ${wf.zones.map(fracText).join(" ")}${wf.zoneTolerance === undefined ? "" : ` ±${wf.zoneTolerance}`}`);
    }
    for (const z of zones) {
      const mark = wf.accordions?.[z.number] ?? null;
      if (z.accordion !== mark) problems.push(`workspace ${n} zone ${z.number} accordion ${z.accordion ?? "none"}, not ${mark ?? "none"}`);
      const listed = wf.seats?.[z.number];
      const seats = listed ?? [];
      if ((listed !== undefined || !wf.onlyListedSeats) && !sameList(z.apps, seats)) problems.push(`workspace ${n} zone ${z.number} seats ${list(z.apps)}, not ${list(seats)}`);
      if (wf.emptyZones?.includes(z.number)) {
        const held = ws.windows.filter((w) => w.zone === z.id);
        if (held.length > 0) problems.push(`workspace ${n} zone ${z.number} holds ${held.map((w) => `window ${w.key} (${w.app ?? w.bundleId})`).join(", ")}, not nothing`);
      }
    }
    const names = ws.variants.map((v) => v.name);
    if (wf.variants !== undefined && !sameList(names, wf.variants)) problems.push(`workspace ${n} variants ${list(names)}, not ${list(wf.variants)}`);
    const active = activeVariant(ws)?.name ?? "none";
    if (wf.activeVariant !== undefined && active !== wf.activeVariant) problems.push(`workspace ${n} active variant ${active}, not ${wf.activeVariant}`);
    for (const [vname, shape] of Object.entries(wf.variantShapes ?? {})) {
      // A variant that is missing is already named by the variants line.
      const vz = [...(ws.variants.find((v) => v.name === vname)?.zones ?? [])].sort((a, b) => a.number - b.number);
      if (vz.length === 0) continue;
      if (vz.length !== shape.zones.length || vz.some((z, i) => !sameFrac(z, shape.zones[i] as Fractions))) {
        problems.push(`workspace ${n} variant ${vname} zones ${vz.map((z) => fracText({ x: z.x, y: z.y, w: z.width, h: z.height })).join(" ")}, not ${shape.zones.map(fracText).join(" ")}`);
      }
      for (const z of vz) {
        const seats = shape.seats?.[z.number] ?? [];
        if (!sameList(z.apps, seats)) problems.push(`workspace ${n} variant ${vname} zone ${z.number} seats ${list(z.apps)}, not ${list(seats)}`);
      }
    }

    for (const [role, place] of Object.entries(wf.members ?? {}) as [Role, number | "free"][]) {
      const w = roleWindow(s, role, titles);
      const holder = w === undefined ? undefined : workspaceOf(s, w.key);
      if (w === undefined || holder?.id !== ws.id) {
        problems.push(`${role} is ${w === undefined ? "not in koko state" : `in workspace ${holder?.number ?? holder?.name}`}, not in workspace ${n}`);
        continue;
      }
      if (place === "free") {
        if (w.placement !== "free") problems.push(`${role} is in a zone, not free`);
        continue;
      }
      const z = zones.find((x) => x.number === place);
      if (w.placement !== "zone" || z === undefined || w.zone !== z.id) {
        problems.push(`${role} is ${w.placement === "zone" ? `in zone ${zones.find((x) => x.id === w.zone)?.number ?? "?"}` : "free"}, not in zone ${place}`);
        continue;
      }
      if (wf.shownOn === "hidden" || wf.shownOn === "any") continue;
      const screen = desk[wf.shownOn];
      const f = wf.zones[place - 1] as Fractions;
      let want = Z(screen.d, desk.inset, f);
      const mark = wf.accordions?.[place];
      if (mark !== undefined) {
        const stack = ws.windows.filter((x) => x.zone === z.id).sort((a, b) => a.key - b.key);
        want = A(want, stack.length, stack.findIndex((x) => x.key === w.key), mark, padding(t));
      }
      const v = screen.d.visible;
      const slack = wf.zoneTolerance === undefined ? 0 : Math.ceil(Math.max(Math.abs(z.x - f.x) * v.w, Math.abs(z.width - f.w) * v.w, Math.abs(z.y - f.y) * v.h, Math.abs(z.height - f.h) * v.h));
      frameChecks.push({ role, w, want, app: ROLES[role].app, where: `${wf.shownOn} zone ${place}`, slack });
    }
  }

  if (frameChecks.length > 0) {
    const ids = frameChecks.map((c) => c.w.windowID);
    const tech = frameChecks.some((c) => techOf(c.app) === "electron") ? "electron" : "native";
    const settled = await stableFrames(framesOf(live(t).kh), ids, { tech, clock: t.clock });
    const read = settled.ok ? settled.value : settled.last;
    if (!settled.ok) problems.push(`role windows still moving after ${settled.ms} ms`);
    for (const c of frameChecks) {
      const got = read?.get(c.w.windowID) ?? null;
      if (got === null) {
        problems.push(`${c.role} window ${c.w.windowID} has no AX frame`);
        continue;
      }
      const minWidth = spec(c.app).minWidth ?? undefined;
      const v = expectFrame(got.frame, c.want, { tech: techOf(c.app), minWidth, what: c.role, where: c.where, seenBy });
      const tolerance = (techOf(c.app) === "electron" ? 4 : 2) + c.slack;
      const want = minWidth !== undefined && minWidth > c.want.width ? { ...c.want, width: minWidth } : c.want;
      if (v.status !== "PASS" && (c.slack === 0 || misses(got.frame, want, tolerance).length > 0)) problems.push(`${c.role} at ${v.actual}, expected ${rectText(c.want)} ±${tolerance} pt`);
    }
  }

  const v = { expected, actual: problems.length === 0 ? `${name} holds` : problems.join("; "), seenBy };
  return problems.length === 0 ? pass(v) : fail(v);
}

// ---- Building a desk ----

const revCounter = (rev: string | null | undefined): number | null => {
  const m = /:(\d+)$/.exec(rev ?? "");
  return m === null ? null : Number(m[1]);
};

/** A mutation's reply, refused or failed as "could not build <desk>", then a wait until `koko state` is at its revision. */
async function applied(t: T, desk: string, call: Promise<KokoResult>): Promise<KokoResult> {
  const r = await call;
  const cmd = r.argv.slice(1).join(" ");
  if (!r.reply.ok) throw new Error(`could not build ${desk}: koko ${cmd} answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
  const want = revCounter(r.reply.revision);
  if (want !== null) {
    const at = await live(t).koko.waitState((s) => (revCounter(s.revision) ?? 0) >= want, `koko state at revision ${r.reply.revision}`);
    if (!at.ok) throw new Error(`could not build ${desk}: koko state did not reach revision ${r.reply.revision} after koko ${cmd}`);
  }
  return r;
}

/** The P12 cap for a launch to reach `koko state`: twice the probed time, at least 5 s, else 15 s. */
export const launchCapMs = (app: AppKey): number => {
  const probed = spec(app).launchToStateMs;
  return probed === null ? 15_000 : Math.max(5_000, 2 * probed);
};

/** The koko window for a CG id once koko tracks it. */
export async function tracked(t: T, cg: number, capMs: number): Promise<KWindow | null> {
  const find = (s: KokoState) => allWindows(s).find((w) => w.windowID === cg);
  const r = await live(t).koko.waitState((s) => find(s) !== undefined, `koko to track window ${cg}`, capMs);
  return r.ok ? (find(r.value) ?? null) : null;
}

/** A suite window of `app` opened by Issue 05's driver, once koko tracks it. */
export async function openTracked(t: T, desk: string, app: AppKey, name: string): Promise<KWindow> {
  const { apps } = live(t);
  const w = app === "vscode" ? await apps.ensureVSCodeProject(name) : await apps.newWindow(app, name);
  const k = await tracked(t, w.cg, launchCapMs(app));
  if (k === null) throw new Error(`could not build ${desk}: koko did not track the new ${catalog[app].name} window ${w.cg} within ${launchCapMs(app) / 1000} s`);
  if (app === "vscode" && (k.pid !== w.pid || k.bundleId !== catalog.vscode.bundleId)) {
    throw new Error(`could not build ${desk}: Koko's VS Code window ${w.cg} no longer matches the registered process`);
  }
  return k;
}

/** The window of a single-window app: the owner's when the app runs, else one the suite launches. */
export async function appWindow(t: T, desk: string, role: "claude" | "whatsapp" | "kokobrain" | "todoist"): Promise<KWindow> {
  const { koko, kh, apps } = live(t);
  const app = ROLES[role].app;
  const { bundleId: bundle, name } = catalog[app];
  const known = roleWindow(await koko.state(), role);
  if (known !== undefined) return known;
  const running = (await kh.appList()).some((a) => a.bundle === bundle);
  const ids = running ? [] : (await apps.launch(app)).windows.map((w) => w.cg);
  const r = await koko.waitState((s) => roleWindow(s, role) !== undefined, `koko to track a ${name} window`, launchCapMs(app));
  const w = r.ok ? roleWindow(r.value, role) : undefined;
  if (w === undefined) throw new Error(`could not build ${desk}: no ${name} window in koko state${ids.length > 0 ? ` after the launch (windows ${ids.join(", ")})` : ""}`);
  return w;
}

/** Claude's window: the owner's when Claude runs, else one the suite launches. */
export const claudeWindow = (t: T, desk: string): Promise<KWindow> => appWindow(t, desk, "claude");

/** The window of `role` in live state, or "could not build". */
async function bound(t: T, desk: string, role: Role): Promise<KWindow> {
  const w = roleWindow(await live(t).koko.state(), role, await titlesOf(t));
  if (w === undefined) throw new Error(`could not build ${desk}: no ${catalog[ROLES[role].app].name} window in koko state`);
  return w;
}

/** In the events log after `mark`: a `#n launched` line, then a `#n observed` line after it (R2 B22). */
export async function launchSettled(t: T, mark: number, capMs: number): Promise<string | null> {
  const { events } = live(t);
  if (!(await events.waitFor(/^#\d+ launched\b/, { after: mark, capMs }))) return `koko logged no #n launched line within ${capMs / 1000} s`;
  const launched = events.slice(mark, events.mark() + 1).find((l) => /^#\d+ launched\b/.test(l.message));
  if (!(await events.waitFor(/^#\d+ observed\b/, { after: launched?.at ?? mark, capMs: 5_000 }))) return "koko logged no #n observed line within 5 s of its launched line";
  return null;
}

const freshFacts: DeskFacts = {
  onlyThese: true,
  everyWindowFree: true,
  workspaces: [
    { number: "ai", name: "initial", shownOn: "MB", zones: HALVES, variants: ["Variant 1"], activeVariant: "Variant 1" },
    { number: "spare", name: "initial", shownOn: "AW", zones: HALVES, variants: ["Variant 1"], activeVariant: "Variant 1" },
  ],
};

/** The desk build-01 leaves: koko's first launch on two displays, nothing seated, nothing in a zone. */
export const fresh: DeskFixture = {
  name: "fresh",
  facts: freshFacts,
  holds: (t) => checkFacts(t, "fresh", freshFacts),
  async build(t) {
    const { safety, events } = live(t);
    if (!Bun.deepEquals(safety.seeded()?.templates, SEED_TEMPLATES)) throw new Error("could not build fresh: the seed's templates are not SEED_TEMPLATES");
    const mark = events.mark();
    await safety.freshStart({ launch: true });
    const unsettled = await launchSettled(t, mark, 15_000);
    if (unsettled !== null) throw new Error(`could not build fresh: ${unsettled}`);
    const v = await fresh.holds(t);
    if (!passed(v)) throw new Error(`could not build fresh: ${v.actual}`);
  },
};

const morningFacts: DeskFacts = {
  workspaces: [
    {
      number: "ai",
      name: "Ai",
      shownOn: "MB",
      zones: HALVES,
      seats: { 1: [catalog.claude.bundleId], 2: [catalog.chrome.bundleId] },
      variants: ["Variant 1"],
      activeVariant: "Variant 1",
      members: { claude: 1, chromeA: 2 },
    },
    { number: "spare", name: "initial", shownOn: "hidden", zones: HALVES, variants: ["Variant 1"], activeVariant: "Variant 1" },
    {
      number: 3,
      name: "Dev",
      shownOn: "AW",
      zones: HALVES,
      accordions: { 2: "vertical" },
      seats: { 1: [catalog.herdr.bundleId], 2: [catalog.vscode.bundleId, catalog["github-desktop"].bundleId] },
      variants: ["Variant 1"],
      activeVariant: "Variant 1",
      members: { herdr: 1, gh: 2, vscode: 2 },
    },
  ],
};

/** The desk day-01 leaves: Ai on the MacBook (Claude | Chrome), Dev on the AW (Herdr | VS Code and GitHub Desktop ↕). */
export const morning: DeskFixture = {
  name: "morning",
  facts: morningFacts,
  holds: (t) => checkFacts(t, "morning", morningFacts),
  async build(t) {
    const name = "morning";
    if (!passed(await fresh.holds(t))) await fresh.build(t);
    const { koko } = live(t);
    const desk = await readDesk(t);
    const run = (call: Promise<KokoResult>) => applied(t, name, call);
    const inWorkspace = async (w: KWindow, n: number) => workspaceOf(await koko.state(), w.key)?.number === n;
    // Outside build mode only `--seat` seats (docs/spec/build-mode-and-templates.md, "Seats").
    const seat = { seat: true };

    await run(koko.rename(desk.ai, "Ai"));
    await run(koko.newWorkspace("Dev", desk.AW.key));
    // `template` names its workspace; it takes no --display since explicit-cli Issue 07 (drivers/koko.ts).
    await run(koko.template("e2e Dev ↕", 3));
    const herdr = await bound(t, name, "herdr");
    await run(koko.send(3, herdr.key));
    await run(koko.zone(1, herdr.key, seat));
    const gh = await bound(t, name, "gh");
    await run(koko.send(3, gh.key));
    const vscode = await openTracked(t, name, "vscode", "koko-e2e-dev");
    if (!(await inWorkspace(vscode, 3))) await run(koko.send(3, vscode.key));
    await run(koko.zone(2, vscode.key, seat));
    await run(koko.zone(2, gh.key, seat));
    const claude = await claudeWindow(t, name);
    if (!(await inWorkspace(claude, desk.ai))) await run(koko.send(desk.ai, claude.key));
    await run(koko.zone(1, claude.key, seat));
    const chrome = await openTracked(t, name, "chrome", "A");
    if (!(await inWorkspace(chrome, desk.ai))) await run(koko.send(desk.ai, chrome.key));
    await run(koko.zone(2, chrome.key, seat));

    const v = await morning.holds(t);
    if (!passed(v)) throw new Error(`could not build morning: ${v.actual}`);
  },
};

const [aiMorning, ws2Morning, devMorning] = morningFacts.workspaces as [WorkspaceFacts, WorkspaceFacts, WorkspaceFacts];
const middayFacts: DeskFacts = {
  workspaces: [
    {
      ...aiMorning,
      variants: ["Variant 1", "Focus"],
      // Full over Halves joins both zones' seats in zone 1, in the old order (build-mode spec, "Choosing a template").
      variantShapes: { Focus: { zones: FULL, seats: { 1: [catalog.claude.bundleId, catalog.chrome.bundleId] } } },
    },
    ws2Morning,
    devMorning,
    { number: 4, name: "Web", shownOn: "hidden", zones: FULL, seats: { 1: [catalog.chrome.bundleId] }, variants: ["Variant 1"], activeVariant: "Variant 1", members: { chromeB: 1 } },
  ],
};

/**
 * The desk day-02 leaves and zones-01 starts from and leaves again: `morning`, plus Ai's Focus variant (Full,
 * Claude and Chrome seated in its zone) with Variant 1 active, and 4 "Web" hidden (Full, Chrome-B seated).
 * Chrome-B's 24 tabs are not rebuilt.
 */
export const midday: DeskFixture = {
  name: "midday",
  facts: middayFacts,
  holds: (t) => checkFacts(t, "midday", middayFacts),
  async build(t) {
    const name = "midday";
    if (!passed(await morning.holds(t))) await morning.build(t);
    const { koko } = live(t);
    const desk = await readDesk(t);
    const run = (call: Promise<KokoResult>) => applied(t, name, call);

    // The variant commands name their workspace and take no --display (explicit-cli Issue 07).
    await run(koko.variantAdd("Focus", desk.ai));
    await run(koko.template("Full", desk.ai));
    await run(koko.variant("Variant 1", desk.ai));
    await run(koko.newWorkspace("Web", desk.AW.key));
    await run(koko.template("Full", 4));
    const chromeB = await openTracked(t, name, "chrome", "B");
    if (workspaceOf(await koko.state(), chromeB.key)?.number !== 4) await run(koko.send(4, chromeB.key));
    // Outside build mode only --seat seats (docs/spec/build-mode-and-templates.md, "Seats").
    await run(koko.zone(1, chromeB.key, { seat: true }));
    await run(koko.switchTo(3, desk.AW.key));

    const v = await midday.holds(t);
    if (!passed(v)) throw new Error(`could not build midday: ${v.actual}`);
  },
};

const callFacts: WorkspaceFacts = {
  number: 5,
  name: "Call",
  shownOn: "hidden",
  zones: HALVES,
  seats: { 2: [catalog.whatsapp.bundleId] },
  emptyZones: [1],
  variants: ["Variant 1"],
  activeVariant: "Variant 1",
  members: { whatsapp: 2 },
};
const afterCallFacts: DeskFacts = { workspaces: [...middayFacts.workspaces, callFacts] };

/**
 * The desk day-03 leaves and day-04 starts from: `midday`, plus 5 "Call" hidden (Halves, zone 1 empty with no
 * seat, WhatsApp in zone 2 and seated there), so the AW’s original workspace holds no WhatsApp.
 */
export const afterCall: DeskFixture = {
  name: "afterCall",
  facts: afterCallFacts,
  holds: (t) => checkFacts(t, "afterCall", afterCallFacts),
  async build(t) {
    const name = "afterCall";
    if (!passed(await midday.holds(t))) await midday.build(t);
    const { koko } = live(t);
    const desk = await readDesk(t);
    const run = (call: Promise<KokoResult>) => applied(t, name, call);

    const whatsapp = await appWindow(t, name, "whatsapp");
    await run(koko.newWorkspace("Call", desk.AW.key));
    // A window never joins a new workspace by itself (R2 B7), and only --seat seats outside build mode.
    await run(koko.send(5, whatsapp.key));
    await run(koko.zone(2, whatsapp.key, { seat: true }));
    await run(koko.switchTo(3, desk.AW.key));

    const v = await afterCall.holds(t);
    if (!passed(v)) throw new Error(`could not build afterCall: ${v.actual}`);
  },
};

/** Each way the owner's template `name` in `koko templates` differs from `zones` (±1e-6) and the accordion `marks`. */
export async function templateProblems(t: T, name: string, zones: Fractions[], marks: Partial<Record<number, Accordion>>): Promise<string[]> {
  const found = (await live(t).koko.templates()).find((x) => x.name === name);
  if (found === undefined) return [`koko templates lists no ${name}`];
  const problems: string[] = [];
  if (found.builtIn) problems.push(`${name} is built in`);
  const got = [...found.zones].sort((a, b) => a.number - b.number);
  if (got.length !== zones.length || got.some((z, i) => !sameFrac(z, zones[i] as Fractions))) {
    problems.push(`${name}'s zones ${got.map((z) => fracText({ x: z.x, y: z.y, w: z.width, h: z.height })).join(" ")}, not ${zones.map(fracText).join(" ")}`);
  }
  for (const z of got) {
    const mark = marks[z.number] ?? null;
    if (z.accordion !== mark) problems.push(`${name} zone ${z.number} accordion ${z.accordion ?? "none"}, not ${mark ?? "none"}`);
  }
  return problems;
}

const NOTES = 6;
const [aiCall, ...restCall] = afterCallFacts.workspaces as [WorkspaceFacts, ...WorkspaceFacts[]];
const notesFacts: WorkspaceFacts = {
  number: NOTES,
  name: "Notes",
  shownOn: "MB",
  zones: WRITING,
  accordions: { 1: "horizontal" },
  seats: { 1: [catalog.kokobrain.bundleId, catalog.claude.bundleId], 3: [catalog.todoist.bundleId] },
  variants: ["Variant 1", "writing"],
  activeVariant: "writing",
  variantShapes: { "Variant 1": { zones: SIXTY_FORTY, seats: { 1: [catalog.kokobrain.bundleId], 2: [catalog.claude.bundleId] } } },
  members: { kokobrain: 1, claude: 1, todoist: 3 },
};
const afterNotesFacts: DeskFacts = {
  // A send keeps the seat (owner decision on Issue 10), so Ai's zone 1 still seats Claude with no window in it.
  workspaces: [{ ...aiCall, shownOn: "hidden", members: { chromeA: 2 }, emptyZones: [1] }, ...restCall, notesFacts],
};

/**
 * The desk day-04 leaves and zones-02 starts from and leaves again: `afterCall`, with Ai hidden (Chrome-A in zone 2,
 * zone 1 empty), and 6 "Notes" on the MacBook: Variant 1 (60 / 40, KokoBrain | Claude seated) and writing, active
 * (Writing, zone 1 ↔ seating KokoBrain and Claude, zone 3 seating Todoist). `koko templates` lists "Writing".
 */
export const afterNotes: DeskFixture = {
  name: "afterNotes",
  facts: afterNotesFacts,
  async holds(t) {
    const v = await checkFacts(t, "afterNotes", afterNotesFacts);
    const expected = `${v.expected}; koko templates lists Writing (Writing's zones, zone 1 ↔)`;
    // A desk that cannot be read leaves no koko to ask for its templates.
    if (/^(source is not live|could not read the desk)/.test(v.actual)) return { ...v, expected };
    const more = await templateProblems(t, "Writing", WRITING, { 1: "horizontal" });
    if (more.length === 0) return { ...v, expected };
    return fail({ expected, actual: passed(v) ? more.join("; ") : `${v.actual}; ${more.join("; ")}`, seenBy: `${v.seenBy} and koko templates` });
  },
  async build(t) {
    const name = "afterNotes";
    if (!passed(await afterCall.holds(t))) await afterCall.build(t);
    const { koko } = live(t);
    const desk = await readDesk(t);
    const run = (call: Promise<KokoResult>) => applied(t, name, call);
    const inNotes = async (w: KWindow) => workspaceOf(await koko.state(), w.key)?.number === NOTES;
    // Outside build mode only --seat seats (docs/spec/build-mode-and-templates.md, "Seats").
    const seat = { seat: true };

    await run(koko.newWorkspace("Notes", desk.MB.key));
    await run(koko.template("60 / 40", NOTES));
    const kokobrain = await appWindow(t, name, "kokobrain");
    if (!(await inNotes(kokobrain))) await run(koko.send(NOTES, kokobrain.key));
    await run(koko.zone(1, kokobrain.key, seat));
    const claude = await claudeWindow(t, name);
    if (!(await inNotes(claude))) await run(koko.send(NOTES, claude.key));
    await run(koko.zone(2, claude.key, seat));
    await run(koko.variantAdd("writing", NOTES));
    // Claude's 60 / 40 seat lands in zone 3 by overlap; the --seat moves it to zone 1.
    await run(koko.template("e2e Writing", NOTES));
    await run(koko.zone(1, claude.key, seat));
    const todoist = await appWindow(t, name, "todoist");
    if (!(await inNotes(todoist))) await run(koko.send(NOTES, todoist.key));
    await run(koko.zone(3, todoist.key, seat));
    const saved = (await koko.templates()).some((x) => !x.builtIn && x.name.toLowerCase() === "writing");
    await run(koko.save("Writing", NOTES, { overwrite: saved }));

    const v = await afterNotes.holds(t);
    if (!passed(v)) throw new Error(`could not build afterNotes: ${v.actual}`);
  },
};

/** The two Dev splits the run plans: koko's Halves, and the owner's 0.47 / 0.53 that presets-01 leaves. */
const DEV_SPLITS = [0.5, 0.47] as const;
/** A drag lands near its plan, not on it: a split within this of a planned one is that one. */
const SPLIT_TOLERANCE = 0.003;
export type DevSplit = (typeof DEV_SPLITS)[number];
export const splitAt = (f: number): Fractions[] => [
  { x: 0, y: 0, w: f, h: 1 },
  { x: f, y: 0, w: 1 - f, h: 1 },
];
const devWidth = (s: KokoState): number | undefined => workspaceByNumber(s, 3)?.zones.find((z) => z.number === 1)?.width;
/** The planned split Dev's divider sits within 0.003 of; anything else is taken as 0.5, which the facts then judge. */
export function devSplit(s: KokoState): DevSplit {
  const w = devWidth(s);
  return w !== undefined && Math.abs(w - 0.47) <= SPLIT_TOLERANCE ? 0.47 : 0.5;
}

const twoScreensFacts = (split: DevSplit, shown: boolean): DeskFacts => {
  const on = (side: Side | "hidden") => (shown ? side : "any");
  const chrome = [catalog.chrome.bundleId];
  return {
    workspaces: [
      // Claude is not required: day-04 moves it.
      { number: "ai", name: "Ai", shownOn: on("MB"), zones: HALVES, seats: { 2: chrome }, onlyListedSeats: true, members: { chromeA: 2 } },
      { ...devMorning, shownOn: on("AW"), zones: splitAt(split), zoneTolerance: SPLIT_TOLERANCE },
      { number: 4, name: "Web", shownOn: on("hidden"), zones: FULL, seats: { 1: chrome }, onlyListedSeats: true, members: { chromeB: 1 } },
      { number: 5, name: "Call", shownOn: on("hidden"), zones: HALVES, onlyListedSeats: true, emptyZones: [1], members: { whatsapp: 2 } },
    ],
  };
};

/**
 * The parts of `afterCall` displays-01 uses, which the scenarios run between them in `full` may leave with other
 * workspaces shown: Ai with Chrome-A seated in zone 2, Dev as `morning` left it (at 0.5, or at presets-01's 0.47),
 * Web with Chrome-B in its zone, Call with WhatsApp in zone 2 and zone 1 empty; the MacBook shows Ai and the AW Dev.
 * Other workspaces, seats and templates are not checked.
 */
export const twoScreens: DeskFixture = {
  name: "twoScreens",
  facts: twoScreensFacts(0.5, true),
  holds: async (t) => checkFacts(t, "twoScreens", twoScreensFacts(devSplit(await live(t).koko.state()), true)),
  async build(t) {
    const name = "twoScreens";
    const { koko } = live(t);
    const parts = await checkFacts(t, "twoScreens", twoScreensFacts(devSplit(await koko.state()), false));
    if (!passed(parts)) await afterCall.build(t);
    const desk = await readDesk(t);
    const run = (call: Promise<KokoResult>) => applied(t, name, call);
    await run(koko.switchTo(desk.ai, desk.MB.key));
    await run(koko.switchTo(3, desk.AW.key));

    const v = await twoScreens.holds(t);
    if (!passed(v)) throw new Error(`could not build twoScreens: ${v.actual}`);
  },
};

/**
 * The window a gather takes for `bundle` (R2 1b, Gather; docs/spec/build-mode-and-templates.md, "Seats"): of the
 * windows of that app in a workspace no display shows, the one not left alone with the lowest key.
 */
export function gatherPick(s: KokoState, bundle: string): KWindow | undefined {
  const shown = new Set(s.displays.map((d) => d.activeWorkspace));
  return s.workspaces
    .filter((w) => !shown.has(w.id))
    .flatMap((w) => w.windows)
    .filter((w) => w.bundleId === bundle && !w.leftAlone)
    .sort((a, b) => a.key - b.key)[0];
}

/** A failing check of `v` with `more` added; `v` as it is when the desk could not be read or nothing is to add. */
function withMore(v: Verdict, expected: string, more: string[], seenBy: string): Verdict {
  if (/^(source is not live|could not read the desk)/.test(v.actual) || more.length === 0) return { ...v, expected };
  return fail({ expected, actual: passed(v) ? more.join("; ") : `${v.actual}; ${more.join("; ")}`, seenBy: `${v.seenBy} and ${seenBy}` });
}

const codingFacts = (split: DevSplit, web: number): DeskFacts => ({
  workspaces: [
    { number: "ai", name: "Ai", shownOn: "MB", zones: HALVES, onlyListedSeats: true, members: { chromeA: 2 } },
    { ...devMorning, zones: splitAt(split), zoneTolerance: SPLIT_TOLERANCE },
    { number: web, name: "Web", shownOn: "hidden", zones: FULL, seats: { 1: [catalog.chrome.bundleId] }, members: { chromeB: 1 } },
  ],
});
const webNumber = (s: KokoState): number => workspaceByName(s, "Web")?.number ?? 4;

/**
 * The desk presets-01 starts from: Dev on the AW with its one variant (Halves, or the owner's 0.47 split, zone 2 ↕),
 * Herdr in zone 1 and GitHub Desktop and the suite's one VS Code window in zone 2; Ai on the MacBook with Chrome-A in
 * zone 2; "Web" hidden, Full, with Chrome-B in its zone and seated there. Other workspaces are not checked.
 */
export const coding: DeskFixture = {
  name: "coding",
  facts: codingFacts(0.5, 4),
  async holds(t) {
    const s = await live(t).koko.state();
    const v = await checkFacts(t, "coding", codingFacts(devSplit(s), webNumber(s)));
    const n = workspaceByNumber(s, 3)?.windows.filter((w) => w.bundleId === catalog.vscode.bundleId).length ?? 0;
    // checkFacts skips frames of a hidden workspace: Chrome-B's park is read here.
    const chromeB = (workspaceByNumber(s, webNumber(s))?.windows ?? []).filter((w) => w.bundleId === catalog.chrome.bundleId);
    const more = [...(n === 1 ? [] : [`Dev holds ${n} VS Code windows, not 1`]), ...(await parkedProblems(t, await readDesk(t, s), chromeB.map((w) => w.windowID), "Chrome-B"))];
    return withMore(v, `${v.expected}; exactly one VS Code window in Dev; Chrome-B parked in Web`, more, "koko state and kh windows frame");
  },
  async build(t) {
    const name = "coding";
    if (!passed(await morning.holds(t))) await morning.build(t);
    const { koko } = live(t);
    const desk = await readDesk(t);
    const run = (call: Promise<KokoResult>) => applied(t, name, call);

    await run(koko.newWorkspace("Web", desk.AW.key));
    const s = await koko.state();
    const web = s.workspaces.find((w) => w.id === s.displays.find((d) => d.id === desk.AW.key)?.activeWorkspace)?.number;
    if (web === undefined || web === null) throw new Error("could not build coding: the AW shows no numbered workspace after koko new --name Web");
    // Web is Full as the day leaves it (midday): presets-01 c11 and c12 judge Chrome-B filling the AW.
    await run(koko.template("Full", web));
    const chromeB = await openTracked(t, name, "chrome", "B");
    if (workspaceOf(await koko.state(), chromeB.key)?.number !== web) await run(koko.send(web, chromeB.key));
    // Outside build mode only --seat seats (docs/spec/build-mode-and-templates.md, "Seats").
    await run(koko.zone(1, chromeB.key, { seat: true }));
    await run(koko.switchTo(3, desk.AW.key));

    const v = await coding.holds(t);
    if (!passed(v)) throw new Error(`could not build coding: ${v.actual}`);
  },
};

const OWNER_SPLIT = 0.47;
const ownerSplitFacts = (split: number): DeskFacts => ({
  workspaces: [
    { number: "ai", name: "Ai", shownOn: "MB", zones: HALVES, onlyListedSeats: true },
    { number: 3, name: "Dev", shownOn: "AW", zones: splitAt(split), accordions: { 2: "vertical" }, onlyListedSeats: true, zoneTolerance: SPLIT_TOLERANCE },
  ],
});
const TEMPLATES_TO_MAKE = ["Code split", "Two pane"];

/**
 * The desk presets-02 starts from: Dev on the AW split at 0.47 ±0.003 with zone 2 ↕, Ai on the MacBook, and no
 * template of the owner's named "Code split" or "Two pane" yet. Seats and members are not checked.
 */
export const ownerSplit: DeskFixture = {
  name: "ownerSplit",
  facts: ownerSplitFacts(OWNER_SPLIT),
  async holds(t) {
    const { koko } = live(t);
    const v = await checkFacts(t, "ownerSplit", ownerSplitFacts(OWNER_SPLIT));
    const expected = `${v.expected}; koko templates lists no ${TEMPLATES_TO_MAKE.join(" and no ")}`;
    if (/^(source is not live|could not read the desk)/.test(v.actual)) return { ...v, expected };
    const names = (await koko.templates()).map((x) => x.name.toLowerCase());
    const taken = TEMPLATES_TO_MAKE.filter((n) => names.includes(n.toLowerCase())).map((n) => `koko templates lists ${n}`);
    return withMore(v, expected, taken, "koko templates");
  },
  async build(t) {
    if (!passed(await morning.holds(t))) await morning.build(t);
    // The CLI cannot drag the divider, so the seeded template stands in for presets-01's drag (owner decision 11).
    await applied(t, "ownerSplit", live(t).koko.template("e2e Dev 47", 3));
    const v = await ownerSplit.holds(t);
    if (!passed(v)) throw new Error(`could not build ownerSplit: ${v.actual}`);
  },
};

// ---- Probe facts ----

const probedMd = resolve(import.meta.dir, "..", "probed.md");

/**
 * One fact of `e2e/probed.md` by probe id and key (`- <key>: <value>` under the probe's "Facts"), JSON-parsed
 * when it is JSON; undefined when the probe or the key is missing. A step that needs a missing fact makes
 * its checks CHECK "probe fact missing: <id>.<key>", never a guess.
 */
export function probedFact(id: string, key: string, file = probedMd): unknown {
  const text = readFileSync(file, "utf8");
  const start = text.indexOf(`\n## ${id}: `);
  if (start === -1) return undefined;
  const end = text.indexOf("\n## ", start + 1);
  const section = text.slice(start, end === -1 ? undefined : end);
  const line = section.split("\n").find((l) => l.startsWith(`  - ${key}: `));
  if (line === undefined) return undefined;
  const raw = line.slice(`  - ${key}: `.length);
  try {
    return JSON.parse(raw) as unknown;
  } catch {
    return raw;
  }
}

/** Waits until a predicate holds, on the run's clock (core/poll.ts). */
export const waitFor = <V>(t: T, probe: () => Promise<V | undefined>, capMs: number, what: string, everyMs = 100) => until(probe, { everyMs, capMs, what, clock: t.clock });

// ---- The step kit ----

/** PASS when nothing is wrong, else FAIL listing every problem. */
export function verdictOf(problems: string[], v: { expected: string; ok: string; seenBy: string; tolerance?: string; facts?: string[]; shot?: string }): Verdict {
  const fields = { expected: v.expected, actual: problems.length === 0 ? v.ok : problems.join("; "), seenBy: v.seenBy, tolerance: v.tolerance, facts: v.facts, shot: v.shot };
  const clean = Object.fromEntries(Object.entries(fields).filter(([, x]) => x !== undefined)) as Omit<Verdict, "status">;
  return problems.length === 0 ? pass(clean) : fail(clean);
}

/** Waits `ms` on the run's clock, through core/poll.ts. */
export async function waitMs(t: T, ms: number): Promise<void> {
  const start = t.clock.now();
  await until(async () => (t.clock.now() - start >= ms ? true : undefined), { everyMs: Math.min(50, ms), capMs: ms, what: `${ms} ms`, clock: t.clock });
}

/** Every layer-0 on-screen window's CG bounds, by id. */
export async function windowFrames(t: T): Promise<Map<number, Rect>> {
  return new Map((await live(t).kh.windows()).filter((w) => w.layer === 0 && w.onscreen).map((w) => [w.id, rectOf(w.frame)]));
}

/** The display whose frame holds the centre of `r`. */
export function displayAt(desk: Desk, r: Rect): Side | null {
  const cx = r.x + r.width / 2;
  const cy = r.y + r.height / 2;
  for (const side of ["MB", "AW"] as const) {
    const f = desk[side].d.frame;
    if (cx >= f.x && cx < f.x + f.w && cy >= f.y && cy < f.y + f.h) return side;
  }
  return null;
}

/** Only the frames whose centre is on `side`. */
export const framesOn = (desk: Desk, frames: Map<number, Rect>, side: Side): Map<number, Rect> => new Map([...frames].filter(([, r]) => displayAt(desk, r) === side));

/** Each window of `before` that is gone or moved more than `tol` in `after`. */
export function framesHeld(before: ReadonlyMap<number, Rect>, after: ReadonlyMap<number, Rect>, tol: number): string[] {
  const out: string[] = [];
  for (const [id, was] of before) {
    const now = after.get(id);
    if (now === undefined) out.push(`window ${id} is gone`);
    else if (["x", "y", "width", "height"].some((k) => Math.abs(now[k as keyof Rect] - was[k as keyof Rect]) > tol)) out.push(`window ${id} moved from ${rectText(was)} to ${rectText(now)}`);
  }
  return out;
}

/** AX frames of `ids` once they hold still (Issue 03's stable wait); a window AX cannot find is left out. */
export async function settledFrames(t: T, ids: number[], tech: "native" | "electron"): Promise<{ frames: Map<number, Rect>; still: boolean; ms: number }> {
  const r = await stableFrames(framesOf(live(t).kh), ids, { tech, clock: t.clock });
  const read = r.ok ? r.value : r.last;
  const frames = new Map<number, Rect>();
  for (const [id, f] of read ?? []) if (f !== null) frames.set(id, f.frame);
  t.settled({ kind: "frames", ms: r.ms, capped: !r.ok });
  return { frames, still: r.ok, ms: r.ms };
}

export async function axFrame(t: T, id: number): Promise<Rect> {
  return rectOf((await live(t).kh.frame(id)).frame);
}

export async function revision(t: T): Promise<string> {
  return (await live(t).koko.ping()).revision;
}
export async function kokoPid(t: T): Promise<number> {
  return (await live(t).koko.ping()).pid;
}

/** koko's events-log lines from `mark` up to now. */
export const linesSince = (t: T, mark: number) => live(t).events.slice(mark, live(t).events.mark() + 1);
/** The `#n …` lines from `mark` whose text matches `re`. */
export const processedSince = (t: T, mark: number, re: RegExp) => linesSince(t, mark).filter((l) => l.event.type === "processed" && re.test(l.message));
/** The screens of the `announce on <screen>` lines from `mark`. */
export const announcedSince = (t: T, mark: number): string[] => linesSince(t, mark).flatMap((l) => (l.event.type === "announce" ? [l.event.screen] : []));

/** Polls `focusedDisplay` until it is `side`'s key (X3: about 200 ms). */
export async function pollFocus(t: T, desk: Desk, side: Side, capMs = 2_000): Promise<boolean> {
  return (await live(t).koko.waitState((s) => s.focusedDisplay === desk[side].key, `focusedDisplay to be the ${side}`, capMs)).ok;
}

/** The focused display set without a key: `koko switch <shown> --display <D>`, a re-assert that moves no window (R2 §1b). */
export async function reassert(t: T, desk: Desk, side: Side): Promise<void> {
  const { koko } = live(t);
  const s = await koko.state();
  const shown = s.workspaces.find((w) => w.id === s.displays.find((d) => d.id === desk[side].key)?.activeWorkspace);
  if (shown?.number === null || shown === undefined) throw new Error(`the ${side} shows no numbered workspace to re-assert`);
  const r = await koko.switchTo(shown.number, desk[side].key);
  if (!r.reply.ok) throw new Error(`koko switch ${shown.number} --display ${desk[side].key} answered ${r.reply.error?.code}`);
  if (!(await pollFocus(t, desk, side))) throw new Error(`focus did not move to the ${side} after the re-assert`);
}

/**
 * The Keys rule (Issue 08, Notation): the step names the display (and window) it expects; focus is polled and
 * re-checked right before the post, and a mismatch posts nothing. A key that acts on the front window goes with
 * `--expect-window`, the others `--global`. Never Return or Esc (kh refuses them too). The hotkeys are armed
 * before the check: arming focuses its sink and closes it, which can leave the focus on the other display, so
 * the step's window or display is focused again after it. macOS activates the next app after the sink is gone
 * (live run 2: #20 observed at 32.241, #21 activated at 32.255), so `focusedDisplay` must hold for 300 ms first.
 */
export async function postKey(t: T, desk: Desk, combo: string, o: { side: Side; window?: number }): Promise<void> {
  const { koko, kh } = live(t);
  if (await kh.ensureArmed()) {
    await stable(async () => (await koko.state()).focusedDisplay, { reads: 3, everyMs: 150, capMs: 2_000, same: (a, b) => a === b, what: "focusedDisplay to hold after arming", clock: t.clock });
    if (o.window === undefined) await reassert(t, desk, o.side);
    else await focusWindow(t, desk, o.window, o.side);
  }
  if (!(await pollFocus(t, desk, o.side))) throw new Error(`focus moved to ${(await koko.state()).focusedDisplay ?? "no display"}, not the ${o.side}`);
  if (o.window === undefined) {
    await kh.press(combo, { global: true });
    return;
  }
  const front = (await kh.focused()).window;
  if (front !== o.window) throw new Error(`focus moved to window ${front ?? "none"}, not ${o.window}`);
  await kh.press(combo, { window: { id: o.window } });
}

/**
 * Focuses a suite or allowed window by AX, then polls until koko's focused display follows (R2 C5). Raising the
 * window already in front posts no activation and no focus change, so koko keeps its focused display and its
 * workspace's most recently focused member: after a `koko send` of that window both stay as they were
 * (docs/spec/send-and-hotkeys.md, "The window you type in keeps the hotkeys", owner answer 5; `sendWindow` sets
 * no most recently focused member). A same-workspace `koko switch` would not help: it focuses nothing. So
 * `koko focus-display <side>` focuses that workspace's most recently focused member, or its lowest-keyed one,
 * which macOS raises over the window; raising `id` again is then an activation that names it, and koko makes it
 * the display's front window, the one a key such as ⌃⌥⌘F2 acts on.
 */
export async function focusWindow(t: T, desk: Desk, id: number, side: Side): Promise<void> {
  const { kh, koko } = live(t);
  const inFront = (await kh.focused()).window === id;
  await kh.focus(id);
  if (inFront && (await koko.state()).focusedDisplay !== desk[side].key) await handOver(t, desk, id, side);
  if (!(await pollFocus(t, desk, side))) throw new Error(`focus did not move to the ${side} after focusing window ${id}`);
}

/** `focusWindow`'s hand-over for a window already in front: koko focuses the side, then an activation names `id`. */
async function handOver(t: T, desk: Desk, id: number, side: Side): Promise<void> {
  const { kh, koko } = live(t);
  const r = await koko.focusDisplay(desk[side].key);
  if (!r.reply.ok) throw new Error(`koko focus-display ${desk[side].key} answered ${r.reply.error?.code}`);
  // koko's focus lands a moment later. When its member is `id` itself nothing is raised, and koko already holds it.
  const raised = await until(async () => ((await kh.focused()).window !== id ? true : undefined), { everyMs: 50, capMs: 1_000, what: `another window to come in front of window ${id}`, clock: t.clock });
  if (raised.ok) await kh.focus(id);
}

/**
 * The Typing rule (P13): pid-posted text when the probe saw it reach the prompt, else an AX value. Returns
 * the fact to add when typing was not exercised.
 */
export async function typeInto(t: T, text: string, title: string): Promise<string | null> {
  const { kh } = live(t);
  const prompt = { kokoPid: await kokoPid(t), title };
  if (probedFact("P13", "afterText") === "probe-ab") {
    await kh.type(text, prompt);
    return null;
  }
  await kh.setValue(text, prompt);
  return "typing not exercised (P13)";
}

/** koko's window titled `title`, by AX, or undefined. */
export async function kokoWindow(t: T, title: string) {
  return (await live(t).kh.controls(await kokoPid(t))).find((w) => w.title === title);
}

/** `border(w)`: koko's layer-3 window around `w`'s frame, outset by `bw/2`, ±2 (R2 F8). */
export async function borderProblems(t: T, id: number, what: string): Promise<string[]> {
  const { kh } = live(t);
  const [frame, mine] = await Promise.all([axFrame(t, id), kh.windows({ pid: await kokoPid(t) })]);
  const half = borderWidth(t) / 2;
  const want = { x: frame.x - half, y: frame.y - half, width: frame.width + 2 * half, height: frame.height + 2 * half };
  const layer3 = mine.filter((w) => w.layer === 3).map((w) => rectOf(w.frame));
  if (layer3.some((r) => ["x", "y", "width", "height"].every((k) => Math.abs(r[k as keyof Rect] - want[k as keyof Rect]) <= 2))) return [];
  return [`no koko border around ${what} at ${rectText(want)} ±2 (layer-3 windows: ${layer3.map(rectText).join("; ") || "none"})`];
}

/**
 * The layer-3 windows that show a border: more than 1 pt each way, centred on a display. koko keeps its border
 * panel ordered in at 0 × 0 below the MacBook when it draws none (live run 2, build01.c8).
 */
export const shownBorders = (desk: Desk, windows: KhWindow[]): KhWindow[] =>
  windows.filter((w) => w.layer === 3 && w.frame.w > 1 && w.frame.h > 1 && displayAt(desk, rectOf(w.frame)) !== null);

/** A screenshot of one display for the report; a failed shot is a note, never the step's failure. */
export async function shotOf(t: T, name: string, desk: Desk, side: Side): Promise<string | undefined> {
  try {
    return await live(t).desktop.shot(name, desk[side].d);
  } catch (e) {
    t.note(`no screenshot ${name}: ${message(e)}`);
    return undefined;
  }
}

/** The tolerance of the spec's Oracles: ±2 pt native, ±4 pt Electron and Catalyst. */
export const tol = (app: AppKey): number => (techOf(app) === "electron" ? 4 : 2);

/** `misses` of `actual` against `want`, as one problem naming `what`, or none. */
export function frameProblem(actual: Rect | undefined, want: Rect, tolerance: number, what: string): string[] {
  if (actual === undefined) return [`${what} has no AX frame`];
  const off = ["x", "y", "width", "height"].filter((k) => Math.abs(actual[k as keyof Rect] - want[k as keyof Rect]) > tolerance);
  return off.length === 0 ? [] : [`${what} at ${rectText(actual)}, expected ${rectText(want)} ±${tolerance} pt (${off.join(", ")} off)`];
}

// ---- Shared by day-02 and zones-01 ----

export const stateNow = (t: T): Promise<KokoState> => live(t).koko.state();

/** Workspace `n`, or the step fails. */
export function wsNumber(s: KokoState, n: number): KWorkspace {
  const w = workspaceByNumber(s, n);
  if (w === undefined) throw new Error(`no workspace ${n}`);
  return w;
}

/** The window of `role` in live state, or the step fails. */
export async function bindRole(t: T, role: Role): Promise<KWindow> {
  const w = roleWindow(await stateNow(t), role, await titlesOf(t));
  if (w === undefined) throw new Error(`no ${role} window in koko state`);
  return w;
}

/** Where a window sits, in words: its workspace and zone number, or free. */
export function placeOf(s: KokoState, w: KWindow | undefined): string {
  if (w === undefined) return "gone";
  const holder = workspaceOf(s, w.key);
  if (w.placement !== "zone") return `free in workspace ${holder?.number}`;
  return `workspace ${holder?.number} zone ${holder?.zones.find((z) => z.id === w.zone)?.number ?? "?"}`;
}

export function inZone(s: KokoState, w: KWindow | undefined, n: number, zone: number): boolean {
  if (w === undefined) return false;
  const holder = workspaceOf(s, w.key);
  return holder?.number === n && w.placement === "zone" && w.zone === holder.zones.find((z) => z.number === zone)?.id;
}

export function seatProblem(w: KWorkspace, zone: number, want: string[]): string[] {
  const got = w.zones.find((z) => z.number === zone)?.apps ?? [];
  return sameList(got, want) ? [] : [`workspace ${w.number} zone ${zone} seats ${list(got)}, not ${list(want)}`];
}

/** Zone 1's width is exactly `want` (a magnet or a clamp, |Δ| < 1e-6), or one problem. */
export function zoneWidthProblem(w: KWorkspace, zone: number, want: number): string[] {
  const got = w.zones.find((z) => z.number === zone)?.width;
  return got !== undefined && Math.abs(got - want) < eps ? [] : [`workspace ${w.number} zone ${zone} width ${got ?? "none"}, not exactly ${+want.toFixed(6)}`];
}

// ---- Shared by the presets scenarios ----

/** A koko mutation a step relies on: a refusal fails the step, else a wait until `koko state` is at its revision. */
export async function cli(t: T, call: Promise<KokoResult>): Promise<KokoResult> {
  const r = await call;
  if (!r.reply.ok) throw new Error(`koko ${r.argv.slice(1).filter((a) => a !== "--json").join(" ")} answered ${r.reply.error?.code}: ${r.reply.error?.message}`);
  const want = revCounter(r.reply.revision);
  if (want !== null) await live(t).koko.waitState((s) => (revCounter(s.revision) ?? 0) >= want, `koko state at revision ${r.reply.revision}`);
  return r;
}

/** The workspace `side` shows. */
export const shownAt = (s: KokoState, desk: Desk, side: Side): KWorkspace | undefined => s.workspaces.find((w) => w.id === s.displays.find((d) => d.id === desk[side].key)?.activeWorkspace);

/**
 * A suite window of `app` in workspace `n`: opened by Issue 05's driver and, when it joined another workspace (it
 * opened on the other display, P10), sent there by `koko send`, which koko does not put back (Issue 33).
 */
export async function openInto(t: T, n: number, app: AppKey, name: string): Promise<{ owned: OwnedWindow; w: KWindow; how: string }> {
  const owned = await live(t).apps.newWindow(app, name);
  const w = await tracked(t, owned.cg, launchCapMs(app));
  if (w === null) throw new Error(`koko did not track the new ${catalog[app].name} window ${owned.cg} within ${launchCapMs(app) / 1000} s`);
  const home = workspaceOf(await stateNow(t), w.key)?.number;
  if (home === n) return { owned, w, how: `${catalog[app].name} ${name} opened in workspace ${n}` };
  await cli(t, live(t).koko.send(n, w.key));
  return { owned, w, how: `${catalog[app].name} ${name} opened in workspace ${home ?? "none"}; sent to ${n} by koko send (setup)` };
}

/** Each of `ids` parked: off every display but the sliver (spec, Oracles). */
export async function parkedProblems(t: T, desk: Desk, ids: number[], what: string): Promise<string[]> {
  const macs = desk.displays.map(macOf);
  const out: string[] = [];
  for (const id of ids) {
    const f = await axFrame(t, id);
    if (!isParked(f, macs)) out.push(`${what}'s window ${id} is visible at ${rectText(f)}`);
  }
  return out;
}

/** The `announce on` screens koko logged from `mark` within `ms`. */
export async function announcedWithin(t: T, mark: number, ms: number): Promise<string[]> {
  await waitMs(t, ms);
  return announcedSince(t, mark);
}

/** Every text a `kh windows texts` watch saw, whole and line by line. */
export const hudTexts = (h: KhTexts | null | undefined): string[] => [...(h?.seen ?? []).map((x) => x.text), ...(h?.windows ?? []).flatMap((w) => w.texts)];
export const hudShows = (h: KhTexts | null | undefined, line: string): boolean => hudTexts(h).some((x) => x.split("\n").includes(line) || x.includes(line));

/** A watch of koko's HUD texts for `ms`, started before a gesture; a failed watch is null, never the step's failure. */
export async function hudWatch(t: T, ms: number): Promise<() => Promise<KhTexts | null>> {
  const watch = live(t).kh.texts(await kokoPid(t), ms).catch((e: unknown) => {
    t.note(`no HUD watch: ${message(e)}`);
    return null;
  });
  return () => watch;
}

export type EdgeDrag = { drag?: KhDrag; skip?: string; mark: number; from?: { x: number; y: number } };

/**
 * An edge of window `cg`, 2 pt inside at mid-height (kh's `edge:<side>` grab), dragged as a resize to
 * `x = V.x + frac·V.w` on the display `side`. The window is raised first, so its own edge takes the press. With
 * no grab point or a refused drag, `skip` says why and nothing was dropped. `electron` is kh's `--electron` grab.
 */
export async function edgeDrag(t: T, desk: Desk, side: Side, cg: number, edge: "left" | "right", frac: number, o: { shift?: "hold"; watchPid?: number; electron?: true } = {}): Promise<EdgeDrag> {
  const { kh, events } = live(t);
  await kh.focus(cg);
  let from: { x: number; y: number } | null = null;
  try {
    from = (await kh.grab(cg, `edge:${edge}`, o.electron === true)).point;
  } catch (e) {
    t.note(`kh windows grab ${cg} --kind edge:${edge}: ${message(e)}`);
  }
  const mark = events.mark();
  if (from === null) {
    const skip = `drag not exercised: no grab point on the window's ${edge} edge (P07)`;
    t.note(skip);
    return { skip, mark };
  }
  const v = V(desk[side].d, desk.inset);
  try {
    const drag = await kh.drag({ window: cg, from, to: { x: v.x + frac * v.width, y: from.y }, kind: "edge", ...(o.shift === undefined ? {} : { shift: o.shift }), ...(o.watchPid === undefined ? {} : { watchPid: o.watchPid }) });
    return { drag, mark, from };
  } catch (e) {
    const skip = `drag not exercised: ${message(e)}`;
    t.note(skip);
    return { skip, mark };
  }
}

/** `f = (droppedFrame.x − V.x)/V.w`, the dropped left edge as a fraction of the zone area, or null. */
export function droppedFraction(desk: Desk, side: Side, d: EdgeDrag | undefined): number | null {
  const dropped = d?.drag?.droppedFrame;
  if (dropped === null || dropped === undefined) return null;
  const v = V(desk[side].d, desk.inset);
  return (dropped.x - v.x) / v.width;
}

/** A plan's drop more than 0.005 off makes a passing check CHECK "drop landed at f" (D3; Issue 08, Notation). */
export const offPlan = (v: Verdict, f: number, plan: number): Verdict => (Math.abs(f - plan) > 0.005 && v.status === "PASS" ? unsure({ ...v, actual: `drop landed at ${f.toFixed(4)}` }) : v);
