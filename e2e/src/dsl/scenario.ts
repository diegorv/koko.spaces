// The scenario shape the owner reads (spec §Scenario DSL and report; D1 §5). A scenario is data: its
// steps and checks are declared in arrays, so the lint and `--list` work without running anything.
// A scenario module calls `scenario(...)` at the top level, exports it as `default`, and does nothing else.
import type { Cut } from "../catalogue";
import type { Clock } from "../core/clock";

export type Verdict = {
  status: "PASS" | "FAIL" | "CHECK" | "INFO";
  expected: string;
  actual: string;
  seenBy: string;
  tolerance?: string;
  facts?: string[];
  shot?: string;
};
type VerdictFields = Omit<Verdict, "status">;

export const pass = (v: VerdictFields): Verdict => ({ status: "PASS", ...v });
export const fail = (v: VerdictFields): Verdict => ({ status: "FAIL", ...v });
/** Could not be judged: a CHECK, with the reason in `actual`. */
export const unsure = (v: VerdictFields): Verdict => ({ status: "CHECK", ...v });
export const info = (v: VerdictFields): Verdict => ({ status: "INFO", ...v });

/**
 * The drivers a step can use. Each later Issue adds its own by module augmentation in its own file:
 * `declare module "../dsl/scenario" { interface Ports { koko: Koko } }`.
 */
export interface Ports {}

export type T = {
  clock: Clock;
  ports: Ports;
  /** A line for the report, under the current step. */
  note(line: string): void;
  /** How the current step waited for the desk to settle. */
  settled(s: { kind: "revision" | "log" | "frames" | "none"; ms: number; capped: boolean }): void;
  /** Processes the harness has spawned so far. */
  spawns(): number;
  runDir: string;
  /**
   * Where a profile that runs this scenario only in part stops: the first call of the step right after the
   * checkpoint that ends that part. It does nothing in a run that names the scenario in full.
   */
  cut(profile: Cut): void;
};

export const drivers = ["cli", "hotkey", "drag", "click", "panel", "menu", "app", "ax", "none"] as const;
export type Driver = (typeof drivers)[number];

export type Check<C> = {
  /** `<id without the dash>.c<k> <kebab-name>`, for example `day01.c4 chrome-seated-right-half`. */
  name: string;
  /** What the owner expects, in plain words. */
  expect: string;
  judge(t: T, ctx: C): Promise<Verdict>;
  /** When it does not pass, the remaining steps are skipped. */
  gate?: boolean;
  /** A spec reference, `<path>.md` or `<path>.md#<heading>` under `docs/spec/` or `.scratch/` (owner decision 15). */
  asBuilt?: string;
} & (
  | { kind?: "plain" }
  | {
      /** "Nothing changed": judged only after koko logs a line matching `handledBy` (R3 §2.2). */
      kind: "unchanged";
      handledBy: RegExp;
    }
);

export type Step<C> = {
  text: string;
  driver: Driver;
  /** The owner's reason for the step, in the owner's words. */
  why: string;
  run(t: T, ctx: C): Promise<void>;
  checks: Check<C>[];
};

export type Fixture<C> = {
  kind: "nothing" | "fresh" | "after";
  after?: string;
  holds(t: T, ctx: C): Promise<Verdict>;
  build(t: T, ctx: C): Promise<void>;
};

const holdsTrivially = async (): Promise<Verdict> => pass({ expected: "nothing", actual: "nothing", seenBy: "the scenario's start" });

export const nothing = (): Fixture<unknown> => ({ kind: "nothing", holds: holdsTrivially, build: async () => {} });
/** koko restarted on an empty state, through the runner's `freshStart` port. */
export const fresh = (): Fixture<unknown> => ({ kind: "fresh", holds: holdsTrivially, build: async () => {} });
/** Carries the desk `id` left, when it passed and `holds` passes; otherwise `build` makes it by CLI. */
export const after = <C>(id: string, f: { holds(t: T, ctx: C): Promise<Verdict>; build(t: T, ctx: C): Promise<void> }): Fixture<C> => ({
  kind: "after",
  after: id,
  holds: f.holds,
  build: f.build,
});

/** What the scenario must never touch, in plain words; with a `judge`, checked after every step. */
export type Never<C> = { name: string; text: string; judge?(t: T, ctx: C): Promise<Verdict> };

export type ScenarioDef<C extends object> = {
  /** `<family>-<nn>`, for example `day-01`. */
  id: string;
  title: string;
  story: string;
  catches: string;
  tags: string[];
  /** `backup`: the session's backup and seed, for a scenario that starts from nothing and resets koko itself (build-01). */
  needs?: { cli?: string[]; apps?: string[]; backup?: true };
  start: Fixture<C>;
  /** Bundle ids of owner windows the scenario may move. */
  mayMove: string[];
  /** Why the desk checks (oracles/desk.ts) do not run after this scenario's steps; left out, they run. */
  deskOff?: string;
  /** The object the steps share, so a later step can use what an earlier one found. */
  context(): C;
  steps: Step<C>[];
  never: Never<C>[];
  leaves: string;
};

export type Scenario = ScenarioDef<object>;

export const scenario = <C extends object>(def: ScenarioDef<C>): Scenario => def as unknown as Scenario;
