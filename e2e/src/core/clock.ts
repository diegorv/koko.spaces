// The only file that may touch a timer (static/no-sleep.test.ts). Everything else waits through
// core/poll.ts, which is the only caller of `sleep`, so the suite never sleeps blind.

export interface Clock {
  /** Milliseconds since the epoch. */
  now(): number;
  sleep(ms: number, signal?: AbortSignal): Promise<void>;
}

export const realClock: Clock = {
  now: () => Date.now(),
  sleep(ms, signal) {
    if (!signal) return Bun.sleep(ms);
    if (signal.aborted) return Promise.resolve();
    return new Promise<void>((resolve) => {
      const finish = () => {
        clearTimeout(timer);
        signal.removeEventListener("abort", finish);
        resolve();
      };
      const timer = setTimeout(finish, ms);
      signal.addEventListener("abort", finish, { once: true });
    });
  },
};

/** A clock whose `sleep` moves `now` forward and resolves at once, so every wait in a self-test is deterministic. */
export class FakeClock implements Clock {
  private t: number;

  constructor(start = 0) {
    this.t = start;
  }

  now(): number {
    return this.t;
  }

  async sleep(ms: number): Promise<void> {
    this.t += ms;
  }

  /** Time passing outside any wait, as between a crash and the owner's restore. */
  advance(ms: number): void {
    this.t += ms;
  }
}
