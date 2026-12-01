import { readFileSync } from "node:fs";
import { join } from "node:path";
import { scenario, nothing, pass } from "../../e2e/src/dsl/scenario";
import { main } from "../../e2e/src/run";
import { setup, runDir } from "../../e2e/src/safety/run-harness";
import { FakeMac, answered } from "../../e2e/src/safety/fake-mac";

async function run(unavailable: boolean) {
  const mac = new FakeMac();
  let reads = 0;
  mac.khWindows.push({ id: 900, pid: 950, bundle: "com.apple.Notes", frame: { x: 40, y: 60, w: 800, h: 500 } });
  const h = setup(mac, argv => {
    if (argv[1] === "windows" && argv[2] === "list" && ++reads === 2 && unavailable)
      return answered('{"windows":[]}');
    return undefined;
  });
  const s = scenario({
    id: "desk-01", title: "desk audit", story: "s", catches: "c", tags: [], start: nothing(),
    mayMove: [], context: () => ({}), never: [], leaves: "l",
    steps: [false, true].map((doMove, i) => ({
      text: "step " + i, driver: "none" as const, why: "sample desk",
      run: async () => { if (doMove) mac.khWindows[0]!.frame.x = 400; },
      checks: [{ name: "desk01.c" + (i + 1) + " ok", expect: "ok", judge: async () => pass({ expected: "ok", actual: "ok", seenBy: "fixture" }) }]
    }))
  });
  h.deps.loadScenarios = async () => [{ scenario: s, file: "audit.scenario.ts" }];
  const exit = await main([], { E2E_LIVE: "1" }, h.deps);
  const result = JSON.parse(readFileSync(join(runDir(mac), "report.json"), "utf8"));
  const row = result.scenarios[0].steps[1].checks.find((c: any) => c.name === "desk.owner-windows-still");
  console.log(JSON.stringify({unavailable, reads, exit, verdict: result.verdict, ownerWindowX: mac.khWindows[0]!.frame.x, row: row.status}));
  return exit;
}
const control = await run(false);
const unavailable = await run(true);
if (control !== 1 || unavailable === 0) process.exitCode = 1;
