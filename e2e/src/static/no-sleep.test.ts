import { expect, test } from "bun:test";
import { offenders } from "./scan";

// The suite never sleeps blind: it waits through core/poll.ts, on a clock the self-tests can fake (spec §Settle).
test("only core/clock.ts uses a timer and only core/poll.ts sleeps", () => {
  const self = "src/static/no-sleep.test.ts";
  expect(offenders(["setTimeout(", "setInterval(", "Bun.sleep", "Bun.sleepSync", "Atomics.wait"], ["src/core/clock.ts"], self)).toEqual([]);
  expect(offenders([".sleep("], ["src/core/poll.ts", "src/core/clock.ts"], self)).toEqual([]);
});
