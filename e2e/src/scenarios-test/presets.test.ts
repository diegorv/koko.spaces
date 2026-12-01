import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { A, coding, gatherPick, morning, ownerSplit, SEED_TEMPLATES, splitAt, THIRDS, Z } from "../../scenarios/fixtures";
import type { KhDisplay } from "../drivers/kh-types";
import { lintScenarios } from "../dsl/lint";
import type { Scenario } from "../dsl/scenario";
import type { KokoState, KWindow, Rect } from "../oracles/state";
import { loadScenarios, main } from "../run";
import { seedSettings } from "../safety/seed";
import { e2eRoot } from "../static/scan";
import { AW, FakeRun, khDisplays, stateFile } from "./fakes";

const files = {
  "presets-01": "scenarios/presets/presets-01-review-layout.scenario.ts",
  "presets-02": "scenarios/presets/presets-02-my-own-templates.scenario.ts",
  "presets-04": "scenarios/presets/presets-04-planning-in-thirds.scenario.ts",
} as const;
type Id = keyof typeof files;

async function loaded(id: Id): Promise<Scenario> {
  const entry = (await loadScenarios(e2eRoot)).find((e) => e.scenario.id === id);
  if (entry === undefined) throw new Error(`no scenario ${id}`);
  expect(entry.file).toBe(files[id]);
  return entry.scenario;
}

/** A testdata desk, changed before the fake lays its zoned windows out, so the AX frames follow the change. */
const deskRun = (name: Parameters<typeof stateFile>[0], change: (s: KokoState) => void = () => {}): FakeRun => {
  const s = stateFile(name);
  change(s);
  return new FakeRun(s);
};
const rejects = async (holds: (r: FakeRun) => Promise<{ status: string; actual: string }>, run: FakeRun, needle: string) => {
  const v = await holds(run);
  expect({ status: v.status, names: v.actual.includes(needle), actual: v.actual }).toEqual({ status: "FAIL", names: true, actual: v.actual });
};
const setSplit = (f: number) => (s: KokoState) => {
  for (const zones of [s.workspaces[2]?.zones ?? [], ...(s.workspaces[2]?.variants.map((v) => v.zones) ?? [])]) {
    Object.assign(zones.find((z) => z.number === 1) ?? {}, { width: f });
    Object.assign(zones.find((z) => z.number === 2) ?? {}, { x: f, width: 1 - f });
  }
};
/** The mutations `morning.build` sends from a fresh desk where each app opens as `opensOn` says. */
async function morningCalls(opensOn: FakeRun["opensOn"]): Promise<string[]> {
  const ref = deskRun("fresh");
  ref.opensOn = opensOn;
  await morning.build(ref.t());
  return ref.mutations();
}
/** Every display-scoped command names its display, every workspace-scoped one its workspace. */
const scoped = (run: FakeRun) => {
  for (const argv of run.kokoArgv()) {
    if (["new", "switch", "delete"].includes(argv[0] as string)) expect(argv).toContain("--display");
    if (["template", "variant", "variant-add", "seat", "save"].includes(argv[0] as string)) expect({ argv, display: argv.includes("--display"), workspace: argv.includes("--workspace") }).toEqual({ argv, display: false, workspace: true });
  }
};

