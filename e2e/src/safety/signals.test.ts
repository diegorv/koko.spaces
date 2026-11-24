import { describe, expect, test } from "bun:test";
import { EventEmitter } from "node:events";
import { installSignals } from "./signals";

function fakeProcess() {
  const emitter = new EventEmitter();
  const exits: number[] = [];
  const stderr: string[] = [];
  return {
    emitter,
    exits,
    stderr,
    process: {
      on: (event: "SIGINT" | "SIGTERM", fn: () => void) => void emitter.on(event, fn),
      exit: (code: number) => void exits.push(code),
      stderr: { write: (s: string) => void stderr.push(s) },
    },
  };
}

describe("signals", () => {
  test("the first SIGINT or SIGTERM runs the abort once and exits 130 or 143", async () => {
    for (const [signal, code] of [["SIGINT", 130], ["SIGTERM", 143]] as const) {
      const p = fakeProcess();
      const aborts: string[] = [];
      let finish!: () => void;
      installSignals({ process: p.process, onAbort: (s) => new Promise<void>((r) => void (aborts.push(s), (finish = r))) });
      p.emitter.emit(signal);
      expect(aborts).toEqual([signal]);
      // The exit waits for the abort sequence to finish.
      expect(p.exits).toEqual([]);
      finish();
      await Promise.resolve();
      await Promise.resolve();
      expect(p.exits).toEqual([code]);
    }
  });

  test("a second signal prints the restore command and exits", () => {
    const p = fakeProcess();
    const aborts: string[] = [];
    installSignals({ process: p.process, onAbort: (s) => new Promise<void>(() => void aborts.push(s)) });
    p.emitter.emit("SIGINT");
    p.emitter.emit("SIGTERM");
    expect(aborts).toEqual(["SIGINT"]);
    expect(p.stderr).toEqual(["koko e2e: restore not finished; run bun run e2e:restore\n"]);
    expect(p.exits).toEqual([143]);
  });
});
