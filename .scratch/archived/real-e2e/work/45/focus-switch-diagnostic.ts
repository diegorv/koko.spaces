// Run from the main checkout. --list loads the plan without calling any external service.
import { appendFileSync, statSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import type { MainDeps } from "../../../../e2e/src/run";
import type { KhFocused } from "../../../../e2e/src/drivers/kh-types";
import type { OwnedWindow } from "../../../../e2e/src/drivers/registry";
import type { Scenario } from "../../../../e2e/src/dsl/scenario";

const args = process.argv.slice(2);
if (args.length !== 1 || !["--list", "--live"].includes(args[0]!)) throw new Error("Use --list or --live");
const repo = process.cwd();
const e2e = join(repo, "e2e");
const stages = ["Focus the suite's VS Code project", "Focus a suite canary in another application", "Focus the same VS Code window from the confirmed canary"];
if (args[0] === "--list") {
  console.log(stages.join("\n"));
  process.exit(0);
}
if (process.env.E2E_LIVE !== "1" || !statSync(join(repo, ".git")).isDirectory()) {
  throw new Error("The diagnostic requires E2E_LIVE=1 in the main checkout");
}

const { observeFocus } = await import(join(repo, ".scratch/real-e2e/work/45/observer.ts")) as typeof import("./observer");
const { liveRun, loadScenarios } = await import(join(e2e, "src/run.ts")) as typeof import("../../../../e2e/src/run");
const { makeProc } = await import(join(e2e, "src/core/proc.ts")) as typeof import("../../../../e2e/src/core/proc");
const { runScenarios } = await import(join(e2e, "src/dsl/runner.ts")) as typeof import("../../../../e2e/src/dsl/runner");
const entries = await loadScenarios(e2e);
const dayOne = entries.find(entry => entry.scenario.id === "day-01")!.scenario;
let journal: {runId: string; restorePath: string} | undefined;
let receiptFile: string | undefined;

function emit(event: string, data: unknown): void {
  if (receiptFile) appendFileSync(receiptFile, JSON.stringify({ at: new Date().toISOString(), event, data }) + "\n");
}
const proc: NonNullable<MainDeps["proc"]> = (log, guardContext) =>
  observeFocus(makeProc({ log, guardContext }), join(e2e, ".build", "kh"), () => journal, emit);

function requireFront(receipt: KhFocused, window: OwnedWindow, phase: string): void {
  emit(phase, {
    requestedPid: window.pid, requestedWindow: window.cg,
    frontPid: receipt.pid, frontAXWindow: receipt.window,
    systemAXPid: receipt.element?.pid ?? null, systemAXWindow: receipt.element?.window ?? null,
  });
  if (receipt.pid !== window.pid || receipt.window !== window.cg) {
    throw new Error(phase + " lacked an exact front PID and AX window match");
  }
}

const exit = await liveRun({
  // The production catalogue entry selects the two-display preflight and backup.
  selected: [dayOne], filters: ["Issue 45 cross-application focus control"],
  deps: { repoRoot: repo, proc },
  async body(c) {
    receiptFile = join(c.runDir, "logs", "issue45-cross-app.ndjson");
    writeFileSync(receiptFile, "", { flag: "wx", mode: 0o600 });
    journal = { runId: c.runId, restorePath: c.paths.restoreFile };
    const { apps, kh } = c.drivers;
    let editor: OwnedWindow | undefined;
    let canary: OwnedWindow | undefined;
    const scenario: Scenario = {
      id: "issue45-cross-app", title: "Cross-application native focus control",
      story: "Switch between two registered suite windows and compare native focus receipts.",
      catches: "A focus check reports a different front application or window after the suite requests VS Code.",
      tags: [], needs: { backup: true }, start: { kind: "nothing", holds: async () => ({
        status: "PASS", expected: "the fresh diagnostic session", actual: "session started", seenBy: "harness",
      }), build: async () => {} }, mayMove: [], context: () => ({}), never: [], leaves: "Restore the captured owner desk.",
      steps: [
        {
          driver: "app", text: stages[0]!, why: "Establish the original focus control and a verified project window.", checks: [],
          async run() {
            editor = await apps.newWindow("vscode", "koko-e2e-dev");
            requireFront(await kh.focus(editor.cg), editor, "editor-control-return");
          },
        },
        {
          driver: "app", text: stages[1]!, why: "Place focus in a different registered process before the intervention.", checks: [],
          async run() {
            canary = await apps.newWindow("koko-e2e-window", "koko-e2e-issue45-canary");
            if (!editor || canary.pid === editor.pid) throw new Error("The independent-process control needs two distinct processes");
            requireFront(await kh.focus(canary.cg), canary, "canary-focus-return");
          },
        },
        {
          driver: "ax", text: stages[2]!, why: "The requested editor focus must now cross an application boundary.", checks: [],
          async run() {
            if (!editor || !canary) throw new Error("Both registered diagnostic windows are required");
            requireFront(await kh.focused(), canary, "canary-before-editor");
            emit("cross-app-attempt", { fromPid: canary.pid, fromWindow: canary.cg, toPid: editor.pid, toWindow: editor.cg });
            requireFront(await kh.focus(editor.cg), editor, "editor-cross-app-return");
          },
        },
      ],
    };
    const start = c.events.mark();
    const stop = setTimeout(() => c.owner.abort("cross-application focus control reached its two-minute body limit"), 120_000);
    try {
      const results = await runScenarios([scenario], {
        clock: c.clock, ports: c.hooks.ports, spawns: () => c.proc.spawned, runDir: c.runDir, events: c.events,
        shouldStop: () => c.hooks.shouldStop() ?? c.koko.aborted(), abortReason: () => c.owner.aborting,
        afterEachStep: c.hooks.afterEachStep, onStepStart: (id, n) => c.owner.setPlace(id + " step " + n),
      });
      const eventsPath = join("logs", "issue45-cross-app.events.ndjson");
      writeFileSync(join(c.runDir, eventsPath), c.events.slice(start, c.events.mark() + 1).map(line => line.raw + "\n").join(""));
      if (results[0]) results[0].events = eventsPath;
      return results;
    } finally {
      clearTimeout(stop);
      journal = undefined;
      receiptFile = undefined;
      c.owner.setPlace(null);
    }
  },
});
process.exit(exit);
