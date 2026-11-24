// P03: which AX attribute, if any, marks unsaved work per app; the checks of Issue 05 may only be tightened by it.
import { appKeys, catalog, type AppKey } from "../../drivers/app-catalog";
import { errorText, type CatalogAnswer, type Probe } from "../kit";

export const p03: Probe = {
  id: "P03",
  question: "Unsaved-work marks per app",
  records:
    "For each catalog app that runs (owner apps read only) and each suite-launched one: `kh app unsaved`. Which AX attribute, if any, answered `edited`, and the window, sheet and dialog counts",
  consumers: ["05", "14", "15"],
  touches: ["owner-read"],
  async run(ctx) {
    const running = await ctx.kh.appList();
    const facts: Record<string, unknown> = {};
    const apps: NonNullable<CatalogAnswer["apps"]> = {};
    for (const key of appKeys) {
      const row = catalog[key];
      for (const app of running.filter((a) => a.bundle === row.bundleId)) {
        const who = ctx.startApps.some((s) => s.pid === app.pid) ? "owner" : "suite";
        try {
          const u = await ctx.kh.appUnsaved(app.pid);
          const attr = u.windows.find((w) => w.editedAttr !== null)?.editedAttr ?? null;
          facts[`${key} (${who}, pid ${app.pid})`] = {
            windows: u.windows.length,
            sheets: u.windows.filter((w) => w.sheet).length,
            dialogs: u.windows.filter((w) => w.dialog).length,
            edited: u.windows.map((w) => w.edited),
            editedAttr: attr,
          };
          if (attr !== null) apps[key as AppKey] = { editedAttr: attr };
        } catch (e) {
          facts[`${key} (${who}, pid ${app.pid})`] = `no answer: ${errorText(e)}`;
        }
      }
    }
    const read = Object.keys(facts).length;
    const marked = Object.entries(apps).map(([k, v]) => `${catalog[k as AppKey].name} ${v?.editedAttr}`);
    return {
      answered: read > 0,
      summary: read === 0 ? "no answer: no catalog app was running" : `${read} app instances read; edited mark: ${marked.length === 0 ? "none" : marked.join(", ")}`,
      facts,
      catalog: { apps },
    };
  },
};
