// Where a window should be, computed independently of koko's math (spec §Oracles; R3 §2.1; R2 B1, B2).
// An expected rect comes from macOS's visible frame, the `barTopInset` the suite seeded and the fractions the
// scenario states, never from koko's own `visibleFrame` or zones: those are read only to check koko's belief.
import { realClock, type Clock } from "../core/clock";
import { stable, type Settled } from "../core/poll";
import { fail, pass, type Verdict } from "../dsl/scenario";
import type { MacWindow } from "./join";
import type { Accordion, KokoState, Rect } from "./state";

/** One display as `kh displays` reads it: `NSScreen`'s frame and visible frame in CG points, uncut by koko. */
export type MacDisplay = { uuid: string; cgId: number; main: boolean; name: string | null; frame: Rect; visible: Rect };

/** The real port is a thin adapter over Issue 04's `kh` (Issue 05's `wire.ts`); the tests pass a fake. */
export interface Frames {
  displays(): Promise<MacDisplay[]>;
  windows(): Promise<MacWindow[]>;
  frame(windowID: number): Promise<{ frame: Rect; minimized: boolean } | null>;
}

export type Tech = "native" | "electron";
/** Fractions of a zone, as a template or a drag plan states them. */
export type Fractions = { x: number; y: number; w: number; h: number };

const tolerance: Record<Tech, number> = { native: 2, electron: 4 };

/** The top moves down by the inset, clamped to the frame, as koko's `Frame.insetTop` does. */
export function cutInset(visible: Rect, inset: number): Rect {
  const top = Math.min(Math.max(inset, 0), visible.height);
  return { x: visible.x, y: visible.y + top, width: visible.width, height: visible.height - top };
}

/** koko applies no zone gap: `ZoneGeometry.frame`'s `gap` defaults to 0 and no caller passes one. */
export function zoneRect(display: MacDisplay, inset: number, f: Fractions): Rect {
  const v = cutInset(display.visible, inset);
  return { x: v.x + f.x * v.width, y: v.y + f.y * v.height, width: f.w * v.width, height: f.h * v.height };
}

/**
 * The window at `index` of `count` in an accordion zone (`ZoneGeometry+Accordion.swift`): stepped by the
 * padding, which shrinks so each window keeps 120 pt. The stack order is ascending window key and counts
 * parked members too (R2 B14); the caller passes `index` and `count`.
 */
export function accordionRect(zone: Rect, index: number, count: number, direction: Accordion, padding = 30): Rect {
  if (count <= 1 || padding <= 0) return zone;
  const side = direction === "horizontal" ? zone.width : zone.height;
  const step = Math.min(padding, Math.max((side - 120) / (count - 1), 0));
  const lead = index * step;
  const length = side - (count - 1) * step;
  return direction === "horizontal" ? { ...zone, x: zone.x + lead, width: length } : { ...zone, y: zone.y + lead, height: length };
}

/**
 * A frame from another display mapped proportionally from `from` into `to`, both zone areas `V` (docs/spec/displays.md,
 * "A frame from another display is mapped onto the display that restores it"). A result whose centre lands off
 * `to` is centred in `to` at its mapped size, so a window never comes back centred on no display.
 */
export function mapFrame(r: Rect, from: Rect, to: Rect): Rect {
  const sx = to.width / from.width;
  const sy = to.height / from.height;
  const m = { x: to.x + (r.x - from.x) * sx, y: to.y + (r.y - from.y) * sy, width: r.width * sx, height: r.height * sy };
  const cx = m.x + m.width / 2;
  const cy = m.y + m.height / 2;
  const on = cx >= to.x && cx < to.x + to.width && cy >= to.y && cy < to.y + to.height;
  return on ? m : { ...m, x: to.x + (to.width - m.width) / 2, y: to.y + (to.height - m.height) / 2 };
}

/** Whole numbers as integers, others with one decimal; minus is ASCII. */
const n = (v: number): string => (Number.isInteger(v) ? String(v) : v.toFixed(1));
const signed = (v: number): string => `${v > 0 ? "+" : ""}${n(v)}`;
export const rectText = (r: Rect): string => `x ${n(r.x)}, y ${n(r.y)}, ${n(r.width)} × ${n(r.height)}`;
const fields = ["x", "y", "width", "height"] as const;

/** Each field of `actual` off `expected` by more than `tol`, as `y +30 pt`. */
export function misses(actual: Rect, expected: Rect, tol: number): string[] {
  return fields.filter((f) => Math.abs(actual[f] - expected[f]) > tol).map((f) => `${f} ${signed(actual[f] - expected[f])} pt`);
}

