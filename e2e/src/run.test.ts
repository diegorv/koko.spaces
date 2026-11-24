import { describe, expect, test } from "bun:test";
import { existsSync, mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { FakeClock } from "./core/clock";
import { makeProc, type ProcLogRecord, type SpawnRequest, type Spawned } from "./core/proc";
import type { RunReport } from "./report/model";
import { main, type MainDeps } from "./run";

const gate = "koko e2e: the live suite drives this Mac's desk. Set E2E_LIVE=1 to run it; a relay build never does. --list works without it.";

const answered = (stdout: string): Spawned => ({
  pid: 1,
  stdout: new Response(stdout).body as ReadableStream<Uint8Array>,
  stderr: new Response("").body as ReadableStream<Uint8Array>,
  exited: Promise.resolve(0),
  exitCode: 0,
  signalCode: null,
  kill: () => {},
});

/** A fake git behind the real proc and guard, temp report folders, and captured output. */
function setup() {
  const root = mkdtempSync(join(tmpdir(), "koko-e2e-run-"));
  const requests: SpawnRequest[] = [];
  const out: string[] = [];
  const err: string[] = [];
  let procs = 0;
  let spawned = () => 0;
  const deps: MainDeps = {
    clock: new FakeClock(new Date(2026, 10, 24, 10, 15, 0).getTime()),
    proc: (log: (r: ProcLogRecord) => void) => {
      procs++;
      const proc = makeProc({
        guardContext: () => ({ backupHeld: false }),
        log,
        spawn: (req) => {
          requests.push(req);
          return answered(req.cmd[1] === "rev-parse" ? "abc1234\n" : "");
        },
      });
      spawned = () => proc.spawned;
      return proc;
    },
    runsRoot: join(root, "runs"),
    latestLink: join(root, "out", "latest"),
    repoRoot: "/repo",
    out: (l) => void out.push(l),
    err: (l) => void err.push(l),
  };
  return { root, deps, requests, out, err, procs: () => procs, spawned: () => spawned() };
}

describe("run", () => {
  test("without E2E_LIVE=1 the run refuses with exit 2 and spawns nothing", async () => {
    for (const env of [{}, { E2E_LIVE: "0" }, { E2E_LIVE: "true" }]) {
      const h = setup();
      expect(await main(["--only", "harness-*"], env, h.deps)).toBe(2);
      expect(h.err).toEqual([gate]);
      expect(h.out).toEqual([]);
      expect(h.procs()).toBe(0);
      expect(h.requests).toEqual([]);
      expect(existsSync(join(h.root, "runs"))).toBe(false);
    }
  });

  test("--list works without E2E_LIVE and prints harness-00", async () => {
    const h = setup();
    expect(await main(["--list"], {}, h.deps)).toBe(0);
    expect(h.out).toEqual(["harness-00\tThe harness writes its report and touches nothing\ttags: harness\tstart: nothing"]);
    expect(h.requests).toEqual([]);
    const filtered = setup();
    expect(await main(["--list", "--tag", "nope"], {}, filtered.deps)).toBe(0);
    expect(filtered.out).toEqual([]);
  });

  test("an unknown flag or a flag without its value prints the usage and exits 2", async () => {
    for (const argv of [["--bogus"], ["harness-00"], ["--only"], ["--list", "--tag"]]) {
      const h = setup();
      expect(await main(argv, { E2E_LIVE: "1" }, h.deps)).toBe(2);
      expect(h.err.join("\n")).toContain("usage: bun run e2e");
      expect(h.requests).toEqual([]);
    }
  });

  test("with E2E_LIVE=1 harness-00 passes and writes report.md and report.json, and the scenario spawns nothing", async () => {
    const h = setup();
    expect(await main(["--only", "harness-*"], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    // Only the two git reads that name the run were spawned.
    expect(h.requests.map((r) => [r.cmd.join(" "), r.cwd])).toEqual([
      ["git rev-parse --short=7 HEAD", "/repo"],
      ["git status --porcelain --untracked-files=no", "/repo"],
    ]);
    expect(h.spawned()).toBe(2);

    const dir = join(h.root, "runs", "20261124-101500-abc1234");
    expect(h.out).toEqual([join(dir, "report.md")]);
    const md = readFileSync(join(dir, "report.md"), "utf8");
    const json = JSON.parse(readFileSync(join(dir, "report.json"), "utf8")) as RunReport;

    expect(md).toContain("Verdict: **PASS**, 1 scenario: 1 PASS, 0 FAIL, 0 CHECK, 0 SKIP");
    expect(md).toContain("- Git: abc1234 (clean)");
    expect(md).toContain("| harness-00 | The harness writes its report and touches nothing | PASS | 3/0/0 |");
    expect(md).toContain("1. Read the harness clock twice (none: the owner wants each step's reason in the report before trusting any scenario), PASS");
    expect(md).toContain("✔ harness00.c1 clock-moves-forward: the second reading is not earlier than the first");
    expect(md).toContain("✔ harness00.c2 nothing-spawned: the step spawned no process: 2 spawned");
    expect(md).toContain(`ℹ harness00.c3 run-folder: ${dir}`);
    expect(md).toContain("✔ never.no-process: no process is spawned and no key, click or drag is posted: 2 spawned");
    expect(md).toContain("## Works as built, maybe not as you expect\n\nNone in this run.");
    expect(md).toContain("- Owner windows not re-homed: none");
    expect(md).toContain("## Probe facts\n\nNone in this run.");
    expect(md).toContain("## Teardown\n\nNone in this run.");

    expect(json.verdict).toBe("PASS");
    expect(json.header.git).toEqual({ sha: "abc1234", dirty: false });
    expect(json.header.filters).toEqual(["--only harness-*"]);
    const [s] = json.scenarios;
    expect(s?.steps[0]?.why).toBe("the owner wants each step's reason in the report before trusting any scenario");
    expect(s?.steps[0]?.checks.map((c) => [c.name, c.status])).toEqual([
      ["harness00.c1 clock-moves-forward", "PASS"],
      ["harness00.c2 nothing-spawned", "PASS"],
      ["harness00.c3 run-folder", "INFO"],
      ["never.no-process", "PASS"],
    ]);

    const logLines = readFileSync(join(dir, "logs", "harness.ndjson"), "utf8").trim().split("\n").map((l) => JSON.parse(l) as ProcLogRecord);
    expect(logLines.map((l) => l.argv[1])).toEqual(["rev-parse", "status"]);
    expect(readFileSync(join(h.root, "out", "latest", "report.json"), "utf8")).toBe(readFileSync(join(dir, "report.json"), "utf8"));
  });

  test("the run id says nogit when git fails, and a dirty tree is reported", async () => {
    const h = setup();
    h.deps.proc = (log) =>
      makeProc({
        guardContext: () => ({ backupHeld: false }),
        log,
        spawn: (req) => (req.cmd[1] === "rev-parse" ? { ...answered(""), exitCode: 128, exited: Promise.resolve(128) } : answered(" M Package.swift\n")),
      });
    expect(await main([], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    const json = JSON.parse(readFileSync(join(h.root, "runs", "20261124-101500-nogit", "report.json"), "utf8")) as RunReport;
    expect(json.header.git).toEqual({ sha: "nogit", dirty: true });
  });
});
