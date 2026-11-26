// What `bun run e2e` runs: the command line, a profile, an Issue's `E2E:` line, and the plan `--list` prints
// (spec §Owner decisions 16; Issue 17). Pure apart from reading the Issue file, so the tests need no process.
import { existsSync, readFileSync, statSync } from "node:fs";
import { isAbsolute, relative, resolve } from "node:path";
import { catalogue, planMinutes, preflightMin, profileRows, profiles, restoreMin, rowMinutes, type Cut, type PlannedRow, type Profile } from "./catalogue";
import type { Scenario } from "./dsl/scenario";
import { select } from "./dsl/select";
import { selectionText } from "./report/markdown";
import type { ScenarioResult, Selection } from "./report/model";

export const usage = "usage: bun run e2e [--profile <quick|day|full> | --issue <path> | --only <glob>...] [--tag <tag>]... [--list]";

/** A command line that cannot run: one message on stderr, exit 2, before anything is spawned. */
export class UsageError extends Error {}

export type Mode = { kind: "all" } | { kind: "only"; only: string[] } | { kind: "profile"; profile: Profile } | { kind: "issue"; path: string };
export type Args = { list: boolean; mode: Mode; tags: string[]; shown: string[] };

const isProfile = (s: string): s is Profile => (profiles as readonly string[]).includes(s);
const selectors = ["--profile", "--issue", "--only"];

export function parseArgs(argv: string[]): Args {
  const only: string[] = [];
  const tags: string[] = [];
  const shown: string[] = [];
  const picked: string[] = [];
  let list = false;
  let mode: Mode = { kind: "all" };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i] ?? "";
    if (a === "--list") {
      list = true;
      continue;
    }
    if (a !== "--tag" && !selectors.includes(a)) throw new UsageError(usage);
    const value = argv[++i];
    if (value === undefined) throw new UsageError(usage);
    shown.push(`${a} ${value}`);
    if (a === "--tag") {
      tags.push(value);
      continue;
    }
    if (picked.includes(a) && a !== "--only") throw new UsageError(`koko e2e: ${a} is given twice; give it once.`);
    if (!picked.includes(a)) picked.push(a);
    if (a === "--only") only.push(value);
    else if (a === "--issue") mode = { kind: "issue", path: value };
    else if (isProfile(value)) mode = { kind: "profile", profile: value };
    else throw new UsageError(`koko e2e: unknown profile "${value}"; the profiles are ${profiles.join(", ")}.`);
  }
  if (picked.length > 1) throw new UsageError(`koko e2e: ${picked.join(" and ")} cannot be combined; --profile, --issue and --only are exclusive.`);
  if (only.length > 0) mode = { kind: "only", only };
  return { list, mode, tags, shown };
}

