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
};

export type Child = { pid: number; lines(): AsyncIterable<string>; stop(): Promise<void> };

export interface Proc {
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

  /** True when the child exits within `capMs`; returns as soon as it does. */
  async function exitsWithin(child: Spawned, capMs: number): Promise<boolean> {
    let done = false;
    const stop = new AbortController();
    const exited = child.exited.then(() => {
      done = true;
      stop.abort();
      return true;
    });
    const polled = until(async () => (done ? true : undefined), { everyMs: exitPollMs, capMs, what: "the child to exit", clock, signal: stop.signal }).then(
      (r) => r.ok || done,
    );
    return Promise.race([exited, polled]);
  }

  async function end(child: Spawned): Promise<void> {
    if (!(await exitsWithin(child, graceMs))) {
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
      const stdout = new Response(child.stdout).text();
      const stderr = new Response(child.stderr).text();
      // Bun's own timer sends the SIGTERM at `timeoutMs`; proc only follows up with SIGKILL.
      const inTime = await exitsWithin(child, ro.timeoutMs);
      if (!inTime) await end(child);
      const ms = clock.now() - start;
      const timedOut = !inTime || ms >= ro.timeoutMs;
      // Logged before the pipes drain, so the log's `now - ms` is the call's start (run.ts).
      log({ argv, exit: child.exitCode, ms, timedOut });
      const result: RunResult = {
        argv,
        exit: child.exitCode,
        signal: child.signalCode,
        stdout: await stdout,
        stderr: await stderr,
        ms,
        timedOut,
      };
      return result;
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
