// P11: whether the suite's new-window call (drivers/app-catalog.ts `chromeWindow`: AppleScript `make new
// window` while Chrome runs, `open --args --new-window` while it does not) gives one new window in the owner's
// Chrome within 10 s, its window id and display, and whether AppleScript sees it (owner decision 12).
import { catalog } from "../../drivers/app-catalog";
import { AppStepFailed } from "../../drivers/apps";
import type { OwnedWindow } from "../../drivers/registry";
import { quitProbeApp, closeProbeWindow, displayAt, errorText, noAnswer, rectText, type Probe } from "../kit";
import { msToState, recordLaunch } from "./p10-where-apps-reopen";

const withinMs = 10_000;
const name = "probe-c1";

export const p11: Probe = {
  id: "P11",
  question: "A new window in the owner's Chrome",
  records:
    "Whether the suite's new-window call gives one new window in the owner's Chrome within 10 s (AppleScript `make new window` while Chrome runs, `open --args --new-window` while it does not), its window id and display, and whether AppleScript `count windows` sees it",
  consumers: ["05", "08"],
  touches: ["suite-windows"],
  async run(ctx) {
    const chromeWasRunning = (await ctx.kh.appList()).some((a) => a.bundle === catalog.chrome.bundleId);
    const started = ctx.clock.now();
    let w: OwnedWindow;
    try {
      w = await ctx.apps.newWindow("chrome", name);
    } catch (e) {
      // Zero or two candidate windows is the answer; a refusal or a missing grant is not.
      if (!(e instanceof AppStepFailed)) return noAnswer(`no answer: ${errorText(e)}`, { chromeWasRunning });
      return { answered: true, summary: `the new-window call gave no single new window: ${errorText(e)}`, facts: { chromeWasRunning, newWindow: errorText(e) }, catalog: { chrome: { newWindowWithin10s: false } } };
    }
    // The whole call: the window's first sight plus newWindow's settle reads (two, 200 ms apart for Chrome).
    const ms = ctx.clock.now() - started;
    // With no Chrome running, the call started one: the suite's to quit, as P12 times it.
    const launched = ctx.apps.owned().find((a) => a.pid === w.pid);
    try {
      if (launched !== undefined) recordLaunch(ctx, "chrome", await msToState(ctx, w.pid, started).catch(() => null));
      const frame = (await ctx.kh.windows({ pid: w.pid })).find((x) => x.id === w.cg)?.frame;
      const display = frame === undefined ? null : (displayAt(await ctx.kh.displays(), frame)?.name ?? "no display");
      const titles = await ctx.apps.chromeTitles().catch((e: unknown) => `no answer: ${errorText(e)}`);
      const sees = Array.isArray(titles) ? titles.some((t) => t.includes(catalog.chrome.title(name))) : null;
      const within = ms <= withinMs;
      return {
        answered: true,
        summary: `the call gave one new window ${within ? "within" : "after"} 10 s (${ms} ms, its settle reads included), window ${w.cg} on ${display ?? "an unknown display"}; AppleScript ${sees === null ? "could not be read" : sees ? "sees it" : "does not see it"}`,
        facts: {
          chromeWasRunning,
          ms,
          windowId: w.cg,
          display,
          frame: frame === undefined ? null : rectText(frame),
          appleScript: Array.isArray(titles) ? { windows: titles.length, seesIt: sees } : titles,
        },
        catalog: { chrome: { newWindowWithin10s: within, ...(sees === null ? {} : { appleScriptSees: sees }) } },
      };
    } finally {
      await closeProbeWindow(ctx, w).catch(() => undefined);
      if (launched !== undefined) await quitProbeApp(ctx, launched).catch(() => undefined);
    }
  },
};
