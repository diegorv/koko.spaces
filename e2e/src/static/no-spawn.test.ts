import { expect, test } from "bun:test";
import { offenders, sources } from "./scan";

// Every process goes through core/proc.ts, so core/guard.ts sees every argv (D1 §4).
test("only core/proc.ts spawns a process", () => {
  const needles = ["Bun.spawn", "Bun.spawnSync", "Bun.$", "node:child_process", "child_process", "execSync", "execFile"];
  expect(sources().some((f) => f.path === "src/core/proc.ts" && f.text.includes("Bun.spawn"))).toBe(true);
  expect(offenders(needles, ["src/core/proc.ts"], "src/static/no-spawn.test.ts")).toEqual([]);
});
