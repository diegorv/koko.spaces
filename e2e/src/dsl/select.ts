// `--only`, `--tag` and the run order. OR within each flag, AND between the two.
import type { Scenario } from "./scenario";

export type Filters = { only: string[]; tags: string[] };

/** `*` matches any run of characters; everything else is literal. */
const globToRegExp = (glob: string): RegExp => new RegExp(`^${glob.split("*").map((p) => p.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join(".*")}$`);

export function select(all: Scenario[], f: Filters): Scenario[] {
  const only = f.only.map(globToRegExp);
  const kept = all
    .filter((s) => only.length === 0 || only.some((re) => re.test(s.id)))
    .filter((s) => f.tags.length === 0 || s.tags.some((t) => f.tags.includes(t)))
    .sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  // In id order, except that a scenario waits until the one it carries from (when selected) has run.
  const ordered: Scenario[] = [];
  const waiting = [...kept];
  while (waiting.length > 0) {
    const i = waiting.findIndex((s) => s.start.after === undefined || !waiting.some((w) => w.id === s.start.after));
    // A cycle (the lint rejects one) falls back to id order.
    const [next] = waiting.splice(Math.max(i, 0), 1);
    if (next !== undefined) ordered.push(next);
  }
  return ordered;
}

const startOf = (s: Scenario): string => (s.start.kind === "after" ? `after ${s.start.after}` : s.start.kind);

export const listLines = (selected: Scenario[]): string[] =>
  selected.map((s) => `${s.id}\t${s.title}\ttags: ${s.tags.join(",")}\tstart: ${startOf(s)}`);
