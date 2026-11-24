// One run holds the desk at a time (spec §Safety, Run lock). `pending/` is made with a plain mkdir, which
// fails when it exists, and `pending/lock` with O_EXCL; a pid with another start time is a crashed run.
import { closeSync, existsSync, fsyncSync, mkdirSync, openSync, readFileSync, writeSync } from "node:fs";
import type { Clock } from "../core/clock";
import type { Proc } from "../core/proc";
import { writeAtomic } from "./fs";
import type { Paths } from "./paths";

export type LockInfo = { runId: string; pid: number; lstart: string; startedAt: string; heartbeat: number };
export type LockState = { state: "none" } | { state: "alive" | "crashed"; info: LockInfo } | { state: "incomplete" };

/** `ps -o lstart=` of a pid, or null when it is not running. */
export async function lstartOf(proc: Proc, pid: number): Promise<string | null> {
  const r = await proc.run(["ps", "-o", "lstart=", "-p", String(pid)], { timeoutMs: 5_000 });
  const out = r.stdout.trim();
  return r.exit === 0 && out !== "" ? out : null;
}

export const describeHolder = (info: LockInfo): string => `run ${info.runId} is in progress (pid ${info.pid})`;

export class RunLock {
  constructor(
    private readonly paths: Paths,
    readonly info: LockInfo,
  ) {}

  /** Called at every step boundary; `e2e:restore` compares koko's file times with the last one. */
  heartbeat(at: number): void {
    this.info.heartbeat = at;
    writeAtomic(this.paths.lock, JSON.stringify(this.info));
  }
}

export async function inspectLock(paths: Paths, proc: Proc): Promise<LockState> {
  if (!existsSync(paths.pending)) return { state: "none" };
  let info: LockInfo;
  try {
    info = JSON.parse(readFileSync(paths.lock, "utf8")) as LockInfo;
  } catch {
    return { state: "incomplete" };
  }
  const lstart = await lstartOf(proc, info.pid);
  return { state: lstart === info.lstart ? "alive" : "crashed", info };
}

export async function takeLock(o: { paths: Paths; proc: Proc; runId: string; pid: number; clock: Clock }): Promise<RunLock> {
  mkdirSync(o.paths.e2eRoot, { recursive: true });
  try {
    mkdirSync(o.paths.pending);
  } catch {
    const held = await inspectLock(o.paths, o.proc);
    throw new Error(held.state === "alive" || held.state === "crashed" ? describeHolder(held.info) : `${o.paths.pending} exists without a lock`);
  }
  const lstart = await lstartOf(o.proc, o.pid);
  if (lstart === null) throw new Error(`cannot read the start time of the harness (pid ${o.pid})`);
  const now = o.clock.now();
  const info: LockInfo = { runId: o.runId, pid: o.pid, lstart, startedAt: new Date(now).toISOString(), heartbeat: now };
  const fd = openSync(o.paths.lock, "wx");
  try {
    writeSync(fd, JSON.stringify(info));
    fsyncSync(fd);
  } finally {
    closeSync(fd);
  }
  return new RunLock(o.paths, info);
}
