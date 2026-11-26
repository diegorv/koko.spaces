// `bun run e2e:probe` (Issue 07): one supervised, hands-off session on the owner's Mac that answers the probe
// table. It runs inside the same safety as `bun run e2e` (preflight, lock, backup, fresh koko, replay), so a
// probe sees only the fresh koko, and every probe's answer lands in the report and merges into `e2e/probed.md`
// and `src/drivers/app-catalog.probed.ts`. Never run it from a relay build; its self-tests use fakes only.
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { fresh, scenario, type Scenario } from "../dsl/scenario";
import { KhRefused } from "../drivers/kh";
import { KokoAbort, KokoDown } from "../drivers/koko";
import type { ScenarioResult, StepResult } from "../report/model";
import { Aborted } from "../safety/owner";
import { liveRun, type MainDeps } from "../run";
import { errorText, noAnswer, probes as table, type Answer, type Probe, type ProbeContext } from "./probes";
import { renderCatalog, renderProbedMd } from "./render";

export type ProbeResult = { probe: Probe; answer: Answer; ms: number };

export type ProbeDeps = MainDeps & {
  probes?: Probe[];
  /** Where `probed.md` is written; `e2e/probed.md` by default. */
  probedMd?: string;
  /** Where `app-catalog.probed.ts` is written; `e2e/src/drivers/app-catalog.probed.ts` by default. */
  catalogFile?: string;
};

export type ProbeHooks = {
  /** Owner input, a STOP file or a signal: a reason to stop before the next probe. */
  shouldStop(): string | null;
  abort(reason: string): void;
  /** The owner watch's place, so an owner-input reason names the probe that was running. */
  setPlace(place: string | null): void;
};

const e2eRoot = resolve(import.meta.dir, "../..");
const gateMessage = "koko e2e:probe: the probe run drives this Mac's desk. Set E2E_LIVE=1 to run it; a relay build never does.";
const runFatal = new Set(["owner_input", "hotkeys_not_armed", "screen_locked"]);

/** The reason a probe's error stops the whole run, or null when only that probe has no answer. */
function runStopper(e: unknown, kokoDowns: number): string | null {
  if (e instanceof Aborted || e instanceof KokoAbort) return e.message;
  if (e instanceof KhRefused && runFatal.has(e.code)) return e.message;
  if (e instanceof KokoDown && kokoDowns >= 2) return `koko stopped answering twice: ${e.message}`;
  return null;
}

/**
 * Runs the probes in table order, `last` ones after the others, with each `atBoundary` called before the
 * first probe, after each one and at the end. A probe that throws records "no answer: <reason>" and the next
 * one runs; owner input, unarmed hotkeys, a locked screen and a lost koko stop the run.
 */
export async function runProbes(list: Probe[], ctx: ProbeContext, hooks: ProbeHooks): Promise<{ results: ProbeResult[]; stopped: string | null }> {
  const answers = ctx.answers as Map<string, Answer>;
  const byId = new Map<string, ProbeResult>();
  const samplers = list.filter((p) => p.atBoundary !== undefined);
  const boundary = async (name: string): Promise<void> => {
    for (const s of samplers) await s.atBoundary?.(ctx, name).catch(() => undefined);
  };
  let stopped: string | null = null;
  let kokoDowns = 0;

  await boundary("start");
  for (const probe of [...list.filter((p) => p.last !== true), ...list.filter((p) => p.last === true)]) {
    stopped ??= hooks.shouldStop();
    if (stopped !== null) {
      byId.set(probe.id, { probe, ms: 0, answer: noAnswer(`no answer: the run stopped before this probe (${stopped})`) });
      continue;
    }
    hooks.setPlace(`probe ${probe.id}`);
    const started = ctx.clock.now();
    let answer: Answer;
    try {
      answer = await probe.run(ctx);
    } catch (e) {
      if (e instanceof KokoDown) kokoDowns++;
      const stop = runStopper(e, kokoDowns);
      answer = noAnswer(`no answer: ${errorText(e)}`);
      if (stop !== null) {
        stopped = stop;
        hooks.abort(stop);
        answer = noAnswer(`no answer: ${stop}`);
      }
    }
    answers.set(probe.id, answer);
    byId.set(probe.id, { probe, answer, ms: ctx.clock.now() - started });
    if (probe.last !== true) await boundary(`after ${probe.id}`);
  }
  await boundary("end");
  hooks.setPlace(null);
  return { results: list.map((p) => byId.get(p.id) as ProbeResult), stopped };
}

