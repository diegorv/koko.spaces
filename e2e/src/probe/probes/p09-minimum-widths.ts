// P09: the width each app settles on when AX asks for 300 pt. Todoist, ChatGPT and Chrome are read on windows
// the suite launched; the owner's WhatsApp and Herdr windows are resized and put back in the same probe.
import { catalog, type AppKey } from "../../drivers/app-catalog";
import type { OwnedApp } from "../../drivers/registry";
import { errorText, settledFrame, suiteLaunchable, withOwnerFrame, type CatalogAnswer, type Probe, type ProbeContext } from "../kit";

const askWidth = 300;
const suiteApps: AppKey[] = ["todoist", "chatgpt", "chrome"];
const ownerApps: AppKey[] = ["herdr", "whatsapp"];

/** The width the window settles on after an AX width of 300 pt. */
async function minWidthOf(ctx: ProbeContext, id: number): Promise<number> {
  const f = (await ctx.kh.frame(id)).frame;
  await ctx.kh.setFrame(id, { x: f.x, y: f.y, w: askWidth, h: f.h });
  return Math.round((await settledFrame(ctx, id)).w);
}

export const p09: Probe = {
  id: "P09",
  question: "Minimum widths of Todoist, ChatGPT, Chrome, WhatsApp and Herdr",
  records:
    "AX-set the width to 300 and read the width the app settles on (after `stable`). Suite windows for Todoist, ChatGPT and Chrome. The owner's WhatsApp and Herdr windows are resized and put back at once (moves the owner decisions allow)",
  consumers: ["05", "11", "12", "13"],
  touches: ["suite-windows", "owner-window-move"],
  async run(ctx) {
    const facts: Record<string, unknown> = {};
    const apps: NonNullable<CatalogAnswer["apps"]> = {};
    for (const app of suiteApps) {
      const row = catalog[app];
      if (suiteLaunchable(ctx, [app]).length === 0) {
        facts[app] = `not measured: the owner's ${row.name} was running at the start`;
        continue;
      }
      let owned: OwnedApp | null = null;
      try {
        const w = app === "chrome" ? await ctx.apps.newWindow(app, "probe-p09") : (await ctx.apps.launch(app, "probe-p09")).windows[0];
        if (w === undefined) throw new Error(`${row.name} showed no window`);
        owned = ctx.apps.owned().find((a) => a.pid === w.pid) ?? null;
        const width = await minWidthOf(ctx, w.cg);
        facts[app] = width;
        apps[app] = { minWidth: width };
      } catch (e) {
        facts[app] = `no answer: ${errorText(e)}`;
      } finally {
        if (owned !== null) await ctx.apps.quitOwned(owned).catch(() => undefined);
      }
    }
    for (const app of ownerApps) {
      const row = catalog[app];
      const w = (await ctx.kh.windows({})).find((x) => x.bundle === row.bundleId && x.layer === 0 && x.onscreen);
      if (w === undefined) {
        facts[app] = `not measured: no ${row.name} window on screen`;
        continue;
      }
      try {
        const width = await withOwnerFrame(ctx, w.id, row.name, () => minWidthOf(ctx, w.id));
        facts[app] = width;
        apps[app] = { minWidth: width };
      } catch (e) {
        facts[app] = `no answer: ${errorText(e)}`;
      }
    }
    const measured = Object.entries(apps).map(([k, v]) => `${catalog[k as AppKey].name} ${v?.minWidth}`);
    return { answered: measured.length > 0, summary: measured.length === 0 ? "no answer: no window could be measured" : `minimum widths: ${measured.join(", ")} pt`, facts, catalog: { apps } };
  },
};
