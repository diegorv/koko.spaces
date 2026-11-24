import type { RunReport } from "./model";

/** report.json, for an agent. */
export const renderJson = (model: RunReport): string => JSON.stringify(model, null, 2) + "\n";
