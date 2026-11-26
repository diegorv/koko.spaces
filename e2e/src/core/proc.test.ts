import { describe, expect, test } from "bun:test";
import { makeKokoLife } from "../safety/koko-life";
import { pathsOf } from "../safety/paths";
import { desktopCall } from "../probe/kit";
import { createKh } from "../drivers/kh";
import { createDesktop } from "../drivers/desktop";
import { FakeClock } from "./clock";
import { makeProc, IncompleteOutputError, Refused, type ProcLogRecord, type SpawnRequest, type Spawned, type Spawner } from "./proc";

type Signal = "SIGTERM" | "SIGKILL";

/** A child that writes `stdout`, keeps its pipes open until it exits, and exits by itself or on one of `exitOn`. */
function fakeChild(o: { stdout?: string[]; stderr?: string; exit?: number; exitOn?: Signal[]; clock: FakeClock }) {
  const kills: { signal: Signal; at: number }[] = [];
  let out!: ReadableStreamDefaultController<Uint8Array>;
  let err!: ReadableStreamDefaultController<Uint8Array>;
  let resolveExit!: (code: number) => void;
  const enc = new TextEncoder();
  const child = {
    pid: 4242,
    exitCode: null as number | null,
    signalCode: null as string | null,
    stdout: new ReadableStream<Uint8Array>({ start: (c) => void (out = c) }),
    stderr: new ReadableStream<Uint8Array>({ start: (c) => void (err = c) }),
    exited: new Promise<number>((r) => (resolveExit = r)),
    kill(signal: Signal) {
      kills.push({ signal, at: o.clock.now() });
      if (o.exitOn?.includes(signal)) finish(null, signal);
    },
  } satisfies Spawned;
  function finish(code: number | null, signal: string | null) {
    child.exitCode = code;
    child.signalCode = signal;
    // A reader that stopped early has already cancelled its stream.
    for (const c of [out, err]) {
      try {
        c.close();
      } catch {}
    }
    resolveExit(code ?? 128);
  }
  for (const line of o.stdout ?? []) out.enqueue(enc.encode(line));
  if (o.stderr) err.enqueue(enc.encode(o.stderr));
  if (o.exit !== undefined) finish(o.exit, null);
  return { child, kills };
}

function harness(make: (req: SpawnRequest) => Spawned, backupHeld = true) {
  const clock = new FakeClock(10_000);
  const requests: SpawnRequest[] = [];
  const records: ProcLogRecord[] = [];
  const spawn: Spawner = (req) => {
    requests.push(req);
    return make(req);
  };
  const proc = makeProc({ guardContext: () => ({ backupHeld }), spawn, clock, log: (r) => records.push(r) });
  return { clock, requests, records, proc };
}

