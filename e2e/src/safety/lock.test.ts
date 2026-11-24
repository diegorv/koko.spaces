import { describe, expect, test } from "bun:test";
import { mkdirSync, readFileSync } from "node:fs";
import { FakeMac, harnessPid } from "./fake-mac";
import { inspectLock, takeLock } from "./lock";

describe("run lock", () => {
  test("the lock is taken once, and a second run is refused naming the holder's pid and run id", async () => {
    const mac = new FakeMac();
    const proc = mac.proc();
    expect(await inspectLock(mac.paths, proc)).toEqual({ state: "none" });
    const lock = await takeLock({ paths: mac.paths, proc, runId: "run-1", pid: harnessPid, clock: mac.clock });
    const written = JSON.parse(readFileSync(mac.paths.lock, "utf8")) as Record<string, unknown>;
    expect(written).toEqual({ runId: "run-1", pid: harnessPid, lstart: "Tue Nov 24 10:00:00 2026", startedAt: new Date(mac.clock.now()).toISOString(), heartbeat: mac.clock.now() });
    expect(await inspectLock(mac.paths, proc)).toEqual({ state: "alive", info: lock.info });

    const second = await takeLock({ paths: mac.paths, proc, runId: "run-2", pid: harnessPid, clock: mac.clock }).catch((e: unknown) => e);
    expect(String(second)).toContain(`run run-1 is in progress (pid ${harnessPid})`);
    expect((JSON.parse(readFileSync(mac.paths.lock, "utf8")) as { runId: string }).runId).toBe("run-1");

    lock.heartbeat(mac.clock.now() + 5_000);
    expect((JSON.parse(readFileSync(mac.paths.lock, "utf8")) as { heartbeat: number }).heartbeat).toBe(mac.clock.now() + 5_000);
  });

  test("a lock whose pid is gone or whose start time differs is a crashed run, and pending without a lock is incomplete", async () => {
    const mac = new FakeMac();
    const proc = mac.proc();
    await takeLock({ paths: mac.paths, proc, runId: "run-1", pid: harnessPid, clock: mac.clock });
    mac.processes.set(harnessPid, "Tue Nov 24 11:00:00 2026");
    expect((await inspectLock(mac.paths, proc)).state).toBe("crashed");
    mac.processes.delete(harnessPid);
    const gone = await inspectLock(mac.paths, proc);
    expect(gone.state === "crashed" && gone.info.runId).toBe("run-1");

    const bare = new FakeMac();
    mkdirSync(bare.paths.pending, { recursive: true });
    expect(await inspectLock(bare.paths, bare.proc())).toEqual({ state: "incomplete" });
  });
});
