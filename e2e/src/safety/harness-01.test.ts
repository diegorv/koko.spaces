import { describe, expect, test } from "bun:test";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import harness01 from "../../scenarios/harness/harness-01-backup-fresh-koko-restore.scenario";
import type { T } from "../dsl/scenario";
import { backup } from "./backup";
import { FakeMac } from "./fake-mac";
import { SEED_TEMPLATES } from "../../scenarios/fixtures";
import { seedSettings } from "./seed";
import type { SafetyPort } from "./session";

const freshState = JSON.stringify({
  source: "live",
  displays: [{ id: "main#1", activeWorkspace: "w1" }, { id: "aw#2", activeWorkspace: "w2" }],
  workspaces: [
    { id: "w1", windows: [{ key: "k1", placement: "free" }] },
    { id: "w2", windows: [] },
  ],
});

/** A canned backup on a temp home, the seeded settings.json, and canned ping and state. */
async function canned(o: { state?: string; settings?: Record<string, unknown> } = {}) {
  const mac = new FakeMac();
  mkdirSync(mac.paths.pending, { recursive: true });
  await backup({ paths: mac.paths, proc: mac.proc(), runId: "run-1", git: { sha: "x", dirty: false }, kokoWasRunning: true, clock: mac.clock });
  const { settings, seed } = seedSettings({ barTopInset: 54, focusBorderColor: "#FF8800" }, SEED_TEMPLATES);
  // koko rewrites the file with every key it knows: values are compared, not bytes.
  writeFileSync(join(mac.paths.kokoFolder, "settings.json"), JSON.stringify({ accordionPadding: 30, ...(o.settings ?? settings) }, null, 4));
  const safety: SafetyPort = {
    paths: mac.paths,
    seed: () => seed,
    seeded: () => settings,
    seedTemplates: SEED_TEMPLATES,
    freshStart: async () => {},
    launch: async () => {},
    ping: async () => '{"ok":true,"ready":true,"trust":"trusted"}',
    state: async () => o.state ?? freshState,
    persist: async () => {},
  };
  const t: T = { clock: mac.clock, ports: { safety }, note: () => {}, settled: () => {}, spawns: () => 0, runDir: mac.home, cut: () => {} };
  return { mac, settings, t };
}

async function verdicts(t: T): Promise<Record<string, string>> {
  const ctx = harness01.context();
  const out: Record<string, string> = {};
  for (const step of harness01.steps) {
    await step.run(t, ctx);
    for (const c of step.checks) out[c.name] = (await c.judge(t, ctx)).status;
  }
  return out;
}

describe("harness-01", () => {
  test("harness-01's checks pass on a canned backup, ping, settings and fresh state, and fail on a changed copy, an old workspace or a missing template", async () => {
    const ok = await canned();
    expect(await verdicts(ok.t)).toEqual({
      "harness01.c1 backup-matches-manifest": "PASS",
      "harness01.c2 koko-ready-and-trusted": "PASS",
      "harness01.c3 seeded-settings": "PASS",
      "harness01.c4 fresh-desk": "PASS",
    });

    const changed = await canned();
    writeFileSync(join(changed.mac.paths.backup, "files", "state.json"), "changed");
    expect((await verdicts(changed.t))["harness01.c1 backup-matches-manifest"]).toBe("FAIL");

    const old = await canned({
      state: JSON.stringify({
        source: "live",
        displays: [{ id: "main#1", activeWorkspace: "w1" }],
        workspaces: [{ id: "w1", windows: [] }, { id: "w7", windows: [] }],
      }),
    });
    expect((await verdicts(old.t))["harness01.c4 fresh-desk"]).toBe("FAIL");
    const zoned = await canned({ state: freshState.replace('"free"', '"zone"') });
    expect((await verdicts(zoned.t))["harness01.c4 fresh-desk"]).toBe("FAIL");

    const base = seedSettings({ barTopInset: 54, focusBorderColor: "#FF8800" }, SEED_TEMPLATES).settings;
    const missing = await canned({ settings: { ...base, templates: SEED_TEMPLATES.slice(1) } });
    expect((await verdicts(missing.t))["harness01.c3 seeded-settings"]).toBe("FAIL");
    const inset = await canned({ settings: { ...base, barTopInset: 0 } });
    expect((await verdicts(inset.t))["harness01.c3 seeded-settings"]).toBe("FAIL");
  });

  test("harness-01's seeded-settings check passes on a settings.json koko rewrote with sorted keys and another colour case", async () => {
    const base = seedSettings({ barTopInset: 54, focusBorderColor: "#FF8800" }, SEED_TEMPLATES).settings;
    const sortKeys = (v: unknown): unknown =>
      Array.isArray(v) ? v.map(sortKeys) : typeof v === "object" && v !== null ? Object.fromEntries(Object.entries(v).sort(([a], [b]) => a.localeCompare(b)).map(([k, x]) => [k, sortKeys(x)])) : v;
    const rewritten = sortKeys({ ...base, focusBorderColor: "#ff8800" }) as Record<string, unknown>;
    const r = await canned({ settings: rewritten });
    expect((await verdicts(r.t))["harness01.c3 seeded-settings"]).toBe("PASS");
  });
});
