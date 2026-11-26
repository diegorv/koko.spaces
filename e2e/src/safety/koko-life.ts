// Starting and stopping koko, input-free: an Apple Event by bundle id to quit, `open` to launch, and the
// socket CLI to see it ready (research 10 §6). koko is never killed (D1 R6).
import { existsSync } from "node:fs";
import type { Clock } from "../core/clock";
import { until } from "../core/poll";
import type { Proc } from "../core/proc";
import { lstartOf } from "./lock";
import { kokoBundleId, type Paths } from "./paths";

export class KokoQuitRefused extends Error {
  constructor(detail: string) {
    super(`koko did not quit (${detail}): give this terminal the Automation permission for koko.spaces in System Settings › Privacy & Security › Automation`);
    this.name = "KokoQuitRefused";
  }
}

export type KokoLife = {
  isRunning(): Promise<boolean>;
  pid(): Promise<{ pid: number; lstart: string } | null>;
  /** Returns at once when koko is not running; otherwise waits until its process and socket file are gone. */
  quit(): Promise<void>;
  launch(): Promise<void>;
  /** Waits until `koko ping` says ready and trusted, then runs `afterLaunch`. */
  waitReady(capMs?: number, runHooks?: boolean): Promise<void>;
  pingRaw(): Promise<string>;
  stateJson(): Promise<string>;
  /** Run after every `waitReady`; Issue 04 adds the hotkey canary. */
  readonly afterLaunch: (() => Promise<void>)[];
};

const pollMs = 200;
const quitCapMs = 10_000;
const refusedCodes = /\((-1743|-1712)\)/;

export function makeKokoLife(o: { proc: Proc; paths: Paths; clock: Clock }): KokoLife {
  const { proc, paths, clock } = o;
  const afterLaunch: (() => Promise<void>)[] = [];

  async function isRunning(): Promise<boolean> {
    const r = await proc.run(["osascript", "-e", `application id "${kokoBundleId}" is running`], { timeoutMs: 5_000 });
    const state = r.stdout.trim();
    if (r.exit !== 0 || r.timedOut || r.signal !== null || !["true", "false"].includes(state)) {
      throw new Error(`cannot tell whether koko runs: ${r.stderr.trim() || state}`);
    }
    return state === "true";
  }

  async function ping(): Promise<{ exit: number | null; stdout: string }> {
    return proc.run([paths.kokoCli, "ping"], { timeoutMs: 6_000 });
  }

  return {
    afterLaunch,
    isRunning,

    async pid() {
      const r = await proc.run(["pgrep", "-x", "KokoSpaces"], { timeoutMs: 5_000 });
      const pid = Number(r.stdout.trim().split("\n")[0]);
      if (r.exit !== 0 || !Number.isInteger(pid) || pid <= 0) return null;
      const lstart = await lstartOf(proc, pid);
      return lstart === null ? null : { pid, lstart };
    },

    async quit() {
      if (!(await isRunning())) return;
      const r = await proc.run(["osascript", "-e", `tell application id "${kokoBundleId}" to quit`], { timeoutMs: quitCapMs });
      if (r.timedOut) throw new KokoQuitRefused("the quit event timed out");
      const code = refusedCodes.exec(r.stderr);
      if (code !== null) throw new KokoQuitRefused(`Apple Event error ${code[1]}`);
      if (r.exit !== 0) throw new Error(`koko's quit event failed: ${r.stderr.trim()}`);
      const gone = await until(async () => ((await isRunning()) || existsSync(paths.kokoSocket) ? undefined : true), {
        everyMs: pollMs,
        capMs: quitCapMs,
        what: "koko to quit",
        clock,
      });
      if (!gone.ok) throw new Error(`koko did not quit within ${quitCapMs / 1000} s (process or socket ${paths.kokoSocket} still there)`);
    },

    async launch() {
      const r = await proc.run(["open", paths.kokoApp], { timeoutMs: 10_000 });
      if (r.exit !== 0) throw new Error(`open ${paths.kokoApp} failed: ${r.stderr.trim()}`);
    },

    async waitReady(capMs = 15_000, runHooks = true) {
      let last = "";
      const ready = await until(
        async () => {
          const r = await ping();
          last = r.stdout.trim();
          if (r.exit !== 0) return undefined;
          try {
            const p = JSON.parse(last) as { ready?: unknown; trust?: unknown };
            return p.ready === true && p.trust === "trusted" ? true : undefined;
          } catch {
            return undefined;
          }
        },
        { everyMs: pollMs, capMs, what: "koko ping to say ready and trusted", clock },
      );
      if (!ready.ok) throw new Error(`koko was not ready and trusted within ${capMs / 1000} s; last ping: ${last === "" ? "no answer" : last}`);
      if (runHooks) for (const hook of afterLaunch) await hook();
    },

    async pingRaw() {
      return (await ping()).stdout;
    },

    async stateJson() {
      const r = await proc.run([paths.kokoCli, "state"], { timeoutMs: 6_000 });
      if (r.exit !== 0) throw new Error(`koko state exited ${r.exit}: ${r.stderr.trim()}`);
      return r.stdout;
    },
  };
}
