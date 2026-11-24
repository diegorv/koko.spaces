// P11: what the throwaway Chrome profile shows in its first 10 s, whether a second `open` with the same
// profile hands its window to the running Chrome, and whether AppleScript sees the throwaway windows.
import type { OwnedApp } from "../../drivers/registry";
import { errorText, noAnswer, suiteLaunchable, waitMs, type Probe } from "../kit";
import { msToState, recordLaunch } from "./p10-where-apps-reopen";

const watchMs = 10_000;

export const p11: Probe = {
  id: "P11",
  question: "The throwaway Chrome profile's first-run sheets",
  records:
    "Every window and sheet in the first 10 s of the throwaway Chrome. Whether `--no-first-run` and `--no-default-browser-check` suppressed them. Whether a second `open` with the same `--user-data-dir` handed a window to the running instance. Whether AppleScript `count windows` sees the throwaway windows",
  consumers: ["05", "08"],
  touches: ["suite-windows"],
  async run(ctx) {
    if (suiteLaunchable(ctx, ["chrome"]).length === 0) return noAnswer("no answer: Google Chrome was running at the start");
    const started = ctx.clock.now();
    const first = await ctx.apps.newWindow("chrome", "probe-c1");
    const chrome: OwnedApp | undefined = ctx.apps.owned().find((a) => a.pid === first.pid);
    const facts: Record<string, unknown> = {};
    try {
      recordLaunch(ctx, "chrome", await msToState(ctx, first.pid, started).catch(() => null));
      const titles = new Set<string>();
      let sheets = 0;
      let dialogs = 0;
      const until = ctx.clock.now() + watchMs;
      while (ctx.clock.now() < until) {
        for (const w of await ctx.kh.windows({ pid: first.pid, titles: true })) if (w.layer === 0) titles.add(w.title ?? "(no title)");
        const u = await ctx.kh.appUnsaved(first.pid);
        sheets = Math.max(sheets, u.windows.filter((w) => w.sheet).length);
        dialogs = Math.max(dialogs, u.windows.filter((w) => w.dialog).length);
        await waitMs(ctx, 500);
      }
      const extra = [...titles].filter((t) => !t.includes("koko-e2e-probe-c1"));
      facts.windowsSeen = [...titles];
      facts.maxSheets = sheets;
      facts.maxDialogs = dialogs;
      const second = await ctx.apps.newWindow("chrome", "probe-c2").catch((e: unknown) => errorText(e));
      const handOff = typeof second === "object" ? second.pid === first.pid : null;
      facts.secondOpen = typeof second === "object" ? { pid: second.pid, handedToRunning: handOff } : `no answer: ${second}`;
      const appleScript = await ctx.apps.chromeTitles().catch((e: unknown) => `no answer: ${errorText(e)}`);
      const cg = (await ctx.kh.windows({ pid: first.pid })).filter((w) => w.layer === 0).length;
      facts.appleScript = Array.isArray(appleScript) ? { windows: appleScript.length, cgWindows: cg, seesThem: appleScript.length === cg } : appleScript;
      const firstRunSheets = [...extra, ...(sheets > 0 ? [`${sheets} sheet(s)`] : []), ...(dialogs > 0 ? [`${dialogs} dialog(s)`] : [])];
      return {
        answered: true,
        summary: `${firstRunSheets.length === 0 ? "no first-run window or sheet" : `first run showed ${firstRunSheets.join(", ")}`}; a second open ${handOff === null ? "could not be read" : handOff ? "handed its window to the running Chrome" : "started another process"}`,
        facts,
        catalog: { chrome: { firstRunSheets, ...(handOff === null ? {} : { handOff }) } },
      };
    } finally {
      if (chrome !== undefined) await ctx.apps.quitOwned(chrome).catch(() => undefined);
    }
  },
};