describe("proc", () => {
  test("a refused argv never reaches the spawner and throws Refused naming the rule", async () => {
    const h = harness(() => {
      throw new Error("spawned");
    });
    const error = await h.proc.run(["pkill", "Herdr"], { timeoutMs: 1_000 }).catch((e: unknown) => e);
    expect(error).toBeInstanceOf(Refused);
    expect((error as Refused).rule).toBe("kill-by-name");
    expect((error as Refused).argv).toEqual(["pkill", "Herdr"]);
    expect(() => h.proc.start(["killall", "x"])).toThrow(Refused);
    expect(h.requests).toEqual([]);
    expect(h.proc.spawned).toBe(0);
    expect(h.records).toEqual([
      { argv: ["pkill", "Herdr"], exit: null, ms: 0, timedOut: false, refused: "kill-by-name" },
      { argv: ["killall", "x"], exit: null, ms: 0, timedOut: false, refused: "kill-by-name" },
    ]);
  });

  test("run returns exit, stdout, stderr and ms from the spawner", async () => {
    let clock!: FakeClock;
    const h = harness(() => fakeChild({ stdout: ["abc", "1234\n"], stderr: "warn\n", exit: 3, clock }).child);
    clock = h.clock;
    const r = await h.proc.run(["git", "status"], { timeoutMs: 5_000, stdin: "in", cwd: "/tmp", env: { A: "1" } });
    expect(r).toEqual({ argv: ["git", "status"], exit: 3, signal: null, stdout: "abc1234\n", stderr: "warn\n", ms: 0, timedOut: false });
    expect(h.requests).toEqual([{ cmd: ["git", "status"], cwd: "/tmp", env: { A: "1" }, stdin: "in", timeout: 5_000, killSignal: "SIGTERM" }]);
    expect(h.records).toEqual([{ argv: ["git", "status"], exit: 3, ms: 0, timedOut: false }]);
  });

  test("run logs its record when the child exits, before the pipes finish draining", async () => {
    const clock = new FakeClock(10_000);
    const starts: number[] = [];
    const proc = makeProc({
      guardContext: () => ({ backupHeld: true }),
      clock,
      log: (r) => void starts.push(clock.now() - r.ms),
      spawn: () => {
        const { child } = fakeChild({ clock });
        // The child exits at once, but its stdout takes 30 ms more to drain.
        let out!: ReadableStreamDefaultController<Uint8Array>;
        const stdout = new ReadableStream<Uint8Array>({ start: (c) => void (out = c) });
        // Many microtask turns after the exit, well past proc's own reading of `ms` (no timers: static/no-sleep).
        void (async () => {
          for (let i = 0; i < 50; i++) await null;
          clock.advance(30);
          out.enqueue(new TextEncoder().encode("big\n"));
          out.close();
        })();
        child.exitCode = 0;
        return { ...child, stdout, stderr: new ReadableStream<Uint8Array>({ start: (c) => c.close() }), exited: Promise.resolve(0) };
      },
    });
    const r = await proc.run(["git", "log"], { timeoutMs: 5_000 });
    expect(r.stdout).toBe("big\n");
    expect(starts).toEqual([10_000]);
  });

  test("a run past its timeout is sent SIGTERM, then SIGKILL after one second, and reports timedOut", async () => {
    let clock!: FakeClock;
    let kills: { signal: Signal; at: number }[] = [];
    const h = harness(() => {
      const f = fakeChild({ exitOn: ["SIGKILL"], clock });
      kills = f.kills;
      return f.child;
    });
    clock = h.clock;
    const r = await h.proc.run(["/w/koko/e2e/.build/kh", "keys", "post"], { timeoutMs: 5_000 });
    // Bun's own timeout sends the SIGTERM (killSignal); proc follows with SIGKILL one second later.
    expect(h.requests[0]).toMatchObject({ timeout: 5_000, killSignal: "SIGTERM" });
    expect(kills).toEqual([{ signal: "SIGKILL", at: 16_000 }]);
    expect(r).toMatchObject({ exit: null, signal: "SIGKILL", timedOut: true, ms: 6_000 });
    expect(h.records).toEqual([{ argv: ["/w/koko/e2e/.build/kh", "keys", "post"], exit: null, ms: 6_000, timedOut: true }]);
  });

  test("a run that exits on the timeout's SIGTERM reports timedOut and is not sent SIGKILL", async () => {
    let f!: ReturnType<typeof fakeChild>;
    let fired = false;
    // Stands in for Bun's timer: the first time anyone reads the clock past the timeout, the child gets SIGTERM.
    class TimerClock extends FakeClock {
      override now(): number {
        const t = super.now();
        if (t >= 12_000 && !fired) {
          fired = true;
          f.child.kill("SIGTERM");
        }
        return t;
      }
    }
    const clock = new TimerClock(10_000);
    const proc = makeProc({
      guardContext: () => ({ backupHeld: true }),
      clock,
      spawn: () => {
        f = fakeChild({ exitOn: ["SIGTERM"], clock });
        return f.child;
      },
    });
    const r = await proc.run(["/w/koko/e2e/.build/kh", "keys", "post"], { timeoutMs: 2_000 });
    expect(f.kills.map((k) => k.signal)).toEqual(["SIGTERM"]);
    expect(r).toMatchObject({ signal: "SIGTERM", timedOut: true });
  });

  test("start streams stdout lines and stop ends the child", async () => {
    let clock!: FakeClock;
    let f!: ReturnType<typeof fakeChild>;
    const h = harness(() => {
      f = fakeChild({ stdout: ["one\ntw", "o\nthree\n"], exitOn: ["SIGTERM"], clock });
      return f.child;
    });
    clock = h.clock;
    const child = h.proc.start(["log", "stream", "--level", "info"], { cwd: "/tmp" });
    expect(child.pid).toBe(4242);
    expect(h.requests).toEqual([{ cmd: ["log", "stream", "--level", "info"], cwd: "/tmp" }]);
    const lines: string[] = [];
    for await (const line of child.lines()) {
      lines.push(line);
      if (lines.length === 3) break;
    }
    expect(lines).toEqual(["one", "two", "three"]);
    await child.stop();
    expect(f.kills.map((k) => k.signal)).toEqual(["SIGTERM"]);
    expect(h.records).toEqual([{ argv: ["log", "stream", "--level", "info"], exit: null, ms: 0, timedOut: false }]);
  });

  test("stop sends SIGKILL when the child outlives SIGTERM by a second", async () => {
    let clock!: FakeClock;
    let f!: ReturnType<typeof fakeChild>;
    const h = harness(() => {
      f = fakeChild({ exitOn: ["SIGKILL"], clock });
      return f.child;
    });
    clock = h.clock;
    await h.proc.start(["caffeinate", "-d"]).stop();
    expect(f.kills).toEqual([
      { signal: "SIGTERM", at: 10_000 },
      { signal: "SIGKILL", at: 11_000 },
    ]);
  });

  test("start reads the child's stderr at once, so a chatty child never blocks on a full pipe", async () => {
    let clock!: FakeClock;
    let f!: ReturnType<typeof fakeChild>;
    const h = harness(() => {
      f = fakeChild({ stderr: "x".repeat(200_000), exitOn: ["SIGTERM"], clock });
      return f.child;
    });
    clock = h.clock;
    const child = h.proc.start(["log", "stream"]);
    expect(f.child.stderr.locked).toBe(true);
    await child.stop();
  });

  test("the spawn counter counts every run and start that reached the spawner", async () => {
    let clock!: FakeClock;
    const h = harness(() => fakeChild({ exit: 0, clock }).child, false);
    clock = h.clock;
    await h.proc.run(["git", "status"], { timeoutMs: 1_000 });
    await h.proc.run(["koko", "switch", "2"], { timeoutMs: 1_000 }).catch(() => undefined);
    h.proc.start(["log", "stream"]);
    expect(h.proc.spawned).toBe(2);
  });

  test("proc runs /bin/echo for real and returns its output", async () => {
    const proc = makeProc({ guardContext: () => ({ backupHeld: false }) });
    const r = await proc.run(["/bin/echo", "hello", "koko"], { timeoutMs: 5_000 });
    expect(r).toMatchObject({ exit: 0, signal: null, stdout: "hello koko\n", stderr: "", timedOut: false });
    expect(proc.spawned).toBe(1);
  });
});

