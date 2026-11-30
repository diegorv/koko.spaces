// Pure expectations for koko's own UI: where its prompts and the build panel sit, the menu-bar label, the
// menu's workspace rows and the "doesn't fit" HUD line. Each is restated from koko's source, cited per
// function, so a change there shows up as a failing checkpoint instead of a silently moved oracle.
import type { Rect } from "./state";

/** Prompts sit a quarter down macOS's uncut visible frame of their display (R2 B2). */
export const promptTop = (k: Rect): number => k.y + k.height / 4;
/** The build panel sits 12 pt below the top of the uncut visible frame. */
export const panelTop = (k: Rect): number => k.y + 12;

const n = (v: number): string => (Number.isInteger(v) ? String(v) : v.toFixed(1));
const signed = (v: number): string => `${v > 0 ? "+" : ""}${n(v)}`;

/** How a prompt or panel frame misses its place on the display whose uncut visible frame is `k`: top and centre x. */
export function placementMisses(frame: Rect, k: Rect, kind: "prompt" | "panel", tol = 2): string[] {
  const top = kind === "prompt" ? promptTop(k) : panelTop(k);
  const dx = frame.x + frame.width / 2 - (k.x + k.width / 2);
  const dy = frame.y - top;
  const out: string[] = [];
  if (Math.abs(dy) > tol) out.push(`top ${signed(dy)} pt`);
  if (Math.abs(dx) > tol) out.push(`centre x ${signed(dx)} pt`);
  return out.reverse();
}

const labelLimit = 12;
// Swift's `String.count` and `prefix` count grapheme clusters, so an emoji or "e" + a combining mark is one.
const segmenter = new Intl.Segmenter(undefined, { granularity: "grapheme" });
const chars = (s: string): string[] => [...segmenter.segment(s)].map((g) => g.segment);
const shortened = (name: string, width: number): string => (chars(name).length > width ? chars(name).slice(0, Math.max(width - 1, 0)).join("") + "…" : name);

/**
 * The status item's label for the workspaces shown, in the displays' reading order
 * (`StatusMenuModel.label(for:)`, `Sources/KokoCore/StatusMenu/StatusMenuModel.swift`): one workspace is its
 * name shortened past 12 characters; more are "N Name" parts joined by " | " when the whole fits, else each
 * numbered part is its number and the unnumbered ones share what is left, shorter names first.
 */
export function statusLabel(shown: { number: number | null; name: string }[]): string {
  if (shown.length <= 1) return shortened(shown[0]?.name ?? "", labelLimit);
  const separator = " | ";
  const joined = shown.map((w) => (w.number === null ? w.name : `${w.number} ${w.name}`)).join(separator);
  if (chars(joined).length <= labelLimit) return joined;
  const unnumbered = shown.map((_, i) => i).filter((i) => shown[i]?.number === null);
  unnumbered.sort((a, b) => chars(shown[a]?.name ?? "").length - chars(shown[b]?.name ?? "").length);
  const numbers = shown.reduce((sum, w) => sum + (w.number === null ? 0 : String(w.number).length), 0);
  let left = labelLimit - separator.length * (shown.length - 1) - numbers;
  const widths = new Map<number, number>();
  unnumbered.forEach((i, offset) => {
    const width = Math.min(chars(shown[i]?.name ?? "").length, Math.floor(left / (unnumbered.length - offset)));
    widths.set(i, width);
    left -= width;
  });
  return shown.map((w, i) => (w.number === null ? shortened(w.name, widths.get(i) ?? 0) : String(w.number))).join(separator);
}

/**
 * One workspace row of the status menu (`StatusMenuModel.swift`, the workspace items; R2 B11): a workspace with
 * no windows reads "empty", and one shown on a display ends with four spaces and "on <display>".
 */
export const menuRow = (name: string, windows: number, display?: string): string =>
  `${name} · ${windows === 0 ? "empty" : `${windows} ${windows === 1 ? "window" : "windows"}`}` + (display === undefined ? "" : `    on ${display}`);

/** The HUD's size report (`WorkspaceState.zoneSizeLine`, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`). */
export function hudLine(app: string, kept: { width: number; height: number }, asked: { width: number; height: number }): string {
  const size = (r: { width: number; height: number }) => `${Math.round(r.width)} × ${Math.round(r.height)}`;
  return `${app} doesn't fit its zone: ${size(kept)} pt in ${size(asked)}`;
}
