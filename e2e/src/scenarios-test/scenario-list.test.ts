import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { afterNotes, midday, SEED_TEMPLATES, twoScreens, WRITING } from "../../scenarios/fixtures";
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
  "day-03": "scenarios/day/day-03-a-call.scenario.ts",
  "displays-01": "scenarios/displays/displays-01-two-screens-all-day.scenario.ts",
  "day-04": "scenarios/day/day-04-notes-on-the-laptop.scenario.ts",
  "zones-02": "scenarios/zones/zones-02-rearranging-by-hand.scenario.ts",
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
        "c15 desk-follows-on-aw", "c16 link-into-parked-chrome", "c17 cmd-grave-parked-sibling", "c18 back-to-docs", "c19 dock-click-shows-dev", "c20 back-after-dock",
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
      ["hotkey", "I want the workspace I was using before I clicked GitHub Desktop."],
      ["hotkey", "Code goes back where it lives."],
    ]);
    const back = "The keyboard puts it back in its half.";
    expect((await loaded("zones-01")).steps.map((st) => [st.driver, st.why])).toEqual([
      ["drag", "The docs page is cramped at half width."],
      ["cli", "I check the docs page on the laptop for a moment, by koko switch, since ⌃⌥⌘4 opens Web where it was last; my 60/40 must still be there."],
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
      ["day02.c4 claude-forgotten", "docs/spec/windows-come-and-go.md#An app that quits leaves a waiting place"],
      ["day02.c16 link-into-parked-chrome", parked],
      ["day02.c17 cmd-grave-parked-sibling", parked],
      ["day02.c19 dock-click-shows-dev", ".scratch/archived/real-e2e/spec.md#Owner decisions"],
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
    expect(zones01.mayMove).toEqual(["com.anthropic.claudefordesktop"]);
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

  test("zones-01 steps 6-9 are unsure, not FAIL, when step 5's drag back to half was refused", async () => {
    const zones01 = await loaded("zones-01");
    const run = new FakeRun(stateFile("midday"));
    // Steps 6 and 8 dragged, so only step 5's refusal can make their checks unsure.
    const dragged = { mark: 0, drag: { ok: true as const, followed: true, timeline: [], droppedFrame: { x: -735, y: 202, w: 600, h: 878 }, shiftPhases: [] } };
    for (const name of ["zones01.c9", "zones01.c10", "zones01.c11", "zones01.c12"]) {
      const check = zones01.steps.flatMap((st) => st.checks).find((c) => c.name.startsWith(`${name} `));
      const v = await check?.judge(run.t(), { d5: { skip: "kh refused the drag: no_resize", mark: 0 }, d6: dragged, d8: dragged });
      expect({ name, status: v?.status, actual: v?.actual }).toEqual({ name, status: "CHECK", actual: expect.stringContaining("step 5's drag back to half was refused (kh refused the drag: no_resize)") });
    }
  });

  test("⌘` goes only to Chrome's pid", () => {
    // One place posts ⌘`, with Chrome's pid and the window it expects in front.
    const day02 = readFileSync(join(e2eRoot, files["day-02"]), "utf8");
    expect([...day02.matchAll(/cmd\+grave/g)]).toHaveLength(1);
    expect(day02).toMatch(/press\("cmd\+grave", \{ pid: chromePid, window: \{ id: from \} \}\)/);
    expect(readFileSync(join(e2eRoot, files["zones-01"]), "utf8")).not.toContain("grave");
  });
});

