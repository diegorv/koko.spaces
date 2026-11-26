// The suite's only waits (spec §Settle): `until` a probe gives a value, or `stable` reads that hold still.
// Assertions are never retried here. A cap that runs out is returned, never thrown; the caller reports it.
import { realClock, type Clock } from "./clock";

export type Settled<T> = { ok: true; value: T; ms: number } | { ok: false; last: T | undefined; ms: number; what: string };

/** Calls `probe` at once, then every `everyMs`, until it returns a value; at the cap, or once `signal` aborts, `ok: false`. */
export async function until<T>(
  probe: () => Promise<T | undefined>,
  o: { everyMs: number; capMs: number; what: string; clock?: Clock; signal?: AbortSignal },
): Promise<Settled<T>> {
  const clock = o.clock ?? realClock;
  const start = clock.now();
  let last: T | undefined;
  for (;;) {
    const value = await probe();
    const ms = clock.now() - start;
    if (value !== undefined) return { ok: true, value, ms };
    last = value;
    if (ms >= o.capMs || o.signal?.aborted) return { ok: false, last, ms, what: o.what };
    await clock.sleep(Math.min(o.everyMs, o.capMs - ms), o.signal);
    if (o.signal?.aborted) return { ok: false, last, ms: clock.now() - start, what: o.what };
  }
}

/** Returns once `reads` reads in a row are `same`; a read that differs restarts the count. */
export async function stable<T>(
  read: () => Promise<T>,
  o: { reads: number; everyMs: number; capMs: number; same: (a: T, b: T) => boolean; what: string; clock?: Clock },
): Promise<Settled<T>> {
  const clock = o.clock ?? realClock;
  const start = clock.now();
  let last: T | undefined;
  let run = 0;
  for (;;) {
    const value = await read();
    run = run > 0 && o.same(last as T, value) ? run + 1 : 1;
    last = value;
    const ms = clock.now() - start;
    if (run >= o.reads) return { ok: true, value, ms };
    if (ms >= o.capMs) return { ok: false, last, ms, what: o.what };
    await clock.sleep(Math.min(o.everyMs, o.capMs - ms));
  }
}
