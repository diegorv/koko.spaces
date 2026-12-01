import { describe, expect, test } from "bun:test";
import { FakeClock } from "../core/clock";
import { renderMarkdown } from "../report/markdown";
import { makeReport, type ScenarioResult } from "../report/model";
import { runScenarios, type EventsPort, type RunnerDeps } from "./runner";
import { after, fail, fresh, info, nothing, pass, scenario, unsure, type Check, type ScenarioDef, type Step, type Verdict } from "./scenario";

type Ctx = { log: string[] };

const ok = (actual = "ok"): Verdict => pass({ expected: "ok", actual, seenBy: "the test" });
const bad = (actual = "bad"): Verdict => fail({ expected: "ok", actual, seenBy: "the test" });

const check = (name: string, judge: () => Promise<Verdict> | Verdict, extra: Partial<Check<Ctx>> = {}): Check<Ctx> =>
  ({ name, expect: `expect ${name}`, judge: async () => judge(), ...extra }) as Check<Ctx>;

const step = (text: string, checks: Check<Ctx>[] = [], run: Step<Ctx>["run"] = async (_t, ctx) => void ctx.log.push(text)): Step<Ctx> => ({
  text,
  driver: "cli",
  why: `why ${text}`,
  run,
  checks,
});

function def(over: Partial<ScenarioDef<Ctx>> & Pick<ScenarioDef<Ctx>, "id">): ScenarioDef<Ctx> {
  return {
    title: `title ${over.id}`,
    story: "story",
    catches: "catches",
    tags: [],
    start: nothing(),
    mayMove: [],
    context: () => ({ log: [] }),
    steps: [step("one", [check("x.c1 one", () => ok())])],
    never: [{ name: "n", text: "never anything" }],
    leaves: "leaves",
    ...over,
  };
}

function deps(over: Partial<RunnerDeps> = {}): RunnerDeps {
  return { clock: new FakeClock(0), ports: {}, spawns: () => 0, runDir: "/tmp/run", ...over };
}

const run = (defs: ScenarioDef<Ctx>[], d: Partial<RunnerDeps> = {}) => runScenarios(defs.map((x) => scenario(x)), deps(d));

const statuses = (r: ScenarioResult) => r.steps.map((s) => [s.status, s.checks.map((c) => [c.name, c.status, c.reason ?? c.actual])]);

