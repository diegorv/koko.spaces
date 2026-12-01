import build01 from "../../scenarios/build/build-01-koko-starts-with-nothing.scenario";
import { describe, expect, test } from "bun:test";
import day01 from "../../scenarios/day/day-01-morning-the-coding-desk.scenario";
import { afterCall, afterNotes, focusWindow, fresh, midday, morning, postKey, probedFact, readDesk, reassert, SEED_TEMPLATES, shownBorders, twoScreens, workspaceOf } from "../../scenarios/fixtures";
import type { KhRect, KhWindow } from "../drivers/kh-types";
import type { OwnedWindow } from "../drivers/registry";
import type { KokoState, KWorkspace } from "../oracles/state";
import { awMainState, awMainDisplays, AW, FakeRun, khDisplays, MB, stateFile } from "./fakes";

// The sanity table's numbers (Issue 08, Notation), written out so the fake desk is checked against them,
// not against the oracle's own math.
const sanity: Record<string, KhRect> = {
  herdr: { x: -242, y: -996, w: 960, h: 996 },
  gh: { x: 718, y: -996, w: 960, h: 966 },
  vscode: { x: 718, y: -966, w: 960, h: 966 },
  claude: { x: 0, y: 87, w: 735, h: 803 },
  chromeA: { x: 735, y: 87, w: 735, h: 803 },
};
const ids = { herdr: 101, gh: 102, claude: 104, chromeA: 105, vscode: 106 };

/** The morning testdata with the AX frames a correct desk has. */
function morningRun(change: (s: KokoState, frames: Map<number, KhRect>) => void = () => {}): FakeRun {
  const run = new FakeRun(stateFile("morning"));
  for (const [role, id] of Object.entries(ids)) run.frames.set(id, { ...(sanity[role] as KhRect) });
  change(run.state, run.frames);
  return run;
}

