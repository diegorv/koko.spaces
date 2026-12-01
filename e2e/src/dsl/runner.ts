// Runs selected scenarios and records a result for every declared step and check (D1 §5 and §6).
import type { Clock } from "../core/clock";
import type { CheckResult, ScenarioResult, Status, StepResult } from "../report/model";
import { drivers, type Check, type Never, type Ports, type Scenario, type ScenarioDef, type Step, type T, type Verdict } from "./scenario";

export type EventsPort = {
  /** A position in koko's events log; `waitFor` looks only at lines after it. */
  mark(): number;
  waitFor(pattern: RegExp, o: { after: number; capMs: number }): Promise<boolean>;
};

export type RunnerDeps = {
  clock: Clock;
  ports: Ports;
  spawns(): number;
  runDir: string;
  events?: EventsPort;
  freshStart?(): Promise<void>;
  /** Checks added to every step that finished: the desk invariants. `s` is the running scenario. */
  afterEachStep?(t: T, s: Scenario): Promise<{ name: string; verdict: Verdict }[]>;
  /** A reason the scenario cannot run here, or null. */
  unmet?(needs: ScenarioDef<object>["needs"]): string | null;
  /** A reason to stop the whole run (owner input, a signal), or null. */
  shouldStop?(): string | null;
  /** Only an already latched abort, without polling a step-boundary STOP file. */
  abortReason?(): string | null;
  /** Each scenario the runner reaches, before its needs are read; one the stopped run skips is not reached. */
  onScenarioStart?(id: string): void;
  /** Before each step runs. */
  onStepStart?(id: string, n: number): void;
  /** The scenarios this run ends at their quick cut (`t.cut("quick")`). */
  cuts?: ReadonlySet<string>;
};

/** Thrown by an active `t.cut`, so the step's remaining code does not run. */
class CutReached extends Error {}

