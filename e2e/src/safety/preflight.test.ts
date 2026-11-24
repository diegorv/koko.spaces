import { describe, expect, test } from "bun:test";
import { mkdirSync, realpathSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { FakeMac, harnessPid } from "./fake-mac";
import { moveAside } from "./fs";
import { takeLock } from "./lock";
import { defaultChecks, preflight, wmChanges, type SessionProbe, type SessionReading } from "./preflight";

const calm: SessionReading = { locked: false, displayAsleep: false, hidIdleS: 300, wm: { EnableTilingByEdgeDrag: 0, EnableTopTilingByEdgeDrag: 0, EnableTilingOptionAccelerator: 0, EnableStandardClickToShowDesktop: 0, GloballyEnabled: 0 } };
const probe = (r: Partial<SessionReading> = {}): SessionProbe => ({ read: async () => ({ ...calm, ...r }) });

async function run(mac: FakeMac, session: SessionProbe | null = probe()) {
  return preflight(defaultChecks({ paths: mac.paths, proc: mac.proc(), session }));
}

describe("preflight", () => {
  test("a calm Mac passes and reports the installed koko", async () => {
    const mac = new FakeMac();
    const r = await run(mac);
    expect(r.refusals).toEqual([]);
    expect(r.facts).toContain(`koko 0.4.0 (57) at ${mac.paths.kokoApp}`);
  });

  test("a pending backup is refused with the fix bun run e2e:restore", async () => {
    const crashed = new FakeMac();
    await takeLock({ paths: crashed.paths, proc: crashed.proc(), runId: "run-1", pid: harnessPid, clock: crashed.clock });
    crashed.processes.delete(harnessPid);
    expect((await run(crashed)).refusals).toEqual([{ name: "pending", refusal: "a backup from run run-1 was never restored", fix: "run `bun run e2e:restore`" }]);

    const incomplete = new FakeMac();
    mkdirSync(incomplete.paths.pending, { recursive: true });
    expect((await run(incomplete)).refusals).toEqual([{ name: "pending", refusal: "a backup from an unknown run was never restored", fix: "run `bun run e2e:restore`" }]);

    const alive = new FakeMac();
    await takeLock({ paths: alive.paths, proc: alive.proc(), runId: "run-2", pid: harnessPid, clock: alive.clock });
    const [refusal] = (await run(alive)).refusals;
    expect(refusal?.refusal).toBe(`run run-2 is in progress (pid ${harnessPid})`);
  });

  test("a locked screen, a sleeping display and an HID idle time under 60 s are each refused with their fix", async () => {
    const mac = new FakeMac();
    const one = async (r: Partial<SessionReading>) => (await run(mac, probe(r))).refusals;
    expect(await one({ locked: true })).toEqual([{ name: "session", refusal: "the screen is locked", fix: "unlock the Mac, then start the run and leave it" }]);
    expect(await one({ displayAsleep: true })).toEqual([{ name: "session", refusal: "a display is asleep", fix: "wake every display, then start the run and leave it" }]);
    expect(await one({ hidIdleS: 12.4 })).toEqual([
      { name: "session", refusal: "the Mac was used 12 s ago; an AFK run needs 60 s without input", fix: "leave the Mac alone for a minute and start the run from the Herdr session" },
    ]);
    expect(await one({ hidIdleS: 60 })).toEqual([]);
  });

  test("with no session probe wired the run is refused", async () => {
    const r = await run(new FakeMac(), null);
    expect(r.refusals).toEqual([{ name: "session", refusal: "no session probe", fix: "build kh (Issue 04)" }]);
  });

  test("a koko CLI that does not resolve into the installed app is refused", async () => {
    const elsewhere = new FakeMac();
    moveAside(elsewhere.paths.kokoCli, join(elsewhere.home, "aside"));
    writeFileSync(join(elsewhere.home, "koko-dev"), "dev build");
    symlinkSync(join(elsewhere.home, "koko-dev"), elsewhere.paths.kokoCli);
    const [refusal] = (await run(elsewhere)).refusals;
    expect(refusal).toEqual({
      name: "koko-cli",
      refusal: `${elsewhere.paths.kokoCli} points at ${realpathSync(join(elsewhere.home, "koko-dev"))}, not into ${elsewhere.paths.kokoApp}`,
      fix: "run scripts/install.sh, which links it to the installed app",
    });

    const missing = new FakeMac();
    moveAside(missing.paths.kokoCli, join(missing.home, "aside"));
    expect((await run(missing)).refusals.map((r) => r.name)).toEqual(["koko-cli"]);
  });

  test("a check that throws is a refusal with a fix, not a crash", async () => {
    const mac = new FakeMac();
    moveAside(mac.paths.kokoBinary, join(mac.home, "aside"));
    const [refusal] = (await run(mac)).refusals;
    expect(refusal?.name).toBe("koko-cli");
    expect(refusal?.refusal).toStartWith("the koko-cli check failed: ");
    expect(refusal?.fix).toBe("fix the cause above, then start the run again");

    const r = await preflight([{ name: "session", run: async () => Promise.reject(new Error("kh session exited 1")) }]);
    expect(r.refusals).toEqual([{ name: "session", refusal: "the session check failed: kh session exited 1", fix: "fix the cause above, then start the run again" }]);
  });

  test("Google Chrome running is refused", async () => {
    const mac = new FakeMac();
    mac.chromeRunning = true;
    expect((await run(mac)).refusals).toEqual([{ name: "chrome", refusal: "Google Chrome is running", fix: "quit Google Chrome; the suite runs its own throwaway profile" }]);
  });

  test("a STOP file left from an earlier run is refused", async () => {
    const mac = new FakeMac();
    mkdirSync(mac.paths.e2eRoot, { recursive: true });
    writeFileSync(mac.paths.stop, "");
    expect((await run(mac)).refusals).toEqual([{ name: "stop", refusal: "a STOP file is waiting", fix: `remove ${mac.paths.stop}` }]);
  });

  test("wmChanges lists every tiling and wallpaper key that is not 0, a missing key counting as on, and Stage Manager on is refused", async () => {
    expect(wmChanges(calm.wm)).toEqual([]);
    expect(wmChanges({ EnableTilingByEdgeDrag: 1, EnableTilingOptionAccelerator: 0, EnableStandardClickToShowDesktop: null })).toEqual([
      { key: "EnableTilingByEdgeDrag", prior: 1, want: 0 },
      { key: "EnableTopTilingByEdgeDrag", prior: null, want: 0 },
      { key: "EnableStandardClickToShowDesktop", prior: null, want: 0 },
    ]);
    const mac = new FakeMac();
    const facts = await run(mac, probe({ wm: { ...calm.wm, EnableTilingByEdgeDrag: 1 } }));
    expect(facts.refusals).toEqual([]);
    expect(facts.facts).toContain("the run turns off: EnableTilingByEdgeDrag (now 1)");
    const stage = await run(mac, probe({ wm: { ...calm.wm, GloballyEnabled: 1 } }));
    expect(stage.refusals).toEqual([{ name: "macos-settings", refusal: "Stage Manager is on", fix: "turn Stage Manager off" }]);
    expect((await run(mac, probe({ wm: { ...calm.wm, GloballyEnabled: null } }))).refusals).toEqual([]);
  });

  test("every argv preflight runs is a read", async () => {
    const mac = new FakeMac();
    mac.chromeRunning = true;
    await takeLock({ paths: mac.paths, proc: mac.proc(), runId: "run-1", pid: harnessPid, clock: mac.clock });
    const before = mac.calls.length;
    await run(mac, probe({ locked: true }));
    const ran = mac.calls.slice(before);
    expect(ran.length).toBeGreaterThan(0);
    const reads = [
      /^ps -o lstart= -p \d+$/,
      /^pgrep /,
      /^osascript -e application id "[^"]+" is running$/,
      /^defaults read /,
      /^plutil -extract \S+ raw -o - /,
      /^\S*koko (ping|state)$/,
      /^\S*koko .*(--help|--dry-run)/,
    ];
    expect(ran.map((a) => a.join(" ")).filter((line) => !reads.some((re) => re.test(line)))).toEqual([]);
  });

  test("a Chrome not started by this run refuses the run with the owner-decision-12 message, and the skipped-quit list reaches the report header", async () => {
    const mac = new FakeMac();
    const skipped = [
      { app: "whatsapp" as const, name: "WhatsApp", pid: 900, reason: "WhatsApp has no unsaved-work mark" },
      { app: "finder" as const, name: "Finder", pid: 400, reason: "never quit" },
    ];
    const withApps = (processes: { pid: number; bundleId: string | null; args: string }[]) =>
      preflight(defaultChecks({ paths: mac.paths, proc: mac.proc(), session: probe(), apps: { processes: async () => processes, skippedQuits: async () => skipped } }));
    const chrome = await withApps([
      { pid: 1, bundleId: "com.apple.finder", args: "/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder" },
      { pid: 2, bundleId: "com.google.Chrome", args: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" },
    ]);
    expect(chrome.refusals).toEqual([
      { name: "chrome", refusal: "Quit Google Chrome before the run: the suite uses its own throwaway Chrome profile (owner decision 12)", fix: "quit Google Chrome; the suite runs its own throwaway profile" },
    ]);
    const calm = await withApps([{ pid: 1, bundleId: "com.apple.finder", args: "Finder" }]);
    expect(calm.refusals).toEqual([]);
    expect(calm.facts).toContain("quit steps that will be skipped unless you quit these apps first: WhatsApp (pid 900): WhatsApp has no unsaved-work mark; Finder (pid 400): never quit");
  });
});
