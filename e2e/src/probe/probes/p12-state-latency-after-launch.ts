// P12: how long after an `open` koko's live state lists the new window, from the launches P10 and P11 timed.
import { appKeys, catalog, type AppKey } from "../../drivers/app-catalog";
import { noAnswer, spread, type CatalogAnswer, type Probe } from "../kit";

export const p12: Probe = {
  id: "P12",
  question: "`koko state` latency after an app launch",
  records: "For each launch in P10 and P11: ms from `open` to the window in live `koko state`. Min, median and max per app",
  consumers: ["05"],
  touches: ["koko-state"],
  async run(ctx) {
    const all = (ctx.shared.get("launchToStateMs") as Record<string, number[]> | undefined) ?? {};
    const facts: Record<string, unknown> = {};
    const apps: NonNullable<CatalogAnswer["apps"]> = {};
    for (const key of appKeys) {
      const s = spread(all[key] ?? []);
      if (s === null) continue;
      facts[key] = { ...s, launches: all[key]?.length };
      // The launch cap reads the slowest launch seen.
      apps[key as AppKey] = { launchToStateMs: s.max };
    }
    if (Object.keys(facts).length === 0) return noAnswer("no answer: P10 and P11 timed no launch");
    return {
      answered: true,
      summary: Object.entries(facts).map(([k, v]) => `${catalog[k as AppKey].name} max ${(v as { max: number }).max} ms`).join(", "),
      facts,
      catalog: { apps },
    };
  },
};
