import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import type { Scenario } from "../dsl/scenario";
import { loadScenarios, main } from "../run";
import { e2eRoot } from "../static/scan";

const files = {
  "build-01": "scenarios/build/build-01-koko-starts-with-nothing.scenario.ts",
  "day-01": "scenarios/day/day-01-morning-the-coding-desk.scenario.ts",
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
