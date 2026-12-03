import { describe, expect, test } from "bun:test";
import { FakeClock } from "../core/clock";
import type { Child, Proc } from "../core/proc";
import { accessibility, acted, added, announceLogged, changed, dragged, envelope, quitTimeout, stacked, tapAndHotkeys, tested } from "../fixtures/events";
import { createEvents, parseEnvelope, parseMessage } from "./events";

const t0 = Date.parse("2026-11-23T14:25:01.000+01:00");
const at = (ms: number): string => {
  const d = new Date(t0 + ms);
  const local = new Date(d.getTime() + 3_600_000).toISOString().replace("T", " ").replace("Z", "");
  return `${local}000+0100`;
};

/** A `log stream` child the test feeds line by line. */
function stream() {
  const queue: string[] = [];
  let wake: (() => void) | null = null;
  let ended = false;
  const child: Child = {
    pid: 77,
    async *lines() {
      for (;;) {
        const line = queue.shift();
        if (line !== undefined) yield line;
        else if (ended) return;
        else await new Promise<void>((r) => (wake = r));
      }
    },
    async stop() {
      ended = true;
      wake?.();
    },
  };
  const push = (line: string) => {
    queue.push(line);
    const w = wake;
    wake = null;
    w?.();
  };
  return { child, push };
}

function setup() {
  const clock = new FakeClock(t0);
  const s = stream();
  const started: string[][] = [];
  const proc: Proc = {
    spawned: 0,
    run: () => Promise.reject(new Error("events only starts")),
    start(argv) {
      started.push(argv);
      return s.child;
    },
  };
  return { clock, push: s.push, started, events: createEvents({ proc, clock }) };
}

/** Lets the stream's reader take what was pushed. */
const drain = async () => {
  for (let i = 0; i < 20; i++) await Promise.resolve();
};

