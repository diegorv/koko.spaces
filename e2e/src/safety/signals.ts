// SIGINT and SIGTERM run the abort sequence once (D1 §4). SIGKILL or a crash leaves `pending/`, which
// blocks the next preflight until `bun run e2e:restore` runs.

export type SignalName = "SIGINT" | "SIGTERM";
export type SignalProcess = {
  on(event: SignalName, listener: () => void): unknown;
  exit(code: number): unknown;
  stderr: { write(text: string): unknown };
};

export const signalExitCodes: Record<SignalName, number> = { SIGINT: 130, SIGTERM: 143 };

export function installSignals(o: { process: SignalProcess; onAbort: (signal: SignalName) => Promise<void> }): void {
  let first: SignalName | null = null;
  const handle = (signal: SignalName) => {
    if (first !== null) {
      o.process.stderr.write("koko e2e: restore not finished; run bun run e2e:restore\n");
      o.process.exit(signalExitCodes[signal]);
      return;
    }
    first = signal;
    void o.onAbort(signal).finally(() => o.process.exit(signalExitCodes[signal]));
  };
  o.process.on("SIGINT", () => handle("SIGINT"));
  o.process.on("SIGTERM", () => handle("SIGTERM"));
}
