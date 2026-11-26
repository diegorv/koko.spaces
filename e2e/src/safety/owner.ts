// The owner coming back mid-run (spec, implementer decisions; D1 §4; R3 S2-6). The suite's own input resets
// the HID idle time too, so input is the owner's only when the Mac was idle for less time than the suite
// has been quiet, and no suite input is in flight. The run stops only when two polls in a row read owner
// input, each newer than the poll before: a hand on the Mac makes a stream of events, while a live run sees
// about one stray event a minute that nobody made (Issue 26). A single quick click may not stop the run.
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
const msTime = (ms: number): string => `${clockTime(ms)}.${String(new Date(ms).getMilliseconds()).padStart(3, "0")}`;

/** One poll that read owner input, as logs/harness.ndjson gets it; `ms` is the session read's duration. */
export type OwnerPollRecord = { watch: "owner input"; hidIdleS: number; now: number; suiteEnd: number; inFlight: number; ms: number };

const numbers = (p: OwnerPollRecord): string =>
  `hidIdleS ${p.hidIdleS}, now ${msTime(p.now)}, suiteEnd ${msTime(p.suiteEnd)}, inFlight ${p.inFlight}, read ${p.ms} ms`;

export type OwnerWatch = {
  /** An input driver wraps every posted key, click or drag in it; the returned function ends it. */
  beginInput(): () => void;
  /** The screen-lock check hook: Issue 04 calls it before every posted event. */
  assertMayPost(): Promise<void>;
  assertActive(): void;
  /** The first reason wins; from then on nothing is posted. */
  abort(reason: string): void;
  /** What is running, as "<scenario> step <n>", for the owner-input reason; null between steps. */
  setPlace(place: string | null): void;
  readonly aborting: string | null;
  readonly inFlight: number;
  /** Polls the probe every 500 ms until two polls in a row read owner input, the run aborts, or `signal` aborts. */
  watch(onOwnerInput: (reason: string) => void, signal: AbortSignal): Promise<void>;
};

/**
 * `input` is kh's own count of calls in flight and the end of its last input (drivers/kh.ts), so the suite's
 * synthetic keys and drags, which reset the HID idle time too, are never read as the owner's.
 */
export function createOwnerWatch(o: {
  session: SessionProbe | null;
  clock: Clock;
  startMs: number;
  input?: () => { inFlight: number; lastEnd: number | null };
  log?: (r: OwnerPollRecord) => void;
}): OwnerWatch {
  const { session, clock } = o;
  // Preflight saw at least 60 s of idle at the start, so the run's start counts as the suite's last input.
  let lastEnd = o.startMs;
  let inFlight = 0;
  let aborting: string | null = null;
  let place: string | null = null;
  // The latest moment the previous read's input can have happened, and the poll that may start a stream.
  let previousLatest: number | null = null;
  let first: OwnerPollRecord | null = null;

  const abort = (reason: string): void => void (aborting ??= reason);

  function assertActive(): void {
    if (aborting !== null) throw new Aborted(aborting);
  }

  /** The reason to stop now, or null. */
  async function seen(): Promise<string | null> {
    if (session === null) return "no session probe";
    const before = clock.now();
    let s;
    try {
      s = await session.read();
    } catch (e) {
      // A failed read is a poll too: the polls on either side of it are not in a row.
      first = null;
      throw e;
    }
    if (s.locked) return "the screen locked";
    const now = clock.now();
    const kh = o.input?.();
    const suiteEnd = Math.max(lastEnd, kh?.lastEnd ?? lastEnd);
    const flying = inFlight + (kh?.inFlight ?? 0);
    // kh reads the idle time somewhere inside the call, so the input happened between these two moments
    // (whole ms, as the clock reads). Input is newer only when it is certainly later than the last read's.
    const earliest = Math.round(before - s.hidIdleS * 1000);
    const newer = previousLatest === null || earliest > previousLatest;
    previousLatest = Math.round(now - s.hidIdleS * 1000);
    if (!isOwnerInput(s.hidIdleS, now, suiteEnd, flying)) {
      first = null;
      return null;
    }
    const poll: OwnerPollRecord = { watch: "owner input", hidIdleS: s.hidIdleS, now, suiteEnd, inFlight: flying, ms: now - before };
    o.log?.(poll);
    if (!newer || first === null) {
      // The same input read again is a quiet poll; new input starts a stream.
      first = newer ? poll : null;
      return null;
    }
    const at = clockTime(first.now - first.hidIdleS * 1000);
    return `you used the Mac at ${at}${place === null ? "" : ` during ${place}`} (${numbers(first)}; then ${numbers(poll)})`;
  }

  return {
    get aborting() {
      return aborting;
    },
    get inFlight() {
      return inFlight + (o.input?.().inFlight ?? 0);
    },
    abort,
    setPlace(p) {
      place = p;
    },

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

    assertActive,
    async assertMayPost() {
      assertActive();
      try {
        const reason = await seen();
        if (reason !== null) abort(reason);
      } finally {
        assertActive();
      }
    },

    async watch(onOwnerInput, signal) {
      if (session === null) return;
      await until(
        async () => {
          if (aborting !== null) return true;
          const reason = await seen().catch(() => null);
          if (reason === null) return undefined;
          abort(reason);
          onOwnerInput(aborting ?? reason);
          return true;
        },
        { everyMs: 500, capMs: Number.POSITIVE_INFINITY, what: "owner input", clock, signal },
      );
    },
  };
}