describe("desk fixtures", () => {
  test("fresh.build runs the fresh start with SEED_TEMPLATES and no koko mutation", async () => {
    const run = new FakeRun(stateFile("morning"));
    await fresh.build(run.t());
    expect(run.calls).toEqual(["freshStart launch true"]);
    expect(run.mutations()).toEqual([]);
    expect((await fresh.holds(run.t())).status).toBe("PASS");

    const other = new FakeRun(stateFile("morning"));
    other.seedTemplates = SEED_TEMPLATES.slice(1);
    await expect(fresh.build(other.t())).rejects.toThrow("could not build fresh: the seed's templates are not SEED_TEMPLATES");
    expect(other.calls).toEqual([]);

    // No launched line after the start: the build says so.
    const silent = new FakeRun(stateFile("morning"));
    silent.safety.freshStart = async () => void silent.calls.push("freshStart");
    await expect(fresh.build(silent.t())).rejects.toThrow("could not build fresh: koko logged no #n launched line");
  });

  test("morning.build issues the CLI calls in order, with --json, --display on new, --workspace on template and --seat on every zone", async () => {
    // VS Code and Claude open on the MacBook, Chrome on the AW: VS Code and Chrome need a send, Claude is already in Ai.
    const run = new FakeRun(stateFile("fresh"));
    run.opensOn = { vscode: "MB", claude: "MB", chrome: "AW" };
    await morning.build(run.t());
    const key = (title: RegExp) => run.windows().find((w) => title.test(w.title ?? ""))?.key;
    const vs = key(/koko-e2e-dev/);
    const cl = run.windows().find((w) => w.bundleId === "com.anthropic.claudefordesktop")?.key;
    const ch = key(/koko-e2e-A/);
    expect(run.mutations()).toEqual([
      "rename 1 Ai",
      `new --name Dev --display ${AW}`,
      "template e2e Dev ↕ --workspace 3",
      "send 3 --window 1",
      // Outside build mode only `--seat` seats (owner decision on Issue 10).
      "zone 1 --window 1 --seat",
      "send 3 --window 2",
      `send 3 --window ${vs}`,
      `zone 2 --window ${vs} --seat`,
      "zone 2 --window 2 --seat",
      `zone 1 --window ${cl} --seat`,
      `send 1 --window ${ch}`,
      `zone 2 --window ${ch} --seat`,
    ]);
    expect(run.kokoArgv().every((a) => a[1] === "--json")).toBe(true);
    expect(run.calls).toEqual(["apps newWindow vscode koko-e2e-dev", "apps launch claude", "apps newWindow chrome A"]);
    expect((await morning.holds(run.t())).status).toBe("PASS");

    // Each app on its own display: no conditional send; a start that is not fresh is built first.
    const own = new FakeRun(stateFile("morning"));
    own.opensOn = { vscode: "AW", claude: "MB", chrome: "MB" };
    own.state.workspaces[0]?.windows.splice(0);
    own.state.workspaces[2]?.windows.splice(0);
    await morning.build(own.t());
    expect(own.calls[0]).toBe("freshStart launch true");
    expect(own.mutations().filter((m) => m.startsWith("send"))).toEqual(["send 3 --window 1", "send 3 --window 2"]);
  });

  test("fresh.holds accepts state-fresh.json and rejects a third workspace, a seat and a zone that is not a half", async () => {
    expect((await fresh.holds(new FakeRun(stateFile("fresh")).t())).status).toBe("PASS");
    const rejects = async (change: (s: KokoState) => void, needle: string) => {
      const run = new FakeRun(stateFile("fresh"));
      change(run.state);
      const v = await fresh.holds(run.t());
      expect({ status: v.status, names: v.actual.includes(needle), actual: v.actual }).toEqual({ status: "FAIL", names: true, actual: v.actual });
    };
    await rejects((s) => void s.workspaces.push({ id: 9, number: 3, preferredDisplay: null, name: "Workspace 3", windows: [], zones: [], variants: [], waiting: [] }), "3 workspaces");
    await rejects((s) => void s.workspaces[0]?.zones[1]?.apps.push("com.google.Chrome"), "workspace 1 zone 2 seats [com.google.Chrome], not []");
    await rejects((s) => void Object.assign(s.workspaces[1]?.zones[0] ?? {}, { width: 0.6 }), "workspace 2 zones (0, 0, 0.6, 1)");
  });

  test("morning.holds accepts state-morning.json with matching fake AX frames and rejects Dev zone 2 without its vertical mark, a missing Chrome seat, Claude 30 pt off its zone, the MacBook showing workspace 2 and source file", async () => {
    expect(await morning.holds(morningRun().t())).toMatchObject({ status: "PASS", actual: "morning holds" });
    const rejects = async (change: (s: KokoState, f: Map<number, KhRect>) => void, needle: string) => {
      const v = await morning.holds(morningRun(change).t());
      expect({ status: v.status, names: v.actual.includes(needle), actual: v.actual }).toEqual({ status: "FAIL", names: true, actual: v.actual });
    };
    await rejects((s) => void Object.assign(s.workspaces[2]?.zones[1] ?? {}, { accordion: null }), "workspace 3 zone 2 accordion none, not vertical");
    await rejects((s) => void s.workspaces[0]?.zones[1]?.apps.splice(0), "workspace 1 zone 2 seats [], not [com.google.Chrome]");
    await rejects((_, f) => void f.set(ids.claude, { ...(sanity.claude as KhRect), y: 117 }), "claude at x 0, y 117, 735 × 803: y +30 pt");
    await rejects((s) => void Object.assign(s.displays[0] ?? {}, { activeWorkspace: 2 }), "workspace 2 is shown on MB, not hidden");
    await rejects((s) => void Object.assign(s, { source: "file" }), "source is not live");
  });

  test("midday.build issues morning's calls, then the variant, template, Web and Chrome-B calls in order, with --display on every display-scoped one", async () => {
    // Chrome-B opens on the MacBook, in Ai: it is sent to Web before it is seated there.
    const run = morningRun();
    run.opensOn = { chrome: "MB" };
    await midday.build(run.t());
    const b = run.windows().find((w) => /koko-e2e-B/.test(w.title ?? ""))?.key;
    const middayCalls = [
      "variant-add Focus --workspace 1",
      "template Full --workspace 1",
      "variant Variant 1 --workspace 1",
      `new --name Web --display ${AW}`,
      "template Full --workspace 4",
      `send 4 --window ${b}`,
      // Only --seat gives Web's zone 1 its seat outside build mode.
      `zone 1 --window ${b} --seat`,
      `switch 3 --display ${AW}`,
    ];
    expect(run.mutations()).toEqual(middayCalls);
    expect(run.calls).toEqual(["apps newWindow chrome B"]);
    expect(await midday.holds(run.t())).toMatchObject({ status: "PASS", actual: "midday holds" });

    // From a desk that is not morning, morning is built first; Chrome-B opening on the AW is already in Web.
    const own = new FakeRun(stateFile("fresh"));
    own.opensOn = { vscode: "AW", claude: "MB", chrome: "AW" };
    await midday.build(own.t());
    const ownB = own.windows().find((w) => /koko-e2e-B/.test(w.title ?? ""))?.key;
    const all = own.mutations();
    expect(all[0]).toBe("rename 1 Ai");
    expect(all.slice(all.indexOf("variant-add Focus --workspace 1"))).toEqual(middayCalls.filter((m) => !m.startsWith("send")).map((m) => m.replace(`--window ${b}`, `--window ${ownB}`)));
    // Every display-scoped command names its display, every workspace-scoped one its workspace.
    for (const argv of own.kokoArgv()) {
      if (["new", "switch"].includes(argv[0] as string)) expect(argv).toContain("--display");
      if (["variant-add", "variant", "template"].includes(argv[0] as string)) expect({ argv, display: argv.includes("--display"), workspace: argv.includes("--workspace") }).toEqual({ argv, display: false, workspace: true });
    }
    expect((await midday.holds(own.t())).status).toBe("PASS");
  });

  test("midday.holds accepts state-midday.json with matching fake frames, and rejects a missing Focus variant, Focus active, Web without its Chrome seat and Ai at 0.45", async () => {
    const middayRun = (change: (s: KokoState) => void = () => {}) => {
      const run = new FakeRun(stateFile("midday"));
      for (const [role, id] of Object.entries(ids)) run.frames.set(id, { ...(sanity[role] as KhRect) });
      change(run.state);
      return run;
    };
    expect(await midday.holds(middayRun().t())).toMatchObject({ status: "PASS", actual: "midday holds" });
    const rejects = async (change: (s: KokoState) => void, needle: string) => {
      const v = await midday.holds(middayRun(change).t());
      expect({ status: v.status, names: v.actual.includes(needle), actual: v.actual }).toEqual({ status: "FAIL", names: true, actual: v.actual });
    };
    await rejects((s) => void s.workspaces[0]?.variants.splice(1), "workspace 1 variants [Variant 1], not [Variant 1, Focus]");
    await rejects((s) => {
      for (const v of s.workspaces[0]?.variants ?? []) v.active = v.name === "Focus";
    }, "workspace 1 active variant Focus, not Variant 1");
    await rejects((s) => void Object.assign(s.workspaces[3]?.zones[0] ?? {}, { apps: [] }), "workspace 4 zone 1 seats [], not [com.google.Chrome]");
    await rejects((s) => {
      Object.assign(s.workspaces[0]?.zones[0] ?? {}, { width: 0.45 });
      Object.assign(s.workspaces[0]?.zones[1] ?? {}, { x: 0.45, width: 0.55 });
    }, "workspace 1 zones (0, 0, 0.45, 1) (0.45, 0, 0.55, 1), not (0, 0, 0.5, 1) (0.5, 0, 0.5, 1)");
    await rejects((s) => void Object.assign(s.workspaces[0]?.variants[1]?.zones[0] ?? {}, { apps: ["com.anthropic.claudefordesktop"] }), "workspace 1 variant Focus zone 1 seats [com.anthropic.claudefordesktop], not [com.anthropic.claudefordesktop, com.google.Chrome]");
  });

  /** A testdata desk with the sanity table's AX frames. */
  const deskRun = (name: "midday" | "after-call" | "after-notes", change: (s: KokoState) => void = () => {}) => {
    const run = new FakeRun(stateFile(name));
    for (const [role, id] of Object.entries(ids)) run.frames.set(id, { ...(sanity[role] as KhRect) });
    change(run.state);
    return run;
  };
  const whatsapp = "net.whatsapp.WhatsApp";

  test("afterCall.build issues midday's calls, then new Call with --display, send and zone for WhatsApp and the switch back, launching WhatsApp only when it is not running", async () => {
    // WhatsApp runs, free in Ai: no launch.
    const run = deskRun("midday");
    await afterCall.build(run.t());
    const callCalls = [`new --name Call --display ${AW}`, "send 5 --window 3", "zone 2 --window 3 --seat", `switch 3 --display ${AW}`];
    expect(run.mutations()).toEqual(callCalls);
    expect(run.calls).toEqual([]);
    expect(await afterCall.holds(run.t())).toMatchObject({ status: "PASS", actual: "afterCall holds" });

    // WhatsApp not running: the suite launches it, and a desk that is not midday is built first.
    const own = new FakeRun(stateFile("fresh"));
    own.opensOn = { vscode: "AW", claude: "MB", chrome: "AW" };
    own.state.workspaces[0]?.windows.splice(own.state.workspaces[0].windows.findIndex((w) => w.bundleId === whatsapp), 1);
    await afterCall.build(own.t());
    const wa = own.windows().find((w) => w.bundleId === whatsapp)?.key;
    expect(own.calls).toContain("apps launch whatsapp");
    const all = own.mutations();
    expect(all[0]).toBe("rename 1 Ai");
    expect(all.slice(-4)).toEqual(callCalls.map((m) => m.replace("--window 3", `--window ${wa}`)));
    expect((await afterCall.holds(own.t())).status).toBe("PASS");
  });

  test("afterCall.holds accepts state-after-call.json and rejects Call zone 1 seating Chrome and Ai zone 2 without its seat", async () => {
    expect(await afterCall.holds(deskRun("after-call").t())).toMatchObject({ status: "PASS", actual: "afterCall holds" });
    const rejects = async (change: (s: KokoState) => void, needle: string) => {
      const v = await afterCall.holds(deskRun("after-call", change).t());
      expect({ status: v.status, names: v.actual.includes(needle), actual: v.actual }).toEqual({ status: "FAIL", names: true, actual: v.actual });
    };
    await rejects((s) => void s.workspaces[4]?.zones[0]?.apps.push("com.google.Chrome"), "workspace 5 zone 1 seats [com.google.Chrome], not []");
    await rejects((s) => void Object.assign(s.workspaces[0]?.zones[1] ?? {}, { apps: [] }), "workspace 1 zone 2 seats [], not [com.google.Chrome]");
    // Chrome-A dropped in Call's empty zone 1.
    await rejects((s) => {
      const ai = s.workspaces[0];
      const chrome = ai?.windows.splice(ai.windows.findIndex((w) => w.key === 5), 1)[0];
      if (chrome !== undefined) s.workspaces[4]?.windows.push({ ...chrome, zone: 8 });
    }, "workspace 5 zone 1 holds");
  });

  test("twoScreens.build only switches when the parts are there with the wrong workspaces shown, and rebuilds otherwise", async () => {
    // The AW shows Web: the parts are there, so two switches put Ai and Dev back.
    const run = deskRun("after-call", (s) => void Object.assign(s.displays[1] ?? {}, { activeWorkspace: 4 }));
    expect((await twoScreens.holds(run.t())).status).toBe("FAIL");
    await twoScreens.build(run.t());
    expect(run.mutations()).toEqual([`switch 1 --display ${MB}`, `switch 3 --display ${AW}`]);
    expect(run.calls).toEqual([]);
    expect(await twoScreens.holds(run.t())).toMatchObject({ status: "PASS", actual: "twoScreens holds" });

    // No Call: afterCall is built, then the same two switches.
    const bare = deskRun("midday");
    await twoScreens.build(bare.t());
    expect(bare.mutations()).toEqual([`new --name Call --display ${AW}`, "send 5 --window 3", "zone 2 --window 3 --seat", `switch 3 --display ${AW}`, `switch 1 --display ${MB}`, `switch 3 --display ${AW}`]);
    expect((await twoScreens.holds(bare.t())).status).toBe("PASS");
  });

  test("twoScreens.holds ignores an extra workspace, an extra template and Claude's absence from Ai", async () => {
    const run = deskRun("after-call", (s) => {
      s.workspaces.push({ id: 9, number: 6, preferredDisplay: null, name: "Notes", windows: [], zones: [], variants: [], waiting: [] });
      const ai = s.workspaces[0];
      ai?.windows.splice(ai.windows.findIndex((w) => w.key === 4), 1);
    });
    run.seedTemplates = [...SEED_TEMPLATES, { name: "Code split", zones: [{ x: 0, y: 0, w: 0.47, h: 1 }, { x: 0.47, y: 0, w: 0.53, h: 1 }], accordions: [] }];
    expect(await twoScreens.holds(run.t())).toMatchObject({ status: "PASS", actual: "twoScreens holds" });
    expect((await afterCall.holds(run.t())).actual).toContain("claude is not in koko state");

    // presets-01's 0.47 split holds, with Dev's windows at that split; any other split does not.
    const split = (f: number) =>
      deskRun("after-call", (s) => {
        Object.assign(s.workspaces[2]?.zones[0] ?? {}, { width: f });
        Object.assign(s.workspaces[2]?.zones[1] ?? {}, { x: f, width: 1 - f });
      });
    const owner = split(0.47);
    const w1 = 0.47 * 1920;
    owner.frames.set(ids.herdr, { x: -242, y: -996, w: w1, h: 996 });
    owner.frames.set(ids.gh, { x: -242 + w1, y: -996, w: 1920 - w1, h: 966 });
    owner.frames.set(ids.vscode, { x: -242 + w1, y: -966, w: 1920 - w1, h: 966 });
    expect((await twoScreens.holds(owner.t())).status).toBe("PASS");
    expect((await twoScreens.holds(split(0.45).t())).actual).toContain("workspace 3 zones (0, 0, 0.45, 1)");
  });

  const writingRow = {
    name: "e2e Writing",
    zones: [
      { x: 0, y: 0, w: 0.6, h: 1 },
      { x: 0.6, y: 0, w: 0.4, h: 1 / 3 },
      { x: 0.6, y: 1 / 3, w: 0.4, h: 2 / 3 },
    ],
    accordions: [{ zone: 1, direction: "horizontal" as const }],
  };
  /** The owner's "Writing" as day-04 step 15 saves it: e2e Writing's zones and mark under another name. */
  const savedWriting = { ...writingRow, name: "Writing" };

  test("SEED_TEMPLATES holds e2e Writing with the 1/3 line and zone 1 horizontal", () => {
    expect(SEED_TEMPLATES.find((x) => x.name === "e2e Writing")).toEqual(writingRow);
  });

  test("afterNotes.build issues afterCall's calls, then the Notes, template, zone, variant-add, e2e Writing, Todoist and save calls in order, with --display on every display-scoped one", async () => {
    // KokoBrain and Todoist do not run: the suite launches both, and each opens in Notes on the MacBook.
    const run = deskRun("after-call");
    await afterNotes.build(run.t());
    const key = (bundle: string) => run.windows().find((w) => w.bundleId === bundle)?.key;
    const kb = key("com.diegorv.kokobrain");
    const td = key("com.todoist.mac.Todoist");
    const notesCalls = (kbSend: boolean, tdSend: boolean, overwrite: boolean) => [
      `new --name Notes --display ${MB}`,
      "template 60 / 40 --workspace 6",
      ...(kbSend ? [`send 6 --window ${kb}`] : []),
      // Outside build mode only --seat seats (owner decision on Issue 10).
      `zone 1 --window ${kb} --seat`,
      "send 6 --window 4",
      "zone 2 --window 4 --seat",
      "variant-add writing --workspace 6",
      "template e2e Writing --workspace 6",
      "zone 1 --window 4 --seat",
      ...(tdSend ? [`send 6 --window ${td}`] : []),
      `zone 3 --window ${td} --seat`,
      `save Writing${overwrite ? " --overwrite" : ""} --workspace 6`,
    ];
    expect(run.mutations()).toEqual(notesCalls(false, false, false));
    expect(run.calls).toEqual(["apps launch kokobrain", "apps launch todoist"]);
    expect(await afterNotes.holds(run.t())).toMatchObject({ status: "PASS", actual: "afterNotes holds" });
    for (const argv of run.kokoArgv()) {
      if (["new", "switch"].includes(argv[0] as string)) expect(argv).toContain("--display");
      if (["variant-add", "template", "save"].includes(argv[0] as string)) expect({ argv, display: argv.includes("--display"), workspace: argv.includes("--workspace") }).toEqual({ argv, display: false, workspace: true });
    }

    // The owner's KokoBrain and Todoist run, each in Ai: both are sent to Notes, nothing is launched. A Writing
    // left by an earlier run is overwritten.
    const own = deskRun("after-call", (s) => {
      const base = { display: MB, visibility: "shown" as const, placement: "free" as const, zone: null, zoneNumber: null, title: null, leftAlone: false };
      s.workspaces[0]?.windows.push(
        { ...base, app: "KokoBrain", bundleId: "com.diegorv.kokobrain", key: 20, windowID: 120, pid: 30120 },
        { ...base, app: "Todoist", bundleId: "com.todoist.mac.Todoist", key: 21, windowID: 121, pid: 30121 },
      );
    });
    own.seedTemplates = [...SEED_TEMPLATES, savedWriting];
    await afterNotes.build(own.t());
    expect(own.calls).toEqual([]);
    expect(own.mutations()).toEqual(notesCalls(true, true, true).map((m) => m.replace(`--window ${kb}`, "--window 20").replace(`--window ${td}`, "--window 21")));
    expect((await afterNotes.holds(own.t())).status).toBe("PASS");

    // A desk that is not afterCall: afterCall is built first, and its calls come before the Notes calls.
    const bare = deskRun("midday");
    await afterNotes.build(bare.t());
    const bareKey = (bundle: string) => bare.windows().find((w) => w.bundleId === bundle)?.key;
    const callCalls = [`new --name Call --display ${AW}`, "send 5 --window 3", "zone 2 --window 3 --seat", `switch 3 --display ${AW}`];
    const bareNotes = notesCalls(false, false, false).map((m) => m.replace(`--window ${kb}`, `--window ${bareKey("com.diegorv.kokobrain")}`).replace(`--window ${td}`, `--window ${bareKey("com.todoist.mac.Todoist")}`));
    expect(bare.mutations()).toEqual([...callCalls, ...bareNotes]);
    expect(bare.calls).toEqual(["apps launch kokobrain", "apps launch todoist"]);
    expect((await afterNotes.holds(bare.t())).status).toBe("PASS");
  });

  test("afterNotes.holds accepts state-after-notes.json and rejects writing inactive, zone 1 without its horizontal mark, Todoist outside zone 3, Ai not seating Claude and a missing Writing template", async () => {
    // The sanity table's numbers on the MacBook: zone 1 of Writing is (0, 87, 882, 803), its two ↔ windows 852 wide
    // at x 0 and 30, and the corner below the 1/3 line (882, 354.7, 588, 535.3).
    const notesRun = (change: (s: KokoState) => void = () => {}, templates = [...SEED_TEMPLATES, savedWriting]) => {
      const run = deskRun("after-notes", change);
      run.frames.set(104, { x: 0, y: 87, w: 852, h: 803 });
      run.frames.set(108, { x: 30, y: 87, w: 852, h: 803 });
      run.frames.set(109, { x: 882, y: 354.7, w: 588, h: 535.3 });
      run.seedTemplates = templates;
      return run;
    };
    expect(await afterNotes.holds(notesRun().t())).toMatchObject({ status: "PASS", actual: "afterNotes holds" });
    const rejects = async (change: (s: KokoState) => void, needle: string, templates?: typeof SEED_TEMPLATES) => {
      const v = await afterNotes.holds(notesRun(change, templates).t());
      expect({ status: v.status, names: v.actual.includes(needle), actual: v.actual }).toEqual({ status: "FAIL", names: true, actual: v.actual });
    };
    await rejects((s) => {
      for (const v of s.workspaces[5]?.variants ?? []) v.active = v.name === "Variant 1";
    }, "workspace 6 active variant Variant 1, not writing");
    await rejects((s) => void Object.assign(s.workspaces[5]?.zones[0] ?? {}, { accordion: null }), "workspace 6 zone 1 accordion none, not horizontal");
    await rejects((s) => void Object.assign(s.workspaces[5]?.windows.find((w) => w.key === 9) ?? {}, { zone: 11 }), "todoist is in zone 2, not in zone 3");
    // A send keeps the seat (owner decision on Issue 10): Ai's zone 1 still seats Claude after it went to Notes.
    await rejects((s) => void Object.assign(s.workspaces[0]?.zones[0] ?? {}, { apps: [] }), "workspace 1 zone 1 seats [], not [com.anthropic.claudefordesktop]");
    await rejects(() => {}, "koko templates lists no Writing", SEED_TEMPLATES);
  });

  test("holds names a desk it cannot read as such, not as a state that is not live", async () => {
    const noSeed = morningRun();
    Object.assign(noSeed.safety, { seed: () => null });
    expect((await morning.holds(noSeed.t())).actual).toBe("could not read the desk: no seed: the fresh start has not run");
    const oneScreen = morningRun((s) => void s.displays.splice(1));
    expect((await morning.holds(oneScreen.t())).actual).toContain("Unsupported catalogue displays");
  });

  test("a global hotkey that arms the hotkeys first still goes to the display the step named", async () => {
    // Fresh focuses the MacBook; the step re-asserts the AW, and closing the canary's sink moves the focus back.
    const run = new FakeRun(stateFile("fresh"));
    const t = run.t();
    const desk = await readDesk(t);
    await reassert(t, desk, "AW");
    await postKey(t, desk, "ctrl+alt+cmd+n", { side: "AW" });
    expect(run.posts).toEqual([`ctrl+alt+cmd+n on ${AW} for none`]);
    // Armed already: the step's focus stands, and no second re-assert goes out.
    const switches = run.mutations().length;
    await postKey(t, desk, "ctrl+alt+cmd+4", { side: "AW" });
    expect(run.posts.at(-1)).toBe(`ctrl+alt+cmd+4 on ${AW} for none`);
    expect(run.mutations()).toHaveLength(switches);

    // A key for a window: that window is focused again after arming, on its display.
    const win = morningRun();
    const wt = win.t();
    const wdesk = await readDesk(wt);
    await focusWindow(wt, wdesk, ids.gh, "AW");
    await postKey(wt, wdesk, "ctrl+alt+cmd+f2", { side: "AW", window: ids.gh });
    expect(win.posts).toEqual([`ctrl+alt+cmd+f2 on ${AW} for ${ids.gh}`]);
  });

  test("focusing the window already in front makes it koko's front window on its display by focus-display and a second raise, and only then", async () => {
    // Live run 2 run 4: after `koko send` the window sent is still in front, koko keeps the display sent from
    // (docs/spec/send-and-hotkeys.md, owner answer 5) and sets no most recently focused member for the window
    // sent; raising it again posts nothing koko sees, and a same-workspace switch focuses nothing.
    const run = morningRun();
    const t = run.t();
    const desk = await readDesk(t);
    await run.kh.ensureArmed();
    run.clock.advance(100);
    await run.kh.focused();
    await run.kh.focus(ids.claude);
    run.clock.advance(100);
    expect((await run.koko().state()).focusedDisplay).toBe(MB);
    await run.koko().send(3, 4);
    await focusWindow(t, desk, ids.claude, "AW");
    expect(run.state.focusedDisplay).toBe(AW);
    expect(run.mutations()).toEqual(["send 3 --window 4", `focus-display ${AW}`]);
    // ⌃⌥⌘F2 acts on the window sent, not on Herdr, which koko focused for the display on the way.
    await run.kh.press("ctrl+alt+cmd+f2", { window: { id: ids.claude } });
    expect(run.posts).toEqual([`ctrl+alt+cmd+f2 on ${AW} for ${ids.claude}`]);

    // A window not in front takes the focus by itself: no focus-display.
    run.state.focusedDisplay = MB;
    await focusWindow(t, desk, ids.gh, "AW");
    expect(run.mutations()).toHaveLength(2);
  });

  test("a border is a layer-3 window with a size on a display, not koko's 0 × 0 panel below the MacBook", async () => {
    const desk = await readDesk(new FakeRun(stateFile("fresh")).t());
    const layer3 = (id: number, frame: KhRect, layer = 3) => ({ id, pid: 4242, bundle: "dev.diegorv.koko", layer, onscreen: true, alpha: 1, frame });
    const border = layer3(2, { x: 98.5, y: 118.5, w: 803, h: 603 });
    const windows = [
      // Live run 2, build01.c8: "x 0, y 956, 0 × 0".
      layer3(1, { x: 0, y: 956, w: 0, h: 0 }),
      border,
      layer3(3, { x: 300, y: 300, w: 1, h: 40 }),
      layer3(4, { x: 5000, y: 5000, w: 200, h: 200 }),
      layer3(5, { x: 100, y: 100, w: 800, h: 600 }, 0),
    ];
    expect(shownBorders(desk, windows)).toEqual([border]);
  });

  test("probe facts are read by id and key from probed.md, JSON when they are JSON, undefined when missing", () => {
    expect(probedFact("X4", "seeded")).toBe(54);
    expect(probedFact("P06", "renameReached")).toBe(false);
    expect(probedFact("P04", "display")).toBe("AW2724HF");
    expect(probedFact("P04", "nope")).toBeUndefined();
    expect(probedFact("P99", "seeded")).toBeUndefined();
  });
});

