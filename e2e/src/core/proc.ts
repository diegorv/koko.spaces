// The only place the harness spawns a process (static/no-spawn.test.ts). Every argv goes through
// core/guard.ts first; a refusal throws and never reaches the spawner.
import { realClock, type Clock } from "./clock";
import { Aborted } from "../safety/owner";
import { isRecovering } from "../safety/recovery-scope";
import { classify, observedOrReleased, type GuardContext } from "./guard";
import { until } from "./poll";

export type RunResult = {
  argv: string[];
  exit: number | null;
  signal: string | null;
  stdout: string;
  stderr: string;
  ms: number;
  timedOut: boolean;
  /** Present only for pipes whose complete output could not be collected. */
  incompleteOutput?: Partial<Record<"stdout" | "stderr", "deadline" | "byte-limit">>;
};

export type Child = { pid: number; lines(): AsyncIterable<string>; stop(): Promise<void> };

export interface Proc {
  /** Waits up to timeoutMs for execution, with 1,000 ms for release and 250 ms
   * for exit acknowledgement and both pipes. Each pipe retains up to 4 MiB.
   * IncompleteOutputError carries the partial result on a drain deadline or byte limit. */
  run(argv: string[], o: { timeoutMs: number; stdin?: string; cwd?: string; env?: Record<string, string> }): Promise<RunResult>;
  /** For long-lived children (`caffeinate`, `log stream`): stdout as lines, and a stop that escalates to SIGKILL. */
  start(argv: string[], o?: { cwd?: string }): Child;
  /** Every `run` and `start` that reached the spawner. */
  readonly spawned: number;
}

export type ProcLogRecord = { argv: string[]; exit: number | null; ms: number; timedOut: boolean; refused?: string };

/** What proc asks of a spawner: the narrow part of `Bun.spawn` it uses, so the self-tests can pass a fake. */
export type SpawnRequest = {
  cmd: string[];
  cwd?: string;
  /** Added to the harness's own environment. */
  env?: Record<string, string>;
  stdin?: string;
  timeout?: number;
  killSignal?: "SIGTERM";
};
export type Spawned = {
  pid: number;
  stdout: ReadableStream<Uint8Array>;
  stderr: ReadableStream<Uint8Array>;
  exited: Promise<number>;
  readonly exitCode: number | null;
  readonly signalCode: string | null;
  kill(signal: "SIGTERM" | "SIGKILL"): void;
};
export type Spawner = (req: SpawnRequest) => Spawned;

export class Refused extends Error {
  constructor(
    readonly argv: string[],
    readonly rule: string,
    readonly reason: string,
  ) {
    super(`refused by the guard (${rule}): ${reason}: ${argv.join(" ")}`);
    this.name = "Refused";
  }
}

const bunSpawner: Spawner = (req) => {
  const p = Bun.spawn({
    cmd: req.cmd,
    cwd: req.cwd,
    env: req.env === undefined ? undefined : { ...process.env, ...req.env },
    stdin: req.stdin === undefined ? "ignore" : new TextEncoder().encode(req.stdin),
    stdout: "pipe",
    stderr: "pipe",
    timeout: req.timeout,
    killSignal: req.killSignal,
  });
  return {
    pid: p.pid,
    stdout: p.stdout,
    stderr: p.stderr,
    exited: p.exited,
    get exitCode() {
      return p.exitCode;
    },
    get signalCode() {
      return p.signalCode === null ? null : String(p.signalCode);
    },
    kill: (signal) => p.kill(signal),
  };
};

// A killed `kh` gets this long after SIGTERM to release its keys and the mouse button (R3 S1-1).
const graceMs = 1_000;
const exitPollMs = 25;
// After the direct child exits (or SIGKILL is sent), reserve at most 250 ms for
// its exit acknowledgement and both pipes together. Total: timeoutMs + 1,250 ms.
const finishMs = 250;
const outputLimit = 4 * 1024 * 1024;

/** Carry bounded diagnostics without handing a truncated reply to a successful-result consumer. */
export class IncompleteOutputError extends Error {
  constructor(readonly result: RunResult) {
    const reasons = Object.entries(result.incompleteOutput ?? {}).map(([pipe, reason]) =>
      reason === "byte-limit" ? `${pipe} exceeded ${outputLimit} bytes` : `${pipe} did not close before the collection deadline`);
    super(`${result.argv[0]} returned incomplete output: ${reasons.join(", ")}`);
    this.name = "IncompleteOutputError";
  }
}

function capture(stream: ReadableStream<Uint8Array>) {
  const reader = stream.getReader();
  let prefix = new Uint8Array(0);
  let size = 0;
  let ended = false;
  let incomplete: "deadline" | "byte-limit" | undefined;
  const finished = (async () => {
    try {
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        const take = Math.min(value.byteLength, outputLimit - size);
        if (take < value.byteLength) incomplete = "byte-limit";
        if (take === 0) continue; // Keep draining so a writer can finish normally.
        if (size + take > prefix.length) {
          const grown = new Uint8Array(Math.min(outputLimit, Math.max(size + take, prefix.length * 2)));
          grown.set(prefix);
          prefix = grown;
        }
        prefix.set(value.subarray(0, take), size);
        size += take;
      }
    } finally {
      ended = true;
      reader.releaseLock();
    }
  })();
  return {
    finished,
    cancel() {
      if (ended) return;
      ended = true;
      incomplete ??= "deadline";
      // Cancellation resolves pending reads even if the source's cleanup promise stalls.
      void reader.cancel().catch(() => {});
    },
    get incomplete() { return incomplete; },
    text: () => new TextDecoder().decode(prefix.subarray(0, size)),
  };
}