describe("oracles/events", () => {
  test("each line format from EventLogLineTests parses: hotkey, url, a switch with shown before and after, an observation, another event, an announcement and a dropped park", () => {
    expect(parseMessage(tested.hotkey.text)).toEqual({ type: "hotkey", kind: "switchToNumber", args: ["3"] });
    expect(parseMessage(tested.hotkeyBuild.text)).toEqual({ type: "hotkey", kind: "toggleBuildMode", args: [] });
    expect(parseMessage(tested.urlDisplay.text)).toEqual({ type: "url", kind: "switchToNumber", args: ["9", "display", "9C1F04B2#0"] });
    expect(parseMessage(tested.switchShown.text)).toEqual({
      type: "processed",
      n: 12,
      kind: "switchToNumber",
      args: ["3"],
      queued: 1,
      shownBefore: { "37D8832A#0": 1, "9C1F04B2#0": 2 },
      shownAfter: { "37D8832A#0": 1, "9C1F04B2#0": 3 },
      effects: 4,
    });
    expect(parseMessage(tested.swap.text)).toMatchObject({ kind: "swapShownWorkspaces", args: ["from", "9C1F04B2#0", "to", "37D8832A#0"], shownAfter: { "37D8832A#0": 2 } });
    expect(parseMessage(tested.focusDisplay.text)).toEqual({ type: "processed", n: 11, kind: "focusDisplay", args: ["9C1F04B2#0"], queued: 0, effects: 1 });
    expect(parseMessage(tested.switchToNumberGone.text)).toMatchObject({ kind: "switchToNumber", args: ["3", "display", "GONE#0", "not", "connected"], effects: 0 });
    expect(parseMessage(tested.focusDisplayGone.text)).toMatchObject({ kind: "focusDisplay", args: ["GONE#0", "not", "connected"], effects: 0 });
    expect(parseMessage(tested.observedChanged.text)).toEqual({ type: "processed", n: 7, kind: "observed", args: [], queued: 2, displays: "changed", effects: 6 });
    expect(parseMessage(tested.observedSame.text)).toMatchObject({ displays: "same", effects: 0 });
    expect(parseMessage(tested.activated.text)).toMatchObject({ kind: "activated", shownBefore: { "9C1F04B2#0": 3 }, shownAfter: { "9C1F04B2#0": 2 } });
    expect(parseMessage(tested.rename.text)).toEqual({ type: "processed", n: 10, kind: "rename", args: ["1"], queued: 0, effects: 0 });
    expect(parseMessage(tested.announce.text)).toEqual({ type: "announce", screen: "AW2724HF" });
    expect(parseMessage(tested.announceNowhere.text)).toEqual({ type: "announce", screen: "no screen" });
    expect(parseMessage(announceLogged.text)).toEqual({ type: "announce", screen: "AW2724HF" });
    expect(parseMessage(tested.droppedPending.text)).toEqual({ type: "droppedPark", window: 7, reason: "move pending" });
    expect(parseMessage(tested.droppedLanded.text)).toEqual({ type: "droppedPark", window: 7, reason: "landed after the observation" });
    expect(parseMessage(tested.hudText.text)).toEqual({ type: "other" });
    expect(parseMessage(added.sendWindow.text)).toMatchObject({ kind: "sendWindow", args: ["3", "to", "2"] });
    expect(parseMessage(added.switchToDisplay.text)).toMatchObject({ kind: "switchTo", args: ["2", "display", "37D8832A#0"], shownAfter: { "37D8832A#0": 2 } });
    for (const f of [...Object.values(tested), ...Object.values(added)]) expect(parseEnvelope(envelope(f.text), 0)).toEqual({ at: Date.parse("2026-11-23T14:25:01.123+01:00"), message: f.text });
  });

  test("an effects line and an activation line parse as other, never as a processed event", () => {
    for (const f of [tested.effectsOf, tested.effectsOfKoko, tested.activationTracked, tested.activationUntracked, tested.activationNone]) {
      expect(parseMessage(f.text)).toEqual({ type: "other" });
    }
  });

  test("an unmanaged window's line parses as other, never as a processed event", () => {
    for (const f of [tested.unmanagedSettled, tested.unmanagedSubrole]) {
      expect(parseMessage(f.text)).toEqual({ type: "other" });
    }
  });

  test("a failed effect's point, a refused observer and dropped windows parse as other, never as a dropped park", () => {
    for (const f of Object.values(accessibility)) expect(parseMessage(f.text)).toEqual({ type: "other" });
  });

  test("a dropped-effects line parses as other, never as a processed event or a dropped park", () => {
    expect(parseMessage(tested.effectsDropped.text)).toEqual({ type: "other" });
  });

  test("a broken-invariant line parses as other, though it names a processed event", () => {
    for (const f of [tested.invariantObserved, tested.invariantSwitch]) {
      expect(parseMessage(f.text)).toEqual({ type: "other" });
    }
  });

  test("a line of what an event changed parses as other, never as a processed event", () => {
    for (const f of Object.values(changed)) expect(parseMessage(f.text)).toEqual({ type: "other" });
  });

  test("the quit-timeout line parses as other", () => {
    expect(parseMessage(quitTimeout.text)).toEqual({ type: "other" });
  });

  test("a drag's armed line and its drop line parse as other, never as a processed event", () => {
    for (const f of Object.values(dragged)) expect(parseMessage(f.text)).toEqual({ type: "other" });
  });

  test("the mouse tap's re-enable, a hotkey recording's lines and a refused hotkey parse as other, never as a hotkey press", () => {
    for (const f of Object.values(tapAndHotkeys)) {
      expect(f.text.startsWith("hotkey ")).toBe(false);
      expect(parseMessage(f.text)).toEqual({ type: "other" });
    }
  });

  test("a switch line and a send or zone hotkey's did-nothing line parse as other, never as a processed event", () => {
    for (const f of Object.values(acted)) expect(parseMessage(f.text)).toEqual({ type: "other" });
  });

  test("a display's stacking line parses as other, never as a processed event", () => {
    for (const f of Object.values(stacked)) expect(parseMessage(f.text)).toEqual({ type: "other" });
  });

  test("lines that are not JSON or have no eventMessage are skipped", async () => {
    const h = setup();
    const starting = h.events.start();
    h.push("Filtering the log data using \"subsystem == \\\"dev.diegorv.koko-spaces\\\"\"");
    await starting;
    const arrived = h.clock.now() - t0;
    expect(h.started).toEqual([["log", "stream", "--level", "debug", "--style", "ndjson", "--predicate", 'subsystem == "dev.diegorv.koko-spaces" AND category == "events" AND process == "KokoSpaces"']]);
    h.push('{"timestamp":"2026-11-23 14:25:01.000000+0100","subsystem":"dev.diegorv.koko-spaces"}');
    h.push(envelope(tested.hotkey.text, at(500)));
    h.push(envelope(tested.rename.text, "yesterday"));
    await drain();
    expect(h.events.lines().map((l) => [l.at - t0, l.message])).toEqual([
      [500, "hotkey switchToNumber 3"],
      // An unparsable timestamp falls back to the time the line arrived.
      [arrived, "#10 rename 1 queued 0 effects 0"],
    ]);
    expect(h.events.lines()[0]?.raw).toBe(envelope(tested.hotkey.text, at(500)));
    expect(parseEnvelope("not json", 0)).toBeNull();
    await h.events.stop();
  });

  test("start fails when the stream prints nothing within 3 s", async () => {
    const h = setup();
    await expect(h.events.start()).rejects.toThrow("koko's events log printed nothing within 3 s");
  });

  test("an event kind the parser has never seen is parsed by its first word", () => {
    expect(parseMessage("#40 frobnicate 3 to 4 queued 0 effects 0")).toEqual({ type: "processed", n: 40, kind: "frobnicate", args: ["3", "to", "4"], queued: 0, effects: 0 });
    expect(parseMessage("hotkey frobnicate")).toEqual({ type: "hotkey", kind: "frobnicate", args: [] });
    // `launched` is matched by kind, never as `#0` (R2 B13).
    expect(parseMessage("#3 launched queued 1 effects 4")).toMatchObject({ kind: "launched", n: 3 });
  });

  test("waitFor finds the first matching line after a mark, and gives false at the cap", async () => {
    const h = setup();
    const starting = h.events.start();
    h.push("Filtering the log data");
    await starting;
    h.push(envelope(tested.hotkey.text, at(0)));
    await drain();
    h.clock.advance(1_000);
    const mark = h.events.mark();
    expect(mark).toBe(h.clock.now());
    expect(await h.events.waitFor(/^hotkey switchToNumber 3$/, { after: mark, capMs: 500 })).toBe(false);
    // The line arrives during the poll, after its first read, as it does live.
    const sleep = h.clock.sleep.bind(h.clock);
    let arrived = false;
    h.clock.sleep = async (ms) => {
      await sleep(ms);
      if (arrived) return;
      arrived = true;
      h.push(envelope(tested.hotkey.text, at(h.clock.now() - t0)));
      await drain();
    };
    const polling = h.clock.now();
    expect(await h.events.waitFor(/^hotkey switchToNumber 3$/, { after: polling, capMs: 500 })).toBe(true);
    expect([arrived, h.clock.now() - polling]).toEqual([true, 100]);
    expect(await h.events.waitFor(/#\d+ launched/, { after: mark, capMs: 300 })).toBe(false);
  });

  test("slice gives the lines between two marks", async () => {
    const h = setup();
    const starting = h.events.start();
    h.push("Filtering the log data");
    await starting;
    for (const [ms, f] of [
      [100, tested.hotkey],
      [1_200, tested.switchShown],
      [1_900, tested.observedSame],
      [2_500, tested.rename],
    ] as const)
      h.push(envelope(f.text, at(ms)));
    await drain();
    expect(h.events.slice(t0 + 1_000, t0 + 2_000).map((l) => l.event.type === "processed" && l.event.kind)).toEqual(["switchToNumber", "observed"]);
    expect(h.events.slice(t0 + 2_500, t0 + 3_000)).toHaveLength(1);
    expect(h.events.slice(t0, t0 + 100)).toEqual([]);
  });
});
