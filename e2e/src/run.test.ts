import { describe, expect, test } from "bun:test";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { makeProc, type ProcLogRecord, type SpawnRequest } from "./core/proc";
import type { RunReport } from "./report/model";
import { main, type MainDeps } from "./run";
import { FakeMac, harnessPid, ownerSettings, ownerState } from "./safety/fake-mac";
import { calmProbe, stillClock } from "./safety/session-harness";

const gate = "koko e2e: the live suite drives this Mac's desk. Set E2E_LIVE=1 to run it; a relay build never does. --list works without it.";

/** A fake Mac (git, koko, defaults…) behind the real proc and guard, and captured output. */
function setup() {
  const mac = new FakeMac();
  const requests: SpawnRequest[] = [];
  const out: string[] = [];
  const err: string[] = [];
  let procs = 0;
  let spawned = () => 0;
  const deps: MainDeps = {
    clock: mac.clock,
    watchClock: stillClock(mac.clock),
    proc: (log: (r: ProcLogRecord) => void, guard) => {
      procs++;
      const proc = makeProc({
        guardContext: guard,
        log,
        clock: mac.clock,
        spawn: (req) => {
          requests.push(req);
          return mac.spawner(req);
        },
      });
      spawned = () => proc.spawned;
      return proc;
    },
    home: mac.home,
    latestLink: join(mac.home, "out", "latest"),
    repoRoot: "/repo",
    harnessPid,
    sessionProbe: calmProbe,
    installSignals: () => {},
    out: (l) => void out.push(l),
    err: (l) => void err.push(l),
  };
  return { mac, deps, requests, out, err, procs: () => procs, spawned: () => spawned() };
}

const runDir = (mac: FakeMac) => join(mac.paths.runs, "20261124-101500-abc1234");

