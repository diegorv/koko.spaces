// Test-only: a session on a FakeMac, with the real proc, guard, koko life, runner and restore.
import type { Clock } from "../core/clock";
import { runScenarios } from "../dsl/runner";
import { fresh, nothing, pass, scenario, type Scenario, type Step } from "../dsl/scenario";
import { harnessPid, type FakeMac } from "./fake-mac";
import type { RehomeRecord } from "./rehome";
import { makeKokoLife } from "./koko-life";
import { createOwnerWatch } from "./owner";
import { defaultChecks, type SessionProbe } from "./preflight";
import { createSession, type BaselineSource, type Boundary, type GuardState, type RunnerHooks, type SessionDeps } from "./session";
import type { ScenarioResult } from "../report/model";
import { SEED_TEMPLATES } from "../../scenarios/fixtures";

export const calmProbe: SessionProbe = {
  read: async () => ({ locked: false, displayAsleep: false, hidIdleS: 600, wm: { EnableTilingByEdgeDrag: 0, EnableTopTilingByEdgeDrag: 0, EnableTilingOptionAccelerator: 0, EnableStandardClickToShowDesktop: 0 } }),
};

/** A clock for the owner watch whose waits never end, so its background poll reads once and then stays quiet. */
export const stillClock = (clock: Clock): Clock => ({ now: () => clock.now(), sleep: () => new Promise<void>(() => {}) });

export function testScenario(o: { id?: string; start?: "fresh" | "nothing"; steps?: Pick<Step<object>, "run">[] } = {}): Scenario {
  const id = o.id ?? "test-01";
  const steps = o.steps ?? [{ run: async () => {} }];
  return scenario({
    id,
    title: "a test scenario",
    story: "the session needs a scenario to run",
    catches: "nothing",
    tags: ["test"],
    start: o.start === "nothing" ? nothing() : fresh(),
    mayMove: [],
    context: () => ({}),
    steps: steps.map((s, i) => ({
      text: `step ${i + 1}`,
      driver: "none" as const,
      why: "a test",
      run: s.run,
      checks: [{ name: `${id.replace("-", "")}.c${i + 1} ok`, expect: "ok", judge: async () => pass({ expected: "", actual: "", seenBy: "the test" }) }],
    })),
    never: [{ name: "nothing", text: "nothing" }],
    leaves: "nothing",
  });
}

export function sessionOn(
  mac: FakeMac,
  o: {
    selected?: Scenario[];
    runScenarios?: (h: RunnerHooks) => Promise<ScenarioResult[]>;
    baselines?: BaselineSource[];
    boundary?: (b: Boundary) => Promise<void>;
    releaseInput?: () => Promise<void>;
    recordDesk?: () => Promise<RehomeRecord>;
    closeWindow?: SessionDeps["closeWindow"];
    quitApp?: SessionDeps["quitApp"];
  } = {},
) {
  const guard: GuardState = { backupHeld: false, pendingDir: mac.paths.pending, arrangementArgs: null };
  const proc = mac.proc(() => guard);
  const koko = makeKokoLife({ proc, paths: mac.paths, clock: mac.clock });
  const owner = createOwnerWatch({ session: calmProbe, clock: stillClock(mac.clock), startMs: mac.clock.now() });
  const selected = o.selected ?? [testScenario()];
  const session = createSession({
    paths: mac.paths,
    proc,
    guard,
    clock: mac.clock,
    runId: "run-1",
    git: { sha: "abc1234", dirty: false },
    harnessPid,
    selected,
    checks: defaultChecks({ paths: mac.paths, proc, session: calmProbe }),
    koko,
    owner,
    baselines: o.baselines,
    seedTemplates: SEED_TEMPLATES,
    releaseInput: o.releaseInput,
    recordDesk: o.recordDesk,
    closeWindow: o.closeWindow,
    quitApp: o.quitApp,
    boundary: o.boundary,
    runScenarios:
      o.runScenarios ??
      ((h) => runScenarios(selected, { clock: mac.clock, ports: h.ports, spawns: () => proc.spawned, runDir: mac.home, freshStart: h.freshStart, shouldStop: h.shouldStop, afterEachStep: h.afterEachStep })),
  });
  return { guard, proc, koko, owner, session };
}

/**
 * A session that dies at `at`: the hook never returns, and the harness's pid and its `caffeinate -w` child
 * are gone, as after a SIGKILL. `alive` keeps the harness pid, as while the run still holds the desk.
 */
export async function crashAt(mac: FakeMac, at: Boundary, o: { alive?: boolean } = {}): Promise<void> {
  let reached!: () => void;
  const hit = new Promise<void>((r) => (reached = r));
  const s = sessionOn(mac, {
    boundary: async (b) => {
      if (b !== at) return;
      reached();
      await new Promise<void>(() => {});
    },
  });
  void s.session.run();
  await hit;
  if (o.alive) return;
  mac.processes.delete(harnessPid);
  for (const c of mac.caffeinates) mac.processes.delete(c.pid);
}
