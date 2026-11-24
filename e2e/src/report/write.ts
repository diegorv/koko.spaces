// Reports live outside the repo (spec, implementer decisions), so removing a worktree never loses one;
// `latestLink` (e2e/out/latest) points at the newest.
import { mkdirSync, renameSync, symlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { renderJson } from "./json";
import { renderMarkdown } from "./markdown";
import type { RunReport } from "./model";

export const runDirOf = (runsRoot: string, runId: string): string => join(runsRoot, runId);

/** Makes the run folder with its `logs/` and `shots/`; safe to call again. */
export function makeRunDir(runsRoot: string, runId: string): string {
  const dir = runDirOf(runsRoot, runId);
  mkdirSync(join(dir, "logs"), { recursive: true });
  mkdirSync(join(dir, "shots"), { recursive: true });
  return dir;
}

export function writeReport(model: RunReport, o: { runsRoot: string; latestLink: string }): { dir: string; md: string; json: string } {
  const dir = makeRunDir(o.runsRoot, model.runId);
  const md = join(dir, "report.md");
  const json = join(dir, "report.json");
  writeFileSync(md, renderMarkdown(model));
  writeFileSync(json, renderJson(model));
  // A new link under a temporary name, renamed over the old one: never a delete.
  mkdirSync(dirname(o.latestLink), { recursive: true });
  const tmp = `${o.latestLink}.${process.pid}.${model.runId}.tmp`;
  symlinkSync(dir, tmp);
  renameSync(tmp, o.latestLink);
  return { dir, md, json };
}
