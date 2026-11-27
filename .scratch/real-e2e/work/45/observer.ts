import { existsSync, readFileSync } from "node:fs";
import { basename } from "node:path";
import type { Proc, RunResult } from "../../../../e2e/src/core/proc";
import type { KhFocused, KhWindow } from "../../../../e2e/src/drivers/kh-types";
import type { Entry } from "../../../../e2e/src/drivers/registry";
import { catalog } from "../../../../e2e/src/drivers/app-catalog";
import { lstartOf } from "../../../../e2e/src/safety/lock";

const numberOrNull = (n: unknown) => typeof n === "number" && Number.isSafeInteger(n) && n > 0 ? n : null;
const sanitizeFocus = (f?: KhFocused) => ({
  frontPid: numberOrNull(f?.pid),
  frontAXWindow: numberOrNull(f?.window),
  systemAXPid: numberOrNull(f?.element?.pid),
  systemAXWindow: numberOrNull(f?.element?.window),
  appElementWindow: numberOrNull(f?.appElement?.window),
});
const readJson = <T>(result: RunResult): T | undefined => {
  try { return JSON.parse(result.stdout) as T; } catch { return undefined; }
};
const filteredWindows = (wins: KhWindow[], titled: boolean) => wins
  .filter(w => w.bundle === "com.microsoft.VSCode" && w.layer === 0)
  .map(w => ({ id: w.id, pid: w.pid, onscreen: w.onscreen, alpha: w.alpha,
    ...(titled ? { titleReadable: w.title != null, suiteFolderTitle: w.title?.includes("vscode-koko-e2e-dev") ?? false } : {}) }));

export function observeFocus(real: Proc, khBin: string, currentRun: () => { runId: string; restorePath: string } | undefined, emit: (event: string, data: unknown) => void): Proc {
  let lastWindows = "";
  let openCount = 0;
  const read = (argv: string[]) => real.run(argv, { timeoutMs: 3000 });
  const observer: Proc = {
    get spawned() { return real.spawned; },
    start: (...args) => real.start(...args),
    async run(argv, options) {
      const context = currentRun();
      const active = context !== undefined;
      const kh = argv[0] === khBin;
      const focusing = kh && argv[1] === "windows" && argv[2] === "focus";
      const id = Number(argv[3]);
      const isCode = ["code", "open"].includes(basename(argv[0]!)) && argv.some(a => a.includes("vscode-koko-e2e-dev"));
      if (active && isCode) {
        openCount++;
        emit("suite-folder-open", { openCount, launcher: basename(argv[0]!), folder: basename(argv.at(-1)!) });
        lastWindows = "";
      }
      let tracked: Extract<Entry, {kind:"window"}> | undefined;
      if (context && focusing) {
        const refuse = () => { throw new Error("Diagnostic refused an unverified focus identity"); };
        if (!existsSync(context.restorePath)) return refuse();
        const doc = JSON.parse(readFileSync(context.restorePath, "utf8")) as { runId: string; entries: Entry[] };
        if (doc.runId !== context.runId || !Array.isArray(doc.entries)) return refuse();
        const listed = await read([khBin, "windows", "list"]);
        if (listed.exit !== 0 || listed.signal || listed.timedOut) return refuse();
        const windows = readJson<{ windows: KhWindow[] }>(listed);
        const current = windows?.windows.filter(w => w.id === id);
        if (current?.length !== 1 || !current[0]?.bundle) return refuse();
        const target = current[0];
        const registered = doc.entries.filter((e): e is Extract<Entry, {kind:"window"}> =>
          e.kind === "window" && e.cg === id);
        const window = registered[0];
        if (registered.length !== 1 || !window || window.cameWithLaunch ||
            (window.app !== "vscode" && window.app !== "koko-e2e-window")) return refuse();
        if (target.pid !== window.pid || target.bundle !== catalog[window.app].bundleId) return refuse();
        if (!doc.entries.some(e => e.kind === "pid" && e.app === window.app && e.pid === window.pid && e.lstart === window.lstart)) return refuse();
        const liveStart = (await lstartOf(real, window.pid))?.replace(/\s+/g, " ") ?? null;
        const verified = liveStart !== null && liveStart === window.lstart;
        emit("target-before-focus", { openCount, id, app: window.app, pid: window.pid, recordedStart: window.lstart, liveStart, verified });
        if (!verified) return refuse();
        if (window.app === "vscode") tracked = window;
      }
      const result = await real.run(argv, options);
      if (active && kh && argv[1] === "windows" && argv[2] === "list") {
        const json = readJson<{windows: KhWindow[]}>(result);
        if (json?.windows) {
          const projected = JSON.stringify(filteredWindows(json.windows, argv.includes("--titles")));
          if (lastWindows !== projected) {
            emit("vscode-windows", { openCount, windows: JSON.parse(projected) });
            lastWindows = projected;
          }
        }
      }
      if (active && focusing && tracked) {
        const reply = readJson<{ focused?: KhFocused; detail?: {
          focused?: KhFocused; capMs?: number; targetPID?: number; currentTargetPID?: number;
          frontPID?: number; axWindow?: number; cgWindow?: number;
        } }>(result);
        const detail = reply?.detail;
        const nested = sanitizeFocus(reply?.focused ?? detail?.focused);
        const flat = detail !== undefined && "targetPID" in detail;
        emit("focus-return", {
          id, pid: tracked.pid, exit: result.exit, timedOut: result.timedOut, signal: result.signal, ms: result.ms,
          capMs: numberOrNull(detail?.capMs), ...nested, targetPID: numberOrNull(detail?.targetPID),
          currentTargetPID: numberOrNull(detail?.currentTargetPID), frontAppFirstOnscreenCG: numberOrNull(detail?.cgWindow),
          frontPid: flat ? numberOrNull(detail.frontPID) : nested.frontPid,
          frontAXWindow: flat ? numberOrNull(detail.axWindow) : nested.frontAXWindow,
        });
        try {
          const now = await lstartOf(real, tracked.pid);
          const focused = readJson<KhFocused>(await read([argv[0]!, "windows", "focused", "--pid", String(tracked.pid)]));
          const all = readJson<{windows:KhWindow[]}>(await read([argv[0]!, "windows", "list"]));
          const front = all?.windows.find(w=>w.pid===focused?.pid && w.layer===0 && w.alpha>0 && w.onscreen);
          emit("focus-followup", { id, pid:tracked.pid, liveStart:now, ...sanitizeFocus(focused), frontAppFirstOnscreenCG: front?.id ?? null, windows: all ? filteredWindows(all.windows,false) : null });
        } catch { emit("focus-followup-unavailable", {id, pid: tracked.pid}); }
      }
      return result;
    },
  };
  return observer;
}
