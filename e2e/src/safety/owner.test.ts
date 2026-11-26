import { describe, expect, test } from "bun:test";
import { FakeClock } from "../core/clock";
import { Aborted, createOwnerWatch, isOwnerInput, type OwnerPollRecord, type OwnerWatch } from "./owner";
import type { SessionReading } from "./preflight";

const start = new Date(2026, 10, 24, 14, 30, 0).getTime();

/** A watch whose probe answers `idle(readCount)` as the HID idle time; each read takes `readMs`. */
function setup(o: { locked?: boolean; idle?: (reads: number) => number; input?: () => { inFlight: number; lastEnd: number | null }; readMs?: number } = {}) {
  const clock = new FakeClock(start);
  let reads = 0;
  const logged: OwnerPollRecord[] = [];
  const h: { clock: FakeClock; idle: (reads: number) => number; reads: () => number; logged: OwnerPollRecord[]; watch: OwnerWatch } = {
    clock,
    idle: o.idle ?? (() => 600),
    reads: () => reads,
    logged,
    watch: createOwnerWatch({
      session: {
        read: async (): Promise<SessionReading> => {
          const reading = { locked: o.locked ?? false, displayAsleep: false, hidIdleS: h.idle(++reads), wm: {} };
          clock.advance(o.readMs ?? 0);
          return reading;
        },
      },
      clock,
      startMs: start,
      input: o.input,
      log: (r) => void logged.push(r),
    }),
  };
  return h;
}

/** HID idle as the probe would read it now, for one input at `at` (ms); idle before it. */
const since = (h: { clock: FakeClock }, at: number) => (h.clock.now() < at ? 600 : (h.clock.now() - at) / 1000);