describe("bounded output", () => {
  const cap = 4 * 1024 * 1024;
  for (const pipe of ["stdout", "stderr"] as const) {
    test(`${pipe} exceeding 4 MiB fails with its bounded prefix and the child's actual status`, async () => {
      const clock = new FakeClock();
      const bytes = "x".repeat(cap + 1);
      const h = harness(() => fakeChild({ clock, stdout: [pipe === "stdout" ? bytes : "ok"], stderr: pipe === "stderr" ? bytes : "", exit: 0 }).child);
      const error = await h.proc.run(["git", "status"], { timeoutMs: 1000 }).catch((e: unknown) => e);
      expect(error instanceof IncompleteOutputError).toBe(true);
      if (!(error instanceof IncompleteOutputError)) throw new Error("expected capped output");
      const { result } = error;
      expect(result).toMatchObject({ incompleteOutput: { [pipe]: "byte-limit" }, exit: 0, signal: null, timedOut: false });
      expect(result[pipe].length).toBe(cap);
      expect(result[pipe].startsWith("xx")).toBe(true);
      expect(result[pipe].endsWith("xx")).toBe(true);
    });
  }
  test("a parseable truncated JSON prefix cannot satisfy a driver call", async () => {
    const bytes = '{"ok":true,"data":"stale"}'.padEnd(cap, " ") + "!";
    const h = harness(() => fakeChild({ clock: new FakeClock(), stdout: [bytes], exit: 0 }).child);
    const desktop = createDesktop({ proc: h.proc, runsDir: "", runId: "test" });
    await expect(desktop.find({ role: "window" })).rejects.toBeInstanceOf(IncompleteOutputError);
  });

  test("an exact-limit UTF-8 stream split inside a character is complete", async () => {
    const bytes = new TextEncoder().encode("x".repeat(cap - 3) + "☃");
    const h = harness(() => ({
      ...fakeChild({ clock: new FakeClock(), exit: 0 }).child,
      stdout: new ReadableStream({ start(c) { c.enqueue(bytes.subarray(0, -1)); c.enqueue(bytes.subarray(-1)); c.close(); } }),
    }));
    const r = await h.proc.run(["git", "status"], { timeoutMs: 1000 });
    expect(r.stdout.length).toBe(cap - 2);
    expect(r.stdout.endsWith("☃")).toBe(true);
    expect(r.incompleteOutput).toBeUndefined();
  });

  test("both readers unlock when their source acknowledgements and post-kill exit never settle", async () => {
    const clock = new FakeClock();
    const signals: string[] = [];
    const canceled: string[] = [];
    const openPipe = (pipe: string) => new ReadableStream<Uint8Array>({
      start(c) { c.enqueue(new TextEncoder().encode(pipe)); },
      cancel() { canceled.push(pipe); return new Promise<void>(() => {}); },
    });
    const stdout = openPipe("stdout");
    const stderr = openPipe("stderr");
    const proc = makeProc({
      clock, guardContext: () => ({ backupHeld: false }),
      spawn: () => ({ pid: 42, stdout, stderr, exitCode: null, signalCode: null,
        exited: new Promise<number>(() => {}), kill: (signal) => { signals.push(signal); } }),
    });
    const start = performance.now();
    const error = await proc.run(["git", "status"], { timeoutMs: 100 }).catch((e: unknown) => e);
    if (!(error instanceof IncompleteOutputError)) throw new Error("expected a drain deadline");
    const r = error.result;
    expect(performance.now() - start).toBeLessThan(1000);
    expect(signals).toEqual(["SIGKILL"]);
    expect(canceled.sort()).toEqual(["stderr", "stdout"]);
    expect([stdout.locked, stderr.locked]).toEqual([false, false]);
    expect(r).toMatchObject({ stdout: "stdout", stderr: "stderr", exit: null, signal: null, timedOut: true,
      incompleteOutput: { stdout: "deadline", stderr: "deadline" } });
  });
});

