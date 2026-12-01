import { describe, expect, test } from "bun:test";
import { envelope } from "./fixtures/events";
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import type { ProcLogRecord } from "./core/proc";
import type { RunReport } from "./report/model";
import { fresh, nothing, pass, scenario, unsure, type T } from "./dsl/scenario";
import { liveRun, main } from "./run";
import type { SafetyPort } from "./safety/session";
import { answered, FakeMac, harnessPid, ownerSettings, ownerState } from "./safety/fake-mac";
import { khDisplays } from "./scenarios-test/fakes";
import { deskState, FakeDesk, mainKey } from "./safety/fake-desk";
import { runDir, setup } from "./safety/run-harness";
import { calmProbe } from "./safety/session-harness";
import build01 from "../scenarios/build/build-01-koko-starts-with-nothing.scenario";
import harness00 from "../scenarios/harness/harness-00-the-report-and-nothing-else.scenario";

const gate = "koko e2e: the live suite drives this Mac's desk. Set E2E_LIVE=1 to run it; a relay build never does. --list works without it.";
/** The four rows the session adds after each completed step, in order. */
const desk = ["desk.parked-not-visible", "desk.on-some-display", "desk.protected-apps-running", "desk.owner-windows-still"];
const deskPass = desk.map((n) => [n, "PASS"]);

/** A runner fixture that meets the daily catalogue's display precondition. */
function setupCatalogue() {
  const mac = new FakeMac();
  mac.koko.state = () => JSON.stringify(deskState());
  return setup(mac, (a) => a[1] === "displays" ? answered(JSON.stringify({ displays: khDisplays })) : undefined);
}

