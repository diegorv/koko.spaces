import { expect, test } from "bun:test";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { Proc } from "../../../../e2e/src/core/proc";
import { createRegistry } from "../../../../e2e/src/drivers/registry";
import { FakeClock } from "../../../../e2e/src/core/clock";
import { observeFocus } from "./observer";

const start = "Fri Nov 27 08:00:00 2026";
const target = { id: 51, pid: 34, bundle: "com.microsoft.VSCode", layer: 0, onscreen: true, alpha: 1 };
const entry = { kind: "window", cg: 51, pid: 34, app: "vscode", lstart: start, cameWithLaunch: false };
const processEntry = { kind: "pid", pid: 34, app: "vscode", lstart: start, name: "Visual Studio Code" };
const kh = "/test/e2e/.build/kh";
async function observe(o: {
  liveWindows?: object[];
  entries?: object[];
  registeredRun?: string;
  missingFile?: boolean;
  liveStart?: string;
  reply?: object;
}) {
  const restorePath = join(mkdtempSync(join(tmpdir(), "koko-issue45-")), "restore.json");
  if (!o.missingFile) writeFileSync(restorePath, JSON.stringify({ runId: o.registeredRun ?? "run-45", entries: o.entries ?? [entry, processEntry] }));
  const issued: string[][] = [];
  const observations: Record<string, any> = {};
  const proc: Proc = { spawned: 0, start() { throw Error("unexpected long-lived command"); }, async run(argv) {
    issued.push(argv);
    let stdout: string;
    let exit = 0;
    if (argv[0] === "ps") stdout = o.liveStart ?? start;
    else if (argv[2] === "list") stdout = JSON.stringify({ windows: o.liveWindows ?? [target] });
    else if (argv[2] === "focused") stdout = JSON.stringify({ pid: 34, window: 51 });
    else if (argv[2] === "focus") { stdout = JSON.stringify(o.reply ?? { error: "failed" }); exit = 1; }
    else throw Error("unexpected command");
    return { argv, exit, stdout, stderr: "", signal: null, timedOut: false, ms: 2 };
  } };
  const observed = observeFocus(proc, kh, () => ({ runId: "run-45", restorePath }), (event, data) => { observations[event] = data; });
  const result = await observed.run([kh, "windows", "focus", "51"], { timeoutMs: 3000 }).catch(e => String(e));
  return { result, observations, focusCalls: issued.filter(a => a[2] === "focus").length };
}

test("an unknown or changed diagnostic VS Code target never reaches native focus", async () => {
  for (const setup of [{ entries: [] }, { entries: [entry] }, { entries: [entry, entry, processEntry] }, { missingFile: true }, { registeredRun: "previous" }, { entries: [{ ...entry, cameWithLaunch: true }] },
    { liveWindows: [] }, { liveWindows: [{ ...target, bundle: null }] }, { liveWindows: [{ ...target, pid: 35 }] },
    { liveWindows: [{ ...target, bundle: "com.apple.finder" }] }, { liveStart: "switch of process identity" }]) {
    const observed = await observe(setup);
    expect({ setup, calls: observed.focusCalls }).toEqual({ setup, calls: 0 });
    expect(String(observed.result)).toContain("refused");
  }
});

test("only a registered, still-owned canary is eligible beside VS Code", async () => {
  const bundle = "dev.diegorv.koko-e2e.window";
  const window = { ...target, bundle };
  const registry = createRegistry({
    runId: "run-45", clock: new FakeClock(Date.parse(start)), kh: { appList: async () => [] },
    persist: async () => {},
    proc: { spawned: 0, start() { throw new Error("unexpected child"); }, async run(argv) {
      return { argv, exit: 0, stdout: argv.includes("-A") ? "" : start, stderr: "", signal: null, timedOut: false, ms: 0 };
    } },
  });
  await registry.start();
  const owner = await registry.registerApp("koko-e2e-window", window.pid);
  if (!owner) throw new Error("Canary setup failed");
  await registry.registerWindow(owner, window.id, "sink", false);
  const entries = registry.entries();
  const result = await observe({ entries, liveWindows: [window] });
  expect(result.focusCalls).toBe(1);
  expect(result.observations["focus-return"]).toBeUndefined();
  for (const setup of [
    { entries: [], liveWindows: [window] },
    { entries: [], liveWindows: [{ ...window, bundle: "com.apple.finder" }] },
    { entries, liveWindows: [{ ...window, bundle: "com.apple.finder" }] },
    { entries, liveWindows: [{ ...window, pid: 999 }] },
    { entries, liveWindows: [window], liveStart: "Fri Nov 27 08:01:00 2026" },
    { entries, liveWindows: [window], registeredRun: "old" },
  ]) {
    const rejected = await observe(setup);
    expect({ setup, calls: rejected.focusCalls }).toEqual({ setup, calls: 0 });
  }
});

test("old nested and new flat receipts retain their distinct numeric deadline evidence", async () => {
  const old = await observe({ reply: { error: "failed", detail: { capMs: 2000, focused: { pid: 34, window: null, element: { pid: 34, window: 55, windowTitle: "private" } } } } });
  expect(old.focusCalls).toBe(1);
  expect(old.observations["focus-return"]).toMatchObject({ id: 51, frontPid: 34, frontAXWindow: null, systemAXPid: 34, systemAXWindow: 55, capMs: 2000 });
  const newer = await observe({ reply: { error: "failed", detail: { targetPID: 34, currentTargetPID: 35, frontPID: 35, axWindow: 53, cgWindow: 52, capMs: 2000, title: "private" } } });
  expect(newer.focusCalls).toBe(1);
  expect(newer.observations["focus-return"]).toMatchObject({ id: 51, targetPID: 34, currentTargetPID: 35, frontPid: 35, frontAXWindow: 53, frontAppFirstOnscreenCG: 52, capMs: 2000 });
  expect(newer.observations["focus-followup"]).toMatchObject({ frontPid: 34, frontAXWindow: 51, frontAppFirstOnscreenCG: 51 });
  expect(JSON.stringify([old.observations, newer.observations])).not.toContain("private");
});