describe("a pipe deadline cannot verify a partial reply", () => {
  function prefix(text: string) {
    return {
      ...fakeChild({ clock: new FakeClock(), exit: 0 }).child,
      stdout: new ReadableStream<Uint8Array>({ start(c) { c.enqueue(new TextEncoder().encode(text)); } }),
    };
  }

  test("Koko readiness and the desktop probe both reject a complete-looking JSON prefix", async () => {
    const h = harness((req) => prefix(req.cmd[1] === "ping" ? '{"ready":true,"trust":"trusted"}' : '{"ok":true,"data":"partial"}'));
    const life = makeKokoLife({ paths: pathsOf("/fixture"), clock: h.clock, proc: h.proc });
    for (const operation of [() => life.waitReady(1, false), () => desktopCall({ proc: h.proc }, ["status"])]) {
      await expect(operation()).rejects.toMatchObject({
        result: { exit: 0, signal: null, timedOut: true, incompleteOutput: { stdout: "deadline" } },
      });
    }
  });

  test("an input call with an incomplete receipt still releases input", async () => {
    const h = harness((req) => req.cmd[1] === "release-all"
      ? fakeChild({ clock: new FakeClock(), exit: 0, stdout: ['{"released":["ctrl","alt","cmd","shift","mouse"]}'] }).child
      : prefix('{"ok":true}'));
    const kh = createKh({ proc: h.proc, clock: h.clock, arming: null });
    await expect(kh.clickDesktop({ x: 10, y: 10 })).rejects.toMatchObject({ result: { incompleteOutput: { stdout: "deadline" } } });
    expect(h.requests.map((r) => r.cmd[1])).toEqual(["mouse", "release-all"]);
  });
});