async function* linesOf(stream: ReadableStream<Uint8Array>): AsyncIterable<string> {
  const decoder = new TextDecoder();
  let pending = "";
  for await (const chunk of stream) {
    pending += decoder.decode(chunk, { stream: true });
    let nl = pending.indexOf("\n");
    while (nl !== -1) {
      yield pending.slice(0, nl);
      pending = pending.slice(nl + 1);
      nl = pending.indexOf("\n");
    }
  }
  pending += decoder.decode();
  if (pending !== "") yield pending;
}

export function makeProc(o: { guardContext: () => GuardContext; spawn?: Spawner; clock?: Clock; log?: (r: ProcLogRecord) => void }): Proc {
  const spawn = o.spawn ?? bunSpawner;
  const clock = o.clock ?? realClock;
  const log = o.log ?? (() => {});
  let spawned = 0;

  function guard(argv: string[]): void {
    const ctx = o.guardContext();
    if (ctx.abortReason != null && !isRecovering() && !observedOrReleased(argv)) {
      log({ argv, exit: null, ms: 0, timedOut: false, refused: "run-aborted" });
      throw new Aborted(ctx.abortReason);
    }
    const verdict = classify(argv, ctx);
    if (verdict.allow) return;
    log({ argv, exit: null, ms: 0, timedOut: false, refused: verdict.rule });
    throw new Refused(argv, verdict.rule, verdict.reason);
  }

  /** Stops polling as soon as the operation settles, including when it rejects. */
  async function finishesWithin(work: Promise<unknown>, capMs: number, timer: Clock = clock): Promise<boolean> {
    let done = false;
    const stop = new AbortController();
    const settled = work.then(() => {
      done = true;
      stop.abort();
      return true;
    });
    const polled = until(async () => (done ? true : undefined), { everyMs: exitPollMs, capMs, what: "the subprocess operation to finish", clock: timer, signal: stop.signal }).then(
      (r) => r.ok || done,
    );
    try {
      return await Promise.race([settled, polled]);
    } finally {
      stop.abort();
    }
  }

  async function end(child: Spawned): Promise<void> {
    if (!(await finishesWithin(child.exited, graceMs))) {
      child.kill("SIGKILL");
      await child.exited;
    }
  }

  return {
    get spawned() {
      return spawned;
    },

    async run(argv, ro) {
      guard(argv);
      const start = clock.now();
      const child = spawn({ cmd: argv, cwd: ro.cwd, env: ro.env, stdin: ro.stdin, timeout: ro.timeoutMs, killSignal: "SIGTERM" });
      spawned++;
      const stdout = capture(child.stdout);
      const stderr = capture(child.stderr);
      const drained = Promise.all([stdout.finished, stderr.finished]);
      // A pipe error may arrive before we await the result. Observe it now and
      // propagate it after the child has received its release opportunity.
      void drained.catch(() => {});
      try {
        const inTime = await finishesWithin(child.exited, ro.timeoutMs);
        // Bun sends SIGTERM at the configured timeout. Give its handler the full grace.
        const exited = inTime || await finishesWithin(child.exited, graceMs);
        if (!exited) child.kill("SIGKILL");
        const deadline = performance.now() + finishMs;
        if (!exited) await finishesWithin(child.exited, finishMs, realClock);
        const ms = clock.now() - start;
        const timedOut = !inTime || ms >= ro.timeoutMs;
        // Record direct-child time before waiting for the remaining pipe bytes.
        log({ argv, exit: child.exitCode, ms, timedOut });
        const complete = await finishesWithin(drained, Math.max(0, deadline - performance.now()), realClock);
        if (!complete) {
          stdout.cancel();
          stderr.cancel();
        }
        const incompleteOutput: RunResult["incompleteOutput"] = {};
        if (stdout.incomplete) incompleteOutput.stdout = stdout.incomplete;
        if (stderr.incomplete) incompleteOutput.stderr = stderr.incomplete;
        const result: RunResult = {
          argv, exit: child.exitCode, signal: child.signalCode, ms, timedOut: timedOut || !complete,
          stdout: stdout.text(), stderr: stderr.text(),
          ...(Object.keys(incompleteOutput).length ? { incompleteOutput } : {}),
        };
        if (result.incompleteOutput) throw new IncompleteOutputError(result);
        return result;
      } finally {
        stdout.cancel();
        stderr.cancel();
      }
    },

    start(argv, so) {
      guard(argv);
      const startedAt = clock.now();
      const child = spawn({ cmd: argv, cwd: so?.cwd });
      spawned++;
      // Nobody reads a long-lived child's stderr; discarding it keeps a full pipe from blocking the child.
      void child.stderr.pipeTo(new WritableStream()).catch(() => undefined);
      void child.exited.then(() => log({ argv, exit: child.exitCode, ms: clock.now() - startedAt, timedOut: false }));
      return {
        pid: child.pid,
        lines: () => linesOf(child.stdout),
        async stop() {
          if (child.exitCode !== null || child.signalCode !== null) return;
          child.kill("SIGTERM");
          await end(child);
        },
      };
    },
  };
}