/** The session backs up and starts koko fresh for this one entry; the probes run in its place. */
const probeScenario: Scenario = scenario({
  id: "probe-run",
  title: "The probe run answers what the designs could not check",
  story: "Issue 07: the facts scenario Issues 08 and later read, observed once on the owner's Mac",
  catches: "a scenario written against a guess",
  tags: ["probe"],
  start: fresh(),
  mayMove: [],
  context: () => ({}),
  steps: [],
  never: [{ name: "owner-app-quit", text: "no owner app is quit" }],
  leaves: "the desk as the replay puts it back",
});

function resultOf(results: ProbeResult[], stopped: string | null, ms: number): ScenarioResult {
  const steps: StepResult[] = results.map((r, i) => ({
    n: i + 1,
    text: `${r.probe.id}: ${r.probe.question}`,
    driver: "none",
    why: r.probe.records,
    status: r.answer.answered ? "INFO" : "CHECK",
    ms: r.ms,
    checks: [],
    notes: [r.answer.summary],
  }));
  return {
    id: probeScenario.id,
    title: probeScenario.title,
    story: probeScenario.story,
    catches: probeScenario.catches,
    tags: probeScenario.tags,
    status: steps.some((s) => s.status === "CHECK") ? "CHECK" : "INFO",
    ms,
    start: { kind: "fresh", why: "koko restarted on an empty state" },
    reason: stopped === null ? null : `run stopped: ${stopped}`,
    never: probeScenario.never.map((n) => n.text),
    steps,
    leaves: probeScenario.leaves,
    events: null,
  };
}

export async function probeMain(env: Record<string, string | undefined>, deps: ProbeDeps = {}): Promise<number> {
  const err = deps.err ?? ((l: string) => console.error(l));
  // The gate comes before anything is built or spawned, as in `bun run e2e`.
  if (env.E2E_LIVE !== "1") {
    err(gateMessage);
    return 2;
  }
  const list = deps.probes ?? table;
  let results: ProbeResult[] = [];
  const ownerMoves: string[] = [];
  let runId = "";
  return liveRun({
    deps,
    selected: [probeScenario],
    filters: ["e2e:probe"],
    probeMode: true,
    async body(c) {
      runId = c.runId;
      const started = c.clock.now();
      const startApps = c.drivers.registry.startSnapshot;
      const ctx: ProbeContext = {
        kh: c.drivers.kh,
        apps: c.drivers.apps,
        desktop: c.drivers.desktop,
        koko: c.koko,
        events: c.events,
        registry: c.drivers.registry,
        clock: c.clock,
        proc: c.proc,
        startApps,
        ownerMoves,
        answers: new Map(),
        shared: new Map(),
        barTopInset: c.hooks.ports.safety?.seed()?.barTopInset ?? null,
      };
      const run = await runProbes(list, ctx, {
        shouldStop: () => c.hooks.shouldStop() ?? c.koko.aborted(),
        abort: (reason) => c.owner.abort(reason),
        setPlace: (place) => c.owner.setPlace(place),
      });
      results = run.results;
      return [resultOf(results, run.stopped, c.clock.now() - started)];
    },
    finish(model) {
      model.probeFacts = [...results.map((r) => `${r.probe.id}: ${r.answer.summary}`), ...ownerMoves.map((m) => `owner window: ${m}`)];
      // The body never ran (an abort, or a backup or fresh start that threw): there is no run to merge.
      if (runId === "") return;
      const date = model.header.startedAt.slice(0, 10);
      const md = deps.probedMd ?? join(e2eRoot, "probed.md");
      const catalogFile = deps.catalogFile ?? join(e2eRoot, "src", "drivers", "app-catalog.probed.ts");
      const committed = (file: string): string => (existsSync(file) ? readFileSync(file, "utf8") : "");
      writeFileSync(md, renderProbedMd(results, { runId, date, ownerMoves, committed: committed(md) }));
      writeFileSync(catalogFile, renderCatalog(results, { runId, committed: committed(catalogFile) }));
    },
  });
}

if (import.meta.main) process.exit(await probeMain(process.env));
