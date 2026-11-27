// Run from the main checkout. --list only validates the selected source paths and steps.
// For a separately authorized AFK run use E2E_LIVE=1 bun <this-file> --live.
import { appendFileSync, statSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { observeFocus } from "./observer";
import type { MainDeps } from "../../../../e2e/src/run";

const mode = process.argv.slice(2);
if (mode.length !== 1 || !["--list", "--live"].includes(mode[0]!)) throw new Error("Use --list or --live");
const repo = process.cwd();
if (mode[0] === "--live" && (!statSync(join(repo, ".git")).isDirectory() || process.env.E2E_LIVE !== "1")) {
  throw new Error("Live diagnostics require E2E_LIVE=1 in the main checkout");
}
const e2e = join(repo, "e2e");
const load = (path: string) => import(join(e2e, path));
const { liveRun, loadScenarios } = await load("src/run.ts") as typeof import("../../../../e2e/src/run");
const { makeProc } = await load("src/core/proc.ts") as typeof import("../../../../e2e/src/core/proc");
const { runScenarios } = await load("src/dsl/runner.ts") as typeof import("../../../../e2e/src/dsl/runner");
const all = await loadScenarios(e2e);
const day = (id: string) => all.find(item => item.scenario.id === id)!.scenario;
const one = day("day-01"), two = day("day-02");
if (one.steps[4]?.text !== "Open the repo in VS Code and snap it right" || two.start.after !== "day-01") {
  throw new Error("The diagnostic predicates no longer match the catalogue");
}
const first = { ...one, id: "issue45-focus", title: "Day-01 steps 1–5, through VS Code focus", steps: one.steps.slice(0,5), leaves: "The diagnostic stopped at step 5." };
const rebuild = { ...two, id: "issue45-rebuild", title: "Day-02 starting desk only", steps: [{
  driver: "none" as const, text: "Record the completed fixture check", why: "The acquisition under study runs during this fixture rebuild.",
  run: async () => {}, checks: [{ name: "issue45.fixture-held", expect: "The normal day-02 start holds", judge: two.start.holds }],
}], leaves: "The diagnostic stopped after checking the starting desk." };
// The altered predecessor ID deliberately forces the normal day-02 rebuild even if all five first steps pass.
if (mode[0] === "--list") {
  console.log(first.title, first.steps.map(s => s.text), rebuild.title);
  process.exit(0);
}
let samplePath: string | undefined;
let restorePath: string | undefined;
let active = false;
let runId: string | undefined;
const emit = (event: string, data: unknown) => {
  if (samplePath) appendFileSync(samplePath, JSON.stringify({ at: new Date().toISOString(), event, data })+"\n");
};
const factory: NonNullable<MainDeps["proc"]> = (log, guardContext) =>
  observeFocus(makeProc({ guardContext, log }), join(e2e, ".build", "kh"), () =>
    active && runId && restorePath ? { runId, restorePath } : undefined, emit);

const exit = await liveRun({
  selected: [one, two], filters: ["Issue 45 diagnostic: day-01 steps 1–5 and day-02 fixture only"],
  deps: { repoRoot: repo, proc: factory },
  async body(c) {
    samplePath = join(c.runDir, "logs", "issue45-observations.ndjson");
    restorePath = c.paths.restoreFile;
    runId = c.runId;
    writeFileSync(samplePath, "", { flag: "wx", mode: 0o600 });
    active = true;
    const began: {id:string;from:number}[] = [];
    const stop = setTimeout(() => c.owner.abort("issue 45 diagnostic reached its 3-minute limit"), 180_000);
    try {
      const results = await runScenarios([first, rebuild], {
        clock:c.clock, ports:{...c.hooks.ports,koko:c.koko,kh:c.drivers.kh,apps:c.drivers.apps,desktop:c.drivers.desktop,events:c.events},
        spawns:()=>c.proc.spawned,runDir:c.runDir,events:c.events,freshStart:c.hooks.freshStart,
        shouldStop:()=>c.hooks.shouldStop()??c.koko.aborted(),abortReason:()=>c.owner.aborting,
        afterEachStep:c.hooks.afterEachStep,unmet:needs=>c.koko.unmet(needs?.cli),
        onScenarioStart:id=>{began.push({id,from:c.events.mark()});emit("scenario",{id});},
        onStepStart:(id,n)=>c.owner.setPlace(id+" step "+n),
      });
      for (const [i,item] of began.entries()) {
        const result=results.find(r=>r.id===item.id);
        if (!result) continue;
        const file=join("logs",item.id+".events.ndjson");
        const lines=c.events.slice(item.from,began[i+1]?.from??c.events.mark()+1);
        writeFileSync(join(c.runDir,file),lines.map(l=>l.raw+"\n").join(""));
        result.events=file;
      }
      return results;
    } finally { clearTimeout(stop);active=false;c.owner.setPlace(null); }
  },
});
process.exit(exit);
