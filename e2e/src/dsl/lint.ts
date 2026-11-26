// The scenario lint (D1 §5 rules; R3 §2.2 and §2.3). Each problem is one sentence naming the scenario and the field.
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { catalogue } from "../catalogue";
import { drivers, type Scenario } from "./scenario";

const idPattern = /^[a-z]+-\d{2}$/;
const filePattern = /(?:^|\/)scenarios\/([a-z]+)\/([a-z]+-\d{2})-[a-z0-9]+(?:-[a-z0-9]+)*\.scenario\.ts$/;
const asBuiltPattern = /^(docs\/spec\/|\.scratch\/)[^#]+\.md(#.+)?$/;

const blank = (s: unknown): boolean => typeof s !== "string" || s.trim() === "";
const headingText = (line: string): string => line.replace(/^#+/, "").trim().toLowerCase();

function asBuiltProblem(ref: string, repoRoot: string): string | null {
  if (!asBuiltPattern.test(ref)) return "is not a docs/spec/ or .scratch/ Markdown reference";
  const [path = "", heading] = ref.split(/#(.*)/s);
  const full = join(repoRoot, path);
  if (!existsSync(full)) return `names ${path}, which does not exist`;
  if (heading === undefined) return null;
  const wanted = heading.trim().toLowerCase();
  const headings = readFileSync(full, "utf8")
    .split("\n")
    .filter((l) => l.startsWith("#"))
    .map(headingText);
  return headings.includes(wanted) ? null : `names the heading "${heading}", which ${path} does not have`;
}

export function lintScenarios(entries: { scenario: Scenario; file: string }[], repoRoot: string): string[] {
  const problems: string[] = [];
  const ids = new Map<string, number>();
  for (const { scenario: s } of entries) ids.set(s.id, (ids.get(s.id) ?? 0) + 1);

  for (const { scenario: s, file } of entries) {
    const say = (p: string) => problems.push(`${s.id}: ${p}.`);
    if (!idPattern.test(s.id)) say(`the id "${s.id}" is not <family>-<nn>`);
    if ((ids.get(s.id) ?? 0) > 1) say("the id is not unique");
    const m = filePattern.exec(file);
    if (m === null || m[2] !== s.id || m[1] !== s.id.split("-")[0]) say(`the file ${file} is not scenarios/<family>/<id>-<slug>.scenario.ts for this id`);

    for (const field of ["title", "story", "catches", "leaves"] as const) if (blank(s[field])) say(`the ${field} is empty`);
    if (!Array.isArray(s.never) || s.never.length === 0) say("never has no entry");
    else s.never.forEach((n, i) => (blank(n.name) || blank(n.text)) && say(`never entry ${i + 1} needs a name and a text`));
    if (!Array.isArray(s.mayMove)) say("mayMove is not an array");

    if (s.steps.length === 0) say("steps has no step");
    const last = s.steps.at(-1);
    if (last !== undefined && last.checks.length === 0) say("the last step has no check: no step may follow the last checkpoint");

    const idNoDash = s.id.replace("-", "");
    const namePattern = new RegExp(`^${idNoDash}\\.c\\d+ [a-z0-9]+(-[a-z0-9]+)*$`);
    const names = new Set<string>();
    s.steps.forEach((st, i) => {
      const n = i + 1;
      if (blank(st.text)) say(`step ${n} has an empty text`);
      if (blank(st.why)) say(`step ${n} has an empty why`);
      if (!(drivers as readonly string[]).includes(st.driver)) say(`step ${n} has an unknown driver "${st.driver}"`);
      for (const c of st.checks) {
        if (!namePattern.test(c.name)) say(`the checkpoint name "${c.name}" in step ${n} is not "${idNoDash}.c<k> <kebab-name>"`);
        if (names.has(c.name)) say(`the checkpoint name "${c.name}" is repeated`);
        names.add(c.name);
        if (blank(c.expect)) say(`the checkpoint ${c.name} has an empty expect`);
        if (c.asBuilt !== undefined) {
          const p = asBuiltProblem(c.asBuilt, repoRoot);
          if (p !== null) say(`the asBuilt of ${c.name} ${p}`);
        }
        if (c.kind === "unchanged" && (!(c.handledBy instanceof RegExp) || c.handledBy.test(""))) {
          say(`the handledBy of ${c.name} must be a RegExp that does not match the empty line`);
        }
      }
    });

    if (s.start.kind === "after" && !ids.has(s.start.after ?? "")) say(`start names after "${s.start.after}", which is no scenario`);
  }

  // `after` links form chains; following one back to where it began is a cycle.
  const prev = new Map(entries.filter((e) => e.scenario.start.kind === "after").map((e) => [e.scenario.id, e.scenario.start.after ?? ""]));
  const reported = new Set<string>();
  for (const id of prev.keys()) {
    const seen = new Set<string>([id]);
    for (let at = prev.get(id); at !== undefined; at = prev.get(at)) {
      if (at === id) {
        if (![...seen].some((x) => reported.has(x))) problems.push(`${id}: start after makes a cycle through ${[...seen].join(", ")}.`);
        for (const x of seen) reported.add(x);
        break;
      }
      if (seen.has(at)) break;
      seen.add(at);
    }
  }
  return problems;
}

const cutCall = /\bt\.cut\(\s*["']quick["']\s*\)/g;

/** A scenario file has one `t.cut("quick")` exactly when its catalogue row is partial in quick. */
export function cutProblems(files: { id: string; file: string; text: string }[]): string[] {
  return files.flatMap(({ id, file, text }) => {
    const cuts = text.match(cutCall)?.length ?? 0;
    const row = catalogue.find((r) => r.id === id);
    if (row?.quickMin !== undefined) return cuts === 1 ? [] : [`${id}: catalogue row ${row.order} is partial in quick, so ${file} needs one t.cut("quick"), not ${cuts}.`];
    return cuts === 0 ? [] : [`${id}: ${file} has a t.cut("quick"), but quick runs this scenario in full or not at all.`];
  });
}

/** Every scenario is a catalogue row, except the harness family: the harness's own self-checks (Issues 01 and 02). */
export const uncatalogued = (ids: string[]): string[] =>
  ids.filter((id) => !id.startsWith("harness-") && !catalogue.some((r) => r.id === id)).map((id) => `${id}: no row of the spec's Scenario catalogue (src/catalogue.ts) names this scenario.`);
