import { expect, test } from "bun:test";
import { existsSync, mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { removeRunTemp } from "../safety/fs";
import { until } from "./poll";
import { IncompleteOutputError, makeProc } from "./proc";

const fixture = join(import.meta.dir, "../../test-support/proc-drain/fixture.ts");

for (const pipe of ["closed", "stdout", "stderr"] as const) {
  test(`run collects the child's available output when the worker inherits ${pipe}`, async () => {
    const directory = mkdtempSync(join(tmpdir(), "koko-e2e-proc-"));
    const proc = makeProc({ guardContext: () => ({ backupHeld: false }) });
    try {
      const start = performance.now();
      const childWaits = pipe === "stderr";
      const outcome = await proc.run([process.execPath, fixture, "parent", pipe, directory, childWaits ? "wait" : "exit"], { timeoutMs: 350 }).catch((e: unknown) => {
        if (e instanceof IncompleteOutputError) return e;
        throw e;
      });
      const elapsed = performance.now() - start;
      expect(outcome instanceof IncompleteOutputError).toBe(pipe !== "closed");
      const r = outcome instanceof IncompleteOutputError ? outcome.result : outcome;
      expect(r.stdout).toBe("output\n");
      expect(r.stderr).toBe("diagnostic\n");
      if (pipe === "closed") {
        expect(r).toMatchObject({ exit: 0, timedOut: false });
        expect(r.incompleteOutput).toBeUndefined();
      } else {
        expect(elapsed).toBeLessThan(1_250);
        expect(r.incompleteOutput).toEqual({ [pipe]: "deadline" });
        expect(r.timedOut).toBe(true);
        if (childWaits) expect(r.signal).toBe("SIGTERM");
        else expect(r.exit).toBe(0);
      }
    } finally {
      const receipt = join(directory, "finished");
      const stopped = await until(async () => {
        if (!existsSync(receipt)) return;
        const pid = Number(readFileSync(receipt, "utf8"));
        expect(String(pid)).toBe(readFileSync(join(directory, "started"), "utf8"));
        try { process.kill(pid, 0); }
        catch (e) { if ((e as NodeJS.ErrnoException).code === "ESRCH") return true; throw e; }
      }, { everyMs: 20, capMs: 3_000, what: "the bounded worker to finish and exit" });
      for (const name of ["started", "finished"]) {
        const path = join(directory, name);
        if (existsSync(path)) removeRunTemp(path);
      }
      removeRunTemp(directory);
      expect(stopped.ok).toBe(true);
    }
  });
}
