import { describe, expect, test } from "bun:test";
import { fresh, morning, probedFact, SEED_TEMPLATES } from "../../scenarios/fixtures";
import type { KhRect } from "../drivers/kh-types";
import type { KokoState } from "../oracles/state";
import { AW, FakeRun, stateFile } from "./fakes";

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

  test("morning.build issues the CLI calls in order, with --json and --display on new and --workspace on template", async () => {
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
      "zone 1 --window 1",
      "send 3 --window 2",
      `send 3 --window ${vs}`,
      `zone 2 --window ${vs}`,
      "zone 2 --window 2",
      `zone 1 --window ${cl}`,
      `send 1 --window ${ch}`,
      `zone 2 --window ${ch}`,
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
    await rejects((s) => void s.workspaces.push({ id: 9, number: 3, name: "Workspace 3", windows: [], zones: [], variants: [] }), "3 workspaces");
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

  test("holds names a desk it cannot read as such, not as a state that is not live", async () => {
    const noSeed = morningRun();
    Object.assign(noSeed.safety, { seed: () => null });
    expect((await morning.holds(noSeed.t())).actual).toBe("could not read the desk: no seed: the fresh start has not run");
    const oneScreen = morningRun((s) => void s.displays.splice(1));
    expect((await morning.holds(oneScreen.t())).actual).toBe("could not read the desk: koko and kh agree on no second display");
  });

  test("probe facts are read by id and key from probed.md, JSON when they are JSON, undefined when missing", () => {
    expect(probedFact("X4", "seeded")).toBe(54);
    expect(probedFact("P06", "renameReached")).toBe(false);
    expect(probedFact("P04", "display")).toBe("AW2724HF");
    expect(probedFact("P04", "nope")).toBeUndefined();
    expect(probedFact("P99", "seeded")).toBeUndefined();
  });
});