const handledCapMs = 3_000;
/** A step whose code calls `t.cut("quick")`, found in its source so a run that never reaches it still knows where it is. */
const cutCall = /\.cut\(\s*["']quick["']\s*\)/;
const stopPrefix = "run stopped: ";

const message = (e: unknown): string => (e instanceof Error ? e.message : String(e));
const passed = (v: { status: Status }): boolean => v.status === "PASS" || v.status === "INFO";

/** FAIL, then CHECK, then PASS; SKIP and INFO never make a status worse. */
function worst(statuses: Status[]): Status {
  if (statuses.includes("FAIL")) return "FAIL";
  if (statuses.includes("CHECK")) return "CHECK";
  return "PASS";
}

function fromVerdict(name: string, expect: string, v: Verdict, asBuilt?: string): CheckResult {
  const r: CheckResult = { name, expect, status: v.status, expected: v.expected, actual: v.actual, seenBy: v.seenBy, facts: v.facts ?? [] };
  if (v.tolerance !== undefined) r.tolerance = v.tolerance;
  if (v.shot !== undefined) r.shot = v.shot;
  if (asBuilt !== undefined) r.asBuilt = asBuilt;
  return r;
}

function skippedCheck(c: Check<object>, reason: string): CheckResult {
  const r: CheckResult = { name: c.name, expect: c.expect, status: "SKIP", expected: "", actual: "", seenBy: "", facts: [], reason };
  if (c.asBuilt !== undefined) r.asBuilt = c.asBuilt;
  return r;
}

function skippedStep(s: Step<object>, n: number, reason: string, checkReason = reason): StepResult {
  return { n, text: s.text, driver: s.driver, why: s.why, status: "SKIP", ms: 0, checks: s.checks.map((c) => skippedCheck(c, checkReason)), notes: [], reason };
}

async function judged(name: string, expect: string, judge: () => Promise<Verdict>, asBuilt?: string): Promise<CheckResult> {
  try {
    return fromVerdict(name, expect, await judge(), asBuilt);
  } catch (e) {
    return fromVerdict(name, expect, { status: "FAIL", expected: expect, actual: `judge threw: ${message(e)}`, seenBy: "the runner" }, asBuilt);
  }
}

/** The stop reason of a run that `shouldStop` ended early, or null. */
export function abortReasonOf(results: ScenarioResult[]): string | null {
  const stopped = results.find((r) => r.reason?.startsWith(stopPrefix));
  return stopped?.reason?.slice(stopPrefix.length) ?? null;
}

export async function runScenarios(selected: Scenario[], deps: RunnerDeps): Promise<ScenarioResult[]> {
  const results: ScenarioResult[] = [];
  let stopReason: string | null = null;

  const stopNow = (): string | null => {
    stopReason ??= deps.shouldStop?.() ?? null;
    return stopReason === null ? null : stopPrefix + stopReason;
  };

  for (const s of selected) {
    const startedAt = deps.clock.now();
    const cutHere = deps.cuts?.has(s.id) === true;
    const cutAt = cutHere ? s.steps.findIndex((st) => cutCall.test(String(st.run))) : -1;
    // In a run that cuts the scenario, the cut's step and every later one are neither run nor listed.
    const listed = cutAt === -1 ? s.steps : s.steps.slice(0, cutAt);
    const base = {
      id: s.id,
      title: s.title,
      story: s.story,
      catches: s.catches,
      tags: s.tags,
      never: s.never.map((n) => n.text),
      leaves: s.leaves,
      events: null,
      ...(cutHere ? { cut: "quick" as const } : {}),
    };
    const skipAll = (reason: string, start: ScenarioResult["start"]): ScenarioResult => ({
      ...base,
      status: "SKIP",
      ms: 0,
      start,
      reason,
      steps: listed.map((st, i) => skippedStep(st, i + 1, reason)),
    });
    const notStarted = {
      kind: s.start.kind === "fresh" ? "fresh" : "nothing",
      why: s.start.kind === "after" ? `not started, after ${s.start.after ?? ""}` : "not started",
    } as const;

    const stopped = stopNow();
    if (stopped !== null) {
      results.push(skipAll(stopped, notStarted));
      continue;
    }
    deps.onScenarioStart?.(s.id);
    const unmet = deps.unmet?.(s.needs) ?? null;
    if (unmet !== null) {
      results.push(skipAll(unmet, notStarted));
      continue;
    }
    if (s.start.kind === "fresh" && deps.freshStart === undefined) {
      results.push(skipAll("a fresh start needs the session of Issue 02", notStarted));
      continue;
    }

    // Notes and settles land on the step that is running; the start's notes go to step 1.
    let notes: string[] = [];
    let settle: StepResult["settle"];
    let cutReached = false;
    const t: T = {
      clock: deps.clock,
      ports: deps.ports,
      runDir: deps.runDir,
      spawns: () => deps.spawns(),
      note: (line) => void notes.push(line),
      settled: (x) => void (settle = x),
      cut(profile) {
        if (deps.cuts?.has(s.id) !== true) return;
        cutReached = true;
        throw new CutReached(`${s.id} ends at its ${profile} cut`);
      },
    };
    const ctx = s.context();

    let start: ScenarioResult["start"];
    let startFailure: string | null = null;
    if (s.start.kind === "nothing") start = { kind: "nothing", why: "nothing to build" };
    else if (s.start.kind === "fresh") {
      start = { kind: "fresh", why: "koko restarted on an empty state" };
      try {
        await deps.freshStart?.();
      } catch (e) {
        startFailure = `the start was not built: ${message(e)}`;
      }
    } else {
      const id = s.start.after ?? "";
      const pred = results.find((r) => r.id === id);
      let because: string;
      if (pred === undefined) because = "was filtered out";
      else if (pred.status === "PASS") {
        const held = await s.start.holds(t, ctx).catch((e: unknown): Verdict => ({ status: "FAIL", expected: "", actual: `holds threw: ${message(e)}`, seenBy: "the runner" }));
        because = passed(held) ? "" : `did not hold: ${held.actual}`;
      } else because = pred.status === "FAIL" ? "failed" : pred.status === "SKIP" ? "was skipped" : "could not be judged";
      if (because === "") start = { kind: "carried", why: `carried from ${id}, verified` };
      else {
        start = { kind: "rebuilt", why: `rebuilt, because ${id} ${because}` };
        try {
          await s.start.build(t, ctx);
          const held = await s.start.holds(t, ctx);
          if (!passed(held)) startFailure = `the start did not hold after it was built: ${held.actual}`;
        } catch (e) {
          startFailure = `the start was not built: ${message(e)}`;
        }
      }
    }

    if (startFailure !== null) {
      results.push({
        ...base,
        status: "FAIL",
        ms: deps.clock.now() - startedAt,
        start,
        reason: startFailure,
        steps: listed.map((st, i) => skippedStep(st, i + 1, "the start was not built")),
      });
      continue;
    }

    const steps: StepResult[] = [];
    let skipReason: string | null = null;
    let reason: string | null = null;
    for (const [i, st] of listed.entries()) {
      const n = i + 1;
      if (skipReason === null) {
        const stop = stopNow();
        if (stop !== null) skipReason = reason = stop;
      }
      if (skipReason !== null) {
        steps.push(skippedStep(st, n, skipReason));
        continue;
      }
      const r = await runStep(st, n);
      // A cut its source scan missed still ends the scenario where the step reaches it.
      if (cutReached) break;
      steps.push(r);
    }

    async function runStep(st: Step<object>, n: number): Promise<StepResult> {
      deps.onStepStart?.(s.id, n);
      settle = undefined;
      const stepNotes = notes;
      const begun = deps.clock.now();
      const result = (status: Status, checks: CheckResult[], why?: string): StepResult => {
        const r: StepResult = { n, text: st.text, driver: st.driver, why: st.why, status, ms: deps.clock.now() - begun, checks, notes: stepNotes };
        if (settle !== undefined) r.settle = settle;
        if (why !== undefined) r.reason = why;
        notes = [];
        return r;
      };
      const failed = (why: string): StepResult => {
        const abort = deps.abortReason?.();
        if (abort != null) skipReason = reason = stopPrefix + abort;
        else skipReason = `because step ${n} failed`;
        return result("FAIL", st.checks.map((c) => skippedCheck(c, "the step did not finish")), why);
      };

      if (!(drivers as readonly string[]).includes(st.driver)) return failed(`unknown driver ${st.driver}`);
      const mark = deps.events?.mark();
      try {
        await st.run(t, ctx);
      } catch (e) {
        if (cutReached) return result("SKIP", []);
        return failed(deps.abortReason?.() ?? message(e));
      }
      const interrupted = deps.abortReason?.();
      if (interrupted != null) return failed(interrupted);
      if (cutReached) return result("SKIP", []);

      const checks: CheckResult[] = [];
      for (const c of st.checks) {
        if (c.kind === "unchanged") {
          const seen = deps.events !== undefined && mark !== undefined && (await deps.events.waitFor(c.handledBy, { after: mark, capMs: handledCapMs }));
          if (!seen) {
            const actual = `koko's handling of the input was not seen (handledBy ${c.handledBy})`;
            checks.push(
              fromVerdict(
                c.name,
                c.expect,
                { status: "CHECK", expected: `koko logs a line matching ${c.handledBy}`, actual, seenBy: deps.events === undefined ? "no events log is wired" : "koko's events log" },
                c.asBuilt,
              ),
            );
            if (c.gate) skipReason ??= `because gate ${c.name} did not pass`;
            continue;
          }
        }
        const r = await judged(c.name, c.expect, () => c.judge(t, ctx), c.asBuilt);
        checks.push(r);
        if (c.gate && !passed(r)) skipReason ??= `because gate ${c.name} did not pass`;
      }
      for (const nv of s.never as Never<object>[]) {
        const judge = nv.judge;
        if (judge !== undefined) checks.push(await judged(`never.${nv.name}`, nv.text, () => judge(t, ctx)));
      }
      for (const extra of (await deps.afterEachStep?.(t, s)) ?? []) checks.push(fromVerdict(extra.name, extra.verdict.expected, extra.verdict));
      return result(worst(checks.map((c) => c.status)), checks);
    }

    const ran = steps.filter((st) => st.status !== "SKIP");
    const result: ScenarioResult = {
      ...base,
      status: ran.length === 0 ? "SKIP" : worst(ran.map((st) => st.status)),
      ms: deps.clock.now() - startedAt,
      start,
      reason,
      steps,
    };
    fillMissing(s, result);
    results.push(result);
  }
  return results;
}

/** A declared check with no result is FAIL "no result recorded" (D1 §6). */
function fillMissing(s: Scenario, r: ScenarioResult): void {
  for (const [i, st] of s.steps.entries()) {
    const step = r.steps[i];
    if (step === undefined) continue;
    for (const c of st.checks) {
      if (step.checks.some((x) => x.name === c.name)) continue;
      step.checks.push({ name: c.name, expect: c.expect, status: "FAIL", expected: c.expect, actual: "no result recorded", seenBy: "the runner", facts: [] });
      step.status = "FAIL";
      r.status = "FAIL";
    }
  }
}