describe("the presets desks", () => {
  test("SEED_TEMPLATES holds e2e Dev 47, and the fresh settings the harness writes include it with zone 2 vertical", () => {
    const row = { name: "e2e Dev 47", zones: [{ x: 0, y: 0, w: 0.47, h: 1 }, { x: 0.47, y: 0, w: 0.53, h: 1 }], accordions: [{ zone: 2, direction: "vertical" as const }] };
    expect(SEED_TEMPLATES.find((x) => x.name === "e2e Dev 47")).toEqual(row);
    expect(seedSettings({ barTopInset: 54 }, SEED_TEMPLATES).settings.templates).toContainEqual(row);
  });

  test("the expected rects follow the plan, not koko", () => {
    const [mb, aw] = khDisplays as [KhDisplay, KhDisplay];
    const near = (got: Rect, want: Rect) => expect(Object.entries(got).map(([k, v]) => [k, Math.round(v * 1e6) / 1e6])).toEqual(Object.entries(want).map(([k, v]) => [k, Math.round(v * 1e6) / 1e6]));
    // The canned AW: kh's visible frame (−242, −1050, 1920, 1050) less the seeded 54 is (−242, −996, 1920, 996).
    const [left, right] = splitAt(0.47).map((f) => Z(aw, 54, f)) as [Rect, Rect];
    near(left, { x: -242, y: -996, width: 0.47 * 1920, height: 996 });
    near(right, { x: -242 + 0.47 * 1920, y: -996, width: 0.53 * 1920, height: 996 });
    for (const [i, y] of [-996, -966, -936].entries()) near(A(right, 3, i, "vertical", 30), { x: -242 + 0.47 * 1920, y, width: 0.53 * 1920, height: 936 });
    // The canned MacBook: (0, 33, 1470, 857) less 54 is (0, 87, 1470, 803).
    for (const [i, x] of [0, 490, 980].entries()) near(Z(mb, 54, THIRDS[i] as (typeof THIRDS)[number]), { x, y: 87, width: 490, height: 803 });
    const [l, r] = splitAt(0.47).map((f) => Z(mb, 54, f)) as [Rect, Rect];
    near(l, { x: 0, y: 87, width: 0.47 * 1470, height: 803 });
    near(r, { x: 0.47 * 1470, y: 87, width: 0.53 * 1470, height: 803 });
  });

  test("gatherPick is the lowest-key Chrome window, not left alone, of a hidden workspace, never the one another display shows", () => {
    // Chrome-A (key 5) is shown in Ai; Chrome-B (key 7) is parked in Web; a second parked Chrome (key 8) in Workspace 2.
    const s = stateFile("coding");
    const parked: KWindow = { app: "Google Chrome", bundleId: "com.google.Chrome", display: AW, visibility: "parked", title: "koko-e2e-other", placement: "free", zone: null, zoneNumber: null, key: 8, windowID: 108, pid: 53631, leftAlone: false };
    s.workspaces[1]?.windows.push(parked);
    expect(gatherPick(s, "com.google.Chrome")?.key).toBe(7);
    Object.assign(s.workspaces[3]?.windows[0] ?? {}, { leftAlone: true });
    expect(gatherPick(s, "com.google.Chrome")?.key).toBe(8);
    // The lowest key overall is Chrome-A's, but Ai is shown on the MacBook.
    expect(Math.min(...s.workspaces.flatMap((w) => w.windows).filter((w) => w.bundleId === "com.google.Chrome").map((w) => w.key))).toBe(5);
    expect(gatherPick(s, "com.github.GitHubClient")).toBeUndefined();
  });

  test("coding.holds accepts state-coding.json at 0.5 or 0.47 and names what is missing: a second Dev variant, Chrome-B outside Web, two VS Code windows", async () => {
    const holds = (r: FakeRun) => coding.holds(r.t());
    expect(await holds(deskRun("coding"))).toMatchObject({ status: "PASS", actual: "coding holds" });
    expect((await holds(deskRun("owner-split"))).status).toBe("PASS");
    expect((await holds(deskRun("coding", setSplit(0.4712)))).status).toBe("PASS");
    await rejects(holds, deskRun("coding", (s) => void s.workspaces[2]?.variants.push({ ...(s.workspaces[2].variants[0] as KokoState["workspaces"][number]["variants"][number]), active: false, name: "review", number: 2 })), "workspace 3 variants [Variant 1, review], not [Variant 1]");
    await rejects(holds, deskRun("coding", (s) => void s.workspaces[1]?.windows.push(...(s.workspaces[3]?.windows.splice(0) ?? []))), "chromeB is in workspace 2, not in workspace 4");
    await rejects(holds, deskRun("coding", (s) => void s.workspaces[2]?.windows.push({ ...(s.workspaces[2].windows[2] as KWindow), key: 20, windowID: 120 })), "Dev holds 2 VS Code windows, not 1");
    await rejects(holds, deskRun("coding", setSplit(0.45)), "workspace 3 zones (0, 0, 0.45, 1)");
  });

  test("ownerSplit.holds accepts state-owner-split.json and names what is missing: Dev at 0.4, a Code split template", async () => {
    const holds = (r: FakeRun) => ownerSplit.holds(r.t());
    expect(await holds(deskRun("owner-split"))).toMatchObject({ status: "PASS", actual: "ownerSplit holds" });
    expect((await holds(deskRun("owner-split", setSplit(0.4725)))).status).toBe("PASS");
    await rejects(holds, deskRun("owner-split", setSplit(0.4)), "workspace 3 zones (0, 0, 0.4, 1) (0.4, 0, 0.6, 1), not (0, 0, 0.47, 1) (0.47, 0, 0.53, 1)");
    const saved = deskRun("owner-split");
    saved.seedTemplates = [...SEED_TEMPLATES, { name: "Code split", zones: [], accordions: [] }];
    await rejects(holds, saved, "koko templates lists Code split");
    await rejects(holds, deskRun("owner-split", (s) => void Object.assign(s.displays[0] ?? {}, { activeWorkspace: 2 })), "workspace 1 is hidden, not shown on MB");
  });
});

