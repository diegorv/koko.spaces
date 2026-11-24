import { describe, expect, test } from "bun:test";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { moveAside } from "./fs";
import { FakeMac } from "./fake-mac";
import { KokoQuitRefused, makeKokoLife } from "./koko-life";

const life = (mac: FakeMac) => makeKokoLife({ proc: mac.proc(), paths: mac.paths, clock: mac.clock });
const isRunningScript = 'application id "dev.diegorv.koko-spaces" is running';
const quitScript = 'tell application id "dev.diegorv.koko-spaces" to quit';

describe("koko life", () => {
  test("quit sends the quit event by bundle id and waits until koko is gone and its socket file is removed", async () => {
    const mac = new FakeMac();
    const koko = life(mac);
    expect(await koko.isRunning()).toBe(true);
    expect(await koko.pid()).toEqual({ pid: 501, lstart: "Tue Nov 24 10:00:00 2026" });
    // The process ends at once; the socket file goes away three polls later.
    let polls = 0;
    mac.onArgv = (argv) => {
      if (argv[2] === quitScript) {
        mac.koko.running = false;
        mac.processes.delete(501);
      }
      if (argv[2] === isRunningScript && !mac.koko.running && ++polls === 3) moveAside(mac.paths.kokoSocket, join(mac.home, ".gone"));
    };
    const before = mac.clock.now();
    await koko.quit();
    expect(existsSync(mac.paths.kokoSocket)).toBe(false);
    expect(mac.clock.now() - before).toBe(400);

    // A socket file that never goes away ends the wait at its 10 s cap, and says so.
    const stuck = new FakeMac();
    stuck.onArgv = (argv) => {
      if (argv[2] === quitScript) stuck.koko.running = false;
    };
    const at = stuck.clock.now();
    expect(await life(stuck).quit().catch((e: unknown) => String(e))).toContain("socket");
    expect(stuck.clock.now() - at).toBe(10_000);

    const clean = new FakeMac();
    const k2 = life(clean);
    await k2.quit();
    expect(clean.calls.filter((c) => c[0] === "osascript").map((c) => c[2])).toEqual([isRunningScript, quitScript, isRunningScript]);
    expect(existsSync(clean.paths.kokoSocket)).toBe(false);
    expect(await k2.isRunning()).toBe(false);
    expect(await k2.pid()).toBeNull();
    // Quitting a koko that is not running sends nothing.
    const sent = clean.calls.length;
    await k2.quit();
    expect(clean.calls.slice(sent).map((c) => c[2])).toEqual([isRunningScript]);
  });

  test("a quit refused with -1743 or -1712, or timed out, throws KokoQuitRefused naming the Automation permission", async () => {
    for (const stderr of ["execution error: Not authorized to send Apple events to koko.spaces. (-1743)\n", "execution error: koko.spaces got an error: AppleEvent timed out. (-1712)\n"]) {
      const mac = new FakeMac();
      mac.koko.quitStderr = stderr;
      const e = await life(mac).quit().catch((x: unknown) => x);
      expect(e).toBeInstanceOf(KokoQuitRefused);
      expect(String(e)).toContain("Automation");
      expect(mac.koko.running).toBe(true);
    }
    const hung = new FakeMac();
    hung.koko.quitHangs = true;
    const e = await life(hung).quit().catch((x: unknown) => x);
    expect(e).toBeInstanceOf(KokoQuitRefused);
    expect(String(e)).toContain("Automation");
  });

  test("waitReady polls ping until ready and trusted, then runs the afterLaunch hooks", async () => {
    const mac = new FakeMac();
    mac.koko.running = false;
    const koko = life(mac);
    const order: string[] = [];
    koko.afterLaunch.push(async () => void order.push(`hook after ${mac.koko.trust}`));
    mac.koko.ready = false;
    mac.koko.trust = "untrusted";
    let pings = 0;
    mac.onArgv = (argv) => {
      if (argv[1] !== "ping") return;
      pings++;
      if (pings === 2) mac.koko.ready = true;
      if (pings === 4) mac.koko.trust = "trusted";
    };
    await koko.launch();
    expect(mac.calls.at(-1)).toEqual(["open", mac.paths.kokoApp]);
    await koko.waitReady();
    expect(pings).toBe(4);
    expect(order).toEqual(["hook after trusted"]);
    expect(await koko.stateJson()).toContain('"source":"live"');

    mac.koko.trust = "untrusted";
    const capped = await koko.waitReady(1_000).catch((e: unknown) => String(e));
    expect(capped).toContain("ready and trusted");
    expect(order).toEqual(["hook after trusted"]);
  });
});
