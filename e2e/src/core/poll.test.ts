import { describe, expect, test } from "bun:test";
import { FakeClock } from "./clock";
import { stable, until } from "./poll";

describe("until", () => {
  test("until returns the first value the probe gives, with the ms it took", async () => {
    const clock = new FakeClock(1_000);
    let calls = 0;
    const r = await until(async () => (++calls === 3 ? "ready" : undefined), { everyMs: 100, capMs: 1_000, what: "ready", clock });
    expect(r).toEqual({ ok: true, value: "ready", ms: 200 });
    expect(calls).toBe(3);
  });

  test("until calls the probe at once, before any wait", async () => {
    const clock = new FakeClock(0);
    const r = await until(async () => 7, { everyMs: 100, capMs: 1_000, what: "seven", clock });
    expect(r).toEqual({ ok: true, value: 7, ms: 0 });
  });

  test("until gives ok false with the last value and what it waited for when the cap runs out", async () => {
    const clock = new FakeClock(0);
    let calls = 0;
    const seen: (number | undefined)[] = [];
    const r = await until<number>(
      async () => {
        calls++;
        seen.push(clock.now());
        return undefined;
      },
      { everyMs: 250, capMs: 1_000, what: "the revision to move", clock },
    );
    expect(r).toEqual({ ok: false, last: undefined, ms: 1_000, what: "the revision to move" });
    expect(seen).toEqual([0, 250, 500, 750, 1_000]);
    expect(calls).toBe(5);
  });

  test("an aborted until stops at the next poll", async () => {
    const clock = new FakeClock(0);
    const ac = new AbortController();
    let calls = 0;
    const r = await until<string>(
      async () => {
        calls++;
        if (calls === 2) ac.abort();
        return undefined;
      },
      { everyMs: 100, capMs: 10_000, what: "a line", clock, signal: ac.signal },
    );
    expect(r).toEqual({ ok: false, last: undefined, ms: 100, what: "a line" });
    expect(calls).toBe(2);
  });
});

describe("stable", () => {
  test("stable returns after the given number of equal reads in a row", async () => {
    const clock = new FakeClock(0);
    const reads = [1, 2, 2, 2, 9];
    let i = 0;
    const r = await stable(async () => reads[i++] ?? -1, { reads: 3, everyMs: 50, capMs: 1_000, same: (a, b) => a === b, what: "x", clock });
    expect(r).toEqual({ ok: true, value: 2, ms: 150 });
    expect(i).toBe(4);
  });

  test("stable restarts its count when a read differs, and gives ok false at the cap with the last read", async () => {
    const clock = new FakeClock(0);
    let n = 0;
    const r = await stable(async () => n++ % 2, { reads: 2, everyMs: 100, capMs: 500, same: (a, b) => a === b, what: "the frame to hold still", clock });
    expect(r).toEqual({ ok: false, last: 1, ms: 500, what: "the frame to hold still" });
    expect(n).toBe(6);
  });

  test("stable within a tolerance uses the same function given", async () => {
    const clock = new FakeClock(0);
    const reads = [100, 101, 102, 150, 151];
    let i = 0;
    const r = await stable(async () => reads[i++] ?? 0, { reads: 2, everyMs: 10, capMs: 1_000, same: (a, b) => Math.abs(a - b) <= 2, what: "x", clock });
    expect(r).toEqual({ ok: true, value: 101, ms: 10 });
  });
});