describe("day-03 and displays-01", () => {
  const unchanged = (s: Scenario) =>
    s.steps.flatMap((st) => st.checks.flatMap((c) => (c.kind === "unchanged" ? [[c.name, c.handledBy instanceof RegExp && !c.handledBy.test("") ? String(c.handledBy) : "none"]] : [])));
  const asBuilt = (s: Scenario) => s.steps.flatMap((st) => st.checks.filter((c) => c.asBuilt !== undefined).map((c) => [c.name, c.asBuilt]));

  test("--list shows day-03 (tags day, full, after day-02) and displays-01 (tag full, after day-03)", async () => {
    const out: string[] = [];
    expect(await main(["--list"], {}, { out: (l) => void out.push(l) })).toBe(0);
    expect(out.filter((l) => /^(day-03|displays-01)\t/.test(l))).toEqual([
      "day-03\tA call: WhatsApp and the shared Chrome page on the big screen, then everything goes home\ttags: day,full\tstart: after day-02",
      "displays-01\tTwo screens all day: each switches on its own, a click on the big screen's desktop, Dev and the docs go down to the laptop and back\ttags: full\tstart: after day-03",
    ]);
  });

  test("both scenarios have the Issue's checkpoints in order", async () => {
    expect(checkpoints(await loaded("day-03"))).toEqual(
      [
        "c1 whatsapp-waiting", "c2 new-follows-keyboard", "c3 named-call", "c4 whatsapp-brought-in", "c5 whatsapp-right-half", "c6 short-drag-stays",
        "c7 chrome-crossed", "c8 sent-home-keyboard-stays", "c9 tool-move-then-send", "c10 chrome-home", "c11 back-to-dev", "c12 alternation-ends-on-ai",
      ].map((n) => `day03.${n}`),
    );
    expect(checkpoints(await loaded("displays-01"))).toEqual(
      [
        "c1 laptop-switches-alone", "c2 laptop-back", "c3 big-screen-switches-alone", "c4 big-screen-back", "c5 focus-only", "c6 border-on-aw",
        "c7 border-on-macbook", "c8 call-on-aw", "c9 desktop-click-focuses-aw", "c10 code-where-i-clicked", "c11 dev-on-laptop", "c12 gh-does-not-fit",
        "c13 fits-at-two-thirds", "c14 half-on-laptop", "c15 dev-back-up", "c16 chrome-c-seated", "c17 floated-wide", "c18 no-border-free",
        "c19 tool-frame-kept", "c20 docs-on-laptop", "c21 docs-back-up", "c22 repark-own-display", "c23 repark-other-display", "c24 desk-as-found",
      ].map((n) => `displays01.${n}`),
    );
  });

  test("every step has the owner's why, in the Issue's words; the koko swap steps name it", async () => {
    expect((await loaded("day-03")).steps.map((st) => [st.driver, st.why])).toEqual([
      ["cli", "Like every morning, WhatsApp sits in the other workspace until a call."],
      ["hotkey", "The call starts; I flick to the big screen and make a workspace in the same breath."],
      ["panel", "Typing a name must replace the suggested one."],
      ["app", "I bring WhatsApp in for the call."],
      ["hotkey", "WhatsApp goes beside the page I will share."],
      ["drag", "I meant to float the page over the big screen, but let go too early."],
      ["drag", "The shared page goes on the left of the big screen for the call."],
      ["hotkey", "After the call the page goes back to the laptop, by its workspace number."],
      ["hotkey", "A window tool flung the page to the big screen by mistake, and I send it straight back."],
      ["hotkey", "The page goes back beside Claude."],
      ["hotkey", "The call is over; back to my code."],
      ["app", "I answer a message, check Claude, answer again, quickly, four times."],
    ]);
    const api = "I look up an API on the big screen.";
    const border = "Where I type is outlined, on either screen.";
    const docs = "I read the docs on the laptop for a while; koko swap trades the two screens, because a move there and back is no undo.";
    const peek = "An app showing a hidden window on its own must not leave it peeking out.";
    expect((await loaded("displays-01")).steps.map((st) => [st.driver, st.why])).toEqual([
      ["cli", "A message comes in; I look at it on the laptop, by koko switch, since ⌃⌥⌘5 opens Call where it was last."],
      ["hotkey", "Back to what I was reading."],
      ["cli", "I look up an API on the big screen, by koko switch, since ⌃⌥⌘4 opens Web where it was last."],
      ["hotkey", api],
      ["hotkey", "I want to type on the laptop; Ai is already there."],
      ["ax", border],
      ["ax", border],
      ["cli", "I put the call workspace on the big screen to read the notes, by koko switch, since ⌃⌥⌘5 opens Call where it was last."],
      ["click", "I click the big screen's empty desktop, meaning 'here'."],
      ["hotkey", "Back to the code on the screen I clicked."],
      ["hotkey", "For a review I put my code on the laptop and the notes up top."],
      ["drag", "GitHub Desktop runs off the screen, so I widen its side."],
      ["drag", "Up on the big screen half is enough."],
      ["hotkey", "My code goes back up."],
      ["app", "I open a second page for the docs."],
      ["drag", "I float the second page wide over the first."],
      ["ax", "Only windows in a zone are outlined."],
      ["ax", "A tool put the page where I wanted; switching away must not undo that."],
      ["cli", docs],
      ["cli", docs],
      ["ax", peek],
      ["ax", peek],
      ["ax", "I am done with the second page."],
    ]);
  });

  test("every unchanged check in day-03 and displays-01 has a handledBy line, and every asBuilt resolves", async () => {
    const day03 = await loaded("day-03");
    const displays01 = await loaded("displays-01");
    expect(unchanged(day03)).toEqual([
      ["day03.c4 whatsapp-brought-in", String(/^#\d+ activated\b/)],
      ["day03.c6 short-drag-stays", String(/^#\d+ pointer\b/)],
    ]);
    expect(unchanged(displays01)).toEqual([
      ["displays01.c5 focus-only", String(/^#\d+ switchToNumber [12]\b/)],
      ["displays01.c6 border-on-aw", String(/^#\d+ activated\b/)],
      ["displays01.c9 desktop-click-focuses-aw", String(/^#\d+ pointer\b/)],
      ["displays01.c13 fits-at-two-thirds", String(/^#\d+ pointer\b/)],
      ["displays01.c18 no-border-free", String(/^#\d+ activated\b/)],
    ]);
    expect(asBuilt(day03)).toEqual([
      ["day03.c6 short-drag-stays", "docs/spec/build-mode-and-templates.md#Seats: which app goes in which zone"],
      ["day03.c12 alternation-ends-on-ai", "docs/spec/switching-and-show-all.md#⌘-Tab to an app whose windows are all elsewhere: the desk follows"],
    ]);
    expect(asBuilt(displays01)).toEqual([]);
    expect(lintScenarios(await loadScenarios(e2eRoot), resolve(e2eRoot, ".."))).toEqual([]);
  });

  test("day-03 starts after day-02 from midday and leaves afterCall; displays-01 starts after day-03 and its last check is twoScreens.holds()", async () => {
    const day03 = await loaded("day-03");
    const displays01 = await loaded("displays-01");
    expect([day03.start.kind, day03.start.after, displays01.start.kind, displays01.start.after]).toEqual(["after", "day-02", "after", "day-03"]);
    expect(day03.leaves).toContain("afterCall");
    expect(displays01.leaves).toContain("twoScreens");
    const last = displays01.steps.at(-1)?.checks.at(-1);
    expect(last?.name).toBe("displays01.c24 desk-as-found");
    // On a desk that is afterCall, with the start frames it had, the check passes; with Chrome-A free it fails as twoScreens.holds does.
    const run = new FakeRun(stateFile("after-call"));
    const start = new Map<number, { x: number; y: number; width: number; height: number }>();
    for (const [id, f] of [[101, { x: -242, y: -996, w: 960, h: 996 }], [102, { x: 718, y: -996, w: 960, h: 966 }], [106, { x: 718, y: -966, w: 960, h: 966 }], [104, { x: 0, y: 87, w: 735, h: 803 }], [105, { x: 735, y: 87, w: 735, h: 803 }]] as const) {
      run.frames.set(id, { ...f });
      start.set(id, { x: f.x, y: f.y, width: f.w, height: f.h });
    }
    expect((await last?.judge(run.t(), { start }))?.status).toBe("PASS");
    expect((await twoScreens.holds(run.t())).status).toBe("PASS");
    run.frames.set(104, { x: 0, y: 117, w: 735, h: 803 });
    expect(await last?.judge(run.t(), { start })).toMatchObject({ status: "FAIL", actual: expect.stringContaining("window 104 moved") });
    run.frames.set(104, { x: 0, y: 87, w: 735, h: 803 });
    Object.assign(run.state.workspaces[0]?.windows.find((w) => w.key === 5) ?? {}, { placement: "free", zone: null });
    expect(await last?.judge(run.t(), { start })).toMatchObject({ status: "FAIL", actual: expect.stringContaining("chromeA is free, not in zone 2") });
  });

  test("displays-01 moves a workspace only by ⌃⌥⌘⇧→ and swaps by koko swap, never by koko move-workspace", () => {
    const text = readFileSync(join(e2eRoot, files["displays-01"]), "utf8");
    expect(text).not.toMatch(/moveWorkspace\(/);
    expect([...text.matchAll(/"ctrl\+alt\+cmd\+shift\+right"/g)]).toHaveLength(1);
    expect(text).not.toMatch(/"ctrl\+alt\+cmd\+(right|left)"/);
    expect([...text.matchAll(/koko\.swap\(/g)].length).toBeGreaterThan(0);
  });
});

describe("day-04 and zones-02", () => {
  const unchanged = (s: Scenario) =>
    s.steps.flatMap((st) => st.checks.flatMap((c) => (c.kind === "unchanged" ? [[c.name, c.handledBy instanceof RegExp && !c.handledBy.test("") ? String(c.handledBy) : "none"]] : [])));
  const asBuilt = (s: Scenario) => s.steps.flatMap((st) => st.checks.filter((c) => c.asBuilt !== undefined).map((c) => [c.name, c.asBuilt]));

  test("--list shows day-04 (tags day, full, after day-03) and zones-02 (tag full, after day-04)", async () => {
    const out: string[] = [];
    expect(await main(["--list"], {}, { out: (l) => void out.push(l) })).toBe(0);
    expect(out.filter((l) => /^(day-04|zones-02)\t/.test(l))).toEqual([
      "day-04\tNotes on the laptop: KokoBrain and Claude side by side or stacked, Todoist in a corner, saved as a template\ttags: day,full\tstart: after day-03",
      "zones-02\tRearranging by hand on the laptop: swap sides, a third window arrives, stack it, float it, drop it on the menu bar\ttags: full\tstart: after day-04",
    ]);
  });

  test("both scenarios have the Issue's checkpoints in order", async () => {
    expect(checkpoints(await loaded("day-04"))).toEqual(
      [
        "c1 notes-on-laptop", "c2 kokobrain-left", "c3 fetch-claude", "c4 claude-sent", "c5 back-to-notes", "c6 claude-does-not-fit", "c7 writing-priority",
        "c8 side-by-side-stack", "c9 todoist-corner", "c10 corner-magnet-third", "c11 first-variant-memory", "c12 writing-memory", "c13 todoist-forgotten",
        "c14 todoist-seat-catches", "c15 template-saved",
      ].map((n) => `day04.${n}`),
    );
    expect(checkpoints(await loaded("zones-02"))).toEqual(
      [
        "c1 term-ready", "c2 side-by-side", "c3 stacked-right", "c4 editor-forward", "c5 swapped", "c6 finder-stays-put", "c7 finder-stacked",
        "c8 cycle-by-key", "c9 shift-floats", "c10 below-the-bar", "c11 notes-glance", "c12 term-back", "c13 back-to-notes",
      ].map((n) => `zones02.${n}`),
    );
  });

  test("every step has the owner's why, in the Issue's words", async () => {
    expect((await loaded("day-04")).steps.map((st) => [st.driver, st.why])).toEqual([
      ["menu", "Afternoon writing happens on the laptop; I make its workspace from the menu."],
      ["hotkey", "KokoBrain's title bar cannot be grabbed, so I use the key."],
      ["app", "Claude is on the other laptop workspace; switching to it takes me there."],
      ["hotkey", "Claude comes along to my notes."],
      ["hotkey", "Back to the notes, with Claude there now."],
      ["hotkey", "Claude next to my notes."],
      ["panel", "Side by side does not fit, so I keep a second layout for writing."],
      ["panel", "In a ↔ stack both fit in the big zone."],
      ["hotkey", "My task list sits in the bottom-right corner."],
      ["drag", "The corner is too short for my list, so I drag its top edge up."],
      ["hotkey", "I look at the plain split again."],
      ["hotkey", "Back to my writing layout."],
      ["app", "Todoist stopped syncing, so I restart it."],
      ["app", "It should go back to its corner by itself."],
      ["panel", "I want this layout again tomorrow."],
    ]);
    expect((await loaded("zones-02")).steps.map((st) => [st.driver, st.why])).toEqual([
      ["cli", "Setup: a small task needs a terminal and an editor on the laptop."],
      ["drag", "Terminal on the left, editor on the right."],
      ["drag", "Today I want the editor on the left."],
      ["hotkey", "The editor is behind the terminal; I bring it forward."],
      ["drag", "The editor goes to the left half."],
      ["app", "I open a folder; the window should stay where macOS put it."],
      ["drag", "I keep the folder with the editor."],
      ["hotkey", "I flip between the folder and the editor."],
      ["drag", "With ⇧ I take it out of the stack and leave it floating."],
      ["drag", "I let go with the window up at the menu bar; it must not end under the bar."],
      ["hotkey", "I check my notes for a moment."],
      ["hotkey", "Back to the task; everything must be where I left it."],
      ["cli", "The task is done; I close its windows and its workspace."],
    ]);
  });

  test("every unchanged check in day-04 and zones-02 has a handledBy line, and every asBuilt resolves", async () => {
    const day04 = await loaded("day-04");
    const zones02 = await loaded("zones-02");
    expect(unchanged(day04)).toEqual([
      ["day04.c8 side-by-side-stack", String(/^#\d+ putFrontWindowInZone 1\b/)],
      ["day04.c10 corner-magnet-third", String(/^#\d+ pointer\b/)],
    ]);
    expect(unchanged(zones02)).toEqual([
      ["zones02.c4 editor-forward", String(/^#\d+ cycleZone\b/)],
      ["zones02.c6 finder-stays-put", String(/^#\d+ observed/)],
      ["zones02.c8 cycle-by-key", String(/^#\d+ cycleZone\b/)],
      ["zones02.c9 shift-floats", String(/^#\d+ pointer\b/)],
      ["zones02.c10 below-the-bar", String(/^#\d+ pointer\b/)],
    ]);
    expect(asBuilt(day04)).toEqual([
      ["day04.c4 claude-sent", "docs/spec/build-mode-and-templates.md#Seats: which app goes in which zone"],
      ["day04.c11 first-variant-memory", "docs/spec/build-mode-and-templates.md#Variants"],
    ]);
    expect(asBuilt(zones02)).toEqual([["zones02.c8 cycle-by-key", "docs/spec/send-and-hotkeys.md#Cycling the windows stacked in a zone"]]);
    expect(lintScenarios(await loadScenarios(e2eRoot), resolve(e2eRoot, ".."))).toEqual([]);
  });

  test("day-04 starts after day-03 from afterCall and leaves afterNotes; zones-02 starts after day-04 from afterNotes, moves nothing of the owner's, and its last check is afterNotes.holds()", async () => {
    const day04 = await loaded("day-04");
    const zones02 = await loaded("zones-02");
    expect([day04.start.kind, day04.start.after, zones02.start.kind, zones02.start.after]).toEqual(["after", "day-03", "after", "day-04"]);
    expect(day04.leaves).toContain("afterNotes");
    expect(zones02.leaves).toContain("afterNotes");
    expect(zones02.mayMove).toEqual([]);
    const last = zones02.steps.at(-1)?.checks.at(-1);
    expect(last?.name).toBe("zones02.c13 back-to-notes");
    // On a desk that is afterNotes the check passes; with a Term left, or Todoist out of its corner, it fails.
    const notesRun = () => {
      const run = new FakeRun(stateFile("after-notes"));
      for (const [id, f] of [[101, { x: -242, y: -996, w: 960, h: 996 }], [102, { x: 718, y: -996, w: 960, h: 966 }], [106, { x: 718, y: -966, w: 960, h: 966 }], [104, { x: 0, y: 87, w: 852, h: 803 }], [108, { x: 30, y: 87, w: 852, h: 803 }], [109, { x: 882, y: 354.7, w: 588, h: 535.3 }]] as const) run.frames.set(id, { ...f });
      run.seedTemplates = [...SEED_TEMPLATES, { name: "Writing", zones: WRITING, accordions: [{ zone: 1, direction: "horizontal" }] }];
      return run;
    };
    const run = notesRun();
    expect((await last?.judge(run.t(), {}))?.status).toBe("PASS");
    expect((await afterNotes.holds(run.t())).status).toBe("PASS");
    const term = notesRun();
    term.state.workspaces.push({ id: 7, number: 7, preferredDisplay: null, name: "Term", windows: [], zones: [], variants: [], waiting: [] });
    expect(await last?.judge(term.t(), {})).toMatchObject({ status: "FAIL", actual: expect.stringContaining('a workspace named "Term" is left') });
    const moved = notesRun();
    Object.assign(moved.state.workspaces[5]?.windows.find((w) => w.key === 9) ?? {}, { zone: 11 });
    expect(await last?.judge(moved.t(), {})).toMatchObject({ status: "FAIL", actual: expect.stringContaining("todoist is in zone 2, not in zone 3") });
  });

  test("kitty is quit only through the registry's pid and lstart check, Todoist only after its unsaved-work check", () => {
    const zones02 = readFileSync(join(e2eRoot, files["zones-02"]), "utf8");
    expect(zones02).toMatch(/apps\.quitOwned\(/);
    expect(zones02).not.toMatch(/ensureNotRunning\(|["']kill["']|-TERM/);
    const day04 = readFileSync(join(e2eRoot, files["day-04"]), "utf8");
    expect(day04).toMatch(/apps\.ensureNotRunning\("todoist"\)/);
    expect(day04).not.toMatch(/quitOwned\(|["']kill["']|-TERM/);
  });
});
