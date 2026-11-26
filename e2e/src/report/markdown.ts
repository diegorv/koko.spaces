// report.md, the run as the owner reads it (spec §Scenario DSL and report; D1 §5 and §6).
import type { CheckResult, RunReport, ScenarioResult, Selection, StepResult } from "./model";

const seconds = (ms: number): string => `${(ms / 1000).toFixed(1)} s`;
const plural = (n: number, word: string): string => `${n} ${word}${n === 1 ? "" : "s"}`;
const none = "None in this run.";
const cell = (text: string): string => text.replaceAll("|", "\\|");

/** The header's Selection line, also the first line of `--list` for a profile or an Issue. */
export function selectionText(s: Selection): string {
  switch (s.kind) {
    case "profile":
      return `profile ${s.profile ?? ""}`;
    case "issue":
      return `Issue ${s.issue ?? ""} (${s.line ?? ""})`;
    case "only":
      return `only ${s.scenarios.map((x) => x.id).join(", ")}`;
    case "all":
      return "all scenarios";
  }
}

function checkLines(c: CheckResult): string[] {
  const lines: string[] = [];
  switch (c.status) {
    case "PASS":
      lines.push(`- ✔ ${c.name}: ${c.expect}: ${c.actual}${c.tolerance === undefined ? "" : ` (${c.tolerance})`}`);
      break;
    case "INFO":
      lines.push(`- ℹ ${c.name}: ${c.actual}`);
      break;
    case "SKIP":
      lines.push(`- – ${c.name}: skipped, ${c.reason ?? c.actual}`);
      break;
    case "FAIL":
    case "CHECK": {
      // The three-line form of D1 §5, kept aligned in a code block.
      const detail = [`expected  ${c.expected}`, `actual    ${c.actual}`, `seen by   ${c.seenBy}`];
      if (c.tolerance !== undefined) detail.push(`tolerance ${c.tolerance}`);
      for (const fact of c.facts) detail.push(`fact      ${fact}`);
      lines.push(`- ${c.status === "FAIL" ? "✘" : "?"} ${c.name}: ${c.expect}`, "  ```", ...detail.map((d) => `  ${d}`), "  ```");
      break;
    }
  }
  if (c.shot !== undefined) lines.push(`  [screenshot](${c.shot})`);
  return lines;
}

function stepLines(s: StepResult): string[] {
  let head = `${s.n}. ${s.text} (${s.driver}: ${s.why}), ${s.status}`;
  if (s.reason !== undefined) head += `, ${s.reason}`;
  if (s.settle !== undefined) head += `, settled in ${s.settle.ms} ms${s.settle.capped ? " (cap reached)" : ""}`;
  const body = [...s.notes.map((n) => `- Note: ${n}`), ...s.checks.flatMap(checkLines)];
  return [head, ...body.map((l) => `   ${l}`)];
}

function scenarioSection(s: ScenarioResult): string[] {
  const lines = [
    `## ${s.id}: ${s.title}`,
    "",
    `Result: **${s.status}**${s.reason === null ? "" : `, ${s.reason}`}, in ${seconds(s.ms)}`,
    "",
    `Story: ${s.story}`,
    "",
    `Catches: ${s.catches}`,
    "",
    `Start: ${s.start.why}`,
    "",
    `Never: ${s.never.join("; ")}`,
    "",
    ...s.steps.flatMap(stepLines),
    "",
    ...(s.cut === undefined ? [] : [`Ends here in profile ${s.cut}.`, ""]),
  ];
  if (s.events !== null) lines.push(`Events: [${s.events}](${s.events})`, "");
  lines.push(`Leaves: ${s.leaves}`, "");
  return lines;
}

function tally(s: ScenarioResult): string {
  const all = s.steps.flatMap((st) => st.checks);
  const n = (status: CheckResult["status"]) => all.filter((c) => c.status === status).length;
  return `${n("PASS")}/${n("FAIL")}/${n("CHECK")}`;
}

const listOrNone = (items: string[]): string[] => (items.length === 0 ? [none] : items.map((i) => `- ${i}`));

export function renderMarkdown(m: RunReport): string {
  const c = m.counts;
  const lines = [
    `# koko e2e run ${m.runId}`,
    "",
    ...m.banners.flatMap((b) => [`> **${b}**`, ""]),
    `Verdict: **${m.verdict}**, ${plural(m.scenarios.length, "scenario")}: ${c.PASS} PASS, ${c.FAIL} FAIL, ${c.CHECK} CHECK, ${c.SKIP} SKIP, in ${seconds(m.header.ms)}`,
    `Scenario verdict: **${m.scenarioVerdict}**`,
    ...(m.abortReason === null ? [] : ["", `Stopped early: ${m.abortReason}`]),
    "",
    `- Date: ${m.header.startedAt}`,
    `- Git: ${m.header.git.sha} (${m.header.git.dirty ? "dirty" : "clean"})`,
    `- Filters: ${m.header.filters.length === 0 ? "none" : m.header.filters.join(" ")}`,
    ...(m.selection === null ? [] : [`- Selection: ${selectionText(m.selection)}`]),
    ...m.header.facts.map((f) => `- ${f}`),
    "",
    "## Summary",
    "",
    "| Scenario | Title | Result | Checks ✔/✘/? | Time |",
    "|---|---|---|---|---|",
    ...m.scenarios.map((s) => `| ${cell(s.id)} | ${cell(s.title)} | ${s.status} | ${tally(s)} | ${seconds(s.ms)} |`),
    "",
    ...m.scenarios.flatMap(scenarioSection),
    "## Works as built, maybe not as you expect",
    "",
    ...(m.asBuilt.length === 0 ? [none] : m.asBuilt.map((a) => `- ${a.scenario} ${a.check}: ${a.expect}: ${a.actual}. As built: ${a.ref} (${a.status})`)),
    "",
    "## Leftovers",
    "",
    ...(
      [
        ["Owner windows not re-homed", m.leftovers.ownerWindowsNotRehomed],
        ["Apps not relaunched", m.leftovers.appsNotRelaunched],
        ["Settings not restored", m.leftovers.settingsNotRestored],
        ["Restore mismatch", m.leftovers.restoreMismatch],
        ["Other", m.leftovers.other],
      ] as const
    ).map(([label, items]) => `- ${label}: ${items.length === 0 ? "none" : items.join("; ")}`),
    "",
    "## Probe facts",
    "",
    ...listOrNone(m.probeFacts),
    "",
    "## Recovery",
    "",
    ...listOrNone(m.recovery.map((r) => `${r.target} (${r.category}, ${r.status}): ${r.message}${r.action === null ? "" : `. ${r.action}`}`)),
    "",
    "## Teardown",
    "",
    ...listOrNone(m.teardown),
    "",
  ];
  return lines.join("\n");
}
