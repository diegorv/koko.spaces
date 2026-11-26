import { describe, expect, test } from "bun:test";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { Proc } from "./core/proc";
import { nothing, pass, scenario, type Scenario } from "./dsl/scenario";
import { main, type MainDeps, type ScenarioEntry } from "./run";
import { e2eLine, parseArgs, planLines, planOf, UsageError, withNotWritten } from "./selection";

const sc = (id: string, tags: string[] = []): Scenario =>
  scenario({
    id,
    title: `title of ${id}`,
    story: "s",
    catches: "c",
    tags,
    start: nothing(),
    mayMove: [],
    context: () => ({}),
    steps: [{ text: "one", driver: "none", why: "w", run: async () => {}, checks: [{ name: `${id.replace("-", "")}.c1 ok`, expect: "ok", judge: async () => pass({ expected: "", actual: "", seenBy: "" }) }] }],
    never: [{ name: "n", text: "n" }],
    leaves: "l",
  });

const written = ["build-01", "day-01", "day-02", "koko-01"].map((id) => sc(id));

/** A repo root holding one Issue file with `body`. */
function issue(body: string): { root: string; path: string } {
  const root = mkdtempSync(join(tmpdir(), "koko-e2e-issue-"));
  writeFileSync(join(root, "17-x.md"), body);
  return { root, path: "17-x.md" };
}

const planOfIssue = (body: string, all = written) => {
  const i = issue(body);
  return planOf(parseArgs(["--issue", i.path]), all, i.root);
};
const usageOf = (f: () => unknown): string => {
  try {
    f();
  } catch (e) {
    if (e instanceof UsageError) return e.message;
    throw e;
  }
  throw new Error("no usage error");
};
const ids = (p: ReturnType<typeof planOf>) => p.selection.scenarios.map((s) => [s.id, s.cut]);

/** `main` with a fake scenario list and a proc that counts every call. */
function harness(entries: Scenario[], repoRoot = "/repo") {
  const out: string[] = [];
  const err: string[] = [];
  let calls = 0;
  const deps: MainDeps = {
    loadScenarios: async () => entries.map((scenario): ScenarioEntry => ({ scenario, file: `scenarios/x/${scenario.id}-x.scenario.ts` })),
    proc: () => {
      calls++;
      return {} as Proc;
    },
    ensureNative: async () => void calls++,
    installSignals: () => void calls++,
    repoRoot,
    out: (l) => void out.push(l),
    err: (l) => void err.push(l),
  };
  return { deps, out, err, calls: () => calls };
}

