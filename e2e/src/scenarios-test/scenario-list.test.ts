import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { midday } from "../../scenarios/fixtures";
import type { Scenario } from "../dsl/scenario";
import { lintScenarios } from "../dsl/lint";
import { loadScenarios, main } from "../run";
import { e2eRoot } from "../static/scan";
import { FakeRun, stateFile } from "./fakes";

const files = {
  "build-01": "scenarios/build/build-01-koko-starts-with-nothing.scenario.ts",
  "day-01": "scenarios/day/day-01-morning-the-coding-desk.scenario.ts",
  "day-02": "scenarios/day/day-02-a-focus-hour-and-a-second-chrome.scenario.ts",
  "zones-01": "scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts",
} as const;

async function loaded(id: keyof typeof files): Promise<Scenario> {
  const entry = (await loadScenarios(e2eRoot)).find((e) => e.scenario.id === id);
  if (entry === undefined) throw new Error(`no scenario ${id}`);
  expect(entry.file).toBe(files[id]);
  return entry.scenario;
}

const checkpoints = (s: Scenario) => s.steps.flatMap((st) => st.checks.map((c) => c.name));

describe("build-01 and day-01", () => {
  test("--list shows build-01 and day-01 with their family tags, build-01 starting from nothing and day-01 after build-01", async () => {
    const out: string[] = [];
    expect(await main(["--list"], {}, { out: (l) => void out.push(l) })).toBe(0);
    expect(out.slice(0, 2)).toEqual([
      "build-01\tkoko starts with nothing: two screens, nothing moves\ttags: build\tstart: nothing",
      "day-01\tMorning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50\ttags: day\tstart: after build-01",
    ]);
    // build-01 resets koko itself, so the session must back up and seed even though its start is nothing.
    expect((await loaded("build-01")).needs).toEqual({ backup: true });
  });

  test("day-01 has a checkpoint named day01.c22 chrome-right-half, and both scenarios have the Issue's checkpoints in order", async () => {
    expect(checkpoints(await loaded("build-01"))).toEqual([
      "build01.c1 empty-and-quit",
      "build01.c2 ready",
      "build01.c3 display-geometry",
      "build01.c4 two-workspaces",
      "build01.c5 halves-both",
      "build01.c6 members-by-centre",
      "build01.c7 nothing-moved",
      "build01.c8 no-border-yet",
      "build01.c9 label",
      "build01.c10 menu-rows",
      "build01.c11 seed-kept",
      "build01.c12 no-workspace-4",
    ]);
    const day01 = await loaded("day-01");
    expect(checkpoints(day01)).toEqual([
      "day01.c1 rename-prompt-on-macbook",
      "day01.c2 named-ai",
      "day01.c3 new-on-aw",
      "day01.c4 prompt-on-aw-selected",
      "day01.c5 named-dev-panel",
      "day01.c6 herdr-left-half",
      "day01.c7 vscode-right-half",
      "day01.c8 gh-brought-in",
      "day01.c9 gh-stacked",
      "day01.c10 accordion-vertical",
      "day01.c11 sideways-does-not-fit",
      "day01.c12 back-to-vertical-done",
      "day01.c13 seats-without-save",
      "day01.c14 cycle-raises-only",
      "day01.c15 second-project-seated",
      "day01.c16 stack-closes-up",
      "day01.c17 claude-below-bar",
      "day01.c18 claude-full",
      "day01.c19 halves-claude-left",
      "day01.c20 chrome-free-below-bar",
      "day01.c21 overlay-on-macbook",
      "day01.c22 chrome-right-half",
      "day01.c23 activate-claude-nothing-moves",
      "day01.c24 activate-editor-nothing-moves",
      "day01.c25 divider-moves",
      "day01.c26 magnet-half",
      "day01.c27 chrome-forgotten",
      "day01.c28 seat-catches-chrome",
    ]);
    expect(day01.steps.findIndex((st) => st.checks.some((c) => c.name === "day01.c22 chrome-right-half"))).toBe(17);
    expect(day01.steps.flatMap((st) => st.checks.filter((c) => c.asBuilt !== undefined).map((c) => [c.name, c.asBuilt]))).toEqual([
      ["day01.c3 new-on-aw", "docs/spec/eligibility-and-first-launch.md#First launch with a second display: it shows a workspace of its own, with its windows"],
    ]);
  });

  test("every step has the owner's why, in the Issue's words", async () => {
    expect((await loaded("build-01")).steps.map((st) => [st.driver, st.why])).toEqual([
      ["app", "Day zero: I start koko with no saved desk at all."],
      ["app", "My windows are already open on both screens, and nothing may jump."],
      ["hotkey", "I press a workspace number that does not exist yet; koko says so and nothing moves."],
    ]);
    const why2 = "I go back and forth between Claude and the editor; nothing may move.";
    expect((await loaded("day-01")).steps.map((st) => [st.driver, st.why])).toEqual([
      ["menu", "Claude and ChatGPT live on the laptop; I name it so the menu bar says where I am."],
      ["hotkey", "My coding desk lives on the big screen, so I create it there."],
      ["panel", "Typing a name must replace the suggested one."],
      ["cli", "Herdr is where I talk to Claude Code; it sits on the left of my coding desk."],
      ["hotkey", "The right half is for my code tools; I put the editor there with the zone key. If it opens on the laptop, I send it to Dev with koko send first."],
      ["app", "GitHub Desktop waits in the other workspace; switching to it while I build brings it here."],
      ["drag", "Dropping it on the right half stacks it with the editor."],
      ["panel", "The edge of the window behind shows, so both stay one click away."],
      ["panel", "I try the stack side by side once; GitHub Desktop cannot be that narrow."],
      ["panel", "Top to bottom is how I keep it."],
      ["hotkey", "I flip between them without leaving the keyboard."],
      ["app", "Another repo should land in the stack without me dragging it."],
      ["ax", "Done with it; the stack closes up."],
      ["app", "On the laptop I read with Claude. If it is on the big screen, I send it to Ai with koko send."],
      ["panel", "I read with Claude alone, full width."],
      ["panel", "Docs go beside Claude."],
      ["app", "I open the docs in Chrome. If it opens on the big screen, I send it to Ai with koko send."],
      ["drag", "Chrome goes beside Claude, 50/50."],
      ["app", why2],
      ["app", why2],
      ["drag", "The docs page is cramped."],
      ["drag", "I put it back about half and expect it exact."],
      ["ax", "I closed the docs window by mistake."],
      ["app", "It should go back to its half by itself."],
    ]);
  });

  test("every unchanged check in build-01 and day-01 has a handledBy line", async () => {
    const unchanged = (s: Scenario) =>
      s.steps.flatMap((st) => st.checks.flatMap((c) => (c.kind === "unchanged" ? [[c.name, c.handledBy instanceof RegExp && !c.handledBy.test("")]] : [])));
    expect(unchanged(await loaded("build-01"))).toEqual([
      ["build01.c7 nothing-moved", true],
      ["build01.c12 no-workspace-4", true],
    ]);
    expect(unchanged(await loaded("day-01")).map(([name, ok]) => [name, ok])).toEqual(
      ["c2 named-ai", "c8 gh-brought-in", "c9 gh-stacked", "c10 accordion-vertical", "c12 back-to-vertical-done", "c14 cycle-raises-only", "c19 halves-claude-left", "c20 chrome-free-below-bar", "c23 activate-claude-nothing-moves", "c24 activate-editor-nothing-moves"].map((n) => [`day01.${n}`, true]),
    );
  });

  test("no step posts Return or Esc, activates or focuses Herdr, or uses open -a", () => {
    for (const file of [...Object.values(files), "scenarios/fixtures.ts"]) {
      const text = readFileSync(join(e2eRoot, file), "utf8");
      const hits = [
        /promptKey\(/,
        /["'](return|esc|escape|enter)["']/i,
        /\bopen -a\b|["']-a["']/,
        /activate\(\s*["']herdr["']/,
        /focus\([^)]*herdr/i,
        /appActivate\([^)]*herdr/i,
      ].filter((re) => re.test(text));
      expect({ file, hits: hits.map(String) }).toEqual({ file, hits: [] });
    }
  });
});

describe("day-02 and zones-01", () => {
  const unchanged = (s: Scenario) =>
    s.steps.flatMap((st) => st.checks.flatMap((c) => (c.kind === "unchanged" ? [[c.name, c.handledBy instanceof RegExp && !c.handledBy.test("") ? String(c.handledBy) : "none"]] : [])));
  const asBuilt = (s: Scenario) => s.steps.flatMap((st) => st.checks.filter((c) => c.asBuilt !== undefined).map((c) => [c.name, c.asBuilt]));

  test("--list shows day-02 (tags day, full, after day-01) and zones-01 (tag full, after day-02)", async () => {
    const out: string[] = [];
    expect(await main(["--list"], {}, { out: (l) => void out.push(l) })).toBe(0);
    expect(out.filter((l) => /^(day-02|zones-01)\t/.test(l))).toEqual([
      "day-02\tA focus hour with Claude alone, back to 50/50; docs in a second Chrome window on the big screen\ttags: day,full\tstart: after day-01",
      "zones-01\tFiddling with the split: give Chrome 60 %, overshoot to the edge, resize from the outer edge, ⇧-resize\ttags: full\tstart: after day-02",
    ]);
  });

  test("both scenarios have the Issue's checkpoints in order", async () => {
    expect(checkpoints(await loaded("day-02"))).toEqual(
      [
        "c1 focus-variant-full", "c2 peek-raises-only", "c3 back-to-halves", "c4 claude-forgotten", "c5 split-while-closed", "c6 claude-reseated", "c7 half-again",
        "c8 accidental-new", "c9 cancelled", "c10 web-on-aw", "c11 below-the-bar", "c12 chrome-b-full", "c13 two-chromes-nothing-moves", "c14 cmd-grave-shown-sibling",
        "c15 desk-follows-on-aw", "c16 link-into-parked-chrome", "c17 cmd-grave-parked-sibling", "c18 back-to-docs", "c19 dock-click-shows-dev-on-macbook", "c20 laptop-back",
        "c21 dev-back-on-aw",
      ].map((n) => `day02.${n}`),
    );
    expect(checkpoints(await loaded("zones-01"))).toEqual(
      [
        "c1 nothing-moves-mid-drag", "c2 split-040", "c3 claude-does-not-fit", "c4 docs-on-laptop", "c5 split-survives", "c6 magnet-half", "c7 third-then-half",
        "c8 clamped-to-a-tenth", "c9 outer-edge-floats", "c10 snapped-back", "c11 shift-resize-floats", "c12 back-to-midday",
      ].map((n) => `zones01.${n}`),
    );
  });

  test("every step has the owner's why, in the Issue's words", async () => {
    expect((await loaded("day-02")).steps.map((st) => [st.driver, st.why])).toEqual([
      ["panel", "For a deep-work hour I want Claude filling the laptop, and the 50/50 back afterwards."],
      ["hotkey", "I peek at the docs without leaving the focus layout."],
      ["hotkey", "The focus hour is over."],
      ["app", "Claude hung; while it restarts I give the docs more room, and Claude should fill what is left of its half, not its old size."],
      ["drag", "With Claude back I want the even split again."],
      ["hotkey", "I hit ⌃⌥⌘N by mistake."],
      ["panel", "I back out."],
      ["hotkey", "I read the docs on the big screen, next to my code."],
      ["app", "My docs Chrome is usually maximized with a full tab strip, so I snap it with the key."],
      ["app", "I switch to Chrome; with a window on each screen nothing should move."],
      ["hotkey", "I flip to my other Chrome window with ⌘`."],
      ["app", "From the docs I switch to GitHub Desktop; the big screen should show my code."],
      ["app", "I click a link in Claude, then flip Chrome windows with ⌘`."],
      ["hotkey", "Back to the docs on the big screen."],
      ["click", "While reading the docs I click GitHub Desktop in the Dock."],
      ["hotkey", "I wanted Dev on the big screen, so the laptop goes back to Claude and Chrome."],
      ["hotkey", "Code goes back where it lives."],
    ]);
    const back = "The keyboard puts it back in its half.";
    expect((await loaded("zones-01")).steps.map((st) => [st.driver, st.why])).toEqual([
      ["drag", "The docs page is cramped at half width."],
      ["hotkey", "I check the docs page on the laptop for a moment; my 60/40 must still be there."],
      ["drag", "Back to about half; the magnet makes it exact."],
      ["drag", "I try a narrow Claude, then undo it."],
      ["drag", "I overshoot the divider almost to the edge."],
      ["drag", "I grab Chrome by its right edge to make it narrower; that should just float it."],
      ["hotkey", back],
      ["drag", "With ⇧ I resize Chrome alone and leave the split as it is."],
      ["hotkey", back],
    ]);
  });

  test("every unchanged check in day-02 and zones-01 has a handledBy line, and every asBuilt resolves", async () => {
    const day02 = await loaded("day-02");
    const zones01 = await loaded("zones-01");
    expect(unchanged(day02)).toEqual([
      ["day02.c2 peek-raises-only", String(/^#\d+ cycleZone\b/)],
      ["day02.c9 cancelled", String(/^#\d+ cancelNewWorkspace\b/)],
      ["day02.c11 below-the-bar", String(/^#\d+ observed/)],
      ["day02.c13 two-chromes-nothing-moves", String(/^#\d+ activated\b/)],
      ["day02.c14 cmd-grave-shown-sibling", String(/^#\d+ activated\b/)],
      ["day02.c16 link-into-parked-chrome", String(/^#\d+ activated\b/)],
    ]);
    expect(unchanged(zones01)).toEqual([
      ["zones01.c6 magnet-half", String(/^#\d+ pointer\b/)],
      ["zones01.c11 shift-resize-floats", String(/^#\d+ pointer\b/)],
    ]);
    const parked = "docs/spec/switching-and-show-all.md#⌘-Tab to an app that also has a window here";
    expect(asBuilt(day02)).toEqual([
      ["day02.c4 claude-forgotten", "docs/spec/windows-come-and-go.md#An app that quits: every window is forgotten"],
      ["day02.c16 link-into-parked-chrome", parked],
      ["day02.c17 cmd-grave-parked-sibling", parked],
      ["day02.c19 dock-click-shows-dev-on-macbook", ".scratch/real-e2e/spec.md#Owner decisions"],
    ]);
    expect(asBuilt(zones01)).toEqual([["zones01.c9 outer-edge-floats", "docs/spec/zone-resize.md#Resizing by an outer edge makes the window free"]]);
    // The lint resolves each one against the spec's headings.
    expect(lintScenarios(await loadScenarios(e2eRoot), resolve(e2eRoot, ".."))).toEqual([]);
  });

  test("day-02 starts after day-01 from morning and leaves midday; zones-01 starts after day-02 from midday, and its last check is midday.holds()", async () => {
    const day02 = await loaded("day-02");
    const zones01 = await loaded("zones-01");
    expect([day02.start.kind, day02.start.after, zones01.start.kind, zones01.start.after]).toEqual(["after", "day-01", "after", "day-02"]);
    expect(day02.leaves).toContain("midday");
    expect(zones01.leaves).toContain("midday");
    expect(zones01.mayMove).toEqual([]);
    const last = zones01.steps.at(-1)?.checks.at(-1);
    expect(last?.name).toBe("zones01.c12 back-to-midday");
    // On a desk that is midday, the check passes; with Chrome-A free it fails as midday.holds does.
    const run = new FakeRun(stateFile("midday"));
    for (const [id, f] of [[101, { x: -242, y: -996, w: 960, h: 996 }], [102, { x: 718, y: -996, w: 960, h: 966 }], [106, { x: 718, y: -966, w: 960, h: 966 }], [104, { x: 0, y: 87, w: 735, h: 803 }], [105, { x: 735, y: 87, w: 735, h: 803 }]] as const) run.frames.set(id, { ...f });
    expect((await last?.judge(run.t(), {}))?.status).toBe("PASS");
    expect((await midday.holds(run.t())).status).toBe("PASS");
    Object.assign(run.state.workspaces[0]?.windows.find((w) => w.key === 5) ?? {}, { placement: "free", zone: null });
    expect(await last?.judge(run.t(), {})).toMatchObject({ status: "FAIL", actual: expect.stringContaining("chromeA is free, not in zone 2") });
  });

  test("⌘` goes only to Chrome's pid", () => {
    // One place posts ⌘`, with Chrome's pid and the window it expects in front.
    const day02 = readFileSync(join(e2eRoot, files["day-02"]), "utf8");
    expect([...day02.matchAll(/cmd\+grave/g)]).toHaveLength(1);
    expect(day02).toMatch(/press\("cmd\+grave", \{ pid: chromePid, window: \{ id: from \} \}\)/);
    expect(readFileSync(join(e2eRoot, files["zones-01"]), "utf8")).not.toContain("grave");
  });
});