describe("day-01 brings a window to the other display's workspace by koko send", () => {
  // The fake kh puts back an AX move onto another display, as koko does (docs/spec/displays.md, "A window moved
  // to another display"; Issue 33).
  const step = (text: string) => {
    const st = day01.steps.find((x) => x.text === text);
    if (st === undefined) throw new Error(`day-01 has no step "${text}"`);
    return st;
  };
  const take = (w: KWorkspace | undefined, key: number) => {
    const i = w?.windows.findIndex((x) => x.key === key) ?? -1;
    const [out] = w?.windows.splice(i, 1) ?? [];
    if (i === -1 || out === undefined) throw new Error(`no window ${key}`);
    return out;
  };

  test("step 2: GitHub Desktop the owner left on the MacBook is sent to Workspace 2 before ⌃⌥⌘N, and its frame there is the one c8 expects", async () => {
    // Live run 2 run 7: the owner's GitHub Desktop sat in the MacBook's zone 2, so the fresh start made it a
    // member of Workspace 1, and the activation of step 6 only focused it there (build-mode spec, "a window of
    // the workspace the other display shows is focused there and nothing moves").
    const run = new FakeRun(stateFile("fresh"));
    const gh = take(run.state.workspaces[1], 2);
    Object.assign(gh, { display: MB });
    run.state.workspaces[0]?.windows.push(gh);
    run.frames.set(ids.gh, { x: 735, y: 87, w: 735, h: 803 });
    const ctx: { ghBeforeStep2?: { x: number; y: number; width: number; height: number }; ws2Ids?: number[] } = {};
    await step("Create a workspace on the big screen").run(run.t(), ctx);
    expect(run.mutations()[0]).toBe("send 2 --window 2");
    expect(workspaceOf(run.state, 2)?.number).toBe(2);
    expect(ctx.ws2Ids).toEqual([ids.gh]);
    const there = run.frames.get(ids.gh) as KhRect;
    expect(there.y).toBeLessThan(0);
    expect(ctx.ghBeforeStep2).toEqual({ x: there.x, y: there.y, width: there.w, height: there.h });
    expect(run.posts.at(-1)).toBe(`ctrl+alt+cmd+n on ${AW} for none`);

    // Already in Workspace 2: no send.
    const kept = new FakeRun(stateFile("fresh"));
    await step("Create a workspace on the big screen").run(kept.t(), {});
    expect(kept.mutations().filter((m) => m.startsWith("send"))).toEqual([]);
  });

  test("step 5: VS Code that opens on the MacBook is sent to Dev, then gets the zone key on the AW", async () => {
    const run = morningRun((s) => {
      take(s.workspaces[2], 6);
      Object.assign(s.workspaces[2]?.zones[1] ?? {}, { apps: ["com.github.GitHubClient"] });
    });
    run.opensOn = { vscode: "MB" };
    await step("Open the repo in VS Code and snap it right").run(run.t(), {});
    const vs = run.windows().find((w) => /koko-e2e-dev/.test(w.title ?? ""));
    // The send leaves the keyboard on the MacBook and sets no front window on Dev, and VS Code is already in
    // front, so koko focuses the AW and VS Code is raised again.
    expect(run.mutations()).toEqual([`send 3 --window ${vs?.key}`, `focus-display ${AW}`]);
    expect(run.calls).toEqual(["apps newWindow vscode koko-e2e-dev"]);
    expect(workspaceOf(run.state, vs?.key ?? 0)?.number).toBe(3);
    expect(run.posts).toEqual([`ctrl+alt+cmd+f2 on ${AW} for ${vs?.windowID}`]);
  });

  test("step 13: Claude on the AW is sent to Ai", async () => {
    const run = morningRun((s, f) => {
      const claude = take(s.workspaces[0], 4);
      Object.assign(claude, { placement: "free", zone: null, display: AW });
      s.workspaces[2]?.windows.push(claude);
      f.set(ids.claude, { x: 200, y: -800, w: 800, h: 600 });
    });
    const ctx: { claudeHow?: string } = {};
    await step("Claude opens on the laptop").run(run.t(), ctx);
    expect(run.mutations()).toEqual(["send 1 --window 4"]);
    expect(run.calls).toEqual([]);
    expect(workspaceOf(run.state, 4)?.number).toBe(1);
    expect(ctx.claudeHow).toBe("the owner's Claude window was bound; it was on the AW and was sent to Ai by koko send");
  });

  test("step 15: a Chrome window that opens on the AW is sent to Ai, then set on the MacBook", async () => {
    const run = morningRun((s) => {
      take(s.workspaces[0], 5);
      Object.assign(s.workspaces[0]?.zones[1] ?? {}, { apps: [] });
    });
    run.opensOn = { chrome: "AW" };
    const ctx: { chromeA?: OwnedWindow; chromeFirst?: { on: string | null } } = {};
    await step("A Chrome window opens for the docs").run(run.t(), ctx);
    const cg = ctx.chromeA?.cg ?? 0;
    const ch = run.windows().find((w) => w.windowID === cg);
    expect(ctx.chromeFirst?.on).toBe("AW");
    expect(run.mutations()).toEqual([`send 1 --window ${ch?.key}`]);
    expect(run.calls).toEqual(["apps newWindow chrome A", `kh setFrame ${cg}`]);
    expect(workspaceOf(run.state, ch?.key ?? 0)?.number).toBe(1);
    // V(MB) is y 87 (33 + the 54 pt inset); the set frame holds, on the MacBook.
    expect(run.frames.get(cg)).toEqual({ x: 200, y: 207, w: 900, h: 600 });
  });
});

