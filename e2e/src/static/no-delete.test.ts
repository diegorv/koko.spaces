import { expect, test } from "bun:test";
import { sources } from "./scan";

// Every delete goes through safety/fs.ts, whose allowlist keeps the owner's files safe (R3 S2-9).
// Word-bounded, so `perform(` or `confirm(` never reads as `rm(`.
const deletes = [/\brmSync\b/, /\bunlinkSync\b/, /\brmdirSync\b/, /\brm\(/, /\bunlink\(/, /\brmdir\(/];

test("only safety/fs.ts deletes files", () => {
  const self = "src/static/no-delete.test.ts";
  expect(sources().some((f) => f.path === "src/safety/fs.ts" && /\bunlinkSync\b/.test(f.text))).toBe(true);
  const offenders = sources()
    .filter((f) => f.path !== self && f.path !== "src/safety/fs.ts")
    .flatMap((f) => {
      const hits = deletes.filter((re) => re.test(f.text)).map((re) => re.source);
      return hits.length === 0 ? [] : [`${f.path}: ${hits.join(", ")}`];
    });
  expect(offenders).toEqual([]);
});