describe("run", () => {
  test("without E2E_LIVE=1 the run refuses with exit 2 and spawns nothing", async () => {
    for (const env of [{}, { E2E_LIVE: "0" }, { E2E_LIVE: "true" }]) {
      const h = setup();
      expect(await main(["--only", "harness-*"], env, h.deps)).toBe(2);
      expect(h.err).toEqual([gate]);
      expect(h.out).toEqual([]);
      expect(h.procs()).toBe(0);
      expect(h.requests).toEqual([]);
      expect(existsSync(h.mac.paths.e2eRoot)).toBe(false);
    }
  });

  test("--list works without E2E_LIVE and lists harness-01 after harness-00, with start: fresh", async () => {
    const h = setup();
    expect(await main(["--list"], {}, h.deps)).toBe(0);
    expect(h.out).toEqual([
      "harness-00\tThe harness writes its report and touches nothing\ttags: harness\tstart: nothing",
      "harness-01\tThe owner's koko state is backed up, koko starts fresh, and the state comes back\ttags: harness\tstart: fresh",
    ]);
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
    expect(await main(["--only", "harness-00"], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    // The two git reads that name the run come first.
    expect(h.requests.slice(0, 2).map((r) => [r.cmd.join(" "), r.cwd])).toEqual([
      ["git rev-parse --short=7 HEAD", "/repo"],
      ["git status --porcelain --untracked-files=no", "/repo"],
    ]);
    // Every spawn is the session's own (git, preflight, the lock, caffeinate); the scenario adds none.
    expect(h.spawned()).toBe(8);

    const dir = runDir(h.mac);
    expect(h.out).toEqual([join(dir, "report.md")]);
    const md = readFileSync(join(dir, "report.md"), "utf8");
    const json = JSON.parse(readFileSync(join(dir, "report.json"), "utf8")) as RunReport;

    expect(md).toContain("Verdict: **PASS**, 1 scenario: 1 PASS, 0 FAIL, 0 CHECK, 0 SKIP");
    expect(md).toContain("- Git: abc1234 (clean)");
    expect(md).toContain(`- koko 0.4.0 (57) at ${h.mac.paths.kokoApp}`);
    expect(md).toContain("| harness-00 | The harness writes its report and touches nothing | PASS | 3/0/0 |");
    expect(md).toContain("1. Read the harness clock twice (none: the owner wants each step's reason in the report before trusting any scenario), PASS");
    expect(md).toContain("✔ harness00.c1 clock-moves-forward: the second reading is not earlier than the first");
    expect(md).toMatch(/✔ harness00\.c2 nothing-spawned: the step spawned no process: 8 spawned/);
    expect(md).toContain(`ℹ harness00.c3 run-folder: ${dir}`);
    expect(md).toMatch(/✔ never\.no-process: no process is spawned and no key, click or drag is posted: 8 spawned/);
    expect(md).toContain("## Works as built, maybe not as you expect\n\nNone in this run.");
    expect(md).toContain("- Owner windows not re-homed: none");
    expect(md).toContain("## Probe facts\n\nNone in this run.");
    expect(md).toContain(`## Teardown\n\n- ✔ no input driver wired\n- ✔ caffeinate stopped\n- ✔ pending/ retired to ${join(h.mac.paths.done, "20261124-101500-abc1234")}`);

    expect(json.verdict).toBe("PASS");
    expect(json.header.git).toEqual({ sha: "abc1234", dirty: false });
    expect(json.header.filters).toEqual(["--only harness-00"]);
    const [s] = json.scenarios;
    expect(s?.steps[0]?.why).toBe("the owner wants each step's reason in the report before trusting any scenario");
    expect(s?.steps[0]?.checks.map((c) => [c.name, c.status])).toEqual([
      ["harness00.c1 clock-moves-forward", "PASS"],
      ["harness00.c2 nothing-spawned", "PASS"],
      ["harness00.c3 run-folder", "INFO"],
      ["never.no-process", "PASS"],
    ]);

    const logLines = readFileSync(join(dir, "logs", "harness.ndjson"), "utf8").trim().split("\n").map((l) => JSON.parse(l) as ProcLogRecord);
    expect(logLines.slice(0, 2).map((l) => l.argv[1])).toEqual(["rev-parse", "status"]);
    expect(readFileSync(join(h.mac.home, "out", "latest", "report.json"), "utf8")).toBe(readFileSync(join(dir, "report.json"), "utf8"));
    // harness-00 starts with nothing: koko was never quit and no backup was taken.
    expect(h.mac.koko.quits).toBe(0);
    expect(existsSync(join(h.mac.paths.done, "20261124-101500-abc1234", "backup"))).toBe(false);
  });

  test("with E2E_LIVE=1 harness-01 backs up, starts koko fresh, passes and puts the owner's files back", async () => {
    const h = setup();
    expect(await main(["--only", "harness-01"], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    const json = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8")) as RunReport;
    expect(json.verdict).toBe("PASS");
    expect(json.scenarios[0]?.start).toEqual({ kind: "fresh", why: "koko restarted on an empty state" });
    expect(json.scenarios[0]?.steps.flatMap((st) => st.checks.map((c) => [c.name, c.status]))).toEqual([
      ["harness01.c1 backup-matches-manifest", "PASS"],
      ["harness01.c2 koko-ready-and-trusted", "PASS"],
      ["harness01.c3 seeded-settings", "PASS"],
      ["harness01.c4 fresh-desk", "PASS"],
    ]);
    expect(json.leftovers.restoreMismatch).toEqual([]);
    expect(json.teardown.every((l) => l.startsWith("✔"))).toBe(true);
    expect(h.mac.file("state.json")).toBe(ownerState);
    expect(h.mac.file("settings.json")).toBe(ownerSettings);
    expect(h.mac.koko.running).toBe(true);
  });

  test("a refused preflight prints every refusal with its fix, exits 2 and writes no report", async () => {
    const h = setup();
    h.mac.chromeRunning = true;
    h.deps.sessionProbe = null;
    expect(await main([], { E2E_LIVE: "1" }, h.deps)).toBe(2);
    expect(h.err).toEqual([
      "koko e2e: preflight refused the run; nothing was changed.",
      "- session: no session probe. Fix: build kh (Issue 04)",
      "- chrome: Google Chrome is running. Fix: quit Google Chrome; the suite runs its own throwaway profile",
    ]);
    expect(h.out).toEqual([]);
    expect(existsSync(h.mac.paths.e2eRoot)).toBe(false);
  });

  test("the run id says nogit when git fails, and a dirty tree is reported", async () => {
    const h = setup();
    h.mac.git = { head: null, status: " M Package.swift\n" };
    expect(await main(["--only", "harness-00"], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    const json = JSON.parse(readFileSync(join(h.mac.paths.runs, "20261124-101500-nogit", "report.json"), "utf8")) as RunReport;
    expect(json.header.git).toEqual({ sha: "nogit", dirty: true });
  });
});
