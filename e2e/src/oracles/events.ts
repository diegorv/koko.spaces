// What koko did: its events log (`EventLogLine`), captured for the whole run, sliced per step and parsed.
// It is the positive control behind every "nothing changed" checkpoint (spec §Oracles; R3 §2.2).
import type { Clock } from "../core/clock";
import { until } from "../core/poll";
import type { Child, Proc } from "../core/proc";
import type { EventsPort } from "../dsl/runner";

export type LogEvent =
  | { type: "hotkey" | "url"; kind: string; args: string[] }
  | {
      type: "processed";
      n: number;
      /** The first word after `#n`, never checked against a closed list: new events add kinds. */
      kind: string;
      args: string[];
      queued: number;
      displays?: "changed" | "same";
      /** Display key → workspace id (`EventLogLine.describe` writes `WorkspaceID.rawValue`, not the number). */
      shownBefore?: Record<string, number>;
      shownAfter?: Record<string, number>;
      effects: number;
    }
  /** The HUD's text is logged private, so only the screen is read. */
  | { type: "announce"; screen: string }
  | { type: "droppedPark"; window: number; reason: "move pending" | "landed after the observation" }
  | { type: "other" };

export type LogLine = { at: number; message: string; raw: string; event: LogEvent };

declare module "../dsl/scenario" {
  interface Ports {
    events?: Events;
  }
}

const startCapMs = 3_000;
const timestamp = /^(\d{4}-\d{2}-\d{2}) (\d{2}:\d{2}:\d{2})(\.\d{1,3})?\d*([+-]\d{2})(\d{2})$/;
const processed = /^#(\d+) (\S+)((?: \S+)*?) queued (\d+)(?: displays (changed|same))?(?: shown \[([^\]]*)\] -> \[([^\]]*)\])? effects (\d+)$/;
const input = /^(hotkey|url) (\S+)((?: \S+)*)$/;
const announce = /^announce on (.+?)(?:: .*)?$/;
const dropped = /^dropped park of window (\d+): (move pending|landed after the observation)$/;

const words = (s: string | undefined): string[] => (s ?? "").split(" ").filter((w) => w !== "");

function shown(pairs: string): Record<string, number> {
  const out: Record<string, number> = {};
  for (const p of words(pairs)) {
    const colon = p.lastIndexOf(":");
    out[p.slice(0, colon)] = Number(p.slice(colon + 1));
  }
  return out;
}

/** The `EventLogLine` text of one line (`Sources/KokoPlatform/Engine/EventLogLine.swift`). */
export function parseMessage(message: string): LogEvent {
  const p = processed.exec(message);
  if (p !== null) {
    const e: LogEvent = { type: "processed", n: Number(p[1]), kind: p[2] as string, args: words(p[3]), queued: Number(p[4]), effects: Number(p[8]) };
    if (p[5] !== undefined) e.displays = p[5] as "changed" | "same";
    if (p[6] !== undefined && p[7] !== undefined) {
      e.shownBefore = shown(p[6]);
      e.shownAfter = shown(p[7]);
    }
    return e;
  }
  const i = input.exec(message);
  if (i !== null) return { type: i[1] as "hotkey" | "url", kind: i[2] as string, args: words(i[3]) };
  const a = announce.exec(message);
  if (a !== null) return { type: "announce", screen: a[1] as string };
  const d = dropped.exec(message);
  if (d !== null) return { type: "droppedPark", window: Number(d[1]), reason: d[2] as "move pending" | "landed after the observation" };
  return { type: "other" };
}

/**
 * One `log stream --style ndjson` object: `eventMessage`, and `timestamp` as `2026-11-23 14:25:01.123456+0100`.
 * Not JSON, or no `eventMessage` (the stream's header line among them), gives null. An unparsable timestamp
 * falls back to `arrived`. The keys are Apple's, as `log stream` prints them in a live run.
 */
export function parseEnvelope(line: string, arrived: number): { at: number; message: string } | null {
  let o: unknown;
  try {
    o = JSON.parse(line);
  } catch {
    return null;
  }
  const { eventMessage, timestamp: ts } = (o ?? {}) as { eventMessage?: unknown; timestamp?: unknown };
  if (typeof eventMessage !== "string") return null;
  const m = typeof ts === "string" ? timestamp.exec(ts) : null;
  const at = m === null ? Number.NaN : Date.parse(`${m[1]}T${m[2]}${m[3] ?? ""}${m[4]}:${m[5]}`);
  return { at: Number.isNaN(at) ? arrived : at, message: eventMessage };
}

export type Events = EventsPort & {
  /** Before any input: resolves once the stream printed its first line. */
  start(): Promise<void>;
  stop(): Promise<void>;
  lines(): LogLine[];
  /** The lines from `from` up to, not including, `to`. */
  slice(from: number, to: number): LogLine[];
};

export function createEvents(o: { proc: Proc; clock: Clock }): Events {
  const { proc, clock } = o;
  const buffer: LogLine[] = [];
  let child: Child | null = null;
  let heard = false;

  async function pump(c: Child): Promise<void> {
    for await (const raw of c.lines()) {
      heard = true;
      const e = parseEnvelope(raw, clock.now());
      if (e !== null) buffer.push({ ...e, raw, event: parseMessage(e.message) });
    }
  }

  return {
    async start() {
      // koko's own `swift test` logs under the same subsystem and category; only the process tells its lines apart.
      const c = proc.start(["log", "stream", "--level", "debug", "--style", "ndjson", "--predicate", 'subsystem == "dev.diegorv.koko-spaces" AND category == "events" AND process == "KokoSpaces"']);
      child = c;
      void pump(c).catch(() => undefined);
      // The stream takes a moment to start (research 10 §5).
      const up = await until(async () => (heard ? true : undefined), { everyMs: 50, capMs: startCapMs, what: "koko's events log to start", clock });
      if (!up.ok) {
        await c.stop();
        throw new Error(`koko's events log printed nothing within ${startCapMs / 1000} s: log stream did not start`);
      }
    },
    async stop() {
      await child?.stop();
    },
    mark: () => clock.now(),
    lines: () => [...buffer],
    slice: (from, to) => buffer.filter((l) => l.at >= from && l.at < to),
    async waitFor(pattern, w) {
      const seen = await until(async () => (buffer.some((l) => l.at >= w.after && pattern.test(l.message)) ? true : undefined), {
        everyMs: 100,
        capMs: w.capMs,
        what: `a log line matching ${pattern}`,
        clock,
      });
      return seen.ok;
    },
  };
}
