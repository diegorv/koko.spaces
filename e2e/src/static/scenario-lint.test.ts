import { describe, expect, test } from "bun:test";
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { cutProblems, lintScenarios, uncatalogued } from "../dsl/lint";
import { after, nothing, pass, scenario, type Scenario, type ScenarioDef } from "../dsl/scenario";
import { loadScenarios } from "../run";
import { e2eRoot } from "./scan";

const repoRoot = resolve(e2eRoot, "..");

describe("scenario lint", () => {
  test("every scenario passes the lint", async () => {
    const entries = await loadScenarios(e2eRoot);
    expect(entries.map((e) => e.scenario.id)).toContain("harness-00");
    expect(lintScenarios(entries, repoRoot)).toEqual([]);
  });

  test("the lint rejects a missing story, catches or leaves, an empty never, a step without a why, a last step without a check, a bad or repeated checkpoint name, an as-built reference to a missing file or heading, an unchanged check whose handledBy matches the empty line, and an after that names no scenario or makes a cycle", () => {
    const root = mkdtempSync(join(tmpdir(), "koko-e2e-lint-"));
    mkdirSync(join(root, "docs/spec"), { recursive: true });
    writeFileSync(join(root, "docs/spec/displays.md"), "# Displays\n\n## Dock clicks  \n\ntext\n");

    const ok = async () => pass({ expected: "", actual: "", seenBy: "" });
    const good = (): ScenarioDef<object> => ({
      id: "zones-01",
      title: "Fiddling with the split",
      story: "the owner gives Chrome 60 %",
      catches: "a divider that does not move",
      tags: ["zones"],
      start: nothing(),
      mayMove: [],
      context: () => ({}),
      steps: [
        {
          text: "Drag the divider",
          driver: "drag",
          why: "the owner's own gesture",
          run: async () => {},
          checks: [
            { name: "zones01.c1 chrome-sixty", expect: "Chrome takes 60 %", judge: ok, asBuilt: "docs/spec/displays.md#dock clicks" },
            { name: "zones01.c2 nothing-else", expect: "nothing else moved", judge: ok, kind: "unchanged", handledBy: /drag ended/ },
          ],
        },
      ],
      never: [{ name: "herdr", text: "no key reaches Herdr" }],
      leaves: "Chrome at 60 %",
    });
    const file = "scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts";
    const lint = (mutate: (d: ScenarioDef<object>) => void, f = file) => {
      const d = good();
      mutate(d);
      return lintScenarios([{ scenario: scenario(d), file: f }], root);
    };
    const step0 = (d: ScenarioDef<object>) => d.steps[0]!;

    expect(lint(() => {})).toEqual([]);
    const cases: [string, (d: ScenarioDef<object>) => void, string, string?][] = [
      ["bad id", (d) => void (d.id = "Zones-1"), 'Zones-1: the id "Zones-1"'],
      ["file not matching the id", () => {}, "the file", "scenarios/zones/zones-02-x.scenario.ts"],
      ["file in another family", () => {}, "the file", "scenarios/day/zones-01-x.scenario.ts"],
      ["missing story", (d) => void (d.story = "  "), "story"],
      ["missing catches", (d) => void (d.catches = ""), "catches"],
      ["missing leaves", (d) => void (d.leaves = ""), "leaves"],
      ["missing title", (d) => void (d.title = ""), "title"],
      ["empty never", (d) => void (d.never = []), "never"],
      ["never without text", (d) => void (d.never = [{ name: "x", text: "" }]), "never"],
      ["mayMove not an array", (d) => void ((d as { mayMove: unknown }).mayMove = undefined), "mayMove"],
      ["no steps", (d) => void (d.steps = []), "steps"],
      ["step without a why", (d) => void (step0(d).why = ""), "why"],
      ["step without a text", (d) => void (step0(d).text = ""), "text"],
      ["unknown driver", (d) => void ((step0(d) as { driver: string }).driver = "keyboard"), "driver"],
      ["last step without a check", (d) => void d.steps.push({ ...step0(d), checks: [] }), "last step"],
      ["bad checkpoint name", (d) => void (step0(d).checks[0]!.name = "zones01.c1 Chrome_Sixty"), "zones01.c1 Chrome_Sixty"],
      ["checkpoint of another scenario", (d) => void (step0(d).checks[0]!.name = "day01.c1 chrome"), "day01.c1 chrome"],
      ["repeated checkpoint name", (d) => void (step0(d).checks[1]!.name = "zones01.c1 chrome-sixty"), "repeated"],
      ["empty expect", (d) => void (step0(d).checks[0]!.expect = " "), "expect"],
      ["as-built outside the spec", (d) => void (step0(d).checks[0]!.asBuilt = "README.md"), "asBuilt"],
      ["as-built to a missing file", (d) => void (step0(d).checks[0]!.asBuilt = "docs/spec/nope.md"), "docs/spec/nope.md"],
      ["as-built to a missing heading", (d) => void (step0(d).checks[0]!.asBuilt = "docs/spec/displays.md#Lid close"), "Lid close"],
      ["handledBy matching the empty line", (d) => void ((step0(d).checks[1] as { handledBy: RegExp }).handledBy = /.*/), "handledBy"],
      ["handledBy not a RegExp", (d) => void ((step0(d).checks[1] as { handledBy: unknown }).handledBy = "drag ended"), "handledBy"],
      ["after that names no scenario", (d) => void (d.start = after("zones-09", { holds: ok, build: async () => {} })), "zones-09"],
    ];
    for (const [label, mutate, needle, f] of cases) {
      const problems = lint(mutate, f);
      expect({ label, hit: problems.some((p) => p.includes(needle)) }).toEqual({ label, hit: true });
    }

    const cyc = (id: string, prev: string): { scenario: Scenario; file: string } => {
      const d = good();
      d.id = id;
      d.start = after(prev, { holds: ok, build: async () => {} });
      d.steps[0]!.checks = [{ name: `${id.replace("-", "")}.c1 ok`, expect: "ok", judge: ok }];
      return { scenario: scenario(d), file: `scenarios/zones/${id}-x.scenario.ts` };
    };
    const cycle = lintScenarios([cyc("zones-01", "zones-02"), cyc("zones-02", "zones-01")], root);
    expect(cycle.some((p) => p.includes("cycle"))).toBe(true);
    const dup = lintScenarios([{ scenario: scenario(good()), file }, { scenario: scenario(good()), file: "scenarios/zones/zones-01-again.scenario.ts" }], root);
    expect(dup.some((p) => p.includes("zones-01") && p.includes("unique"))).toBe(true);
  });

  test("a scenario file has a t.cut('quick') exactly when its catalogue row is partial in quick", async () => {
    const files = (await loadScenarios(e2eRoot)).map((e) => ({ id: e.scenario.id, file: e.file, text: readFileSync(join(e2eRoot, e.file), "utf8") }));
    expect(files.map((f) => f.id)).toContain("day-01");
    expect(cutProblems(files)).toEqual([]);

    const cut = 'async run(t) {\n  t.cut("quick");\n}';
    const one = (id: string, text: string) => cutProblems([{ id, file: `scenarios/x/${id}-x.scenario.ts`, text }]);
    expect(one("day-01", "no cut here")).toEqual(["day-01: catalogue row 2 is partial in quick, so scenarios/x/day-01-x.scenario.ts needs one t.cut(\"quick\"), not 0."]);
    expect(one("day-01", `${cut}\n${cut}`)).toEqual(["day-01: catalogue row 2 is partial in quick, so scenarios/x/day-01-x.scenario.ts needs one t.cut(\"quick\"), not 2."]);
    expect(one("koko-01", cut)).toEqual([]);
    expect(one("build-01", cut)).toEqual(['build-01: scenarios/x/build-01-x.scenario.ts has a t.cut("quick"), but quick runs this scenario in full or not at all.']);
    expect(one("harness-00", cut)).toHaveLength(1);
    expect(one("day-02", "t.cut( 'quick' )")).toHaveLength(1);
  });

  test("every scenario file's id is a catalogue id", async () => {
    expect(uncatalogued((await loadScenarios(e2eRoot)).map((e) => e.scenario.id))).toEqual([]);
    expect(uncatalogued(["day-01", "day-99", "harness-00", "zones-07"])).toEqual([
      "day-99: no row of the spec's Scenario catalogue (src/catalogue.ts) names this scenario.",
      "zones-07: no row of the spec's Scenario catalogue (src/catalogue.ts) names this scenario.",
    ]);
  });

  test("no file under scenarios has a name bun collects as a test", () => {
    const names = [...new Bun.Glob("scenarios/**/*").scanSync({ cwd: e2eRoot })];
    expect(names.length).toBeGreaterThan(0);
    expect(names.filter((n) => /(\.test\.|_test\.|\.spec\.|_spec\.)/.test(n))).toEqual([]);
  });
});