/** The one `E2E:` line of an Issue, above its first `## Comments` heading (Comments quote reports). */
export function e2eLine(text: string, file: string): { line: string; n: number; tokens: string[] } {
  const lines = text.split("\n").map((l) => l.replace(/\r$/, ""));
  const comments = lines.findIndex((l) => /^## Comments\s*$/.test(l));
  const hits = (comments === -1 ? lines : lines.slice(0, comments)).flatMap((l, i) => (l.startsWith("E2E:") ? [{ line: l.trimEnd(), n: i + 1 }] : []));
  const [hit] = hits;
  if (hit === undefined) throw new UsageError(`koko e2e: ${file} has no E2E: line above ## Comments.`);
  if (hits.length > 1) throw new UsageError(`koko e2e: ${file} has ${hits.length} E2E: lines, on lines ${hits.map((h) => h.n).join(", ")}; an Issue has exactly one.`);
  const tokens = hit.line.slice("E2E:".length).split(",").map((t) => t.trim());
  if (tokens.includes("")) throw new UsageError(`koko e2e: ${file} line ${hit.n} has an empty token: "${hit.line}".`);
  return { ...hit, tokens };
}

const notWrittenYet = (id: string) => new UsageError(`koko e2e: ${id} is in the catalogue but has no scenario file yet.`);

/**
 * The union of the tokens' rows, in catalogue order. A row ends at its quick cut only when every token that
 * names it is `quick`; an id named on its own must have a scenario file, so a sign-off never passes on nothing.
 */
export function resolveTokens(tokens: string[], where: string, written: ReadonlySet<string>): PlannedRow[] {
  const cuts = new Map<string, Cut | null>();
  const add = (id: string, cut: Cut | null) => {
    const prev = cuts.get(id);
    cuts.set(id, prev === undefined ? cut : prev === null ? null : cut);
  };
  for (const t of tokens) {
    if (isProfile(t)) for (const r of profileRows(t)) add(r.row.id, r.cut);
    else if (catalogue.some((r) => r.id === t)) {
      if (!written.has(t)) throw notWrittenYet(t);
      add(t, null);
    } else throw new UsageError(`koko e2e: ${where}: unknown token "${t}"; the valid tokens are ${[...profiles, ...catalogue.map((r) => r.id)].join(", ")}.`);
  }
  return catalogue.filter((r) => cuts.has(r.id)).map((row) => ({ row, cut: cuts.get(row.id) ?? null }));
}

/** A planned row with its scenario, or null when the row has no scenario file yet. */
export type PlanRow = PlannedRow & { scenario: Scenario | null };

export type Plan = {
  selection: Selection;
  /** The catalogue rows of a `--profile` or `--issue` run; null for `--only` and a run of everything. */
  rows: PlanRow[] | null;
  /** The scenarios that run, in run order. */
  scenarios: Scenario[];
  /** The scenarios that end at their quick cut. */
  cuts: Set<string>;
};

export function planOf(args: Args, all: Scenario[], repoRoot: string): Plan {
  const { mode, tags } = args;
  if (mode.kind === "all" || mode.kind === "only") {
    const only = mode.kind === "only" ? mode.only : [];
    const missing = only.find((o) => catalogue.some((r) => r.id === o) && !all.some((s) => s.id === o));
    if (missing !== undefined) throw notWrittenYet(missing);
    const scenarios = select(all, { only, tags });
    return {
      selection: { kind: mode.kind, profile: null, issue: null, line: null, scenarios: scenarios.map((s) => ({ id: s.id, cut: null })) },
      rows: null,
      scenarios,
      cuts: new Set(),
    };
  }

  let planned: PlannedRow[];
  let selection: Omit<Selection, "scenarios">;
  if (mode.kind === "profile") {
    planned = profileRows(mode.profile);
    selection = { kind: "profile", profile: mode.profile, issue: null, line: null };
  } else {
    const full = isAbsolute(mode.path) ? mode.path : resolve(repoRoot, mode.path);
    const rel = relative(repoRoot, full);
    const shown = rel.startsWith("..") || isAbsolute(rel) ? full : rel;
    if (!existsSync(full)) throw new UsageError(`koko e2e: --issue ${mode.path}: no such file (a relative path starts at the repo root, ${repoRoot}).`);
    if (!statSync(full).isFile()) throw new UsageError(`koko e2e: --issue ${mode.path}: not a file.`);
    const e2e = e2eLine(readFileSync(full, "utf8"), shown);
    planned = resolveTokens(e2e.tokens, `${shown} line ${e2e.n}`, new Set(all.map((s) => s.id)));
    selection = { kind: "issue", profile: null, issue: shown, line: e2e.line };
  }
  const rows = planned
    .map((r): PlanRow => ({ ...r, scenario: all.find((s) => s.id === r.row.id) ?? null }))
    .filter((r) => tags.length === 0 || (r.scenario?.tags.some((t) => tags.includes(t)) ?? false));
  const running = rows.filter((r): r is PlanRow & { scenario: Scenario } => r.scenario !== null);
  return {
    selection: { ...selection, scenarios: rows.map((r) => ({ id: r.row.id, cut: r.cut })) },
    rows,
    scenarios: running.map((r) => r.scenario),
    cuts: new Set(running.filter((r) => r.cut !== null).map((r) => r.row.id)),
  };
}

const notWrittenReason = (r: PlanRow): string => `not written yet (catalogue row ${r.row.order})`;
const min = (n: number): string => `${n} min`;

/** `--list` of a profile or an Issue: what runs, in order, with its minutes and the total. */
export function planLines(plan: Plan): string[] {
  const rows = plan.rows ?? [];
  return [
    `Selection: ${selectionText(plan.selection)}`,
    `preflight and backup\t\t${min(preflightMin)}`,
    ...rows.map((r) =>
      [r.row.id, r.row.title, min(rowMinutes(r)), ...(r.cut === null ? [] : [`ends at the ${r.cut} cut`]), ...(r.scenario === null ? [`SKIP ${notWrittenReason(r)}`] : [])].join("\t"),
    ),
    `restore\t\t${min(restoreMin)}`,
    `total\t\t${min(planMinutes(rows))}`,
  ];
}

/** The run's results in plan order, with a SKIP for each row that has no scenario file yet. */
export function withNotWritten(rows: PlanRow[], results: ScenarioResult[]): ScenarioResult[] {
  return rows.flatMap((r): ScenarioResult[] => {
    if (r.scenario !== null) return results.filter((x) => x.id === r.row.id);
    const reason = notWrittenReason(r);
    return [
      {
        id: r.row.id,
        title: r.row.title,
        story: "",
        catches: "",
        tags: [],
        status: "SKIP",
        ms: 0,
        start: { kind: "nothing", why: "not started" },
        reason,
        never: [],
        steps: [],
        leaves: "",
        events: null,
      },
    ];
  });
}
