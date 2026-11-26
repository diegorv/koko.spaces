import { expect, test } from "bun:test";
import { FakeClock } from "../core/clock";
import { makeProc } from "../core/proc";
import { makeDrivers } from "../drivers/wire";
import { answered } from "../safety/fake-mac";
import type { ProbeContext } from "./kit";
import { p14 } from "./probes/p14-drag-pacing-near-divider";
import { runProbes } from "./run-probe";

// Run the complete probe with a fake desk. KH refusals come from fake children, decoded by the real driver.
// Count entry into placement, focus and drag even if an admission check would subsequently reject the call.
async function measure(code: string | null, site: "divider" | "shift" | "setup") {
  const clock = new FakeClock(0);
  const attempts: string[] = [];
  const closed: number[] = [];
  const aborts: string[] = [];
  let releases = 0;
  const frame = { x: 0, y: 0, w: 900, h: 600 };
  const display = { uuid: "AW", frame, visible: frame };
  const state = {
    displays: [{ id: "AW#1", isMain: false, name: "AW2724HF", activeWorkspace: 9 }],
    workspaces: [{ id: 9, number: 3, windows: [1, 2].map((id) => ({ key: id, windowID: id })), zones: [] }],
  };
  const proc = makeProc({
    clock, guardContext: () => ({ backupHeld: true }),
    spawn: ({ cmd: [, group, verb, ...args] }) => {
      const reply = (v: unknown, exit = 0) => answered(JSON.stringify(v), exit);
      const refusal = () => reply({ refused: code, detail: { site } }, 3);
      if (group === "release-all") { releases++; return reply({ released: ["ctrl", "alt", "cmd", "shift", "mouse"] }); }
      if (group === "displays") return code && site === "setup" ? refusal() : reply({ displays: [display] });
      if (verb === "frame") return reply({ frame });
      if (verb === "focus") return reply({ focused: {} });
      if (verb === "grab") return reply({ point: { x: 3, y: 4 } });
      if (group === "mouse" && verb === "drag") {
        const inject = site === "divider" ? attempts.filter((a) => a === "edge").length === 1 && args.includes("edge") : args.includes("--shift");
        return code && inject ? refusal() : reply({ followed: true, droppedFrame: null });
      }
      throw new Error("unhandled fake argv " + [group, verb, ...args].join(" "));
    },
  });
  const koko = {
    state: async () => state, ping: async () => ({ pid: 900 }), waitState: async () => ({ ok: true, value: state }),
    newWorkspace: async () => {}, template: async () => void attempts.push("place"), zone: async () => {},
  };
  const events = { mark: () => 0, slice: () => [] };
  const wired = makeDrivers({ run: { proc, clock, runsDir: "" }, runId: "fake", restore: { putRegistry: async () => {} }, koko: koko as unknown as ProbeContext["koko"], events: events as unknown as ProbeContext["events"] });
  let cg = 0;
  const kh: ProbeContext["kh"] = { ...wired.kh,
    focus: async (...args) => { attempts.push("focus"); return wired.kh.focus(...args); },
    drag: async (plan) => { attempts.push(plan.kind ?? "move"); return wired.kh.drag(plan); },
  };
  const apps = {
    newWindow: async () => ({ cg: ++cg }),
    closeWindow: async (w: { cg: number }) => { closed.push(w.cg); if (w.cg === 1) throw new Error("secondary cleanup failure"); },
  };
  const ctx = { clock, proc, koko, kh, apps, events, shared: new Map(), answers: new Map() } as unknown as ProbeContext;
  const later = { ...p14, id: "next", run: async () => { attempts.push("next"); return { answered: true, summary: "", facts: {} }; } };
  const run = await runProbes([p14, later], ctx, { shouldStop: () => null, abort: (s) => void aborts.push(s), setPlace: () => {} });
  return { ...run, attempts, releases, closed, aborts, x1: ctx.shared.get("x1") };
}

const divider = ["place", "focus", "edge"];
const allAttempts = [...Array.from({ length: 6 }, () => divider).flat(), "place", "move"];
for (const site of ["divider", "shift"] as const) {
  for (const code of ["owner_input", "screen_locked", "hotkeys_not_armed"]) {
    test(`P14 propagates ${code} at the ${site} drag and attempts no later experiment`, async () => {
      const r = await measure(code, site);
      const reason = `kh refused (${code}): {"site":"${site}"}`;
      expect(r.attempts).toEqual(site === "divider" ? divider : allAttempts);
      expect(r.aborts).toEqual([reason]);
      expect(r.stopped).toBe(reason);
      expect(r.results.map((x) => x.answer.answered)).toEqual([false, false]);
      expect(r.results[0]?.answer.summary).toBe("no answer: " + reason);
      expect(r.results[1]?.answer.summary).toContain("stopped before this probe");
      expect(r.releases).toBe(1);
      expect(r.closed).toEqual([1, 2]);
    });
  }
  test(`P14 records a neighbour in front at the ${site} drag as an ordinary measurement`, async () => {
    const r = await measure("neighbour_in_front", site);
    expect(r.stopped).toBeNull();
    expect(r.results.map((x) => x.answer.answered)).toEqual([true, true]);
    expect(r.attempts).toEqual([...allAttempts, "next"]);
    expect(site === "shift" ? r.x1 : r.results[0]?.answer.summary).toContain("neighbour_in_front");
  });
}
test("P14 completes a successful run and an uncaught fatal during setup already stops the next probe", async () => {
  expect((await measure(null, "divider")).attempts).toEqual([...allAttempts, "next"]);
  const r = await measure("screen_locked", "setup");
  expect(r.attempts).toEqual([]);
  expect(r.stopped).toBe('kh refused (screen_locked): {"site":"setup"}');
});