describe("selection", () => {
  test("an E2E line of profiles and ids gives their union in catalogue order, without duplicates", () => {
    const p = planOfIssue("# 10\n\nE2E: day-02, quick\n");
    expect(ids(p)).toEqual([
      ["build-01", null],
      ["day-01", "quick"],
      ["day-02", null],
      ["koko-01", "quick"],
    ]);
    expect(p.selection).toMatchObject({ kind: "issue", profile: null, issue: "17-x.md", line: "E2E: day-02, quick" });
    expect(p.scenarios.map((s) => s.id)).toEqual(["build-01", "day-01", "day-02", "koko-01"]);
    expect([...p.cuts]).toEqual(["day-01", "koko-01"]);
    expect(ids(planOfIssue("E2E: quick, build-01,quick ,day-02,day-02\n"))).toEqual(ids(p));
  });

  test("a scenario named on its own runs in full even when quick also names it", () => {
    const p = planOfIssue("E2E: quick, day-01\n");
    expect(ids(p)).toEqual([
      ["build-01", null],
      ["day-01", null],
      ["koko-01", "quick"],
    ]);
    expect([...p.cuts]).toEqual(["koko-01"]);
    // `day` runs every quick row in full.
    expect(ids(planOfIssue("E2E: quick, day\n")).every(([, cut]) => cut === null)).toBe(true);
  });

  test("an unknown token is a usage error that names it and lists the valid tokens", () => {
    const message = usageOf(() => planOfIssue("E2E: quick, day-6\n"));
    expect(message).toContain('unknown token "day-6"');
    expect(message).toContain("17-x.md line 1");
    expect(message).toContain("quick, day, full, build-01, day-01, day-02, zones-01");
    expect(message).toContain("displays-02");
  });

  test("an empty token, no E2E line and two E2E lines are usage errors, each naming the file", () => {
    const empty = usageOf(() => planOfIssue("E2E: quick,,day-02\n"));
    expect(empty).toContain("17-x.md line 1 has an empty token");
    expect(usageOf(() => planOfIssue("E2E:\n"))).toContain("empty token");
    const none = usageOf(() => planOfIssue("# 10\n\n- [ ] E2E: quick\n  E2E: day-02\n"));
    expect(none).toContain("17-x.md has no E2E: line");
    const two = usageOf(() => planOfIssue("# 10\n\nE2E: quick\ntext\nE2E: day-02\n"));
    expect(two).toContain("17-x.md has 2 E2E: lines, on lines 3, 5");
    expect(usageOf(() => planOf(parseArgs(["--issue", "nope.md"]), written, "/repo"))).toContain("--issue nope.md: no such file");
    const dir = issue("E2E: quick\n").root;
    expect(usageOf(() => planOf(parseArgs(["--issue", dir]), written, dir))).toBe(`koko e2e: --issue ${dir}: not a file.`);
  });

  test("an E2E line under ## Comments is ignored", () => {
    expect(usageOf(() => planOfIssue("# 10\n\ntext\n\n## Comments\n\nE2E: quick\n"))).toContain("no E2E: line");
    expect(ids(planOfIssue("# 10\n\nE2E: day-02\n\n## Comments\n\nE2E: quick\n"))).toEqual([["day-02", null]]);
  });

  test("a catalogue id with no scenario file is a usage error under --issue and a SKIP not written yet under --profile", () => {
    expect(usageOf(() => planOfIssue("E2E: day-03\n"))).toBe("koko e2e: day-03 is in the catalogue but has no scenario file yet.");
    expect(usageOf(() => planOf(parseArgs(["--only", "day-03"]), written, "/repo"))).toBe("koko e2e: day-03 is in the catalogue but has no scenario file yet.");
    // A profile inside the line still runs: its rows with no file are a SKIP.
    const quickOnly = planOfIssue("E2E: quick, day-01\n", written.filter((s) => s.id !== "koko-01"));
    expect(planLines(quickOnly).find((l) => l.startsWith("koko-01"))).toContain("SKIP not written yet (catalogue row 14)");

    const day = planOf(parseArgs(["--profile", "day"]), written, "/repo");
    expect(ids(day)).toEqual(["build-01", "day-01", "day-02", "day-03", "day-04", "day-05", "koko-01"].map((id) => [id, null]));
    expect(day.scenarios.map((s) => s.id)).toEqual(["build-01", "day-01", "day-02", "koko-01"]);
    expect(planLines(day).filter((l) => l.includes("SKIP"))).toEqual([
      `day-03\tA call: WhatsApp and the shared Chrome page on the big screen, then everything goes home\t5 min\tSKIP not written yet (catalogue row 5)`,
      `day-04\tNotes on the laptop: KokoBrain and Claude side by side or stacked, Todoist in a corner, saved as a template\t5 min\tSKIP not written yet (catalogue row 6)`,
      `day-05\tEvening: find everything, minimize and hide, tidy up the call workspace, quit the day's apps and koko\t4 min\tSKIP not written yet (catalogue row 13)`,
    ]);
    const ran = day.scenarios.map((s) => ({ id: s.id, status: "PASS" }) as never);
    const results = withNotWritten(day.rows ?? [], ran);
    expect(results.map((r) => [r.id, r.status, r.reason ?? null])).toEqual([
      ["build-01", "PASS", null],
      ["day-01", "PASS", null],
      ["day-02", "PASS", null],
      ["day-03", "SKIP", "not written yet (catalogue row 5)"],
      ["day-04", "SKIP", "not written yet (catalogue row 6)"],
      ["day-05", "SKIP", "not written yet (catalogue row 13)"],
      ["koko-01", "PASS", null],
    ]);
  });

  test("--tag narrows a profile, and --only and no selection keep Issue 01's order", () => {
    const tagged = [sc("build-01", ["build"]), sc("day-01", ["day"]), sc("harness-00", ["harness"])];
    expect(ids(planOf(parseArgs(["--profile", "quick", "--tag", "day"]), tagged, "/repo"))).toEqual([["day-01", "quick"]]);
    const all = planOf(parseArgs([]), tagged, "/repo");
    expect([all.selection.kind, all.rows, ids(all)]).toEqual(["all", null, [["build-01", null], ["day-01", null], ["harness-00", null]]]);
    const only = planOf(parseArgs(["--only", "day-*", "--only", "harness-00"]), tagged, "/repo");
    expect([only.selection.kind, ids(only)]).toEqual(["only", [["day-01", null], ["harness-00", null]]]);
  });

  test("two of --profile, --issue and --only are a usage error, and --profile nope is one", async () => {
    const cases: [string[], string][] = [
      [["--profile", "quick", "--issue", "x.md"], "--profile and --issue cannot be combined"],
      [["--only", "day-01", "--profile", "day"], "--only and --profile cannot be combined"],
      [["--issue", "x.md", "--only", "day-01", "--list"], "--issue and --only cannot be combined"],
      [["--profile", "quick", "--profile", "day"], "--profile is given twice"],
      [["--profile", "nope"], 'unknown profile "nope"; the profiles are quick, day, full'],
      [["--profile"], "usage: bun run e2e"],
    ];
    for (const [argv, needle] of cases) {
      for (const env of [{}, { E2E_LIVE: "1" }]) {
        const h = harness(written);
        expect(await main(argv, env, h.deps)).toBe(2);
        expect(h.err).toHaveLength(1);
        expect({ argv, err: h.err[0]?.includes(needle) }).toEqual({ argv, err: true });
        expect(h.out).toEqual([]);
        expect(h.calls()).toBe(0);
      }
    }
  });

  test("--issue with --list prints the plan without E2E_LIVE", async () => {
    const i = issue("# 10\n\nE2E: quick, day-02\n");
    const h = harness(written.filter((s) => s.id !== "koko-01"), i.root);
    expect(await main(["--issue", i.path, "--list"], {}, h.deps)).toBe(0);
    expect(h.out).toEqual([
      "Selection: Issue 17-x.md (E2E: quick, day-02)",
      "preflight and backup\t\t1.5 min",
      "build-01\tkoko starts with nothing: two screens, nothing moves\t1 min",
      "day-01\tMorning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50\t4.5 min\tends at the quick cut",
      "day-02\tA focus hour with Claude alone, back to 50/50; docs in a second Chrome window on the big screen\t5.5 min",
      "koko-01\tNext morning and a crash: the desk comes back, seats still catch apps\t1.5 min\tends at the quick cut\tSKIP not written yet (catalogue row 14)",
      "restore\t\t1.5 min",
      "total\t\t15.5 min",
    ]);
    expect(h.err).toEqual([]);
    expect(h.calls()).toBe(0);

    const none = harness(written, i.root);
    writeFileSync(join(i.root, "18-y.md"), "# 18\n\nNo line here.\n");
    expect(await main(["--issue", join(i.root, "18-y.md"), "--list"], {}, none.deps)).toBe(2);
    expect(none.err).toEqual(["koko e2e: 18-y.md has no E2E: line above ## Comments."]);
    expect(none.calls()).toBe(0);
  });

  test("the E2E line reader returns the line, its number and its trimmed tokens", () => {
    expect(e2eLine("x\r\nE2E:  quick ,day-02  \r\n", "f.md")).toEqual({ line: "E2E:  quick ,day-02", n: 2, tokens: ["quick", "day-02"] });
  });
});