describe("day-01 seats only in build mode", () => {
  // docs/spec/build-mode-and-templates.md, Seats: "build mode is the seat editor, and outside it placing a window
  // only places it". Live run 2 run 7: the zone key came after Done (#156 setBuildMode false, #158
  // putFrontWindowInZone 1), and the Chrome drop after #163 setBuildMode false, so neither seated.
  const step = (text: string) => {
    const st = day01.steps.find((x) => x.text === text);
    if (st === undefined) throw new Error(`day-01 has no step "${text}"`);
    return st;
  };
  const check = (name: string) => {
    const c = day01.steps.flatMap((s) => s.checks).find((x) => x.name === name);
    if (c === undefined) throw new Error(`day-01 has no check "${name}"`);
    return c;
  };
  /** Ai with Claude and Chrome-A free and nothing seated, the hotkeys armed. */
  async function aiFree(): Promise<FakeRun> {
    const run = morningRun((s, f) => {
      for (const w of s.workspaces[0]?.windows ?? []) Object.assign(w, { placement: "free", zone: null });
      for (const z of s.workspaces[0]?.zones ?? []) z.apps = [];
      f.set(ids.chromeA, { x: 200, y: 207, w: 900, h: 600 });
    });
    await run.kh.ensureArmed();
    run.clock.advance(100);
    await run.kh.focused();
    return run;
  }
  const chromeA: OwnedWindow = { app: "chrome", cg: ids.chromeA, pid: 53631, lstart: "Tue Nov 24 10:00:00 2026", title: "koko-e2e-A", cameWithLaunch: false };

  test("step 15: Claude gets the zone key while building, before Done", async () => {
    const run = await aiFree();
    await step("Claude alone, full width").run(run.t(), {});
    expect(run.gestures).toEqual(["ctrl+alt+cmd+m", "press Full", "ctrl+alt+cmd+f1", "press Done"]);
    expect(run.posts.at(-1)).toBe(`ctrl+alt+cmd+f1 on ${MB} for ${ids.claude}`);
  });

  test("step 18: Chrome is dragged while building, moved below the panel first when the panel covers its tab strip, then Done", async () => {
    const run = await aiFree();
    await step("Drag Chrome into the right half").run(run.t(), { chromeA });
    expect(run.gestures).toEqual(["ctrl+alt+cmd+m", `drag ${ids.chromeA}`, "press Done"]);
    // The panel spans y 99 to 549; Chrome keeps its x and width, below the panel, down to V(MB)'s bottom (890).
    expect(run.frames.get(ids.chromeA)).toEqual({ x: 200, y: 557, w: 900, h: 333 });
    // The grab comes from the moved frame, clear of the panel.
    expect(run.dragFrom).toEqual([{ x: 920, y: 563 }]);

    // A panel clear of Chrome's top moves nothing.
    const clear = await aiFree();
    clear.panelFrame = { x: 485, y: 99, w: 500, h: 80 };
    await step("Drag Chrome into the right half").run(clear.t(), { chromeA });
    expect(clear.calls).not.toContain(`kh setFrame ${ids.chromeA}`);
    expect(clear.gestures).toEqual(["ctrl+alt+cmd+m", `drag ${ids.chromeA}`, "press Done"]);
  });

  test("c21 counts koko's layer-1000 windows only while on screen: the ordered-out overlay and HUD are no overlay", async () => {
    const run = morningRun();
    const pid = (await run.koko().ping()).pid;
    const v = { x: 0, y: 87, w: 1470, h: 803 };
    const drag18 = { ok: true as const, followed: true, timeline: [{ t: 0, x: 1100, y: 300, frame: null, shift: false, koko: [{ id: 7, layer: 1000, frame: v }] }], droppedFrame: null, shiftPhases: [] };
    // `kh windows list` reads `.optionAll`: koko's overlay and HUD panels stay listed after orderOut (live run 2 run 7).
    run.kokoWindows = [7, 8].map((id) => ({ id, pid, bundle: "dev.diegorv.koko-spaces", layer: 1000, onscreen: false, alpha: 1, frame: v }));
    expect(await check("day01.c21 overlay-on-macbook").judge(run.t(), { drag18 })).toMatchObject({ status: "PASS" });
    (run.kokoWindows[0] as KhWindow).onscreen = true;
    expect(await check("day01.c21 overlay-on-macbook").judge(run.t(), { drag18 })).toMatchObject({ status: "FAIL", actual: "1 overlay window(s) on screen 300 ms after Done" });
  });
});


