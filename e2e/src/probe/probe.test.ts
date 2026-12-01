import { describe, expect, test } from "bun:test";
import { existsSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { FakeClock } from "../core/clock";
import { makeProc, type ProcLogRecord, type SpawnRequest } from "../core/proc";
import { appKeys, type AppKey } from "../drivers/app-catalog";
import { KhRefused } from "../drivers/kh";
import type { KhRect } from "../drivers/kh-types";
import { KokoDown } from "../drivers/koko";
import type { StartApp } from "../drivers/registry";
import type { RunReport } from "../report/model";
import { FakeMac, harnessPid } from "../safety/fake-mac";
import { Aborted } from "../safety/owner";
import { calmProbe, stillClock } from "../safety/session-harness";
import { probes, type Answer, type Probe, type ProbeContext } from "./probes";
import { probedFact } from "../../scenarios/fixtures";
import { p07 } from "./probes/p07-grab-points-per-app";
import { p08 } from "./probes/p08-open-b-vs-dock-click";
import { p09 } from "./probes/p09-minimum-widths";
import { p10 } from "./probes/p10-where-apps-reopen";
import { renderCatalog, renderProbedMd } from "./render";
import { probeMain, runProbes, type ProbeDeps, type ProbeResult } from "./run-probe";

const gate = "koko e2e:probe: the probe run drives this Mac's desk. Set E2E_LIVE=1 to run it; a relay build never does.";

const answer = (summary: string, extra: Partial<Answer> = {}): Answer => ({ answered: true, summary, facts: {}, ...extra });
const fakeProbe = (id: string, run: Probe["run"], extra: Partial<Probe> = {}): Probe => ({
  id,
  question: `question ${id}`,
  records: `records ${id}`,
  consumers: ["08"],
  touches: ["koko-state"],
  run,
  ...extra,
});

/** A probe context whose drivers are only what each test hands it. */
function fakeCtx(over: Partial<Record<keyof ProbeContext, unknown>> = {}): ProbeContext {
  return {
    kh: {},
    apps: {},
    desktop: {},
    koko: {},
    events: {},
    clock: new FakeClock(0),
    proc: {},
    startApps: [],
    ownerMoves: [],
    answers: new Map(),
    shared: new Map(),
    ...over,
  } as unknown as ProbeContext;
}

/** A FakeMac behind the real proc and guard, as run.test.ts builds it, with the probe run's own deps. */
function setup(mac = new FakeMac()) {
  const requests: SpawnRequest[] = [];
  const out: string[] = [];
  const err: string[] = [];
  const dir = mkdtempSync(join(tmpdir(), "koko-probe-test-"));
  const deps: ProbeDeps = {
    clock: mac.clock,
    watchClock: stillClock(mac.clock),
    proc: (log: (r: ProcLogRecord) => void, guard) =>
      makeProc({
        guardContext: guard,
        log,
        clock: mac.clock,
        spawn: (req) => {
          requests.push(req);
          return mac.spawner(req);
        },
      }),
    home: mac.home,
    applications: mac.applications,
    latestLink: join(mac.home, "out", "latest"),
    repoRoot: "/repo",
    harnessPid,
    sessionProbe: calmProbe,
    installSignals: () => {},
    ensureNative: async () => {},
    out: (l) => void out.push(l),
    err: (l) => void err.push(l),
    probedMd: join(dir, "probed.md"),
    catalogFile: join(dir, "app-catalog.probed.ts"),
  };
  return { mac, deps, requests, out, err, dir };
}

const hooks = () => {
  const aborted: string[] = [];
  const places: (string | null)[] = [];
  return { aborted, places, h: { shouldStop: () => aborted[0] ?? null, abort: (r: string) => void aborted.push(r), setPlace: (p: string | null) => void places.push(p) } };
};

describe("probe run", () => {
  test("the probe table holds P01–P15 of the spec's Probe run list and X1–X6, each with its question, what it records and the Issues that read it", () => {
    const ids = [...Array.from({ length: 15 }, (_, i) => `P${String(i + 1).padStart(2, "0")}`), ...Array.from({ length: 6 }, (_, i) => `X${i + 1}`)];
    expect(probes.map((p) => p.id)).toEqual(ids);
    for (const p of probes) {
      expect(`${p.id}: ${p.question.length > 10 && p.records.length > 10}`).toBe(`${p.id}: true`);
      expect(p.consumers.length).toBeGreaterThan(0);
      for (const c of p.consumers) expect(`${p.id} ${c}`).toMatch(/^\S+ \d{2}(–\d{2})?$/);
      expect(p.touches.length).toBeGreaterThan(0);
    }
    // P15 samples at every boundary and answers last, so its answer covers the whole run.
    const p15 = probes.find((p) => p.id === "P15");
    expect([p15?.last, typeof p15?.atBoundary]).toEqual([true, "function"]);
  });

  test("e2e:probe refuses without E2E_LIVE=1", async () => {
    for (const env of [{}, { E2E_LIVE: "0" }, { E2E_LIVE: "yes" }]) {
      const h = setup();
      let built = 0;
      h.deps.ensureNative = async () => void built++;
      expect(await probeMain(env, h.deps)).toBe(2);
      expect(h.err).toEqual([gate]);
      expect([h.requests.length, built, h.out.length]).toEqual([0, 0, 0]);
      expect(existsSync(h.mac.paths.e2eRoot)).toBe(false);
      expect(existsSync(h.deps.probedMd as string)).toBe(false);
    }
  });

  test("probes run only after the backup and the fresh start, and the run ends with the restore, relaunch and re-home replay", async () => {
    const h = setup();
    const seen: { backup: boolean; launches: number; dockSnapshot: string }[] = [];
    h.deps.probes = [
      fakeProbe("P01", async (ctx) => {
        // The probe run's guard has the probe-mode allowances: a Dock snapshot is not refused.
        const r = await ctx.proc.run(["agent-desktop", "snapshot", "--surface", "dock"], { timeoutMs: 1_000 }).then(
          () => "passed the guard",
          (e: unknown) => String(e),
        );
        seen.push({ backup: existsSync(h.mac.paths.manifest), launches: h.mac.koko.launches, dockSnapshot: r });
        return answer("seen", { catalog: { apps: { todoist: { minWidth: 400 } } } });
      }),
      fakeProbe("P02", async () => {
        throw new Error("no AX tree");
      }),
    ];
    const code = await probeMain({ E2E_LIVE: "1" }, h.deps);
    expect(seen).toEqual([{ backup: true, launches: 1, dockSnapshot: "passed the guard" }]);
    const runDir = join(h.mac.paths.runs, "20261124-101500-abc1234");
    const json = JSON.parse(readFileSync(join(runDir, "report.json"), "utf8")) as RunReport;
    expect(json.probeFacts).toEqual(["P01: seen", "P02: no answer: no AX tree"]);
    // An unanswered probe is a CHECK, so the run says so with exit 1.
    expect([code, json.verdict]).toEqual([1, "CHECK"]);
    expect(json.scenarios[0]?.steps.map((s) => [s.text, s.status])).toEqual([
      ["P01: question P01", "INFO"],
      ["P02: question P02", "CHECK"],
    ]);
    expect(json.teardown.some((l) => /^✔ .*koko.*(relaunch|ready)/i.test(l))).toBe(true);
    expect(json.teardown.some((l) => l.startsWith("✔ pending/ retired to"))).toBe(true);
    expect(h.mac.koko.running).toBe(true);
    // The probes see the start snapshot preflight read: it is read once, so the run start never moves.
    expect(h.requests.filter((r) => r.cmd.join(" ") === "ps -A -o pid=,lstart=,comm=")).toHaveLength(1);
    // The answers are rendered for the session to commit.
    expect(readFileSync(h.deps.probedMd as string, "utf8")).toContain("## P02: question P02\n\n- Answer: no answer: no AX tree");
    expect(readFileSync(h.deps.catalogFile as string, "utf8")).toContain("todoist: { minWidth: 400, reopensAt: null, launchToStateMs: null, editedAttr: null },");
  });

  test("a probe that throws records no answer with its reason and the next probe runs, while owner input, hotkeys_not_armed and screen_locked abort the run", async () => {
    const ran: string[] = [];
    const ok = (id: string) => fakeProbe(id, async () => (ran.push(id), answer(`${id} ok`)));
    const throwing = fakeProbe("P02", async () => {
      ran.push("P02");
      throw new Error("the panel never opened");
    });
    const one = hooks();
    const r = await runProbes([ok("P01"), throwing, ok("P03")], fakeCtx(), one.h);
    expect(ran).toEqual(["P01", "P02", "P03"]);
    expect(r.results.map((x) => [x.probe.id, x.answer.answered, x.answer.summary])).toEqual([
      ["P01", true, "P01 ok"],
      ["P02", false, "no answer: the panel never opened"],
      ["P03", true, "P03 ok"],
    ]);
    expect([r.stopped, one.aborted]).toEqual([null, []]);
    // Each probe runs with its id as the owner watch's place, and the place clears after the last.
    expect(one.places).toEqual(["probe P01", "probe P02", "probe P03", null]);

    for (const [error, reason] of [
      [new Aborted("you used the Mac at 10:20:30 during probe P02"), "the run is stopping: you used the Mac at 10:20:30 during probe P02"],
      [new KhRefused("owner_input", {}), "kh refused (owner_input): {}"],
      [new KhRefused("hotkeys_not_armed", { reason: "x" }), 'kh refused (hotkeys_not_armed): {"reason":"x"}'],
      [new KhRefused("screen_locked", {}), "kh refused (screen_locked): {}"],
    ] as const) {
      ran.length = 0;
      const h = hooks();
      const stops = fakeProbe("P02", async () => {
        ran.push("P02");
        throw error;
      });
      const res = await runProbes([ok("P01"), stops, ok("P03")], fakeCtx(), h.h);
      expect(ran).toEqual(["P01", "P02"]);
      expect([res.stopped, h.aborted]).toEqual([reason, [reason]]);
      expect(res.results.map((x) => x.answer.summary)).toEqual(["P01 ok", `no answer: ${reason}`, `no answer: the run stopped before this probe (${reason})`]);
    }

    // A koko that stops answering once is a probe's problem; twice, the run's.
    ran.length = 0;
    const down = (id: string) => fakeProbe(id, async () => (ran.push(id), Promise.reject(new KokoDown("not_running", "koko is not running"))));
    const twice = hooks();
    const res = await runProbes([down("P01"), down("P02"), ok("P03")], fakeCtx(), twice.h);
    expect(ran).toEqual(["P01", "P02"]);
    expect(twice.aborted).toEqual(["koko stopped answering twice: koko stopped answering (not_running): koko is not running"]);
    expect(res.results[0]?.answer.summary).toBe("no answer: koko stopped answering (not_running): koko is not running");
  });

  test("P15 samples at every probe boundary from before the first probe, and answers after every other probe", async () => {
    const order: string[] = [];
    const sampler = fakeProbe("P15", async () => (order.push("P15 run"), answer("sampled")), {
      last: true,
      atBoundary: async (_ctx, b) => void order.push(`sample ${b}`),
    });
    const a = fakeProbe("P01", async () => (order.push("P01 run"), answer("a")));
    const x = fakeProbe("X1", async () => (order.push("X1 run"), answer("x")));
    const r = await runProbes([a, sampler, x], fakeCtx(), hooks().h);
    expect(order).toEqual(["sample start", "P01 run", "sample after P01", "X1 run", "sample after X1", "P15 run", "sample end"]);
    // The results keep the table's order.
    expect(r.results.map((x) => x.probe.id)).toEqual(["P01", "P15", "X1"]);
  });

  test("probed.md and app-catalog.probed.ts are rendered from the answers, every catalog key present and null where unanswered", () => {
    const results: ProbeResult[] = [
      { probe: fakeProbe("P09", async () => answer("")), ms: 1200, answer: answer("Todoist settles at 400 pt", { facts: { todoist: 400 }, catalog: { apps: { todoist: { minWidth: 400 }, herdr: { minWidth: 520 } } } }) },
      { probe: fakeProbe("P11", async () => answer(""), { consumers: ["05", "08"] }), ms: 900, answer: answer("one new window within 10 s", { catalog: { chrome: { newWindowWithin10s: true, appleScriptSees: false } } }) },
      { probe: fakeProbe("P10", async () => answer(""), { consumers: ["10–15"] }), ms: 10, answer: { answered: false, summary: "no answer: every catalog app was running", facts: {} } },
    ];
    const md = renderProbedMd(results, { runId: "20261124-101500-abc1234", date: "2026-11-24", ownerMoves: ["Herdr (window 7): changed and put back to 0,33 900×700"] });
    expect(md).toContain("Generated by `bun run e2e:probe` (Issue 07)");
    expect(md).toContain(
      ["## P09: question P09", "", "- Answer: Todoist settles at 400 pt", "- Records: records P09", "- Facts:", "  - todoist: 400", "- Run: 20261124-101500-abc1234, 2026-11-24", "- Read by: Issue 08"].join("\n"),
    );
    expect(md).toContain("- Answer: no answer: every catalog app was running");
    expect(md).toContain("- Read by: Issue 05, Issue 08");
    expect(md).toContain("- Read by: Issues 10–15");
    expect(md).toContain("## Owner windows moved and put back\n\n- Herdr (window 7): changed and put back to 0,33 900×700");

    const ts = renderCatalog(results, { runId: "20261124-101500-abc1234" });
    expect(ts.startsWith("// Generated by `bun run e2e:probe` (Issue 07)")).toBe(true);
    for (const k of appKeys) expect(ts).toMatch(new RegExp(`\\n  ${k.includes("-") ? `"${k}"` : k}: \\{ minWidth: `));
    expect(ts).toContain("  todoist: { minWidth: 400, reopensAt: null, launchToStateMs: null, editedAttr: null },");
    expect(ts).toContain("  herdr: { minWidth: 520, reopensAt: null, launchToStateMs: null, editedAttr: null },");
    expect(ts).toContain('  "github-desktop": { minWidth: null, reopensAt: null, launchToStateMs: null, editedAttr: null },');
    expect(ts).toContain("export const probedChrome = { newWindowWithin10s: true, appleScriptSees: false };");
    // With no answers at all, every value is null.
    const empty = renderCatalog([], { runId: "20261124-101500-abc1234" });
    for (const k of appKeys) expect(empty).toContain(`  ${k.includes("-") ? `"${k}"` : k}: { minWidth: null, reopensAt: null, launchToStateMs: null, editedAttr: null },`);
    expect(empty).toContain("export const probedChrome = { newWindowWithin10s: null, appleScriptSees: null };");
  });

  describe("a probe run merges into the committed facts", () => {
    const earlier = { runId: "20261120-090000-0000001", date: "2026-11-20", ownerMoves: [] };
    const later = { runId: "20261121-090000-0000002", date: "2026-11-21", ownerMoves: [] };
    const result = (probe: Probe, a: Answer): ProbeResult => ({ probe, answer: a, ms: 1 });
    const p02 = fakeProbe("P02", async () => answer(""));

    test("a probe with no answer keeps the committed answer and lists this run's reason", async () => {
      const h = setup();
      const committed = renderProbedMd([result(p02, answer("idle resets", { facts: { resets: true } }))], earlier);
      writeFileSync(h.deps.probedMd as string, committed);
      h.deps.probes = [
        fakeProbe("P02", async () => {
          throw new Error("no AX tree");
        }),
      ];
      await probeMain({ E2E_LIVE: "1" }, h.deps);
      const md = readFileSync(h.deps.probedMd as string, "utf8");
      expect(md).toContain(
        [
          "## P02: question P02",
          "",
          "- Answer: idle resets",
          "- Records: records P02",
          "- Facts:",
          "  - resets: true",
          "- Run: 20261120-090000-0000001, 2026-11-20",
          "- No answer in run 20261124-101500-abc1234, 2026-11-24: no AX tree",
          "- Read by: Issue 08",
        ].join("\n"),
      );
      expect(probedFact("P02", "resets", h.deps.probedMd as string)).toBe(true);
      // A second run without an answer adds its line under the first one's.
      const again = renderProbedMd([result(p02, { answered: false, summary: "no answer: kh refused", facts: {} })], { ...later, committed: md });
      expect(again).toContain("- No answer in run 20261124-101500-abc1234, 2026-11-24: no AX tree\n- No answer in run 20261121-090000-0000002, 2026-11-21: kh refused\n- Read by: Issue 08");
      expect(again.match(/## P02: /g)).toHaveLength(1);
    });

    test("a run whose probes never ran leaves the committed files as they are", async () => {
      const mac = new FakeMac();
      // koko refuses to quit, so the run stops before the backup and no probe runs.
      mac.koko.quitStderr = "execution error: Not authorized to send Apple events to koko.spaces. (-1743)\n";
      const h = setup(mac);
      const md = renderProbedMd([result(p02, answer("idle resets", { facts: { resets: true } }))], earlier);
      const ts = renderCatalog([result(p02, answer("w", { catalog: { apps: { herdr: { minWidth: 300 } } } }))], { runId: earlier.runId });
      writeFileSync(h.deps.probedMd as string, md);
      writeFileSync(h.deps.catalogFile as string, ts);
      let ran = false;
      h.deps.probes = [fakeProbe("P02", async () => ((ran = true), answer("idle holds")))];
      await probeMain({ E2E_LIVE: "1" }, h.deps);
      expect(ran).toBe(false);
      expect(readFileSync(h.deps.probedMd as string, "utf8")).toBe(md);
      expect(readFileSync(h.deps.catalogFile as string, "utf8")).toBe(ts);
    });

    test("an answered probe replaces the committed answer and names its run", () => {
      const committed = renderProbedMd([result(p02, answer("idle resets", { facts: { resets: true } }))], earlier);
      const md = renderProbedMd([result(p02, answer("idle holds", { facts: { resets: false } }))], { ...later, committed });
      expect(md).toContain(["- Answer: idle holds", "- Records: records P02", "- Facts:", "  - resets: false", "- Run: 20261121-090000-0000002, 2026-11-21"].join("\n"));
      expect(md).not.toContain("idle resets");
      expect(md).not.toContain("20261120-090000-0000001");
      expect(md.split("\n")[2]).toContain("merge");
    });

    test("P07 merges per app", () => {
      const point = (x: number) => ({ window: "suite", point: { x, y: 10 }, role: "AXWindow" });
      const none = { window: "suite", point: null, role: null };
      const committed = renderProbedMd([result(p07, answer("x", { facts: { "chrome titlebar": point(1), "github-desktop titlebar": none, "kitty edge:right": point(3) } }))], earlier);
      const md = renderProbedMd(
        [result(p07, answer("y", { facts: { "chrome titlebar": "no answer: kh refused (window_not_following): {}", "github-desktop titlebar": point(2), "kitty edge:right": point(4) } }))],
        { ...later, committed },
      );
      const file = join(mkdtempSync(join(tmpdir(), "koko-probe-test-")), "probed.md");
      writeFileSync(file, md);
      // GitHub Desktop and kitty were found this run; Chrome was not, so the committed Chrome point stays.
      expect(probedFact("P07", "github-desktop titlebar", file)).toEqual(point(2));
      expect(probedFact("P07", "kitty edge:right", file)).toEqual(point(4));
      expect(probedFact("P07", "chrome titlebar", file)).toEqual(point(1));
      expect(md).toContain(
        [
          `  - chrome titlebar: ${JSON.stringify(point(1))}`,
          "    - Run: 20261120-090000-0000001, 2026-11-20",
          "    - No answer in run 20261121-090000-0000002, 2026-11-21: kh refused (window_not_following): {}",
          `  - github-desktop titlebar: ${JSON.stringify(point(2))}`,
        ].join("\n"),
      );
      expect(md).toContain("- Answer: grab point found for 3 of 3: chrome titlebar, github-desktop titlebar, kitty edge:right");
      expect(md).toContain("- Run: 20261121-090000-0000002, 2026-11-21");
    });

    test("a catalog key stays when this run reads null", async () => {
      const h = setup();
      const p09Answer = answer("w", { catalog: { apps: { herdr: { minWidth: 300 }, todoist: { minWidth: 380 } }, chrome: { appleScriptSees: true } } });
      writeFileSync(h.deps.catalogFile as string, renderCatalog([result(fakeProbe("P09", async () => answer("")), p09Answer)], { runId: earlier.runId }));
      h.deps.probes = [fakeProbe("P09", async () => answer("w", { catalog: { apps: { herdr: { minWidth: null }, todoist: { minWidth: 400 } } } }))];
      await probeMain({ E2E_LIVE: "1" }, h.deps);
      const ts = readFileSync(h.deps.catalogFile as string, "utf8");
      expect(ts).toContain("  herdr: { minWidth: 300, reopensAt: null, launchToStateMs: null, editedAttr: null },");
      expect(ts).toContain("  todoist: { minWidth: 400, reopensAt: null, launchToStateMs: null, editedAttr: null },");
      expect(ts).toContain("export const probedChrome = { newWindowWithin10s: null, appleScriptSees: true };");
      expect(ts.startsWith("// Generated by `bun run e2e:probe` (Issue 07)")).toBe(true);
      expect(ts.split("\n")[0]).toContain("merge");
      expect(ts).toContain("// Merged from runs: 20261120-090000-0000001, 20261124-101500-abc1234.");
      // A run that read no value is not named.
      expect(renderCatalog([], { runId: later.runId, committed: ts })).toContain("// Merged from runs: 20261120-090000-0000001, 20261124-101500-abc1234.");
    });

    test("a section the renderer did not write is kept", () => {
      const hand = "## Live run 2 (Issue 09)\n\nWritten by hand.\n\n- P13: typing reached koko's prompt.\n";
      const committed = `${renderProbedMd([result(p02, answer("idle resets"))], { ...earlier, ownerMoves: ["Herdr: moved"] })}\n${hand}`;
      const md = renderProbedMd([result(p02, answer("idle holds"))], { ...later, committed });
      expect(md).toContain(hand);
      expect(md.indexOf("## Owner windows moved and put back")).toBeLessThan(md.indexOf("## Live run 2"));
      expect(md).not.toContain("Herdr: moved");
      expect(md.match(/## Owner windows moved and put back/g)).toHaveLength(1);
    });
  });

  test("an owner window resized to read its minimum width gets its frame back in the same probe and is listed in the report", async () => {
    // WhatsApp and Herdr run as the owner's, and so do Todoist, ChatGPT and Chrome: no suite window to read.
    const owner = { 7: { bundle: "dev.herdr.app", frame: { x: 0, y: 33, w: 900, h: 700 } }, 8: { bundle: "net.whatsapp.WhatsApp", frame: { x: 100, y: 100, w: 800, h: 600 } } } as Record<number, { bundle: string; frame: KhRect }>;
    const frames = new Map<number, KhRect>(Object.entries(owner).map(([id, w]) => [Number(id), { ...w.frame }]));
    const sets: string[] = [];
    // Each app holds a minimum width: an AX width under it settles at the minimum.
    const minimum: Record<string, number> = { "dev.herdr.app": 520, "net.whatsapp.WhatsApp": 660 };
    const kh = {
      windows: async () => Object.entries(owner).map(([id, w]) => ({ id: Number(id), pid: Number(id) * 10, bundle: w.bundle, layer: 0, onscreen: true, alpha: 1, frame: frames.get(Number(id)) })),
      frame: async (id: number) => ({ id, frame: { ...(frames.get(id) as KhRect) }, minimized: false, axFound: true }),
      setFrame: async (id: number, r: KhRect) => {
        sets.push(`${id} w=${r.w}`);
        const bundle = owner[id]?.bundle ?? "";
        const next = { x: r.x, y: r.y, w: Math.max(r.w ?? 0, minimum[bundle] ?? 0), h: r.h ?? 0 };
        frames.set(id, next);
        return next;
      },
    };
    const ctx = fakeCtx({
      kh,
      startApps: [
        { bundleId: "dev.herdr.app", pid: 70, lstart: "x" },
        { bundleId: "net.whatsapp.WhatsApp", pid: 80, lstart: "x" },
        { bundleId: "com.todoist.mac.Todoist", pid: 90, lstart: "x" },
        { bundleId: "com.openai.codex", pid: 91, lstart: "x" },
        { bundleId: "com.google.Chrome", pid: 92, lstart: "x" },
      ] satisfies StartApp[],
    });
    const a = await p09.run(ctx);
    expect(a.catalog?.apps).toEqual({ herdr: { minWidth: 520 }, whatsapp: { minWidth: 660 } });
    // Each owner window was put back to the frame it had, in the same probe.
    expect(frames.get(7)).toEqual(owner[7]?.frame as KhRect);
    expect(frames.get(8)).toEqual(owner[8]?.frame as KhRect);
    expect(sets).toEqual(["7 w=300", "7 w=900", "8 w=300", "8 w=800"]);
    expect(ctx.ownerMoves).toEqual(["Herdr (window 7): changed and put back to 0,33 900×700", "WhatsApp (window 8): changed and put back to 100,100 800×600"]);
    expect(a.facts.todoist).toBe("not measured: the owner's Todoist was running at the start");
  });

  test("reopen probes quit only apps the suite launched itself", async () => {
    const launched: AppKey[] = [];
    const quit: string[] = [];
    let pid = 500;
    const apps = {
      launch: async (app: AppKey) => {
        launched.push(app);
        const p = pid++;
        return { app: { app, pid: p, lstart: "s", launchedBySuite: true }, windows: [{ app, cg: p * 10, pid: p, lstart: "s", title: app, cameWithLaunch: true }] };
      },
      quitOwned: async (a: { app: AppKey }) => (quit.push(a.app), "quit"),
      reopen: async () => "opened",
      activate: async () => "activated",
      owned: () => [],
    };
    const displays = [{ cgId: 1, uuid: "AW", main: false, name: "AW2724HF", frame: { x: -242, y: -1080, w: 1920, h: 1080 }, visible: { x: -242, y: -1055, w: 1920, h: 1055 } }];
    let windowId = 9000;
    const kh = {
      displays: async () => displays,
      windows: async () => [{ id: windowId++, pid: 999, bundle: "x", layer: 0, onscreen: true, alpha: 1, frame: { x: 0, y: 0, w: 10, h: 10 } }],
      appList: async () => [],
      setFrame: async (_id: number, r: KhRect) => r,
      frame: async (id: number) => ({ id, frame: { x: -182, y: -995, w: 800, h: 600 }, minimized: false, axFound: true }),
    };
    // Everything but Todoist, kitty, Chrome and KokoE2EWindow was running when the run started.
    const startApps = ["dev.herdr.app", "com.t3tools.t3code", "com.apple.finder", "com.microsoft.VSCode", "com.github.GitHubClient", "net.whatsapp.WhatsApp", "com.anthropic.claudefordesktop", "com.openai.codex", "com.diegorv.kokobrain"].map(
      (bundleId, i) => ({ bundleId, pid: 100 + i, lstart: "x" }),
    );
    const state = { displays: [{ id: "AW#1", isMain: false, name: "AW2724HF", frame: { x: 0, y: 0, width: 0, height: 0 }, visibleFrame: { x: 0, y: 0, width: 0, height: 0 }, activeWorkspace: 1 }], workspaces: [] };
    const koko = { state: async () => state };
    const events = { mark: () => 0, waitFor: async () => true, lines: () => [], slice: () => [] };
    const desktop = { find: async () => null };
    const ownerApps = /herdr|t3|finder|vscode|github-desktop|whatsapp|claude|chatgpt|kokobrain/;
    for (const probe of [p10, p08]) {
      launched.length = 0;
      quit.length = 0;
      await probe.run(fakeCtx({ apps, kh, koko, events, desktop, startApps }));
      expect(`${probe.id} launched ${launched.join(",")}`).not.toMatch(ownerApps);
      expect(launched.length).toBeGreaterThan(0);
      for (const app of quit) expect(`${probe.id} quit ${app}`).toBe(`${probe.id} quit ${launched.includes(app as AppKey) ? app : "an app it did not launch"}`);
    }
  });
});

test("a probe swallowing a real Koko fatal cannot publish an answered experiment or run the next probe", async () => {
  const h = setup();
  const message = "trust lost at the first experiment";
  h.mac.koko.reply = (a) => a[0] === "show-all" ? { exit: 4, stdout: JSON.stringify({ ok: false, error: { code: "not_trusted", message, choices: [] } }) } : null;
  let next = 0;
  h.deps.probes = [
    fakeProbe("P01", async (ctx) => {
      await ctx.koko.showAll().catch(() => undefined);
      await ctx.koko.showAll().catch(() => undefined);
      return answer("incorrect success");
    }),
    fakeProbe("P02", async () => { next++; return answer("next"); }),
  ];
  expect(await probeMain({ E2E_LIVE: "1" }, h.deps)).toBe(1);
  const report: RunReport = JSON.parse(readFileSync(join(h.mac.paths.runs, "20261124-101500-abc1234", "report.json"), "utf8"));
  const reason = "koko cannot go on (not_trusted): " + message;
  expect(report.abortReason).toBe(reason);
  expect(report.probeFacts).toEqual(["P01: no answer: " + reason, "P02: no answer: the run stopped before this probe (" + reason + ")"]);
  expect(next).toBe(0);
  expect(h.requests.filter((r) => r.cmd[1] === "show-all" && r.cmd[2] === "--json")).toHaveLength(1);
});
