import { fail, info, nothing, pass, scenario } from "../../src/dsl/scenario";

type Ctx = { spawnsAtStart?: number; spawnsBefore?: number; first?: number; second?: number };

const spawnsSeenBy = "the harness's spawn counter (t.spawns())";

export default scenario<Ctx>({
  id: "harness-00",
  title: "The harness writes its report and touches nothing",
  story: "Before any scenario drives the desk, the owner needs to see that a run says what each step was for and what it saw.",
  catches: "A report that drops a step, a checkpoint or its reason, or a harness that spawns a process when the scenario asked for none.",
  tags: ["harness"],
  start: nothing(),
  mayMove: [],
  deskOff: "harness-00 is report-only and spawns no process",
  context: () => ({}),
  steps: [
    {
      text: "Read the harness clock twice",
      driver: "none",
      why: "the owner wants each step's reason in the report before trusting any scenario",
      async run(t, ctx) {
        ctx.spawnsBefore = t.spawns();
        ctx.spawnsAtStart ??= ctx.spawnsBefore;
        ctx.first = t.clock.now();
        ctx.second = t.clock.now();
      },
      checks: [
        {
          name: "harness00.c1 clock-moves-forward",
          expect: "the second reading is not earlier than the first",
          async judge(_t, ctx) {
            const v = { expected: "second ≥ first", actual: `first ${ctx.first}, second ${ctx.second}`, seenBy: "the harness clock (t.clock.now())" };
            return (ctx.second ?? 0) >= (ctx.first ?? Infinity) ? pass(v) : fail(v);
          },
        },
        {
          name: "harness00.c2 nothing-spawned",
          expect: "the step spawned no process",
          async judge(t, ctx) {
            const after = t.spawns();
            const v = { expected: `${ctx.spawnsBefore} spawned, as before the step`, actual: `${after} spawned`, seenBy: spawnsSeenBy };
            return after === ctx.spawnsBefore ? pass(v) : fail(v);
          },
        },
        {
          name: "harness00.c3 run-folder",
          expect: "where this run's report and logs are",
          async judge(t) {
            return info({ expected: "", actual: t.runDir, seenBy: "the runner" });
          },
        },
      ],
    },
  ],
  never: [
    {
      name: "no-process",
      text: "no process is spawned and no key, click or drag is posted",
      async judge(t, ctx) {
        const now = t.spawns();
        const v = { expected: `${ctx.spawnsAtStart} spawned, as when the scenario started`, actual: `${now} spawned`, seenBy: spawnsSeenBy };
        return now === ctx.spawnsAtStart ? pass(v) : fail(v);
      },
    },
  ],
  leaves: "the desk as it was; nothing was touched",
});