test("readDesk rejects changed physical display roles before returning a scenario target", async () => {
  const run = new FakeRun(stateFile("fresh"));
  const laptop = khDisplays[0]!;
  const external = khDisplays[1]!;
  const invalid = [
    [external],
    [{ ...laptop, builtIn: false }, external],
    [{ ...laptop, main: false }, { ...external, main: true }],
    [laptop, { ...external, main: true }],
    [laptop, { ...external, uuid: laptop.uuid }],
    [laptop, { ...external, name: "Other monitor" }],
    [laptop, { ...external, builtIn: true }],
    [laptop, { ...external, frame: { ...external.frame, y: 0 } }],
  ];
  const t = run.t();
  for (const topology of invalid) {
    t.ports.kh = { ...run.kh, displays: async () => topology };
    await expect(readDesk(t)).rejects.toThrow("Unsupported catalogue displays");
  }
  t.ports.kh = run.kh;
  expect((await readDesk(t)).MB.key).toBe(MB);
  expect((await readDesk(t)).AW.key).toBe(AW);
  expect(run.mutations()).toEqual([]);
});

test("AW-main rebuilds Ai on the physical laptop as workspace 2 and Dev on AW as workspace 3", async () => {
  const run = new FakeRun(awMainState(stateFile("fresh")), awMainDisplays);
  expect((await fresh.holds(run.t())).status).toBe("PASS");
  run.opensOn = { vscode: "MB", claude: "MB", chrome: "AW" };
  await morning.build(run.t());
  expect(run.mutations()).toContain("rename 2 Ai");
  expect(run.mutations()).toContain(`new --name Dev --display ${AW}`);
  const page = run.windows().find(w => w.title?.includes("koko-e2e-A"))!;
  expect(run.mutations()).toContain(`send 2 --window ${page.key}`);
  expect(run.mutations()).toContain(`zone 2 --window ${page.key} --seat`);
  expect((await morning.holds(run.t())).status).toBe("PASS");
  const wrong = awMainState(stateFile("fresh"));
  for (const ws of wrong.workspaces) { ws.number = ws.number === 1 ? 2 : 1; ws.name = `Workspace ${ws.number}`; }
  expect((await fresh.holds(new FakeRun(wrong, awMainDisplays).t())).status).toBe("FAIL");
});

test("build-01 checks main-first numbering on the physical screens and day-01 renames the laptop", async () => {
  const run = new FakeRun(awMainState(stateFile("fresh")), awMainDisplays);
  const t = run.t(), desk = await readDesk(t);
  const c4 = build01.steps.flatMap(s => s.checks).find(c => c.name.startsWith("build01.c4 "))!;
  expect((await c4.judge(t, { f0: [], desk })).status).toBe("PASS");
  await day01.steps[0]!.run(t, day01.context());
  expect(run.mutations()).toContain("rename 2 Ai");
  expect(run.mutations()).not.toContain("rename 1 Ai");
});