describe("owner input", () => {
  test("an HID idle time shorter than the time since the suite's last input is owner input", () => {
    // The suite's last input ended 10 s ago; the Mac saw input 3 s ago: someone else.
    expect(isOwnerInput(3, start + 10_000, start, 0)).toBe(true);
    // Idle about as long as the suite has been quiet (half a second of slack): no one.
    expect(isOwnerInput(9.6, start + 10_000, start, 0)).toBe(false);
    expect(isOwnerInput(600, start + 10_000, start, 0)).toBe(false);
  });

  test("a single HID event outside the suite's input does not abort", async () => {
    const h = setup();
    h.clock.advance(10_000);
    // One event 300 ms before the first poll; nothing after it, while twenty polls read it again.
    const event = h.clock.now() - 300;
    const ctl = new AbortController();
    const seen: string[] = [];
    h.idle = (reads) => {
      if (reads === 20) ctl.abort();
      return since(h, event);
    };
    await h.watch.watch((reason) => void seen.push(reason), ctl.signal);
    expect(h.reads()).toBe(20);
    expect(seen).toEqual([]);
    expect(h.watch.aborting).toBeNull();
  });

  test("owner input on two consecutive polls aborts, naming the first one's time", async () => {
    // A hand on the mouse: every poll reads input 100 ms old.
    const h = setup({ idle: () => 0.1 });
    h.clock.advance(10_300);
    const seen: string[] = [];
    await h.watch.watch((reason) => void seen.push(reason), new AbortController().signal);
    expect(h.reads()).toBe(2);
    expect(seen).toEqual([
      "you used the Mac at 14:30:10 (hidIdleS 0.1, now 14:30:10.300, suiteEnd 14:30:00.000, inFlight 0, read 0 ms; then hidIdleS 0.1, now 14:30:10.800, suiteEnd 14:30:00.000, inFlight 0, read 0 ms)",
    ]);
    expect(h.watch.aborting).toBe(seen[0] ?? "");
  });

  test("a failed session read between two owner-input polls breaks the run of polls", async () => {
    // A hand on the mouse, but the second `kh session` read fails: polls 1 and 3 are not consecutive.
    const h = setup({
      idle: (reads) => {
        if (reads === 2) throw new Error("kh session timed out");
        return 0.1;
      },
    });
    h.clock.advance(10_300);
    const seen: string[] = [];
    await h.watch.watch((reason) => void seen.push(reason), new AbortController().signal);
    expect(h.reads()).toBe(4);
    expect(seen).toHaveLength(1);
    expect(seen[0]).toStartWith("you used the Mac at 14:30:11 (hidIdleS 0.1, now 14:30:11.300,");
  });

  test("two stray events separated by a quiet poll do not abort", async () => {
    const kh = { inFlight: 0, lastEnd: null as number | null };
    const h = setup({ input: () => kh });
    h.clock.advance(10_000);
    // Event A, then a poll that reads A again: quiet.
    const a = h.clock.now() - 200;
    h.idle = () => since(h, a);
    await h.watch.assertMayPost();
    h.clock.advance(500);
    await h.watch.assertMayPost();
    // Event B, then a poll while a suite key is in flight: quiet too.
    h.clock.advance(500);
    const b = h.clock.now() - 100;
    h.idle = () => since(h, b);
    await h.watch.assertMayPost();
    h.clock.advance(500);
    kh.inFlight = 1;
    h.idle = () => 0;
    await h.watch.assertMayPost();
    kh.inFlight = 0;
    kh.lastEnd = h.clock.now();
    // Event C, then a poll that reads C again.
    h.clock.advance(5_000);
    const c = h.clock.now() - 100;
    h.idle = () => since(h, c);
    await h.watch.assertMayPost();
    h.clock.advance(500);
    await h.watch.assertMayPost();
    expect(h.watch.aborting).toBeNull();
  });

  test("a poll that reads owner input logs its numbers, and the abort reason carries the same", async () => {
    // Each `kh session` read takes 120 ms; the owner's input is 50 ms old at each read.
    const h = setup({ idle: (reads) => (reads === 1 ? 600 : 0.05), readMs: 120 });
    h.clock.advance(20_000);
    await h.watch.assertMayPost();
    expect(h.logged).toEqual([]);
    h.clock.advance(500);
    await h.watch.assertMayPost();
    const first: OwnerPollRecord = { watch: "owner input", hidIdleS: 0.05, now: start + 20_740, suiteEnd: start, inFlight: 0, ms: 120 };
    expect(h.logged).toEqual([first]);
    h.clock.advance(500);
    expect(await h.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
    expect(h.logged).toEqual([first, { ...first, now: start + 21_360 }]);
    expect(h.watch.aborting).toBe(
      "you used the Mac at 14:30:20 (hidIdleS 0.05, now 14:30:20.740, suiteEnd 14:30:00.000, inFlight 0, read 120 ms; then hidIdleS 0.05, now 14:30:21.360, suiteEnd 14:30:00.000, inFlight 0, read 120 ms)",
    );
  });

  test("no owner input is reported while a suite input is in flight", async () => {
    expect(isOwnerInput(0, start + 10_000, start, 1)).toBe(false);
    const h = setup();
    h.clock.advance(5_000);
    const end = h.watch.beginInput();
    expect(h.watch.inFlight).toBe(1);
    // The suite's own key resets HID idle; while it is in flight that is not the owner.
    h.idle = () => 0;
    await h.watch.assertMayPost();
    end();
    end();
    expect(h.watch.inFlight).toBe(0);
    // One second after the suite's input ended, idle 1 s is the suite's own; idle 0.2 s on two polls is someone else.
    h.clock.advance(1_000);
    h.idle = () => 1;
    await h.watch.assertMayPost();
    expect(h.watch.aborting).toBeNull();
    h.idle = () => 0.2;
    await h.watch.assertMayPost();
    h.clock.advance(500);
    expect(await h.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
  });

  test("assertMayPost throws while the screen is locked, after owner input and while aborting", async () => {
    const locked = setup({ locked: true });
    expect(await locked.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
    expect(locked.watch.aborting).toBe("the screen locked");

    const used = setup({ idle: (reads) => (reads === 1 ? 4 : 0.5) });
    used.clock.advance(30_000);
    await used.watch.assertMayPost();
    used.clock.advance(1_000);
    expect(await used.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
    expect(used.watch.aborting).toStartWith("you used the Mac at 14:30:26 (");

    const aborting = setup();
    aborting.watch.abort("received SIGINT");
    aborting.watch.abort("a later reason");
    expect(aborting.watch.aborting).toBe("received SIGINT");
    expect(String(await aborting.watch.assertMayPost().catch((e: unknown) => e))).toContain("received SIGINT");
    expect(aborting.reads()).toBe(0);
  });

  test("the owner-input reason names the scenario and step that was running, once the run says which", async () => {
    const used = setup({ idle: (reads) => (reads === 1 ? 4 : 0.5) });
    used.clock.advance(30_000);
    used.watch.setPlace("day-01 step 3");
    await used.watch.assertMayPost();
    used.clock.advance(1_000);
    expect(await used.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
    expect(used.watch.aborting).toStartWith("you used the Mac at 14:30:26 during day-01 step 3 (");

    const between = setup({ idle: (reads) => (reads === 1 ? 4 : 0.5) });
    between.clock.advance(30_000);
    between.watch.setPlace("day-01 step 3");
    between.watch.setPlace(null);
    await between.watch.assertMayPost();
    between.clock.advance(1_000);
    await between.watch.assertMayPost().catch(() => undefined);
    expect(between.watch.aborting).toStartWith("you used the Mac at 14:30:26 (");
  });

  test("kh's own input counts as the suite's: a kh call in flight, and the end of kh's last input, are not the owner", async () => {
    const kh = { inFlight: 0, lastEnd: null as number | null };
    const h = setup({ idle: () => 0.3, input: () => kh });
    h.clock.advance(20_000);
    // kh posted a key that is still in flight: the reset HID idle is the suite's.
    kh.inFlight = 1;
    expect(h.watch.inFlight).toBe(1); // The abort replay waits for the real driver.
    await h.watch.assertMayPost();
    // kh's key ended 0.4 s ago; HID idle 0.3 s is that key, not the owner.
    kh.inFlight = 0;
    kh.lastEnd = h.clock.now() - 400;
    await h.watch.assertMayPost();
    expect(h.watch.aborting).toBeNull();
    // Five seconds after kh's last input, HID idle 0.3 s on two polls is someone else.
    h.clock.advance(5_000);
    await h.watch.assertMayPost();
    h.clock.advance(500);
    expect(await h.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
  });

  test("with no session probe nothing may be posted", async () => {
    const watch = createOwnerWatch({ session: null, clock: new FakeClock(start), startMs: start });
    expect(await watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
  });

  test("the watch polls every 500 ms, aborts on owner input and reports it once", async () => {
    const h = setup({ idle: (reads) => (reads === 4 ? 1 : reads === 5 ? 0.2 : 600) });
    h.clock.advance(10_000);
    const seen: string[] = [];
    await h.watch.watch((reason) => void seen.push(reason), new AbortController().signal);
    expect(h.reads()).toBe(5);
    expect(h.clock.now() - start).toBe(12_000);
    expect(seen).toHaveLength(1);
    expect(seen[0]).toStartWith("you used the Mac at 14:30:10 (");
    expect(h.watch.aborting).toBe(seen[0] ?? "");

    const ctl = new AbortController();
    const quiet = setup({ idle: (reads) => (reads === 3 ? (ctl.abort(), 600) : 600) });
    await quiet.watch.watch(() => {}, ctl.signal);
    expect(quiet.reads()).toBe(3);
    expect(quiet.watch.aborting).toBeNull();
  });
});

for (const locked of [true, false]) {
  test(`a signal during the awaited admission sample wins over the later locked=${locked} reading`, async () => {
    const h = setup({ locked });
    // read() has returned a Promise, but its result has not yet been consumed by assertMayPost.
    const admission = h.watch.assertMayPost();
    h.watch.abort("received SIGTERM");
    await expect(admission).rejects.toThrow("the run is stopping: received SIGTERM");
    expect(h.watch.aborting).toBe("received SIGTERM");
  });
}
