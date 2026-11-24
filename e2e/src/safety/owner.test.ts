import { describe, expect, test } from "bun:test";
import { FakeClock } from "../core/clock";
import { Aborted, createOwnerWatch, isOwnerInput, type OwnerWatch } from "./owner";
import type { SessionReading } from "./preflight";

const start = new Date(2026, 10, 24, 14, 30, 0).getTime();

/** A watch whose probe answers `idle(readCount)` as the HID idle time. */
function setup(o: { locked?: boolean; idle?: (reads: number) => number; input?: () => { inFlight: number; lastEnd: number | null } } = {}) {
  const clock = new FakeClock(start);
  let reads = 0;
  const h: { clock: FakeClock; idle: (reads: number) => number; reads: () => number; watch: OwnerWatch } = {
    clock,
    idle: o.idle ?? (() => 600),
    reads: () => reads,
    watch: createOwnerWatch({
      session: { read: async (): Promise<SessionReading> => ({ locked: o.locked ?? false, displayAsleep: false, hidIdleS: h.idle(++reads), wm: {} }) },
      clock,
      startMs: start,
      input: o.input,
    }),
  };
  return h;
}

describe("owner input", () => {
  test("an HID idle time shorter than the time since the suite's last input is owner input", () => {
    // The suite's last input ended 10 s ago; the Mac saw input 3 s ago: someone else.
    expect(isOwnerInput(3, start + 10_000, start, 0)).toBe(true);
    // Idle about as long as the suite has been quiet (half a second of slack): no one.
    expect(isOwnerInput(9.6, start + 10_000, start, 0)).toBe(false);
    expect(isOwnerInput(600, start + 10_000, start, 0)).toBe(false);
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
    // One second after the suite's input ended, idle 1 s is the suite's own; idle 0.2 s is someone else.
    h.clock.advance(1_000);
    h.idle = () => 1;
    await h.watch.assertMayPost();
    expect(h.watch.aborting).toBeNull();
    h.idle = () => 0.2;
    expect(await h.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
  });

  test("assertMayPost throws while the screen is locked, after owner input and while aborting", async () => {
    const locked = setup({ locked: true });
    expect(await locked.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
    expect(locked.watch.aborting).toBe("the screen locked");

    const used = setup({ idle: () => 4 });
    used.clock.advance(30_000);
    expect(await used.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
    expect(used.watch.aborting).toBe("you used the Mac at 14:30:26");

    const aborting = setup();
    aborting.watch.abort("received SIGINT");
    aborting.watch.abort("a later reason");
    expect(aborting.watch.aborting).toBe("received SIGINT");
    expect(String(await aborting.watch.assertMayPost().catch((e: unknown) => e))).toContain("received SIGINT");
    expect(aborting.reads()).toBe(0);
  });

  test("the owner-input reason names the scenario and step that was running, once the run says which", async () => {
    const used = setup({ idle: () => 4 });
    used.clock.advance(30_000);
    used.watch.setPlace("day-01 step 3");
    expect(await used.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
    expect(used.watch.aborting).toBe("you used the Mac at 14:30:26 during day-01 step 3");

    const between = setup({ idle: () => 4 });
    between.clock.advance(30_000);
    between.watch.setPlace("day-01 step 3");
    between.watch.setPlace(null);
    await between.watch.assertMayPost().catch(() => undefined);
    expect(between.watch.aborting).toBe("you used the Mac at 14:30:26");
  });

  test("kh's own input counts as the suite's: a kh call in flight, and the end of kh's last input, are not the owner", async () => {
    const kh = { inFlight: 0, lastEnd: null as number | null };
    const h = setup({ idle: () => 0.3, input: () => kh });
    h.clock.advance(20_000);
    // kh posted a key that is still in flight: the reset HID idle is the suite's.
    kh.inFlight = 1;
    await h.watch.assertMayPost();
    // kh's key ended 0.4 s ago; HID idle 0.3 s is that key, not the owner.
    kh.inFlight = 0;
    kh.lastEnd = h.clock.now() - 400;
    await h.watch.assertMayPost();
    expect(h.watch.aborting).toBeNull();
    // Five seconds after kh's last input, HID idle 0.3 s is someone else.
    h.clock.advance(5_000);
    expect(await h.watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
  });

  test("with no session probe nothing may be posted", async () => {
    const watch = createOwnerWatch({ session: null, clock: new FakeClock(start), startMs: start });
    expect(await watch.assertMayPost().catch((e: unknown) => e)).toBeInstanceOf(Aborted);
  });

  test("the watch polls every 500 ms, aborts on owner input and reports it once", async () => {
    const h = setup({ idle: (reads) => (reads === 4 ? 1 : 600) });
    h.clock.advance(10_000);
    const seen: string[] = [];
    await h.watch.watch((reason) => void seen.push(reason), new AbortController().signal);
    expect(h.reads()).toBe(4);
    expect(h.clock.now() - start).toBe(11_500);
    expect(seen).toEqual(["you used the Mac at 14:30:10"]);
    expect(h.watch.aborting).toBe("you used the Mac at 14:30:10");

    const ctl = new AbortController();
    const quiet = setup({ idle: (reads) => (reads === 3 ? (ctl.abort(), 600) : 600) });
    await quiet.watch.watch(() => {}, ctl.signal);
    expect(quiet.reads()).toBe(3);
    expect(quiet.watch.aborting).toBeNull();
  });
});