describe("run", () => {
  test("without E2E_LIVE=1 the run refuses with exit 2 and spawns nothing", async () => {
    for (const env of [{}, { E2E_LIVE: "0" }, { E2E_LIVE: "true" }]) {
      const h = setup();
      expect(await main(["--only", "harness-*"], env, h.deps)).toBe(2);
      expect(h.err).toEqual([gate]);
      expect(h.out).toEqual([]);
      expect(h.procs()).toBe(0);
      expect(h.builds()).toBe(0);
      expect(h.requests).toEqual([]);
      expect(existsSync(h.mac.paths.e2eRoot)).toBe(false);
    }
  });

  test("--list works without E2E_LIVE and lists every scenario in run order, harness-01 after harness-00 with start: fresh", async () => {
    const h = setup();
    expect(await main(["--list"], {}, h.deps)).toBe(0);
    expect(h.out).toEqual([
      "build-01\tkoko starts with nothing: two screens, nothing moves\ttags: build\tstart: nothing",
      "day-01\tMorning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50\ttags: day\tstart: after build-01",
      "day-02\tA focus hour with Claude alone, back to 50/50; docs in a second Chrome window on the big screen\ttags: day,full\tstart: after day-01",
      "day-03\tA call: WhatsApp and the shared Chrome page on the big screen, then everything goes home\ttags: day,full\tstart: after day-02",
      "day-04\tNotes on the laptop: KokoBrain and Claude side by side or stacked, Todoist in a corner, saved as a template\ttags: day,full\tstart: after day-03",
      "displays-01\tTwo screens all day: each switches on its own, a click on the big screen's desktop, Dev and the docs go down to the laptop and back\ttags: full\tstart: after day-03",
      "harness-00\tThe harness writes its report and touches nothing\ttags: harness\tstart: nothing",
      "harness-01\tThe owner's koko state is backed up, koko starts fresh, and the state comes back\ttags: harness\tstart: fresh",
      "presets-04\tPlanning in thirds: Halves → Thirds remap; a variant made before any window spreads them\ttags: presets,full,corners\tstart: after displays-01",
      "zones-01\tFiddling with the split: give Chrome 60 %, overshoot to the edge, resize from the outer edge, ⇧-resize\ttags: full\tstart: after day-02",
      "zones-02\tRearranging by hand on the laptop: swap sides, a third window arrives, stack it, float it, drop it on the menu bar\ttags: full\tstart: after day-04",
      "presets-01\tThe coding desk gets a review layout that pulls Chrome in, then goes back\ttags: presets,full\tstart: after zones-02",
      "presets-02\tMy own templates: save the code split, use it on the laptop, rename, overwrite\ttags: presets,full\tstart: after presets-01",
    ]);
    expect(h.requests).toEqual([]);
    expect(h.builds()).toBe(0);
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
    // The native helpers are built once, after the gate.
    expect(h.builds()).toBe(1);
    // The two git reads that name the run come first.
    expect(h.requests.slice(0, 2).map((r) => [r.cmd.join(" "), r.cwd])).toEqual([
      ["git rev-parse --short=7 HEAD", "/repo"],
      ["git status --porcelain --untracked-files=no", "/repo"],
    ]);
    // Every spawn is the session's own (git, preflight with koko's ping, state, 27 help probes and dry run,
    // the app list and ps reads of the skipped-quit check, the lock, caffeinate, the events log,
    // kh's release-all in the teardown); the scenario adds none.
    expect(h.spawned()).toBe(42);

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
    expect(md).toMatch(/✔ harness00\.c2 nothing-spawned: the step spawned no process: 41 spawned/);
    expect(md).toContain(`ℹ harness00.c3 run-folder: ${dir}`);
    expect(md).toMatch(/✔ never\.no-process: no process is spawned and no key, click or drag is posted: 41 spawned/);
    expect(md).toContain("## Works as built, maybe not as you expect\n\nNone in this run.");
    expect(md).toContain("- Owner windows not re-homed: none");
    expect(md).toContain("## Probe facts\n\nNone in this run.");
    expect(md).toContain(`## Teardown\n\n- ✔ modifiers and the mouse button released\n- ✔ caffeinate stopped\n- ✔ pending/ retired to ${join(h.mac.paths.done, "20261124-101500-abc1234")}`);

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

  test("every harness.ndjson line carries the wall-clock time of its start", async () => {
    const h = setup();
    expect(await main(["--only", "harness-00"], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    const lines = readFileSync(join(runDir(h.mac), "logs", "harness.ndjson"), "utf8").trim().split("\n").map((l) => JSON.parse(l) as { at: string; ms: number });
    for (const l of lines) expect(l.at).toMatch(/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$/);
    // The first git read starts when the run does, and was logged before the run folder existed.
    expect(lines[0]?.at).toBe(new Date(2026, 10, 24, 10, 15, 0).toISOString());
  });

  test("a poll that reads owner input once writes its numbers to harness.ndjson and does not stop the run", async () => {
    const h = setup();
    let reads = 0;
    h.deps.sessionProbe = {
      async read() {
        const calm = await calmProbe.read();
        // Preflight's read is calm; the watch's read takes 2 s and finds input 0.2 s old.
        if (++reads === 1) return calm;
        h.mac.clock.advance(2_000);
        return { ...calm, hidIdleS: 0.2 };
      },
    };
    expect(await main(["--only", "harness-00"], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    const lines = readFileSync(join(runDir(h.mac), "logs", "harness.ndjson"), "utf8").trim().split("\n").map((l) => JSON.parse(l) as Record<string, unknown>);
    const owner = lines.filter((l) => l.watch === "owner input");
    expect(owner).toHaveLength(1);
    const [line] = owner as { at: string; hidIdleS: number; now: number; suiteEnd: number; inFlight: number; ms: number }[];
    expect(line).toMatchObject({ hidIdleS: 0.2, suiteEnd: new Date(2026, 10, 24, 10, 15, 0).getTime(), inFlight: 0, ms: 2_000 });
    expect(line?.at).toBe(new Date((line?.now ?? 0) - 2_000).toISOString());
  });

  test("with E2E_LIVE=1 harness-01 backs up, starts koko fresh, passes and puts the owner's files back", async () => {
    const h = setup();
    expect(await main(["--only", "harness-01"], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    const json = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8")) as RunReport;
    expect(json.verdict).toBe("PASS");
    expect(json.scenarios[0]?.start).toEqual({ kind: "fresh", why: "koko restarted on an empty state" });
    expect(json.scenarios[0]?.steps.flatMap((st) => st.checks.map((c) => [c.name, c.status]))).toEqual([
      ["harness01.c1 backup-matches-manifest", "PASS"],
      ...deskPass,
      ["harness01.c2 koko-ready-and-trusted", "PASS"],
      ["harness01.c3 seeded-settings", "PASS"],
      ["harness01.c4 fresh-desk", "PASS"],
      ...deskPass,
    ]);
    expect(json.leftovers.restoreMismatch).toEqual([]);
    expect(json.teardown.every((l) => l.startsWith("✔"))).toBe(true);
    expect(h.mac.file("state.json")).toBe(ownerState);
    expect(h.mac.file("settings.json")).toBe(ownerSettings);
    expect(h.mac.koko.running).toBe(true);
  });

  test("with E2E_LIVE=1 the session records the owner's desk and its teardown re-homes it with the real drivers behind the real guard", async () => {
    const desk = new FakeDesk();
    desk.put(1, { key: 1, windowID: 11, pid: 501, bundleId: "com.apple.Terminal", app: "Terminal", title: "secret-title", zoneNumber: 1, display: mainKey });
    // The run's fresh koko shows the fresh desk; the owner's koko comes back with Terminal out of its zone.
    const owner = desk.state;
    const freshDesk = new FakeMac().koko.state();
    desk.mac.koko.state = () => (desk.mac.koko.launches === 1 ? freshDesk : JSON.stringify(owner));
    desk.mac.onArgv = (argv) => {
      if (argv[0] === "open" && argv[1] === desk.mac.paths.kokoApp && desk.mac.koko.launches === 1) {
        const term = owner.workspaces[0]?.windows[0];
        if (term !== undefined) Object.assign(term, { placement: "free", zone: null });
      }
    };
    const h = setup(desk.mac);
    expect(await main(["--only", "harness-01"], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    expect(desk.mutations()).toEqual(["zone 1 --window 1"]);
    const json = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8")) as RunReport;
    expect(json.teardown).toContain("✔ the owner's windows re-homed");
    expect(json.teardown).toContain('  zone Terminal window 1 into zone 1 of "Code": done');
    expect(json.leftovers.ownerWindowsNotRehomed).toEqual([]);
    expect(readFileSync(join(runDir(h.mac), "logs", "harness.ndjson"), "utf8")).not.toContain("secret-title");
  });

  test("with E2E_LIVE=1 koko's events log runs from after preflight to the end, and each scenario's slice is written beside the report", async () => {
    const h = setup();
    let loggedAt = 0;
    const logged = scenario({
      id: "x-01",
      title: "A step koko logs",
      story: "s",
      catches: "c",
      tags: ["harness"],
      start: nothing(),
      mayMove: [],
      context: () => ({}),
      steps: [
        {
          text: "press a hotkey",
          driver: "none",
          why: "w",
          async run() {
            h.mac.clock.advance(1_000);
            loggedAt = h.mac.clock.now();
            h.mac.logLine("hotkey switchToNumber 3");
          },
          checks: [{ name: "x01.c1 logged", expect: "koko logs the hotkey", kind: "unchanged", handledBy: /^hotkey switchToNumber 3$/, judge: async () => pass({ expected: "", actual: "", seenBy: "" }) }],
        },
      ],
      never: [],
      leaves: "l",
    });
    h.deps.loadScenarios = async () => [{ scenario: logged, file: "x.scenario.ts" }];
    expect(await main([], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    const argv = h.requests.map((r) => r.cmd.slice(r.cmd[0] === "log" ? 0 : 1, 3).join(" "));
    const stream = argv.indexOf("log stream --level");
    expect(stream).toBeGreaterThan(argv.indexOf("switch --json"));
    expect(stream).toBeLessThan(h.requests.findIndex((r) => r.cmd[0] === "caffeinate"));
    expect(h.mac.logStreams.map((s) => s.stopped)).toEqual([true]);

    const dir = runDir(h.mac);
    const json = JSON.parse(readFileSync(join(dir, "report.json"), "utf8")) as RunReport;
    expect(json.scenarios[0]?.events).toBe("logs/x-01.events.ndjson");
    expect(json.scenarios[0]?.steps[0]?.checks.map((c) => [c.name, c.status])).toEqual([["x01.c1 logged", "PASS"], ...deskPass]);
    const slice = readFileSync(join(dir, "logs", "x-01.events.ndjson"), "utf8");
    expect(slice).toBe(`${envelope("hotkey switchToNumber 3", h.mac.logTimestamp(loggedAt))}\n`);
    expect(readFileSync(join(dir, "report.md"), "utf8")).toContain("Events: [logs/x-01.events.ndjson](logs/x-01.events.ndjson)");
  });

  test("with no session probe given, the live run reads kh session for preflight and the owner watch, and its teardown releases kh's input", async () => {
    const h = setup();
    delete h.deps.sessionProbe;
    expect(await main(["--only", "harness-00"], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    const kh = h.requests.filter((r) => r.cmd[0]?.endsWith("/kh") === true).map((r) => r.cmd.slice(1).join(" "));
    expect(kh.filter((c) => c === "session").length).toBeGreaterThan(0);
    expect(kh.at(-1)).toBe("release-all");
    const json = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8")) as RunReport;
    expect(json.teardown[0]).toBe("✔ modifiers and the mouse button released");

    // kh session's facts are what preflight judges: a sleeping display refuses the run.
    const asleep = setup();
    delete asleep.deps.sessionProbe;
    asleep.mac.khSession.displayAsleep = { "1": false, "2": true };
    expect(await main(["--only", "harness-00"], { E2E_LIVE: "1" }, asleep.deps)).toBe(2);
    expect(asleep.err.join("\n")).toContain("- session:");
  });

  test("E2E_PAUSE_AFTER=backup pauses after the backup is in pending and before the fresh start, and any other value refuses", async () => {
    const h = setup();
    const seen: { line: string; backup: boolean; launches: number }[] = [];
    h.deps.out = (line) => void seen.push({ line, backup: existsSync(join(h.mac.paths.backup, "manifest.json")), launches: h.mac.koko.launches });
    const started = h.mac.clock.now();
    expect(await main(["--only", "harness-01"], { E2E_LIVE: "1", E2E_PAUSE_AFTER: "backup" }, h.deps)).toBe(0);
    expect(seen[0]).toEqual({ line: `paused after backup: pid ${harnessPid}`, backup: true, launches: 0 });
    // Nobody killed it: after the 120 s cap the run went on, started koko fresh and passed.
    expect(h.mac.clock.now() - started).toBeGreaterThanOrEqual(120_000);
    expect(h.mac.koko.launches).toBeGreaterThan(0);
    expect(JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8")).verdict).toBe("PASS");

    for (const value of ["fresh-start", "Backup", ""]) {
      const typo = setup();
      expect(await main(["--only", "harness-01"], { E2E_LIVE: "1", E2E_PAUSE_AFTER: value }, typo.deps)).toBe(2);
      expect(typo.err).toEqual([`koko e2e: E2E_PAUSE_AFTER takes only "backup", not ${JSON.stringify(value)}; nothing was changed.`]);
      expect(typo.requests).toEqual([]);
    }
  });

  test("the events log stops even when the session throws after it started", async () => {
    const h = setup();
    // Another run takes the lock between preflight and takeLock.
    h.mac.onArgv = (argv) => {
      if (argv[0] === "log") mkdirSync(h.mac.paths.pending, { recursive: true });
    };
    await expect(main(["--only", "harness-00"], { E2E_LIVE: "1" }, h.deps)).rejects.toThrow("exists without a lock");
    expect(h.mac.logStreams.map((s) => s.stopped)).toEqual([true]);
  });

  for (const mirrored of [false, true]) test(`the captured AW-main desk is admitted only with distinct screens (mirrored=${mirrored})`, async () => {
    const mac = new FakeMac();
    const desk = deskState();
    const [mb, aw] = desk.displays;
    Object.assign(mb!, { frame: { x: mirrored ? 0 : -1470, y: mirrored ? 0 : 711, width: 1470, height: 956 }, isMain: false, name: "Built-in Retina Display" });
    Object.assign(aw!, { frame: { x: 0, y: 0, width: 1920, height: 1080 }, isMain: true, name: "AW2724HF" });
    mac.koko.state = () => JSON.stringify(desk);
    const displays = khDisplays.map((d) => ({ ...d, main: !d.main, frame: { ...d.frame, x: d.main && !mirrored ? -1470 : 0, y: d.main && !mirrored ? 711 : 0 } }));
    const h = setup(mac, (a) => a[1] === "displays" ? answered(JSON.stringify({ displays })) : undefined);
    let entered = false;
    h.deps.loadScenarios = async () => [{ file: "fixture", scenario: scenario({
      id: "build-01", title: "Catalogue fixture", tags: [], story: "", catches: "", start: fresh(), never: [], leaves: "", mayMove: [], context: () => ({}),
      steps: [{ text: "enter", driver: "none", why: "", run: async () => { entered = true; }, checks: [] }],
    }) }];
    expect(await main(["--only", "build-01"], { E2E_LIVE: "1" }, h.deps)).toBe(mirrored ? 2 : 0);
    if (!mirrored) {
      expect(entered).toBe(true);
      expect(h.requests.some(({ cmd }) => cmd[0] === "displayplacer")).toBe(false);
      return;
    }
    expect(h.err.join("\n")).toContain("AW2724HF");
    expect(h.err.join("\n")).toContain("MacBook");
    expect(entered).toBe(false);
    expect(mac.koko.quits).toBe(0);
    expect(existsSync(mac.paths.e2eRoot)).toBe(false);
    expect(h.requests.some(({ cmd }) => ["caffeinate", "log", "open", "displayplacer"].includes(cmd[0]!) || ["release-all", "keys", "mouse", "export", "import"].includes(cmd[1] ?? ""))).toBe(false);
  });

  test("with E2E_LIVE=1 --profile quick runs the profile's scenarios to their cuts and report.json names the selection", async () => {
    const h = setupCatalogue();
    const ran: string[] = [];
    const fake = (id: string, cutInStep2: boolean) => {
      const step = (text: string) => ({ text, driver: "none" as const, why: "w", run: async () => void ran.push(`${id} ${text}`), checks: [] });
      const two = step("two");
      const cutTwo = {
        ...two,
        run: async (t: { cut(p: "quick"): void }) => {
          t.cut("quick");
          ran.push(`${id} two`);
        },
      };
      return scenario({
        id,
        title: `title of ${id}`,
        story: "s",
        catches: "c",
        tags: [],
        start: nothing(),
        mayMove: [],
        context: () => ({}),
        steps: [step("one"), cutInStep2 ? cutTwo : two, step("three")],
        never: [],
        leaves: "l",
      });
    };
    h.deps.loadScenarios = async () => [
      { scenario: fake("build-01", false), file: "b.scenario.ts" },
      { scenario: fake("day-01", true), file: "d.scenario.ts" },
    ];
    await main(["--profile", "quick"], { E2E_LIVE: "1" }, h.deps);
    expect(ran).toEqual(["build-01 one", "build-01 two", "build-01 three", "day-01 one"]);
    const json = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8")) as RunReport;
    expect(json.selection).toMatchObject({
      kind: "profile",
      profile: "quick",
      scenarios: [
        { id: "build-01", cut: null },
        { id: "day-01", cut: "quick" },
        { id: "koko-01", cut: "quick" },
      ],
    });
    expect(json.scenarios.map((s) => [s.id, s.status, s.cut ?? null, s.steps.length, s.reason])).toEqual([
      ["build-01", "PASS", null, 3, null],
      ["day-01", "PASS", "quick", 1, null],
      ["koko-01", "SKIP", null, 0, "not written yet (catalogue row 14)"],
    ]);
    expect(readFileSync(join(runDir(h.mac), "report.md"), "utf8")).toContain("- Selection: profile quick");
  });

  test("a koko that lacks a hard requirement refuses the run with the cli-evolution Issue that adds it", async () => {
    const h = setupCatalogue();
    h.mac.koko.missing = ["zone"];
    expect(await main([], { E2E_LIVE: "1" }, h.deps)).toBe(2);
    expect(h.err).toEqual([
      "koko e2e: preflight refused the run; nothing was changed.",
      "- koko-capabilities: the installed koko lacks `koko zone` (cli-evolution Issue 05 with 09). Fix: install a build that has it",
    ]);
  });

  test("a scenario whose needs.cli names a command the installed koko lacks is SKIP with the sentence that says so", async () => {
    const h = setupCatalogue();
    h.mac.koko.missing = ["seat"];
    const seats = scenario({
      id: "presets-02",
      title: "Seats",
      story: "s",
      catches: "c",
      tags: [],
      needs: { cli: ["seat"] },
      start: nothing(),
      mayMove: [],
      context: () => ({}),
      steps: [{ text: "seat", driver: "cli", why: "w", run: async () => {}, checks: [] }],
      never: [],
      leaves: "l",
    });
    h.deps.loadScenarios = async () => [{ scenario: seats, file: "p.scenario.ts" }];
    await main([], { E2E_LIVE: "1" }, h.deps);
    const json = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8")) as RunReport;
    expect(json.header.facts).toContain("koko lacks `koko seat` (cli-evolution Issue 13); the scenarios that need it SKIP");
    expect([json.scenarios[0]?.status, json.scenarios[0]?.reason]).toEqual(["SKIP", "the installed koko lacks `koko seat` (cli-evolution Issue 13); install a build that has it"]);
  });

  test("a live run gives every scenario step the koko, kh, apps, desktop, events and safety ports", async () => {
    const h = setup();
    let seen: string[] = [];
    const probe = scenario({
      id: "test-01",
      title: "Ports",
      story: "s",
      catches: "c",
      tags: [],
      start: nothing(),
      mayMove: [],
      context: () => ({}),
      steps: [{ text: "look", driver: "none", why: "w", run: async (t) => void (seen = Object.keys(t.ports).sort()), checks: [] }],
      never: [],
      leaves: "l",
    });
    h.deps.loadScenarios = async () => [{ scenario: probe, file: "t.scenario.ts" }];
    await main([], { E2E_LIVE: "1" }, h.deps);
    expect(seen).toEqual(["apps", "desktop", "events", "kh", "koko", "safety"]);
  });

  test("koko answering not_trusted mid-run stops the run: the next scenario is SKIP with the reason", async () => {
    const h = setup();
    h.mac.koko.reply = (args) => (args.join(" ") === "show-all --json" ? { exit: 4, stdout: '{"error":{"choices":[],"code":"not_trusted","message":"koko lost Accessibility"},"ok":false}\n' } : null);
    const showsAll = (id: string) =>
      scenario({
        id,
        title: "Show all",
        story: "s",
        catches: "c",
        tags: [],
        start: fresh(),
        mayMove: [],
        context: () => ({}),
        steps: [{ text: "show all", driver: "cli", why: "w", run: async (t) => void (await t.ports.koko?.showAll()), checks: [] }],
        never: [],
        leaves: "l",
      });
    h.deps.loadScenarios = async () => [
      { scenario: showsAll("x-01"), file: "x.scenario.ts" },
      { scenario: showsAll("x-02"), file: "x.scenario.ts" },
    ];
    expect(await main([], { E2E_LIVE: "1" }, h.deps)).toBe(1);
    const json = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8")) as RunReport;
    const why = "koko cannot go on (not_trusted): koko lost Accessibility";
    expect(json.scenarios.map((s) => s.status)).toEqual(["FAIL", "SKIP"]);
    expect(json.scenarios[0]?.steps[0]?.reason).toBe(why);
    expect(json.scenarios[1]?.reason).toBe(`run stopped: ${why}`);
    expect(h.mac.calls.filter((c) => c.slice(1).join(" ") === "show-all --json")).toHaveLength(1);
  });

  test("a refused preflight prints every refusal with its fix, exits 2 and writes no report", async () => {
    const h = setupCatalogue();
    // The owner's running Chrome is a test app, never a refusal.
    h.mac.chromeRunning = true;
    h.deps.sessionProbe = null;
    mkdirSync(h.mac.paths.e2eRoot, { recursive: true });
    writeFileSync(h.mac.paths.stop, "");
    expect(await main([], { E2E_LIVE: "1" }, h.deps)).toBe(2);
    expect(h.err).toEqual([
      "koko e2e: preflight refused the run; nothing was changed.",
      "- session: no session probe. Fix: build kh (Issue 04)",
      `- stop: a STOP file is waiting. Fix: remove ${h.mac.paths.stop}`,
    ]);
    expect(h.out).toEqual([]);
    expect(readdirSync(h.mac.paths.e2eRoot)).toEqual(["STOP"]);
  });

  test("the run id says nogit when git fails, and a dirty tree is reported", async () => {
    const h = setup();
    h.mac.git = { head: null, status: " M Package.swift\n" };
    expect(await main(["--only", "harness-00"], { E2E_LIVE: "1" }, h.deps)).toBe(0);
    const json = JSON.parse(readFileSync(join(h.mac.paths.runs, "20261124-101500-nogit", "report.json"), "utf8")) as RunReport;
    expect(json.header.git).toEqual({ sha: "nogit", dirty: true });
  });

  test("a live run's teardown quits an app the suite launched through the app driver behind the real guard", async () => {
    const h = setup();
    const pid = 4321;
    const lstart = "Tue Nov 24 10:20:00 2026";
    const code = await liveRun({
      deps: h.deps,
      selected: [],
      filters: [],
      async body(c) {
        h.mac.processes.set(pid, lstart);
        expect(await c.drivers.registry.registerApp("kitty", pid)).not.toBeNull();
        return [];
      },
    });
    expect(code).toBe(0);
    expect(h.mac.calls.map((a) => a.join(" "))).toContain(`kill -TERM ${pid}`);
    expect(h.mac.processes.has(pid)).toBe(false);
    const json = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8")) as RunReport;
    expect(json.teardown).toContain("✔ the apps the suite launched: 1 quit, 0 already gone");
    expect(json.leftovers.other).toEqual([]);
  });
});
describe("recovery in the published run result", () => {
  for (const fault of ["import", "release", "retire", "optional", "SIGINT", "SIGTERM", "owner"] as const) {
    test(`passing scenarios with ${fault} in recovery`, async () => {
      const h = setup();
      let signal: ((s: "SIGINT" | "SIGTERM") => Promise<void>) | undefined;
      h.deps.installSignals = (cb) => { signal = cb; };
      h.mac.onArgv = (a) => {
        if (a[1] === "release-all" && fault === "release") throw new Error("release interrupted");
        if (a[1] === "release-all" && (fault === "SIGINT" || fault === "SIGTERM")) void signal?.(fault);
      };
      h.mac.defaultsImportFailure = ["import", "SIGINT", "SIGTERM", "owner"].includes(fault);
      const result = await liveRun({
        deps: h.deps, selected: [scenario({ id: "pass", title: "Pass", story: "", catches: "", tags: [], start: fresh(), mayMove: [], context: () => ({}), steps: [], never: [], leaves: "" })],
        filters: [], body: async (c) => {
          if (fault === "retire") writeFileSync(h.mac.paths.done, "retirement refused");
          if (fault === "optional") await c.hooks.ports.safety!.persist({ kind: "tmpdir", path: h.mac.paths.kokoFolder });
          if (fault === "owner") c.owner.abort("owner input");
          return [{ id: "pass", title: "Pass", story: "", catches: "", tags: [], status: "PASS", ms: 1, start: { kind: "fresh", why: "" }, reason: null, never: [], steps: [], leaves: "", events: null }];
        },
      });
      const aborted = ["SIGINT", "SIGTERM", "owner"].includes(fault);
      const verdict = aborted ? "ABORTED" : fault === "retire" ? "CHECK" : fault === "optional" ? "PASS" : "FAIL";
      expect(result).toBe(fault === "SIGINT" ? 130 : fault === "SIGTERM" ? 143 : fault === "optional" ? 0 : 1);
      const json = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8"));
      const md = readFileSync(join(runDir(h.mac), "report.md"), "utf8");
      expect(json).toMatchObject({ verdict, scenarioVerdict: "PASS", counts: { PASS: 1, FAIL: 0 } });
      expect(json.abortReason).toBe(fault === "owner" ? "owner input" : aborted ? `received ${fault}` : null);
      const category = fault === "retire" ? "retirement" : fault === "optional" ? "optional" : "essential";
      expect(json.recovery).toContainEqual(expect.objectContaining({ category, status: "failed", action: expect.any(String) }));
      expect(md).toContain(`Verdict: **${verdict}**`);
      expect(md).toContain("Scenario verdict: **PASS**");
      expect(md).toContain(`${category}, failed`);
    });
  }
});

test("a scenario exception stays the first abort reason when SIGTERM arrives during failed release", async () => {
  const h = setup();
  let signal!: (s: "SIGTERM") => Promise<void>;
  h.deps.installSignals = (cb) => { signal = cb; };
  h.mac.onArgv = a => {
    if (a[1] === "release-all") { void signal("SIGTERM"); throw new Error("release failed"); }
  };
  expect(await liveRun({ deps: h.deps, filters: [], selected: [], body: async () => { throw new Error("scenario interrupted first"); } })).toBe(143);
  const report = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8"));
  expect(report).toMatchObject({ verdict: "ABORTED", abortReason: "scenario interrupted first" });
  expect(report.recovery).toContainEqual(expect.objectContaining({ stage: "release-input", status: "failed" }));
});

for (const complete of [false, true]) {
  test(`the runner verifies a ${complete ? "complete" : "partial"} release receipt after failed input`, async () => {
    const receipt = complete ? ["ctrl", "alt", "cmd", "shift", "mouse"] : ["ctrl"];
    const h = setup(new FakeMac(), (a) => a[1] === "mouse" ? answered('{"error":"input interrupted"}', 1)
      : a[1] === "release-all" ? answered(JSON.stringify({ released: receipt })) : undefined);
    const code = await liveRun({ deps: h.deps, selected: [], filters: [], body: async (c) => {
      await c.drivers.kh.movePointer({ x: 1, y: 1 }).catch(() => undefined);
      return [{ id: "pass", title: "Pass", story: "", catches: "", tags: [], status: "PASS", ms: 1, start: { kind: "nothing", why: "" }, reason: null, never: [], steps: [], leaves: "", events: null }];
    } });
    expect(code).toBe(complete ? 0 : 1);
    const dir = runDir(h.mac);
    const json = JSON.parse(readFileSync(join(dir, "report.json"), "utf8"));
    expect(json).toMatchObject({ verdict: complete ? "PASS" : "FAIL", counts: { PASS: 1 } });
    expect(json.recovery).toContainEqual(expect.objectContaining({ stage: "release-input", status: complete ? "complete" : "failed" }));
    expect(existsSync(h.mac.paths.pending)).toBe(!complete);
    if (!complete) {
      expect(readFileSync(join(dir, "report.md"), "utf8")).toContain("alt, cmd, shift, mouse");
      const pending = JSON.parse(readFileSync(h.mac.paths.restoreFile, "utf8"));
      expect(pending.progress.stages).toContainEqual(expect.objectContaining({ id: "release-input", state: "started" }));
    }
  });
}

for (const abort of [false, true]) {
  test(`a retained scenario port cannot register work during ${abort ? "aborted" : "normal"} teardown`, async () => {
    let port!: SafetyPort;
    const setting = { kind: "macos-setting", domain: "com.apple.WindowManager", key: "EnableTilingByEdgeDrag", type: "bool", prior: "1" } as const;
    const attempt = async () => { try { await port.persist(setting); return "admitted"; } catch { return "closed"; } };
    let late!: Promise<string>;
    const h = setup(new FakeMac(), (args) => {
      if (args[1] === "release-all") late = attempt();
      return undefined;
    });
    const code = await liveRun({ deps: h.deps, selected: [], filters: [], body: async (c) => {
      port = c.hooks.ports.safety!;
      if (abort) c.owner.abort("first");
      return [];
    } });
    expect(code).toBe(abort ? 1 : 0);
    expect(await late).toBe("closed");
    const archived = JSON.parse(readFileSync(join(h.mac.paths.done, "20261124-101500-abc1234", "restore.json"), "utf8"));
    expect(archived.entries).not.toContainEqual(setting);
    // Even when another run has reused pending/, the previous port cannot rewrite its restore file.
    mkdirSync(h.mac.paths.pending);
    writeFileSync(h.mac.paths.restoreFile, "next run's record");
    expect(await attempt()).toBe("closed");
    expect(readFileSync(h.mac.paths.restoreFile, "utf8")).toBe("next run's record");
  });
}

describe("the desk checks after each completed step", () => {
  const notes = { id: 900, pid: 950, bundle: "com.apple.Notes" };

  /** A scenario whose authored checks always pass; each step's `run` gets the FakeMac. */
  function deskScenario(id: string, steps: ((mac: FakeMac, t: T) => void | Promise<void>)[], over: { mayMove?: string[]; gateFails?: boolean; deskOff?: string; backup?: true; judging?: () => void } = {}) {
    let mac!: FakeMac;
    const s = scenario({
      id,
      title: "Desk",
      story: "s",
      catches: "c",
      tags: [],
      start: nothing(),
      mayMove: over.mayMove ?? [],
      ...(over.deskOff === undefined ? {} : { deskOff: over.deskOff }),
      ...(over.backup === undefined ? {} : { needs: { backup: over.backup } }),
      context: () => ({}),
      steps: steps.map((run, i) => ({
        text: `step ${i + 1}`,
        driver: "none" as const,
        why: "w",
        run: async (t: T) => run(mac, t),
        checks: [{ name: `${id.replace("-", "")}.c${i + 1} ok`, expect: "ok", gate: over.gateFails === true, judge: async () => (over.judging?.(), over.gateFails === true ? unsure({ expected: "", actual: "gate", seenBy: "the test" }) : pass({ expected: "", actual: "", seenBy: "the test" })) }],
      })),
      never: [],
      leaves: "l",
    });
    return { s, bind: (m: FakeMac) => void (mac = m) };
  }

  async function runDesk(scenarios: ReturnType<typeof deskScenario>[], reply?: (argv: string[]) => ReturnType<typeof answered> | undefined, prep?: (h: ReturnType<typeof setup>) => void) {
    const h = setup(new FakeMac(), reply);
    prep?.(h);
    requests = h.requests;
    h.mac.khWindows.push({ ...notes, frame: { x: 40, y: 60, w: 800, h: 500 } });
    for (const x of scenarios) x.bind(h.mac);
    h.deps.loadScenarios = async () => scenarios.map((x) => ({ scenario: x.s, file: "d.scenario.ts" }));
    const code = await main([], { E2E_LIVE: "1" }, h.deps);
    const json = JSON.parse(readFileSync(join(runDir(h.mac), "report.json"), "utf8")) as RunReport;
    return { h, code, json };
  }

  let requests: { cmd: string[] }[] = [];
  const moveNotes = (dx: number) => (mac: FakeMac) => void (mac.khWindows[0]!.frame = { x: 40 + dx, y: 60, w: 800, h: 500 });
  const rows = (json: RunReport, scenario = 0) => json.scenarios[scenario]?.steps.map((st) => st.checks.map((c) => [c.name, c.status]));

  test("an unowned window outside mayMove that moves 10 pt fails desk.owner-windows-still while the authored checks pass, and the failure reaches the run", async () => {
    const { h, code, json } = await runDesk([deskScenario("desk-01", [() => {}, moveNotes(10)])]);
    expect(rows(json)).toEqual([
      [["desk01.c1 ok", "PASS"], ...deskPass],
      [["desk01.c2 ok", "PASS"], ["desk.parked-not-visible", "PASS"], ["desk.on-some-display", "PASS"], ["desk.protected-apps-running", "PASS"], ["desk.owner-windows-still", "FAIL"]],
    ]);
    const still = json.scenarios[0]?.steps[1]?.checks.find((c) => c.name === "desk.owner-windows-still");
    expect(still?.actual).toContain("com.apple.Notes");
    expect(still?.actual).toContain("window 900");
    expect(json.scenarios[0]?.status).toBe("FAIL");
    expect(json.verdict).toBe("FAIL");
    expect(code).toBe(1);
    expect(json.teardown.every((l) => l.startsWith("✔"))).toBe(true);
    // Title-free: the desk reads kh windows without --titles.
    expect(h.requests.filter((r) => r.cmd[1] === "windows" && r.cmd[2] === "list").every((r) => !r.cmd.includes("--titles"))).toBe(true);
  });

  test("the same move inside mayMove passes, and a move of exactly 2 pt passes", async () => {
    const allowed = await runDesk([deskScenario("desk-01", [() => {}, moveNotes(10)], { mayMove: [notes.bundle] })]);
    expect(allowed.json.scenarios[0]?.status).toBe("PASS");
    expect(allowed.code).toBe(0);
    const tiny = await runDesk([deskScenario("desk-01", [() => {}, moveNotes(2)])]);
    expect(rows(tiny.json)?.[1]).toContainEqual(["desk.owner-windows-still", "PASS"]);
    expect(tiny.code).toBe(0);
  });

  test("desk history does not carry across scenarios", async () => {
    const { json, code } = await runDesk([deskScenario("desk-01", [() => {}]), deskScenario("desk-02", [moveNotes(10)])]);
    expect(rows(json, 1)).toEqual([[["desk02.c1 ok", "PASS"], ...deskPass]]);
    expect(code).toBe(0);
  });

  test("a skipped step takes no desk sample", async () => {
    const { h, json } = await runDesk([deskScenario("desk-01", [() => {}, () => {}], { gateFails: true })]);
    expect(json.scenarios[0]?.steps.map((st) => st.status)).toEqual(["CHECK", "SKIP"]);
    expect(rows(json)?.[1]).toEqual([["desk01.c2 ok", "SKIP"]]);
    expect(h.requests.filter((r) => r.cmd[1] === "windows" && r.cmd[2] === "list")).toHaveLength(1);
  });

  test("a reader error gives CHECK rows naming the reader, and the run goes on", async () => {
    const { json, code } = await runDesk([deskScenario("desk-01", [() => {}]), deskScenario("desk-02", [() => {}])], (a) =>
      a[1] === "windows" && a[2] === "list" ? answered('{"error":"no window server"}', 1) : undefined);
    for (const i of [0, 1]) {
      const checks = json.scenarios[i]?.steps[0]?.checks ?? [];
      expect(checks.map((c) => [c.name, c.status])).toEqual([[`desk0${i + 1}.c1 ok`, "PASS"], ...desk.map((n) => [n, "CHECK"])]);
      expect(checks[1]?.seenBy).toBe("kh windows list");
      expect(checks[1]?.actual).toContain("no window server");
    }
    expect(json.verdict).toBe("CHECK");
    expect(code).toBe(1);
  });

  test("a stop latched while the authored checks are judged takes no desk sample", async () => {
    let signal: ((s: "SIGINT" | "SIGTERM") => Promise<void>) | undefined;
    let mark = 0;
    const judging = () => { mark = requests.length; void signal?.("SIGINT"); };
    const { h, json } = await runDesk([deskScenario("desk-01", [() => {}], { judging })], undefined, (h) => { h.deps.installSignals = (cb) => { signal = cb; }; });
    expect(json.abortReason).toBe("received SIGINT");
    expect(rows(json)).toEqual([[["desk01.c1 ok", "PASS"]]]);
    const after = h.requests.slice(mark).map((r) => r.cmd.slice(1).join(" "));
    expect(after.filter((a) => a === "state" || a.startsWith("windows") || a === "displays")).toEqual([]);
  });

  test("a scenario with deskOff takes no desk sample, even with koko quit on purpose, and says why once; harness-00 and build-01 are off", async () => {
    // The requests from step 1's start to step 3's start hold the samples steps 1 and 2 would take.
    const marks: number[] = [];
    const quit = (_mac: FakeMac, t: T) => (marks.push(requests.length), t.ports.safety!.freshStart({ launch: false }));
    const mark = () => void marks.push(requests.length);
    const { h, code, json } = await runDesk([deskScenario("desk-01", [quit, () => {}, mark], { deskOff: "koko is quit on purpose", backup: true })]);
    expect(code).toBe(0);
    expect(rows(json)).toEqual([[["desk01.c1 ok", "PASS"]], [["desk01.c2 ok", "PASS"]], [["desk01.c3 ok", "PASS"]]]);
    expect(json.scenarios[0]?.steps.map((st) => st.notes)).toEqual([["desk checks off: koko is quit on purpose"], [], []]);
    const during = h.requests.slice(marks[0], marks[1]).map((r) => r.cmd.slice(1).join(" "));
    expect(during.filter((a) => a === "state" || a.startsWith("windows") || a === "displays")).toEqual([]);
    expect(harness00.deskOff).toBeDefined();
    expect(build01.deskOff).toBeDefined();
  });
});