/** `x 718, y -966, 960 × 966`, then `: ` and every field off when any is. */
export function actualText(actual: Rect, expected: Rect, tol: number): string {
  const off = misses(actual, expected, tol);
  return off.length === 0 ? rectText(actual) : `${rectText(actual)}: ${off.join(", ")}`;
}

/**
 * The frame check every geometry checkpoint uses. An app whose `minWidth` exceeds its zone keeps its own
 * width at the zone's left edge (D1 §3), and the verdict says how far it spills.
 */
export function expectFrame(actual: Rect, expected: Rect, o: { tech: Tech; minWidth?: number; what: string; where: string; seenBy: string }): Verdict {
  const tol = tolerance[o.tech];
  const facts: string[] = [];
  let want = expected;
  if (o.minWidth !== undefined && o.minWidth > expected.width) {
    want = { ...expected, width: o.minWidth };
    facts.push(`${o.what} is ${n(o.minWidth)} wide in a ${n(expected.width)} zone, spills ${n(o.minWidth - expected.width)} pt`);
  }
  const v = { expected: `${o.what} at ${rectText(want)} on ${o.where}, ±${tol} pt`, actual: actualText(actual, want, tol), seenBy: o.seenBy, tolerance: `±${tol} pt`, facts };
  return misses(actual, want, tol).length === 0 ? pass(v) : fail(v);
}

export const overlap = (a0: number, a1: number, b0: number, b1: number): number => Math.max(0, Math.min(a1, b1) - Math.max(a0, b0));

/**
 * No more than koko's one-point park sliver inside any visible frame (`ParkingGeometry.parkPoint`), so an
 * overlap 2 pt wide or tall at most is parked (D1 §3). The parked y is never asserted: macOS lifts it (R2 B3).
 */
export function isParked(frame: Rect, displays: MacDisplay[]): boolean {
  return displays.every((d) => {
    const v = d.visible;
    return overlap(frame.x, frame.x + frame.width, v.x, v.x + v.width) <= 2 || overlap(frame.y, frame.y + frame.height, v.y, v.y + v.height) <= 2;
  });
}

/**
 * koko's `visibleFrame` against macOS's visible frame less the seeded inset, ±1 pt: a mismatch means koko's
 * inset or display math is off (spec §Oracles). Displays join by uuid; two with one uuid join in `#index` order.
 */
export function displayGeometry(state: KokoState, displays: MacDisplay[], inset: number): Verdict {
  const tol = 1;
  const expected: string[] = [];
  const actual: string[] = [];
  let ok = true;
  const sorted = [...state.displays].sort((a, b) => indexOf(a.id) - indexOf(b.id));
  for (const d of state.displays) {
    const uuid = d.id.slice(0, d.id.lastIndexOf("#"));
    const nth = sorted.filter((x) => x.id.startsWith(`${uuid}#`)).indexOf(d);
    const mac = displays.filter((m) => m.uuid === uuid)[nth];
    if (mac === undefined) {
      ok = false;
      expected.push(`${d.id} on a macOS display`);
      actual.push(`${d.id}: macOS lists no display with that uuid`);
      continue;
    }
    const want = cutInset(mac.visible, inset);
    expected.push(`${d.id} at ${rectText(want)}`);
    actual.push(`${d.id} ${actualText(d.visibleFrame, want, tol)}`);
    if (misses(d.visibleFrame, want, tol).length > 0) ok = false;
  }
  const v = { expected: `${expected.join("; ")}, ±${tol} pt`, actual: actual.join("; "), seenBy: "koko state against kh displays", tolerance: `±${tol} pt` };
  return ok ? pass(v) : fail(v);
}

const indexOf = (key: string): number => Number(key.slice(key.lastIndexOf("#") + 1));

type Read = Map<number, { frame: Rect; minimized: boolean } | null>;

const same = (a: Read, b: Read): boolean =>
  [...a].every(([id, x]) => {
    const y = b.get(id) ?? null;
    if (x === null || y === null) return x === y;
    return x.minimized === y.minimized && fields.every((f) => Math.abs(x.frame[f] - y.frame[f]) <= 1);
  });

/**
 * Waits for `ids` to hold still: 2 equal reads for native apps and 4 for Electron, 150 ms apart, 1 pt apart
 * at most (D1 §3). A cap that runs out returns the last frames; the step becomes CHECK "still moving after <cap>".
 */
export function stableFrames(frames: Frames, ids: number[], o: { tech: Tech; clock?: Clock }): Promise<Settled<Read>> {
  const electron = o.tech === "electron";
  return stable(async () => new Map(await Promise.all(ids.map(async (id) => [id, await frames.frame(id)] as const))), {
    reads: electron ? 4 : 2,
    everyMs: 150,
    capMs: electron ? 8_000 : 3_000,
    same,
    what: `windows ${ids.join(", ")} to hold still`,
    clock: o.clock ?? realClock,
  });
}
