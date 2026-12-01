// Test-only fake external boundaries for the production runner.
import { join } from "node:path";
import { makeProc, type ProcLogRecord, type SpawnRequest, type Spawned } from "../core/proc";
import type { MainDeps } from "../run";
import { FakeMac, harnessPid } from "./fake-mac";
import { calmProbe, stillClock } from "./session-harness";

/** A fake Mac (git, koko, defaults…) behind the real proc and guard, and captured output. */
export function setup(mac = new FakeMac(), reply?: (argv: string[]) => Spawned | undefined) {
  const requests: SpawnRequest[] = [];
  const out: string[] = [];
  const err: string[] = [];
  let procs = 0;
  let builds = 0;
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
          return reply?.(req.cmd) ?? mac.spawner(req);
        },
      });
      spawned = () => proc.spawned;
      return proc;
    },
    home: mac.home,
    applications: mac.applications,
    latestLink: join(mac.home, "out", "latest"),
    repoRoot: "/repo",
    harnessPid,
    sessionProbe: calmProbe,
    installSignals: () => {},
    ensureNative: async () => void builds++,
    out: (l) => void out.push(l),
    err: (l) => void err.push(l),
  };
  return { mac, deps, requests, out, err, procs: () => procs, builds: () => builds, spawned: () => spawned() };
}

export const runDir = (mac: FakeMac) => join(mac.paths.runs, "20261124-101500-abc1234");
