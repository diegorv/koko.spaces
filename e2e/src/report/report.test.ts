import { describe, expect, test } from "bun:test";
import { existsSync, lstatSync, mkdtempSync, readFileSync, readlinkSync, statSync, symlinkSync, mkdirSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { renderJson } from "./json";
import { renderMarkdown } from "./markdown";
import { makeReport, runVerdict, type CheckResult, type ScenarioResult, type StepResult } from "./model";
import { writeReport } from "./write";
import { FakeDesk, mainKey } from "../safety/fake-desk";
import { recordOwnerDesk, runRehome } from "../safety/rehome";

const check = (o: Partial<CheckResult> & Pick<CheckResult, "name" | "status">): CheckResult => ({
  expect: "it holds",
  expected: "e",
  actual: "a",
  seenBy: "s",
  facts: [],
  ...o,
});

const step = (o: Partial<StepResult> & Pick<StepResult, "n" | "status">): StepResult => ({
  text: `step ${o.n}`,
  driver: "cli",
  why: `reason ${o.n}`,
  ms: 100,
  checks: [],
  notes: [],
  ...o,
});

const scenarioResult = (o: Partial<ScenarioResult> & Pick<ScenarioResult, "id" | "status">): ScenarioResult => ({
  title: `title of ${o.id}`,
  story: "a story",
  catches: "a bug",
  tags: ["t"],
  ms: 1_500,
  start: { kind: "nothing", why: "nothing to build" },
  reason: null,
  never: ["no Herdr key", "no T3 quit"],
  steps: [],
  leaves: "the desk",
  events: null,
  ...o,
});

const failing = scenarioResult({
  id: "day-01",
  status: "FAIL",
  start: { kind: "rebuilt", why: "rebuilt, because build-01 failed" },
  steps: [
    step({
      n: 1,
      status: "FAIL",
      text: "Snap GitHub Desktop into zone 2 with ⌃⌥⌘F2",
      driver: "hotkey",
      why: "the owner's own move",
      settle: { kind: "frames", ms: 410, capped: false },
      checks: [
        check({ name: "day01.c1 gh-in-zone-2", status: "PASS", expect: "GitHub Desktop fills zone 2", actual: "x 718, w 942", tolerance: "±2 pt" }),
        check({
          name: "day01.c2 stack-of-two",
          status: "FAIL",
          expect: "zone 2 holds GitHub Desktop and VS Code",
          expected: "VS Code at y 84",
          actual: "VS Code at y 54",
          seenBy: "AX frame of window 41234",
          shot: "shots/day-01-c2.png",
        }),
        check({
          name: "day01.c3 dock-click",
          status: "CHECK",
          expect: "a Dock click switches the MacBook",
          expected: "MacBook switched",
          actual: "not seen",
          seenBy: "events log",
          asBuilt: "docs/spec/displays.md#Dock clicks",
        }),
        check({ name: "day01.c4 note", status: "INFO", actual: "rev 31" }),
      ],
      notes: ["koko logged: switch 2 on AW"],
    }),
    step({ n: 2, status: "SKIP", reason: "because step 1 failed", checks: [check({ name: "day01.c5 x", status: "SKIP", reason: "because step 1 failed" })] }),
  ],
});
const passing = scenarioResult({
  id: "build-01",
  status: "PASS",
  steps: [step({ n: 1, status: "PASS", checks: [check({ name: "build01.c1 ok", status: "PASS", asBuilt: "docs/spec/x.md" })] })],
});

const model = (scenarios: ScenarioResult[], abortReason: string | null = null) =>
  makeReport({
    runId: "20261124-101500-abc1234",
    startedAt: Date.UTC(2026, 10, 24, 10, 15, 0),
    finishedAt: Date.UTC(2026, 10, 24, 10, 16, 3),
    git: { sha: "abc1234", dirty: true },
    filters: ["--only day-*"],
    scenarios,
    abortReason,
  });

describe("report", () => {
  test("the JSON report parses back to the same model", () => {
    const m = model([passing, failing]);
    expect(JSON.parse(renderJson(m))).toEqual(m);
    expect(renderJson(m).endsWith("}\n")).toBe(true);
    expect(m.schema).toBe(1);
    expect(m.counts).toEqual({ PASS: 1, FAIL: 1, CHECK: 0, SKIP: 0, INFO: 0 });
  });

  test("the report header and report.json name the selection", () => {
    const byProfile = model([passing]);
    byProfile.selection = {
      kind: "profile",
      profile: "quick",
      issue: null,
      line: null,
      scenarios: [
        { id: "build-01", cut: null },
        { id: "day-01", cut: "quick" },
      ],
    };
    expect(renderMarkdown(byProfile)).toContain("\n- Selection: profile quick\n");
    expect(JSON.parse(renderJson(byProfile)).selection).toEqual({
      kind: "profile",
      profile: "quick",
      issue: null,
      line: null,
      scenarios: [
        { id: "build-01", cut: null },
        { id: "day-01", cut: "quick" },
      ],
    });

    const byIssue = model([passing]);
    const issue = ".scratch/real-e2e/issues/10-day-02.md";
    byIssue.selection = { kind: "issue", profile: null, issue, line: "E2E: quick, day-02", scenarios: [{ id: "day-02", cut: null }] };
    expect(renderMarkdown(byIssue)).toContain(`\n- Selection: Issue ${issue} (E2E: quick, day-02)\n`);
    expect(JSON.parse(renderJson(byIssue)).selection).toEqual({ kind: "issue", profile: null, issue, line: "E2E: quick, day-02", scenarios: [{ id: "day-02", cut: null }] });
    expect(byIssue.schema).toBe(1);

    // A report with no selection (the probe run's) has no Selection line.
    expect(renderMarkdown(model([passing]))).not.toContain("Selection:");
  });

  test("the Markdown report opens with the verdict and the summary table, then one section per scenario", () => {
    const md = renderMarkdown(model([passing, failing]));
    const lines = md.split("\n");
    expect(lines[0]).toBe("# koko e2e run 20261124-101500-abc1234");
    expect(md).toContain("Verdict: **FAIL**, 2 scenarios: 1 PASS, 1 FAIL, 0 CHECK, 0 SKIP, in 63.0 s");
    expect(md).toContain("- Git: abc1234 (dirty)");
    expect(md).toContain("- Filters: --only day-*");
    expect(md).toContain("| Scenario | Title | Result | Checks ✔/✘/? | Time |");
    expect(md).toContain("| build-01 | title of build-01 | PASS | 1/0/0 | 1.5 s |");
    expect(md).toContain("| day-01 | title of day-01 | FAIL | 1/1/1 | 1.5 s |");
    const order = ["## Summary", "## build-01: title of build-01", "## day-01: title of day-01", "## Works as built, maybe not as you expect", "## Leftovers", "## Probe facts", "## Teardown"];
    const at = order.map((h) => lines.indexOf(h));
    expect(at.every((i) => i > 0)).toBe(true);
    expect([...at].sort((a, b) => a - b)).toEqual(at);
    expect(md).toContain("Story: a story");
    expect(md).toContain("Catches: a bug");
    expect(md).toContain("Start: rebuilt, because build-01 failed");
    expect(md).toContain("Never: no Herdr key; no T3 quit");
    expect(md).toContain("1. Snap GitHub Desktop into zone 2 with ⌃⌥⌘F2 (hotkey: the owner's own move), FAIL, settled in 410 ms");
    expect(md).toContain("2. step 2 (cli: reason 2), SKIP, because step 1 failed");
    expect(md).toContain("✔ day01.c1 gh-in-zone-2: GitHub Desktop fills zone 2: x 718, w 942 (±2 pt)");
    expect(md).toContain("ℹ day01.c4 note: rev 31");
    expect(md).toContain("– day01.c5 x: skipped, because step 1 failed");
    expect(md).toContain("[screenshot](shots/day-01-c2.png)");
    expect(md).toContain("koko logged: switch 2 on AW");
    expect(md).toContain("Leaves: the desk");
  });

  test("a | in a summary-table cell is escaped so the table keeps its columns", () => {
    const md = renderMarkdown(model([scenarioResult({ id: "x-01", status: "PASS", title: "zone 1 | zone 2" })]));
    expect(md).toContain("| x-01 | zone 1 \\| zone 2 | PASS | 0/0/0 | 1.5 s |");
  });

  test("a failed or unsure check prints expected, actual and seen by on three lines", () => {
    const lines = renderMarkdown(model([failing])).split("\n");
    for (const [head, expected, actual, seenBy] of [
      ["✘ day01.c2 stack-of-two: zone 2 holds GitHub Desktop and VS Code", "VS Code at y 84", "VS Code at y 54", "AX frame of window 41234"],
      ["? day01.c3 dock-click: a Dock click switches the MacBook", "MacBook switched", "not seen", "events log"],
    ] as const) {
      const i = lines.findIndex((l) => l.includes(head));
      expect(i).toBeGreaterThan(0);
      const detail = lines.slice(i + 1, i + 6).map((l) => l.trim());
      expect(detail).toContain(`expected  ${expected}`);
      expect(detail).toContain(`actual    ${actual}`);
      expect(detail).toContain(`seen by   ${seenBy}`);
      expect(detail.indexOf(`expected  ${expected}`) + 1).toBe(detail.indexOf(`actual    ${actual}`));
      expect(detail.indexOf(`actual    ${actual}`) + 1).toBe(detail.indexOf(`seen by   ${seenBy}`));
    }
  });

  test("as-built checks are listed again under Works as built, maybe not as you expect, each with its spec reference", () => {
    const m = model([passing, failing]);
    expect(m.asBuilt).toEqual([
      { scenario: "build-01", check: "build01.c1 ok", expect: "it holds", actual: "a", ref: "docs/spec/x.md", status: "PASS" },
      {
        scenario: "day-01",
        check: "day01.c3 dock-click",
        expect: "a Dock click switches the MacBook",
        actual: "not seen",
        ref: "docs/spec/displays.md#Dock clicks",
        status: "CHECK",
      },
    ]);
    const md = renderMarkdown(m);
    const section = md.slice(md.indexOf("## Works as built, maybe not as you expect"), md.indexOf("## Leftovers"));
    expect(section).toContain("- build-01 build01.c1 ok: it holds: a. As built: docs/spec/x.md (PASS)");
    expect(section).toContain("- day-01 day01.c3 dock-click: a Dock click switches the MacBook: not seen. As built: docs/spec/displays.md#Dock clicks (CHECK)");
    const none = renderMarkdown(model([scenarioResult({ id: "harness-00", status: "PASS" })]));
    expect(none).toContain("## Works as built, maybe not as you expect\n\nNone in this run.");
  });

  test("the leftovers, probe facts and teardown sections say none when empty", () => {
    const md = renderMarkdown(model([passing]));
    const tail = md.slice(md.indexOf("## Leftovers"));
    for (const label of ["Owner windows not re-homed", "Apps not relaunched", "Settings not restored", "Restore mismatch", "Other"]) {
      expect(tail).toContain(`- ${label}: none`);
    }
    expect(tail).toContain("## Probe facts\n\nNone in this run.");
    expect(tail).toContain("## Teardown\n\nNone in this run.");
  });

  test("the run verdict is FAIL with any FAIL, CHECK with any CHECK and no FAIL, ABORTED when stopped, else PASS", () => {
    const s = (status: ScenarioResult["status"]) => scenarioResult({ id: "x-01", status });
    expect(runVerdict([s("PASS"), s("CHECK"), s("FAIL")], false)).toBe("FAIL");
    expect(runVerdict([s("PASS"), s("CHECK"), s("SKIP")], false)).toBe("CHECK");
    expect(runVerdict([s("PASS"), s("SKIP"), s("INFO")], false)).toBe("PASS");
    expect(runVerdict([s("PASS")], true)).toBe("ABORTED");
    expect(runVerdict([], false)).toBe("PASS");
    const aborted = model([s("PASS")], "owner input");
    expect([aborted.verdict, aborted.abortReason]).toEqual(["ABORTED", "owner input"]);
  });

  test("writing a report creates report.md, report.json, logs and shots in the run folder and points the latest link at it", () => {
    const root = mkdtempSync(join(tmpdir(), "koko-e2e-report-"));
    const runsRoot = join(root, "runs");
    const latestLink = join(root, "out", "latest");
    mkdirSync(join(root, "out"));
    symlinkSync(join(root, "old-run"), latestLink);
    const m = model([passing]);
    const written = writeReport(m, { runsRoot, latestLink });
    const dir = join(runsRoot, m.runId);
    expect(written).toEqual({ dir, md: join(dir, "report.md"), json: join(dir, "report.json") });
    expect(readFileSync(join(dir, "report.md"), "utf8")).toBe(renderMarkdown(m));
    expect(JSON.parse(readFileSync(join(dir, "report.json"), "utf8"))).toEqual(m);
    expect(statSync(join(dir, "logs")).isDirectory()).toBe(true);
    expect(statSync(join(dir, "shots")).isDirectory()).toBe(true);
    expect(lstatSync(latestLink).isSymbolicLink()).toBe(true);
    expect(readlinkSync(latestLink)).toBe(dir);
    expect(existsSync(join(latestLink, "report.md"))).toBe(true);
  });

  test("ownerWindowsNotRehomed lines from re-homing render in the Markdown and the JSON from one model, with no window title", async () => {
    const d = new FakeDesk();
    const titles = ["secret-term-title", "secret-code-title", "secret-chat-title"];
    d.put(1, { key: 1, windowID: 11, pid: 501, bundleId: "com.apple.Terminal", app: "Terminal", title: titles[0], zoneNumber: 1, display: mainKey });
    d.put(3, { key: 41, windowID: 4100, pid: 700, bundleId: "com.microsoft.VSCode", app: "Visual Studio Code", title: titles[1], zoneNumber: 2 });
    d.put(4, { key: 60, windowID: 6000, pid: 900, bundleId: "net.whatsapp.WhatsApp", app: "WhatsApp", title: titles[2] });
    const record = await recordOwnerDesk(d.koko(), d.kh, d.mac.clock);
    for (const w of d.state.workspaces) w.windows = [];
    // Terminal survived but lost its zone, and koko refuses it; VS Code was not relaunched; WhatsApp came back.
    d.put(1, { key: 1, windowID: 11, pid: 501, bundleId: "com.apple.Terminal", app: "Terminal", title: titles[0], display: mainKey });
    d.put(2, { key: 160, windowID: 16000, pid: 1900, bundleId: "net.whatsapp.WhatsApp", app: "WhatsApp", title: "WhatsApp (2)" });
    d.refuse = (args) => (args[0] === "zone" ? { code: "refused", message: "Zone 1 is held", exit: 4 } : null);
    const out = await runRehome({ koko: d.koko(), kh: d.kh, clock: d.mac.clock }, record, [{ app: "whatsapp", bundleId: "net.whatsapp.WhatsApp" }]);
    expect(out.notRehomed).toEqual([
      "Visual Studio Code: want zone 2 of Dev, have no window (window gone)",
      "Terminal: want zone 1 of Code, have free in Code (koko refused: Zone 1 is held)",
    ]);

    const m = model([passing]);
    m.leftovers.ownerWindowsNotRehomed = out.notRehomed;
    m.teardown = out.teardown;
    const md = renderMarkdown(m);
    const json = renderJson(m);
    expect(md).toContain(`- Owner windows not re-homed: ${out.notRehomed.join("; ")}`);
    expect((JSON.parse(json) as typeof m).leftovers.ownerWindowsNotRehomed).toEqual(out.notRehomed);
    expect(md).toContain('- send WhatsApp window 160 to "Notes": done');
    // Every argv the run would log to harness.ndjson, as proc logs it.
    const ndjson = d.mac.calls.map((argv) => JSON.stringify({ argv })).join("\n");
    for (const title of titles) {
      expect(md).not.toContain(title);
      expect(json).not.toContain(title);
      expect(ndjson).not.toContain(title);
    }
  });
});