describe("runner", () => {
  test("steps run in order and each check's verdict is recorded with its expected, actual and seen by", async () => {
    const seen: string[] = [];
    let now = 0;
    const clock = { now: () => now, sleep: async () => {} };
    const [r] = await run(
      [
        def({
          id: "x-01",
          context: () => ({ log: seen }),
          steps: [
            step("one", [check("x01.c1 a", () => pass({ expected: "e1", actual: "a1", seenBy: "s1", tolerance: "±2 pt", facts: ["f"] }))], async (t, ctx) => {
              ctx.log.push("one");
              t.note("a note");
              t.settled({ kind: "revision", ms: 120, capped: false });
              now += 50;
            }),
            step("two", [check("x01.c2 b", () => ok(`after ${seen.join(",")}`), { asBuilt: "docs/spec/x.md" })]),
          ],
        }),
      ],
      { clock },
    );
    expect(seen).toEqual(["one", "two"]);
    expect(r?.status).toBe("PASS");
    expect(r?.start).toEqual({ kind: "nothing", why: "nothing to build" });
    expect(r?.never).toEqual(["never anything"]);
    const [s1, s2] = r?.steps ?? [];
    expect(s1).toEqual({
      n: 1,
      text: "one",
      driver: "cli",
      why: "why one",
      status: "PASS",
      ms: 50,
      settle: { kind: "revision", ms: 120, capped: false },
      checks: [{ name: "x01.c1 a", expect: "expect x01.c1 a", status: "PASS", expected: "e1", actual: "a1", seenBy: "s1", tolerance: "±2 pt", facts: ["f"] }],
      notes: ["a note"],
    });
    expect(s2?.checks[0]).toMatchObject({ name: "x01.c2 b", actual: "after one,two", asBuilt: "docs/spec/x.md", facts: [] });
  });

  test("a step that throws fails, and its checks and the remaining steps skip with the reason", async () => {
    const [r] = await run([
      def({
        id: "x-01",
        steps: [
          step("one", [check("x01.c1 a", () => ok())], async () => {
            throw new Error("kh exited 3");
          }),
          step("two", [check("x01.c2 b", () => ok())]),
        ],
      }),
    ]);
    expect(r?.status).toBe("FAIL");
    expect(r?.steps.map((s) => [s.status, s.reason])).toEqual([
      ["FAIL", "kh exited 3"],
      ["SKIP", "because step 1 failed"],
    ]);
    expect(statuses(r!)).toEqual([
      ["FAIL", [["x01.c1 a", "SKIP", "the step did not finish"]]],
      ["SKIP", [["x01.c2 b", "SKIP", "because step 1 failed"]]],
    ]);
  });

  test("a gate check that does not pass skips the remaining steps", async () => {
    const ran: string[] = [];
    const [r] = await run([
      def({
        id: "x-01",
        context: () => ({ log: ran }),
        steps: [
          step("one", [check("x01.c1 gate", () => unsure({ expected: "e", actual: "?", seenBy: "s" }), { gate: true }), check("x01.c2 more", () => ok())]),
          step("two", [check("x01.c3 b", () => ok())]),
        ],
      }),
    ]);
    expect(ran).toEqual(["one"]);
    expect(r?.status).toBe("CHECK");
    expect(statuses(r!)).toEqual([
      ["CHECK", [["x01.c1 gate", "CHECK", "?"], ["x01.c2 more", "PASS", "ok"]]],
      ["SKIP", [["x01.c3 b", "SKIP", "because gate x01.c1 gate did not pass"]]],
    ]);
  });

  test("a non-gate check that fails does not stop the scenario", async () => {
    const [r] = await run([def({ id: "x-01", steps: [step("one", [check("x01.c1 a", () => bad())]), step("two", [check("x01.c2 b", () => ok())])] })]);
    expect(r?.steps.map((s) => s.status)).toEqual(["FAIL", "PASS"]);
    expect(r?.status).toBe("FAIL");
  });

  test("an unchanged check whose handledBy line is not seen is CHECK and its judge does not run", async () => {
    let judged = 0;
    const unchanged = check(
      "x01.c1 nothing-moved",
      () => {
        judged++;
        return ok();
      },
      { kind: "unchanged", handledBy: /hotkey 1 on AW/ },
    );
    const waits: { pattern: RegExp; after: number; capMs: number }[] = [];
    const events: EventsPort = {
      mark: () => 7,
      waitFor: async (pattern, o) => {
        waits.push({ pattern, ...o });
        return false;
      },
    };
    const [withEvents] = await run([def({ id: "x-01", steps: [step("one", [unchanged])] })], { events });
    const [noEvents] = await run([def({ id: "x-01", steps: [step("one", [unchanged])] })]);
    expect(judged).toBe(0);
    expect(waits).toEqual([{ pattern: /hotkey 1 on AW/, after: 7, capMs: 3_000 }]);
    for (const r of [withEvents, noEvents]) {
      expect(r?.status).toBe("CHECK");
      expect(r?.steps[0]?.checks[0]).toMatchObject({ status: "CHECK", actual: "koko's handling of the input was not seen (handledBy /hotkey 1 on AW/)" });
    }
  });

  test("an unchanged check whose handledBy line is seen runs its judge", async () => {
    let marks = 0;
    const events: EventsPort = { mark: () => ++marks, waitFor: async () => true };
    const [r] = await run(
      [def({ id: "x-01", steps: [step("one", [check("x01.c1 nothing-moved", () => ok("frames held"), { kind: "unchanged", handledBy: /switch/ })])] })],
      { events },
    );
    expect(marks).toBe(1);
    expect(r?.steps[0]?.checks[0]).toMatchObject({ status: "PASS", actual: "frames held" });
  });

  test("a judge that throws is FAIL with the error as actual", async () => {
    const [r] = await run([
      def({
        id: "x-01",
        steps: [
          step("one", [
            check("x01.c1 a", () => {
              throw new Error("no window 41234");
            }),
          ]),
        ],
      }),
    ]);
    expect(r?.steps[0]?.checks[0]).toMatchObject({ status: "FAIL", expect: "expect x01.c1 a", actual: "judge threw: no window 41234" });
    expect(r?.status).toBe("FAIL");
  });

  test("never rules with a judge are checked after every step", async () => {
    let calls = 0;
    const [r] = await run([
      def({
        id: "x-01",
        steps: [step("one", [check("x01.c1 a", () => ok())]), step("two", [check("x01.c2 b", () => ok())])],
        never: [
          { name: "herdr-keys", text: "no key reaches Herdr", judge: async () => (++calls === 2 ? bad("a key reached Herdr") : ok()) },
          { name: "plain", text: "nothing judged" },
        ],
      }),
    ]);
    expect(calls).toBe(2);
    expect(r?.never).toEqual(["no key reaches Herdr", "nothing judged"]);
    expect(statuses(r!)).toEqual([
      ["PASS", [["x01.c1 a", "PASS", "ok"], ["never.herdr-keys", "PASS", "ok"]]],
      ["FAIL", [["x01.c2 b", "PASS", "ok"], ["never.herdr-keys", "FAIL", "a key reached Herdr"]]],
    ]);
    expect(r?.steps[1]?.checks[1]?.expect).toBe("no key reaches Herdr");
  });

  test("afterEachStep adds its checks to every step that finished", async () => {
    const [r] = await run([def({ id: "x-01" })], { afterEachStep: async () => [{ name: "desk.no-parked-visible", verdict: ok("none") }] });
    expect(r?.steps[0]?.checks.map((c) => c.name)).toEqual(["x.c1 one", "desk.no-parked-visible"]);
  });

  test("afterEachStep gets the running scenario, and a skipped or cut step never reaches it", async () => {
    const seen: string[] = [];
    await run(
      [
        def({ id: "x-01", steps: [step("one", [check("x01.c1 a", () => ok())]), step("two", [check("x01.c2 b", () => bad(), { gate: true })]), step("three")] }),
        def({ id: "x-02", steps: [step("one", [check("x02.c1 a", () => ok())]), step("two", [], async (t) => t.cut("quick"))] }),
      ],
      { cuts: new Set(["x-02"]), afterEachStep: async (_t, s) => (seen.push(s.id), []) },
    );
    expect(seen).toEqual(["x-01", "x-01", "x-02"]);
  });

  test("a carried start is used only when the predecessor passed and holds passes, otherwise build runs and the start says why", async () => {
    const built: string[] = [];
    const chained = (id: string, holds: () => Verdict) =>
      def({
        id,
        start: after<Ctx>("a-01", {
          holds: async () => holds(),
          build: async () => void built.push(id),
        }),
      });
    const failing = def({ id: "a-01", steps: [step("one", [check("a01.c1 a", () => bad())])] });
    const passing = def({ id: "a-01" });

    const carried = await run([passing, chained("a-02", () => ok())]);
    expect(carried[1]?.start).toEqual({ kind: "carried", why: "carried from a-01, verified" });
    expect(built).toEqual([]);

    let holdsCalls = 0;
    const didNotHold = await run([passing, chained("a-02", () => (++holdsCalls === 1 ? bad("Chrome on the MacBook") : ok()))]);
    expect(didNotHold[1]?.start).toEqual({ kind: "rebuilt", why: "rebuilt, because a-01 did not hold: Chrome on the MacBook" });

    const afterFail = await run([failing, chained("a-02", () => ok())]);
    expect(afterFail[1]?.start).toEqual({ kind: "rebuilt", why: "rebuilt, because a-01 failed" });

    const filtered = await run([chained("a-02", () => ok())]);
    expect(filtered[0]?.start).toEqual({ kind: "rebuilt", why: "rebuilt, because a-01 was filtered out" });
    expect(filtered[0]?.status).toBe("PASS");
    expect(built).toEqual(["a-02", "a-02", "a-02"]);
  });

  test("a start whose build fails fails the scenario and skips its steps", async () => {
    const throwing = def({
      id: "a-02",
      start: after<Ctx>("a-01", {
        holds: async () => ok(),
        build: async () => {
          throw new Error("koko zone exited 4");
        },
      }),
    });
    const notHolding = def({ id: "a-03", start: after<Ctx>("a-01", { holds: async () => bad("zone 2 empty"), build: async () => {} }) });
    const [r1, r2] = await run([throwing, notHolding]);
    expect([r1?.status, r1?.reason]).toEqual(["FAIL", "the start was not built: koko zone exited 4"]);
    expect(statuses(r1!)).toEqual([["SKIP", [["x.c1 one", "SKIP", "the start was not built"]]]]);
    expect([r2?.status, r2?.reason]).toEqual(["FAIL", "the start did not hold after it was built: zone 2 empty"]);
    expect(r2?.steps[0]?.status).toBe("SKIP");
  });

  test("onScenarioStart is called once for each scenario the runner reaches, in order, and onStepStart before each step that runs", async () => {
    const seen: string[] = [];
    const two = def({ id: "x-02", steps: [step("a"), step("b", [check("x.c2 b", () => ok())])] });
    const unmet = def({ id: "x-03", needs: { cli: ["seat"] } });
    const results = await run([def({ id: "x-01" }), two, unmet], {
      unmet: (needs) => (needs?.cli === undefined ? null : "no seat"),
      onScenarioStart: (id) => void seen.push(`start ${id}`),
      onStepStart: (id, n) => void seen.push(`step ${id} ${n}`),
    });
    expect(results.map((r) => r.status)).toEqual(["PASS", "PASS", "SKIP"]);
    // The unmet scenario is reached, so its events slice starts there, but it runs no step.
    expect(seen).toEqual(["start x-01", "step x-01 1", "start x-02", "step x-02 1", "step x-02 2", "start x-03"]);
  });

  test("a scenario whose needs are unmet is SKIP with the reason", async () => {
    const asked: unknown[] = [];
    const [r, other] = await run([def({ id: "x-01", needs: { apps: ["whatsapp"] } }), def({ id: "x-02" })], {
      unmet: (needs) => {
        asked.push(needs);
        return needs?.apps?.includes("whatsapp") ? "WhatsApp is not installed" : null;
      },
    });
    expect(asked).toEqual([{ apps: ["whatsapp"] }, undefined]);
    expect([r?.status, r?.reason]).toEqual(["SKIP", "WhatsApp is not installed"]);
    expect(statuses(r!)).toEqual([["SKIP", [["x.c1 one", "SKIP", "WhatsApp is not installed"]]]]);
    expect(other?.status).toBe("PASS");
  });

  test("a skipped scenario that starts after another names that scenario in its start's why", async () => {
    const chained = def({ id: "a-02", needs: { apps: ["whatsapp"] }, start: after<Ctx>("a-01", { holds: async () => ok(), build: async () => {} }) });
    const [r] = await run([chained], { unmet: () => "WhatsApp is not installed" });
    expect(r?.status).toBe("SKIP");
    expect(r?.start).toEqual({ kind: "nothing", why: "not started, after a-01" });
  });

  test("a fresh start with no fresh-start port is SKIP with the reason", async () => {
    const [r] = await run([def({ id: "x-01", start: fresh() })]);
    expect([r?.status, r?.reason]).toEqual(["SKIP", "a fresh start needs the session of Issue 02"]);
    let restarted = 0;
    const [wired] = await run([def({ id: "x-01", start: fresh() })], { freshStart: async () => void restarted++ });
    expect(restarted).toBe(1);
    expect([wired?.status, wired?.start.kind]).toEqual(["PASS", "fresh"]);
  });

  test("a stop request skips the remaining scenarios and the run is ABORTED", async () => {
    let asks = 0;
    const results = await run(
      [def({ id: "x-01" }), def({ id: "x-02", steps: [step("one", [check("x02.c1 a", () => ok())]), step("two", [check("x02.c2 b", () => ok())])] }), def({ id: "x-03" })],
      { shouldStop: () => (++asks >= 4 ? "owner input" : null) },
    );
    // Asked before x-01, before its step 1, before x-02, and before x-02's step 1, where the stop comes.
    expect(results.map((r) => [r.id, r.status, r.reason])).toEqual([
      ["x-01", "PASS", null],
      ["x-02", "SKIP", "run stopped: owner input"],
      ["x-03", "SKIP", "run stopped: owner input"],
    ]);
    expect(results[1]?.steps.map((s) => [s.status, s.reason])).toEqual([
      ["SKIP", "run stopped: owner input"],
      ["SKIP", "run stopped: owner input"],
    ]);
    const { abortReasonOf } = await import("./runner");
    expect(abortReasonOf(results)).toBe("owner input");
    expect(abortReasonOf(results.slice(0, 1))).toBeNull();
  });

  test("INFO checks never change a status", async () => {
    const note = () => info({ expected: "", actual: "rev 31", seenBy: "koko state" });
    const [r] = await run([
      def({ id: "x-01", steps: [step("one", [check("x01.c1 a", note)]), step("two", [check("x01.c2 b", () => ok()), check("x01.c3 c", note, { gate: true })])] }),
    ]);
    expect(r?.steps.map((s) => s.status)).toEqual(["PASS", "PASS"]);
    expect(r?.status).toBe("PASS");
  });

  test("t.cut('quick') ends a scenario run as a quick cut and does nothing in a full run", async () => {
    const cutScenario = (log: string[]) =>
      def({
        id: "x-01",
        context: () => ({ log }),
        steps: [
          step("one", [check("x01.c1 a", () => unsure({ expected: "e", actual: "?", seenBy: "s" }))]),
          step("two", [check("x01.c2 b", () => bad())], async (t, ctx) => {
            t.cut("quick");
            ctx.log.push("two");
          }),
          step("three", [check("x01.c3 c", () => ok())]),
        ],
      });

    const quickLog: string[] = [];
    const [quick] = await run([cutScenario(quickLog)], { cuts: new Set(["x-01"]) });
    expect(quickLog).toEqual(["one"]);
    expect(quick?.status).toBe("CHECK");
    expect(quick?.cut).toBe("quick");
    expect(statuses(quick!)).toEqual([["CHECK", [["x01.c1 a", "CHECK", "?"]]]]);
    const md = renderMarkdown(makeReport({ runId: "r", startedAt: 0, finishedAt: 1, git: { sha: "abc1234", dirty: false }, filters: [], scenarios: [quick!], abortReason: null }));
    expect(md).toContain("1. one (cli: why one), CHECK");
    expect(md).toContain("Ends here in profile quick.");
    expect(md).not.toContain("2. two");

    const fullLog: string[] = [];
    const [whole] = await run([cutScenario(fullLog)], { cuts: new Set(["x-02"]) });
    expect(fullLog).toEqual(["one", "two", "three"]);
    expect(whole?.status).toBe("FAIL");
    expect(whole?.cut).toBeUndefined();
    expect(whole?.steps.map((s) => s.status)).toEqual(["CHECK", "FAIL", "PASS"]);
    const [noCuts] = await run([cutScenario([])]);
    expect(noCuts?.steps).toHaveLength(3);
  });

  test("a scenario cut in this run lists only the steps before its cut, even when a step before the cut fails", async () => {
    const steps = [
      step("one", [check("x01.c1 a", () => ok())], async () => {
        throw new Error("boom");
      }),
      step("two", [check("x01.c2 b", () => ok())]),
      step("three", [check("x01.c3 c", () => ok())], async (t) => t.cut("quick")),
      step("four", [check("x01.c4 d", () => ok())]),
    ];
    const cuts = new Set(["x-01"]);
    const [failed] = await run([def({ id: "x-01", steps })], { cuts });
    expect(failed?.status).toBe("FAIL");
    expect(failed?.cut).toBe("quick");
    expect(failed?.steps.map((s) => [s.n, s.status])).toEqual([
      [1, "FAIL"],
      [2, "SKIP"],
    ]);
    const md = renderMarkdown(makeReport({ runId: "r", startedAt: 0, finishedAt: 1, git: { sha: "abc1234", dirty: false }, filters: [], scenarios: [failed!], abortReason: null }));
    expect(md).toContain("Ends here in profile quick.");
    expect(md).not.toContain("3. three");

    const [unmet] = await run([def({ id: "x-01", steps })], { cuts, unmet: () => "no koko" });
    expect([unmet?.status, unmet?.cut, unmet?.steps.length]).toEqual(["SKIP", "quick", 2]);
  });

  test("an unknown driver fails the step at run time", async () => {
    const [r] = await run([def({ id: "x-01", steps: [{ ...step("one", [check("x01.c1 a", () => ok())]), driver: "keyboard" as never }] })]);
    expect([r?.steps[0]?.status, r?.steps[0]?.reason]).toEqual(["FAIL", "unknown driver keyboard"]);
  });
});