describe("presets-01, presets-02 and presets-04", () => {
  test("the presets scenarios pass the scenario lint", async () => {
    const all = await loadScenarios(e2eRoot);
    const entries = all.filter((e) => e.scenario.id.startsWith("presets-"));
    expect(entries.map((e) => [e.scenario.id, e.file])).toEqual(Object.entries(files));
    // The whole set, so a start after another family's scenario resolves.
    expect(lintScenarios(all, resolve(e2eRoot, "..")).filter((p) => p.startsWith("presets-"))).toEqual([]);
    for (const { scenario: s } of entries) {
      const prefix = s.id.replace("-", "");
      const names = s.steps.flatMap((st) => st.checks.map((c) => c.name));
      expect(new Set(names).size).toBe(names.length);
      for (const n of names) expect(n).toMatch(new RegExp(`^${prefix}\\.c\\d+ [a-z0-9]+(-[a-z0-9]+)*$`));
      for (const st of s.steps) expect([st.driver.length > 0, st.why.trim().length > 0]).toEqual([true, true]);
      // A "nothing moved" check is judged only after koko logged handling the input, or names its own positive control.
      for (const c of s.steps.flatMap((st) => st.checks)) {
        if (/no (AX frame|window) moved|nothing moved|nothing moves|nothing changes/i.test(c.expect)) expect({ name: c.name, controlled: c.kind === "unchanged" || /positive control/.test(c.expect) }).toEqual({ name: c.name, controlled: true });
      }
    }
  });

  test("each scenario has the Issue's checkpoints in order, the owner's whys and its positive controls", async () => {
    const checkpoints = (s: Scenario) => s.steps.flatMap((st) => st.checks.map((c) => c.name));
    const unchanged = (s: Scenario) => s.steps.flatMap((st) => st.checks.flatMap((c) => (c.kind === "unchanged" ? [[c.name, String(c.handledBy)]] : [])));
    const p1 = await loaded("presets-01");
    expect(checkpoints(p1)).toEqual(
      [
        "c1 vscode-free", "c2 reseat-goes-last", "c3 ghd-does-not-fit", "c4 ghd-fits", "c5 review-is-a-copy", "c6 chrome-seated-in-review", "c7 back-to-coding",
        "c8 review-gathers-chrome", "c9 gathered-chrome-stays", "c10 chrome-home", "c11 chrome-free-in-web", "c12 web-seat-back", "c13 dev-back",
      ].map((n) => `presets01.${n}`),
    );
    expect(p1.steps.map((st) => [st.driver, st.why])).toEqual([
      ["drag", "I pull VS Code out of the stack for a moment to read it beside the terminal."],
      ["hotkey", "back into the stack."],
      ["drag", "I give the terminal a bit more room."],
      ["drag", "too far: my usual split gives the stack a little more than half, and GitHub Desktop just fits."],
      ["panel", "a review layout for PR time, a copy of my coding desk."],
      ["cli", "the PR page belongs in the review stack."],
      ["hotkey", "CI is still running: back to coding for now."],
      ["panel", "CI is green: the review starts."],
      ["hotkey", "review done, back to coding."],
      ["hotkey", "the PR page goes back to the docs workspace."],
      ["hotkey", "I check the page landed in the docs workspace."],
      ["hotkey", "full again, as I keep the docs."],
      ["hotkey", "back to code."],
    ]);
    expect(unchanged(p1)).toEqual([
      ["presets01.c5 review-is-a-copy", String(/^#\d+ addVariant\b/)],
      ["presets01.c6 chrome-seated-in-review", String(/^#\d+ seatApp\b/)],
      ["presets01.c7 back-to-coding", String(/^hotkey cycleVariant\b/)],
      ["presets01.c12 web-seat-back", String(/^#\d+ putFrontWindowInZone 1\b/)],
    ]);
    const asBuilt = (s: Scenario) => s.steps.flatMap((st) => st.checks.filter((c) => c.asBuilt !== undefined).map((c) => [c.name, c.asBuilt]));
    const seats = "docs/spec/build-mode-and-templates.md#Seats: which app goes in which zone";
    expect(asBuilt(p1)).toEqual([
      ["presets01.c8 review-gathers-chrome", seats],
      ["presets01.c9 gathered-chrome-stays", "docs/spec/build-mode-and-templates.md#Variants"],
      ["presets01.c11 chrome-free-in-web", seats],
    ]);

    const p2 = await loaded("presets-02");
    expect(checkpoints(p2)).toEqual(["c1 template-saved", "c2 name-taken", "c3 split-on-laptop", "c4 magnet-two-thirds", "c5 renamed-in-place", "c6 overwritten", "c7 back-to-ai"].map((n) => `presets02.${n}`));
    expect(p2.steps.map((st) => [st.driver, st.why])).toEqual([
      ["panel", "I keep my coding split to reuse it."],
      ["panel", "I mistype a name I already used."],
      ["cli", "a research desk on the laptop; making it is not the point."],
      ["panel", "the same split for research."],
      ["drag", "the file list needs more room."],
      ["panel", "a better name."],
      ["panel", "the template should match what I have now."],
      ["hotkey", "research done, back to Ai."],
    ]);
    expect(unchanged(p2)).toEqual([["presets02.c4 magnet-two-thirds", String(/^#\d+ pointer\b/)]]);
    expect(asBuilt(p2)).toEqual([]);

    const p4 = await loaded("presets-04");
    expect(checkpoints(p4)).toEqual(["c1 thirds-remap", "c2 middle-filled", "c3 all-full", "c4 spread-oldest-first", "c5 full-by-memory", "c6 spread-by-memory", "c7 desk-as-found"].map((n) => `presets04.${n}`));
    expect(p4.steps.map((st) => [st.driver, st.why])).toEqual([
      ["cli", "a planning desk on the big screen."],
      ["panel", "I need a third column for the tasks."],
      ["cli", "the task list goes in the middle."],
      ["panel", "one page at a time, all three big."],
      ["hotkey", "spread them again with the variant I made before any window was here."],
      ["hotkey", "full to read, then spread to compare."],
      ["cli", "planning is done: the big screen goes back to how I found it."],
    ]);
    expect(unchanged(p4)).toEqual([]);
    expect(asBuilt(p4)).toEqual([]);

    expect([p1.start.after, p2.start.after, p4.start.after]).toEqual(["zones-02", "presets-01", "displays-01"]);
    expect([p1.mayMove, p2.mayMove, p4.mayMove]).toEqual([["dev.herdr.app", "com.github.GitHubClient"], [], []]);
  });

  test("--list prints presets-01, presets-02 and presets-04 with their tags", async () => {
    const out: string[] = [];
    expect(await main(["--list"], {}, { out: (l) => void out.push(l) })).toBe(0);
    // In run order: each after the scenario it starts from.
    expect(out.filter((l) => l.startsWith("presets-"))).toEqual([
      "presets-04\tPlanning in thirds: Halves → Thirds remap; a variant made before any window spreads them\ttags: presets,full,corners\tstart: after displays-01",
      "presets-01\tThe coding desk gets a review layout that pulls Chrome in, then goes back\ttags: presets,full\tstart: after zones-02",
      "presets-02\tMy own templates: save the code split, use it on the laptop, rename, overwrite\ttags: presets,full\tstart: after presets-01",
    ]);
    const corners: string[] = [];
    expect(await main(["--list", "--tag", "corners"], {}, { out: (l) => void corners.push(l) })).toBe(0);
    expect(corners.map((l) => l.split("\t")[0])).toEqual(["presets-04"]);
  });

  test("no step posts Return or Esc, focuses Herdr or uses open -a", () => {
    for (const file of Object.values(files)) {
      const text = readFileSync(join(e2eRoot, file), "utf8");
      const hits = [/promptKey\(/, /["'](return|esc|escape|enter)["']/i, /\bopen -a\b|["']-a["']/, /activate\(\s*["']herdr["']/, /focus\([^)]*herdr/i, /appActivate\([^)]*herdr/i].filter((re) => re.test(text));
      expect({ file, hits: hits.map(String) }).toEqual({ file, hits: [] });
    }
  });

  test("presets-01 build() sends the expected CLI calls against a fake koko driver", async () => {
    // Chrome-B opens on the MacBook, in Ai: it is sent to Web before it is seated there.
    const run = deskRun("morning");
    run.opensOn = { chrome: "MB" };
    const start = (await loaded("presets-01")).start;
    await start.build(run.t(), {});
    const b = run.windows().find((w) => /koko-e2e-B/.test(w.title ?? ""))?.key;
    expect(run.mutations()).toEqual([`new --name Web --display ${AW}`, "template Full --workspace 4", `send 4 --window ${b}`, `zone 1 --window ${b} --seat`, `switch 3 --display ${AW}`]);
    expect(run.calls).toEqual(["apps newWindow chrome B"]);
    scoped(run);
    expect(await start.holds(run.t(), {})).toMatchObject({ status: "PASS", actual: "coding holds" });

    // From a desk that is not morning, morning is built first.
    const bare = deskRun("fresh");
    bare.opensOn = { vscode: "AW", claude: "MB", chrome: "AW" };
    await start.build(bare.t(), {});
    expect(bare.mutations().slice(0, 2)).toEqual(["rename 1 Ai", `new --name Dev --display ${AW}`]);
    expect(bare.mutations().slice(-4)).toEqual([`new --name Web --display ${AW}`, "template Full --workspace 4", `zone 1 --window ${bare.windows().find((w) => /koko-e2e-B/.test(w.title ?? ""))?.key} --seat`, `switch 3 --display ${AW}`]);
    scoped(bare);
    expect((await start.holds(bare.t(), {})).status).toBe("PASS");
  });

  test("presets-02 build() sends the expected CLI calls against a fake koko driver, ending with template e2e Dev 47", async () => {
    const start = (await loaded("presets-02")).start;
    const run = deskRun("coding");
    await start.build(run.t(), {});
    expect(run.mutations()).toEqual(["template e2e Dev 47 --workspace 3"]);
    expect(await start.holds(run.t(), {})).toMatchObject({ status: "PASS", actual: "ownerSplit holds" });

    const opensOn = { vscode: "AW", claude: "MB", chrome: "AW" } as const;
    const bare = deskRun("fresh");
    bare.opensOn = { ...opensOn };
    await start.build(bare.t(), {});
    expect(bare.mutations()).toEqual([...(await morningCalls({ ...opensOn })), "template e2e Dev 47 --workspace 3"]);
    scoped(bare);
    expect((await start.holds(bare.t(), {})).status).toBe("PASS");
  });

  test("presets-04 build() sends only morning.build's CLI calls against a fake koko driver", async () => {
    const start = (await loaded("presets-04")).start;
    const run = deskRun("fresh");
    run.opensOn = { vscode: "MB", claude: "MB", chrome: "AW" };
    await start.build(run.t(), {});
    expect(run.mutations()).toEqual(await morningCalls({ vscode: "MB", claude: "MB", chrome: "AW" }));
    scoped(run);
    expect((await morning.holds(run.t())).status).toBe("PASS");
    expect((await start.holds(run.t(), {})).status).toBe("PASS");
  });

  test("holds() accepts the canned start desk and names what is missing", async () => {
    const [p1, p2, p4] = await Promise.all([loaded("presets-01"), loaded("presets-02"), loaded("presets-04")]);
    expect((await p1.start.holds(deskRun("coding").t(), {})).status).toBe("PASS");
    await rejects((r) => p1.start.holds(r.t(), {}), deskRun("coding", (s) => void s.workspaces[2]?.variants.push({ ...(s.workspaces[2].variants[0] as KokoState["workspaces"][number]["variants"][number]), active: false, name: "review", number: 2 })), "workspace 3 variants [Variant 1, review], not [Variant 1]");
    await rejects((r) => p1.start.holds(r.t(), {}), deskRun("coding", (s) => void s.workspaces[1]?.windows.push(...(s.workspaces[3]?.windows.splice(0) ?? []))), "chromeB is in workspace 2, not in workspace 4");

    expect((await p2.start.holds(deskRun("owner-split").t(), {})).status).toBe("PASS");
    await rejects((r) => p2.start.holds(r.t(), {}), deskRun("owner-split", setSplit(0.4)), "workspace 3 zones (0, 0, 0.4, 1)");

    expect(await p4.start.holds(deskRun("morning").t(), {})).toMatchObject({ status: "PASS" });
    const full = deskRun("morning", (s) => {
      for (let n = 4; n <= 9; n++) s.workspaces.push({ id: 10 + n, number: n, preferredDisplay: null, name: `Workspace ${n}`, windows: [], zones: [], variants: [], waiting: [] });
    });
    await rejects((r) => p4.start.holds(r.t(), {}), full, "no workspace number from 1 to 9 is free");
    await rejects((r) => p4.start.holds(r.t(), {}), deskRun("morning", (s) => void Object.assign(s.displays[1] ?? {}, { activeWorkspace: null })), "the AW shows no workspace");
  });
});
