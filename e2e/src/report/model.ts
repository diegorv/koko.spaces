// The one model a run's report.md and report.json are both rendered from (D1 §6), so the two never disagree.
import type { Cut, Profile } from "../catalogue";
import type { Driver } from "../dsl/scenario";

export type Status = "PASS" | "FAIL" | "CHECK" | "SKIP" | "INFO";
export type RunVerdict = "PASS" | "FAIL" | "CHECK" | "ABORTED";

export type CheckResult = {
  name: string;
  expect: string;
  status: Status;
  expected: string;
  actual: string;
  seenBy: string;
  tolerance?: string;
  facts: string[];
  shot?: string;
  /** The spec reference of a check that asserts behaviour as built (owner decision 15). */
  asBuilt?: string;
  reason?: string;
};

export type StepResult = {
  n: number;
  text: string;
  driver: Driver;
  why: string;
  status: Status;
  ms: number;
  settle?: { kind: "revision" | "log" | "frames" | "none"; ms: number; capped: boolean };
  checks: CheckResult[];
  notes: string[];
  reason?: string;
};

export type ScenarioResult = {
  id: string;
  title: string;
  story: string;
  catches: string;
  tags: string[];
  status: Status;
  ms: number;
  start: { kind: "nothing" | "fresh" | "carried" | "rebuilt"; why: string };
  reason: string | null;
  never: string[];
  steps: StepResult[];
  leaves: string;
  events: string | null;
  /** Set when the run ends the scenario at its cut: the cut's step and the later ones are neither run nor listed. */
  cut?: Cut;
};

/** What the run was asked for: `scenarios` in run order, `cut` null for a scenario run in full. */
export type Selection = {
  kind: "profile" | "issue" | "only" | "all";
  profile: Profile | null;
  /** The Issue file, relative to the repo root when it is under it. */
  issue: string | null;
  /** The Issue's `E2E:` line, as written. */
  line: string | null;
  scenarios: { id: string; cut: Cut | null }[];
};

export type AsBuiltLine = { scenario: string; check: string; expect: string; actual: string; ref: string; status: Status };

export type RecoveryResult = {
  stage: string;
  target: string;
  category: "essential" | "optional" | "retirement";
  status: "complete" | "failed" | "skipped" | "manual";
  message: string;
  action: string | null;
};

export type RunReport = {
  schema: 1;
  runId: string;
  verdict: RunVerdict;
  scenarioVerdict: RunVerdict;
  recovery: RecoveryResult[];
  abortReason: string | null;
  banners: string[];
  header: {
    startedAt: string;
    finishedAt: string;
    ms: number;
    git: { sha: string; dirty: boolean };
    filters: string[];
    facts: string[];
  };
  /** Scenario statuses. */
  counts: Record<Status, number>;
  /** Null in a run that selects no catalogue scenarios, such as the probe run. */
  selection: Selection | null;
  scenarios: ScenarioResult[];
  asBuilt: AsBuiltLine[];
  leftovers: {
    ownerWindowsNotRehomed: string[];
    appsNotRelaunched: string[];
    settingsNotRestored: string[];
    restoreMismatch: string[];
    other: string[];
  };
  probeFacts: string[];
  teardown: string[];
};

/** SKIP and INFO never fail a run; a run that stopped early is ABORTED whatever the rest. */
export function runVerdict(scenarios: ScenarioResult[], aborted: boolean): RunVerdict {
  if (aborted) return "ABORTED";
  if (scenarios.some((s) => s.status === "FAIL")) return "FAIL";
  if (scenarios.some((s) => s.status === "CHECK")) return "CHECK";
  return "PASS";
}

export function makeReport(o: {
  runId: string;
  startedAt: number;
  finishedAt: number;
  git: { sha: string; dirty: boolean };
  filters: string[];
  scenarios: ScenarioResult[];
  abortReason: string | null;
  recovery?: RecoveryResult[];
}): RunReport {
  const counts: Record<Status, number> = { PASS: 0, FAIL: 0, CHECK: 0, SKIP: 0, INFO: 0 };
  for (const s of o.scenarios) counts[s.status]++;
  const asBuilt: AsBuiltLine[] = o.scenarios.flatMap((s) =>
    s.steps.flatMap((step) =>
      step.checks.flatMap((c) =>
        c.asBuilt === undefined ? [] : [{ scenario: s.id, check: c.name, expect: c.expect, actual: c.actual, ref: c.asBuilt, status: c.status }],
      ),
    ),
  );
  const recovery = o.recovery ?? [];
  const scenarioVerdict = runVerdict(o.scenarios, false);
  const unresolved = (category: RecoveryResult["category"]) => recovery.some((r) => r.category === category && (r.status === "failed" || r.status === "skipped"));
  const verdict = o.abortReason !== null ? "ABORTED"
    : scenarioVerdict === "FAIL" || unresolved("essential") ? "FAIL"
    : unresolved("retirement") ? "CHECK" : scenarioVerdict;
  return {
    schema: 1,
    runId: o.runId,
    verdict,
    scenarioVerdict,
    recovery,
    abortReason: o.abortReason,
    banners: [],
    header: {
      startedAt: new Date(o.startedAt).toISOString(),
      finishedAt: new Date(o.finishedAt).toISOString(),
      ms: o.finishedAt - o.startedAt,
      git: o.git,
      filters: o.filters,
      facts: [],
    },
    counts,
    selection: null,
    scenarios: o.scenarios,
    asBuilt,
    leftovers: { ownerWindowsNotRehomed: [], appsNotRelaunched: [], settingsNotRestored: [], restoreMismatch: [], other: [] },
    probeFacts: [],
    teardown: [],
  };
}
