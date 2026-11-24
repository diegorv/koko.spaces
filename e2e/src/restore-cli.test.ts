import { describe, expect, test } from "bun:test";
import { existsSync, readdirSync, readFileSync, utimesSync } from "node:fs";
import { join } from "node:path";
import { main } from "./restore-cli";
import { FakeMac, harnessPid, ownerSettings, ownerState } from "./safety/fake-mac";
import type { LockInfo } from "./safety/lock";
import { crashAt } from "./safety/session-harness";

async function cli(mac: FakeMac, argv: string[]) {
  const out: string[] = [];
  const err: string[] = [];
  const code = await main(argv, { home: mac.home, proc: (g) => mac.proc(g), clock: mac.clock, out: (l) => void out.push(l), err: (l) => void err.push(l) });
  return { code, out, err };
}

/** koko's live files last written at `ms` after the run's last heartbeat. */
function writtenAfterHeartbeat(mac: FakeMac, ms: number): void {
  const lock = JSON.parse(readFileSync(mac.paths.lock, "utf8")) as LockInfo;
  const at = new Date(lock.heartbeat + ms);
  for (const name of ["state.json", "settings.json"]) utimesSync(join(mac.paths.kokoFolder, name), at, at);
}

const listing = (dir: string): string[] => (existsSync(dir) ? readdirSync(dir, { recursive: true }).map(String).sort() : []);

describe("e2e:restore", () => {
  test("--dry-run prints the age and the plan and changes nothing", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    mac.clock.advance((2 * 60 + 14) * 60_000);
    const before = { koko: listing(mac.paths.kokoFolder), e2e: listing(mac.paths.e2eRoot), state: mac.file("state.json"), calls: mac.calls.length };
    const r = await cli(mac, ["--dry-run"]);
    expect(r.code).toBe(0);
    expect(r.out.slice(0, 3)).toEqual(["run run-1", "backup taken 2 h 14 min ago", "plan:"]);
    expect(r.out.slice(3)).toEqual([
      "  1. release modifiers and the mouse button",
      "  2. quit koko, move the run's files aside, put back the 4 files and the defaults domain of the backup",
      "  3. relaunch koko and wait until it is ready and trusted",
      expect.stringMatching(/^ {2}4\. stop caffeinate \(pid \d+\)$/) as unknown as string,
      "  5. retire pending/ to done/run-1/",
    ]);
    expect({ koko: listing(mac.paths.kokoFolder), e2e: listing(mac.paths.e2eRoot), state: mac.file("state.json") }).toEqual({ koko: before.koko, e2e: before.e2e, state: before.state });
    expect(mac.calls.slice(before.calls).map((c) => c[0])).toEqual(["ps"]);
  });

  test("with nothing pending it says so and exits 0", async () => {
    const mac = new FakeMac();
    expect(await cli(mac, [])).toEqual({ code: 0, out: ["nothing to restore"], err: [] });
    expect(mac.calls).toEqual([]);
  });

  test("it refuses while the lock's run is alive", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start", { alive: true });
    const r = await cli(mac, ["--yes"]);
    expect(r.code).toBe(2);
    expect(r.err).toEqual([`koko e2e: run run-1 is still running, pid ${harnessPid}; nothing was restored`]);
    expect(existsSync(mac.paths.pending)).toBe(true);
  });

  test("it refuses when the installed koko build differs from the backup's, unless --accept-build", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "fresh-start");
    writtenAfterHeartbeat(mac, 0);
    mac.install({ build: "58", binary: "binary 58" });
    const r = await cli(mac, []);
    expect(r.code).toBe(2);
    expect(r.err[0]).toContain("the installed koko is 0.4.0 (58, binary ");
    expect(r.err[0]).toContain("the backup was taken with 0.4.0 (57, binary ");
    expect(r.err[0]).toContain("--accept-build");
    expect(existsSync(mac.paths.pending)).toBe(true);
    expect((await cli(mac, ["--accept-build"])).code).toBe(0);
    expect(mac.file("state.json")).toBe(ownerState);
  });

  test("it refuses when koko's live files changed after the run's last heartbeat, unless --yes", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "scenarios");
    writtenAfterHeartbeat(mac, 10_000);
    expect((await cli(mac, ["--dry-run"])).code).toBe(0);
    // Within 10 s of the heartbeat is the run's own write.
    const ownWrite = await cli(mac, []);
    expect(ownWrite.code).toBe(0);

    const later = new FakeMac();
    await crashAt(later, "scenarios");
    writtenAfterHeartbeat(later, 60_000);
    const r = await cli(later, []);
    expect(r.code).toBe(2);
    expect(r.err[0]).toContain("koko's state.json changed at");
    expect(r.err[0]).toContain("--yes");
    expect(later.file("state.json")).not.toBe(ownerState);
    const yes = await cli(later, ["--yes"]);
    expect(yes.code).toBe(0);
    expect(later.file("state.json")).toBe(ownerState);
    expect(later.file("settings.json")).toBe(ownerSettings);
    // The owner's later desk went aside, not away.
    expect(existsSync(join(later.paths.done, "run-1", "displaced", "1", "state.json"))).toBe(true);
  });

  test("a pending folder with no finished backup is retired without touching koko's files", async () => {
    const mac = new FakeMac();
    await crashAt(mac, "baseline-before");
    const r = await cli(mac, []);
    expect(r.code).toBe(0);
    expect(r.out).toContain("no finished backup: koko's files were never touched");
    expect(r.out.at(-1)).toBe(`✔ pending/ retired to ${join(mac.paths.done, "run-1-incomplete")}`);
    expect(existsSync(mac.paths.pending)).toBe(false);
    expect(mac.calls.some((c) => c[2]?.endsWith("to quit"))).toBe(false);
    expect(mac.file("state.json")).toBe(ownerState);
    expect(mac.koko.running).toBe(true);
  });

  test("an unknown flag prints the usage", async () => {
    const r = await cli(new FakeMac(), ["--force"]);
    expect(r.code).toBe(2);
    expect(r.err[0]).toContain("usage: bun run e2e:restore");
  });
});
