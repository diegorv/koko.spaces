// The owner coming back mid-run (spec, implementer decisions; D1 §4; R3 S2-6). The suite's own input resets
// the HID idle time too, so input is the owner's only when the Mac was idle for less time than the suite
// has been quiet, and no suite input is in flight.
import type { Clock } from "../core/clock";
import { until } from "../core/poll";
import type { SessionProbe } from "./preflight";

export class Aborted extends Error {
  constructor(reason: string) {
    super(`the run is stopping: ${reason}`);
    this.name = "Aborted";
  }
}

export const isOwnerInput = (hidIdleS: number, nowMs: number, lastOwnInputEndMs: number, inFlight: number): boolean =>
  inFlight === 0 && hidIdleS < (nowMs - lastOwnInputEndMs) / 1000 - 0.5;

const pad = (n: number): string => String(n).padStart(2, "0");
const clockTime = (ms: number): string => {
  const d = new Date(ms);
  return `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
};

export type OwnerWatch = {
  /** An input driver wraps every posted key, click or drag in it; the returned function ends it. */
  beginInput(): () => void;
  /** The screen-lock check hook: Issue 04 calls it before every posted event. */
  assertMayPost(): Promise<void>;
  /** The first reason wins; from then on nothing is posted. */
  abort(reason: string): void;
  readonly aborting: string | null;
  readonly inFlight: number;
  /** Polls the probe every 500 ms until owner input is seen, the run aborts, or `signal` aborts. */
  watch(onOwnerInput: (reason: string) => void, signal: AbortSignal): Promise<void>;
};

export function createOwnerWatch(o: { session: SessionProbe | null; clock: Clock; startMs: number }): OwnerWatch {
  const { session, clock } = o;
  // Preflight saw at least 60 s of idle at the start, so the run's start counts as the suite's last input.
  let lastEnd = o.startMs;
  let inFlight = 0;
  let aborting: string | null = null;

  const abort = (reason: string): void => void (aborting ??= reason);

  /** The reason to stop now, or null. */
  async function seen(): Promise<string | null> {
    if (session === null) return "no session probe";
    const s = await session.read();
    if (s.locked) return "the screen locked";
    const now = clock.now();
    return isOwnerInput(s.hidIdleS, now, lastEnd, inFlight) ? `you used the Mac at ${clockTime(now - s.hidIdleS * 1000)}` : null;
  }

  return {
    get aborting() {
      return aborting;
    },
    get inFlight() {
      return inFlight;
    },
    abort,

    beginInput() {
      inFlight++;
      let ended = false;
      return () => {
        if (ended) return;
        ended = true;
        inFlight--;
        lastEnd = clock.now();
      };
    },

    async assertMayPost() {
      if (aborting !== null) throw new Aborted(aborting);
      const reason = await seen();
      if (reason === null) return;
      abort(reason);
      throw new Aborted(reason);
    },

    async watch(onOwnerInput, signal) {
      if (session === null) return;
      await until(
        async () => {
          if (aborting !== null) return true;
          const reason = await seen().catch(() => null);
          if (reason === null) return undefined;
          abort(reason);
          onOwnerInput(reason);
          return true;
        },
        { everyMs: 500, capMs: Number.POSITIVE_INFINITY, what: "owner input", clock, signal },
      );
    },
  };
}
