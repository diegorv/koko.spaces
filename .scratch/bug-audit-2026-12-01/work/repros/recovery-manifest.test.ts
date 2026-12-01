import { expect, test } from "bun:test";
import { existsSync, readFileSync, renameSync, utimesSync } from "node:fs";
import { join } from "node:path";
import { main } from "../../e2e/src/restore-cli";
import { FakeMac, ownerSettings } from "../../e2e/src/safety/fake-mac";
import { crashAt } from "../../e2e/src/safety/session-harness";

test("recovery resumes after first prevalidation failed and exact original manifest is readable again", async () => {
  const mac = new FakeMac();
  await crashAt(mac, "fresh-start");
  const at = new Date(JSON.parse(readFileSync(mac.paths.lock, "utf8")).heartbeat);
  for (const f of ["settings.json", "state.json"]) utimesSync(join(mac.paths.kokoFolder,f), at, at);
  const errors:string[] = [];
  const cli = (argv:string[]) => main(argv, {home:mac.home, applications: mac.applications, clock:mac.clock,
    proc:g=>mac.proc(g), out:()=>{}, err:s=>errors.push(s.replaceAll(mac.home,"<fixture>"))});
  const unavailable = join(mac.home, "original-manifest");
  renameSync(mac.paths.manifest, unavailable);
  expect(await cli([])).toBe(1);
  expect(existsSync(mac.paths.displaced)).toBe(false);
  renameSync(unavailable, mac.paths.manifest);
  const retry = await cli([]);
  const manual = await cli(["--resolve","run-1","koko-files","repair","restored original manifest"]);
  console.log({retry,manual,pending:existsSync(mac.paths.pending),ownerSettingsActive:mac.file("settings.json")===ownerSettings,errors});
  expect(retry).toBe(0);
});
