import { expect, test } from "bun:test";
import { loadScenarios } from "../run";
import { e2eRoot } from "../static/scan";
import { AW, MB, FakeRun, awMainDisplays, awMainState, khDisplays, stateFile } from "./fakes";
import type { KhDragPlan } from "../drivers/kh-types";
import { readDesk, WRITING, SEED_TEMPLATES, rectOf } from "../../scenarios/fixtures";
import day02 from "../../scenarios/day/day-02-a-focus-hour-and-a-second-chrome.scenario";
import day03 from "../../scenarios/day/day-03-a-call.scenario";
import displays01 from "../../scenarios/displays/displays-01-two-screens-all-day.scenario";

const catalogue = (await loadScenarios(e2eRoot)).map(e => e.scenario).filter(s => !s.id.startsWith("harness-"));
for (const main of ["AW", "MB"] as const) {
  const prepare = (name: Parameters<typeof stateFile>[0]) => main === "AW"
    ? new FakeRun(awMainState(stateFile(name)), awMainDisplays)
    : new FakeRun(stateFile(name), khDisplays);

  test(`all eleven catalogue starts rebuild and verify their desk with ${main} main`, async () => {
    expect(catalogue).toHaveLength(11);
    for (const scenario of catalogue) {
      const run = prepare("fresh");
      const t = run.t(), ctx = scenario.context();
      await scenario.start.build(t, ctx);
      const held = await scenario.start.holds(t, ctx);
      expect({ id: scenario.id, actual: held.status === "PASS" ? "" : held.actual }).toEqual({ id: scenario.id, actual: "" });
      expect(run.mac.calls.some(argv => argv[0] === "displayplacer")).toBe(false);
    }
  });

  test(`workspace hotkeys use the physical laptop's initial number with ${main} main`, async () => {
    const ai = main === "AW" ? 2 : 1;
    const displayRun = prepare("after-call");
    await displays01.steps[4]!.run(displayRun.t(), displays01.context());
    expect(displayRun.posts.some(p => p.startsWith(`ctrl+alt+cmd+${ai} on ${AW} `))).toBe(true);
    const sendRun = prepare("after-call");
    const page = sendRun.windows().find(w => w.title?.includes("koko-e2e-A"))!;
    await sendRun.koko().switchTo(5, AW);
    await sendRun.koko().send(5, page.key);
    const ctx = day03.context();
    await day03.steps.find(step => step.text.startsWith("The call ends"))!.run(sendRun.t(), ctx);
    expect(sendRun.posts.some(p => p.startsWith(`ctrl+alt+cmd+shift+${ai} on ${AW} `))).toBe(true);
  });

  test(`catalogue checkpoints judge the physical frames and workspace identities with ${main} main`, async () => {
    async function judge(id: string, name: string, run: FakeRun, ctx = {}) {
      const check = catalogue.find(s => s.id === id)!.steps.flatMap(st => st.checks).find(c => c.name.startsWith(name + " "))!;
      const v = await check.judge(run.t(), ctx);
      expect({ check: name, status: v.status, failure: v.status === "PASS" ? "" : v.actual }).toEqual({ check: name, status: "PASS", failure: "" });
    }
    const freshRun = prepare("fresh");
    const desk = await readDesk(freshRun.t());
    await judge("build-01", "build01.c3", freshRun, { desk });
    await judge("build-01", "build01.c4", freshRun, { desk });
    const morning = prepare("morning");
    morning.desktop.menu = async () => ({ labels: [main === "AW" ? "koko.spaces, 3 Dev | 2 Ai" : "koko.spaces, 1 Ai | 3 Dev"], workspaces: [], section: null, deleteSubmenu: false, tracked: [] });
    await judge("day-02", "day02.c3", morning);
    await judge("day-03", "day03.c11", morning);
    morning.desktop.menu = async () => ({ labels: ["koko.spaces, stale order"], workspaces: [], section: null, deleteSubmenu: false, tracked: [] });
    const labelCheck = day03.steps.flatMap(st => st.checks).find(c => c.name.startsWith("day03.c11 "))!;
    expect((await labelCheck.judge(morning.t(), {})).status).toBe("FAIL");
    await judge("zones-01", "zones01.c12", prepare("midday"));
    await judge("zones-01", "zones01.c10", prepare("midday"));
    const call = prepare("after-call");
    call.events.emit(`#4 activated queued 1 shown [${MB}:6 ${AW}:3] -> [${MB}:1 ${AW}:3] effects 1`);
    call.clock.advance(5);
    await judge("day-04", "day04.c3", call);
    const notes = prepare("after-notes");
    notes.seedTemplates = [...SEED_TEMPLATES, { name: "Writing", zones: WRITING, accordions: [{ zone: 1, direction: "horizontal" }] }];
    await judge("zones-02", "zones02.c13", notes);
    const coding = prepare("coding");
    const dev = coding.state.workspaces.find(w => w.number === 3)!;
    const byApp = (app: string) => dev.windows.find(w => w.bundleId === app)!.key;
    await judge("presets-01", "presets01.c7", coding, {
      keys: { herdr: byApp("dev.herdr.app"), gh: byApp("com.github.GitHubClient"), vscode: byApp("com.microsoft.VSCode") },
      c4: new Map(dev.windows.map(w => [w.windowID, rectOf(coding.frames.get(w.windowID)!)])),
    });
    await judge("presets-02", "presets02.c7", prepare("owner-split"), { research: 8 });
    await judge("presets-04", "presets04.c7", freshRun, { plan: 3, before: { number: main === "AW" ? 1 : 2, frames: new Map() } });
  });

  test(`the short drag leaves Chrome's center on the laptop with ${main} main`, async () => {
    const run = prepare("midday");
    const chrome = run.windows().find(w => w.title?.includes("koko-e2e-A"))!;
    const before = run.frames.get(chrome.windowID)!;
    const panel = run.displays.find(d => d.builtIn)!.frame;
    const calls: KhDragPlan[] = [];
    const originalDrag = run.kh.drag.bind(run.kh);
    run.kh.drag = async plan => { calls.push(plan); return originalDrag(plan); };
    await day03.steps.find(step => step.text.startsWith("A too-short first drag"))!.run(run.t(), day03.context());
    expect(calls).toHaveLength(1);
    const [plan] = calls as [KhDragPlan];
    const center = { x: before.x + before.w / 2 + plan.to.x - plan.from.x, y: before.y + before.h / 2 + plan.to.y - plan.from.y };
    expect(center.x).toBeGreaterThanOrEqual(panel.x);
    expect(center.x).toBeLessThan(panel.x + panel.w);
    expect(center.y).toBeGreaterThanOrEqual(panel.y);
    expect(center.y).toBeLessThan(panel.y + panel.h);
    expect(run.displays.some(({ frame: f }) => plan.to.x >= f.x && plan.to.x < f.x + f.w && plan.to.y >= f.y && plan.to.y < f.y + f.h)).toBe(true);
  });

  for (const dock of ["AW", "MB"] as const) {
    test(`Dock on ${dock} with ${main} main sends Back to the clicked display`, async () => {
      const run = prepare("midday"), t = run.t(), ctx = day02.context();
      const ai = main === "AW" ? 2 : 1;
      const screenId = dock === "AW" ? AW : MB;
      const screen = run.displays.find(d => `${d.uuid}#0` === screenId)!;
      const before = dock === "AW" ? 4 : ai;
      await run.koko().switchTo(4, AW);
      const tile = { x: screen.frame.x + 12, y: screen.frame.y + 15, w: 32, h: 32 };
      run.desktop.dockItem = async () => tile;
      run.kh.clickDock = async (point) => {
        expect(point).toEqual({ x: tile.x + 16, y: tile.y + 16 });
        run.events.emit("#100 pointer queued 1 effects 0");
        run.clock.advance(2);
        await run.koko().switchTo(3, screenId);
        if (dock === "MB") {
          const gh = run.windows().find(w => w.bundleId === "com.github.GitHubClient")!;
          run.frames.get(gh.windowID)!.w = 960; // The app enforces its independently measured minimum.
        }
        run.events.emit(`#101 activated queued 1 shown [${screenId}:${before}] -> [${screenId}:3] effects 1`);
        run.clock.advance(2);
      };
      const click = day02.steps[14]!, back = day02.steps[15]!;
      await click.run(t, ctx);
      const result = await click.checks[0]!.judge(t, ctx);
      expect(result.actual).toBe(`the ${dock} Dock click selected Dev`);
      expect(result.status).toBe("PASS");
      if (dock === "MB") {
        const gh = run.windows().find(w => w.bundleId === "com.github.GitHubClient")!;
        run.frames.get(gh.windowID)!.w = 735;
        expect((await click.checks[0]!.judge(t, ctx)).status).toBe("FAIL");
      }
      await back.run(t, ctx);
      expect(run.posts.at(-1)).toStartWith(`ctrl+alt+cmd+b on ${screenId} `);
      await run.koko().switchTo(before, screenId);
      expect((await back.checks[0]!.judge(t, ctx)).status).toBe("PASS");
    });
  }
}

test("a changed main display after preparation cannot silently exchange Ai and the spare", async () => {
  const initial = new FakeRun(stateFile("fresh")).t();
  const later = new FakeRun(awMainState(stateFile("fresh")), awMainDisplays).t();
  later.ports.catalogueDisplays = await readDesk(initial);
  let abort = "";
  later.ports.onDisplayMismatch = reason => { abort = reason; };
  await expect(readDesk(later)).rejects.toThrow("changed after preflight");
  expect(abort).toContain("changed after preflight");
});
