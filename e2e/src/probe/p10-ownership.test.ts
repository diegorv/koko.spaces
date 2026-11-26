import { expect, test } from "bun:test";
import { readFileSync, readdirSync } from "node:fs";
import { basename, join } from "node:path";
import { answered, FakeMac } from "../safety/fake-mac";
import { setup } from "../safety/run-harness";
import type { RestoreDoc } from "../safety/restore";
import { p10 } from "./probes/p10-where-apps-reopen";
import { probeMain } from "./run-probe";

for (const openedBy of ["owner", "suite"] as const) {
  test(`interrupted P10 records and cleans only suite processes when the ${openedBy} opened the second GitHub Desktop`, async () => {
    const mac = new FakeMac();
    mac.git.head = basename(mac.home); // Each fake run gets its own run temp folder.
    const bundle = "com.github.GitHubClient";
    const first = 801;
    const second = 802;
    const frame = { x: 0, y: 0, w: 1400, h: 900 };
    const quits: number[] = [];
    let interrupt!: () => void;
    let reopened = false;
    const start = (pid: number) => {
      mac.apps.push({ bundle, pid });
      mac.processes.set(pid, "Tue Nov 24 10:20:00 2026");
    };
    const h = setup(mac, (a) => {
      if (a[1] === "displays") return answered(JSON.stringify({ displays: [{ name: "AW2724HF", main: false, frame, visible: frame }] }));
      if (a[2] === "set-frame") return answered(JSON.stringify({ frame }));
      if (a[1] === "windows" && a[2] === "list" && a.includes("--pid")) {
        const pid = Number(a[a.indexOf("--pid") + 1]);
        return answered(JSON.stringify({ windows: mac.apps.filter((x) => x.pid === pid).map(() => ({ pid, bundle, id: pid + 10, title: "GitHub Desktop", frame, layer: 0 })) }));
      }
      if (a[0] === "open" && a.at(-1) === bundle) {
        if (a.includes("-g")) start(first); // P10's initial launch.
        else {
          reopened = true;
          // open -b was admitted. It either reopens the already-running owner's app, or launches the suite's.
          interrupt();
          if (openedBy === "suite") start(second);
        }
        return answered("");
      }
      if (a[0] === "osascript" && a[2] === `tell application id "${bundle}" to quit`) {
        quits.push(mac.apps.find((app) => app.bundle === bundle)!.pid);
        // FakeMac handles the Apple Event and removes that pid.
      }
      if (openedBy === "owner" && !reopened && a[0] === "ps" && a.at(-1) === String(first) && !mac.processes.has(first) && !mac.processes.has(second)) {
        // The owner opens their own instance between P10's quit and the driver's pre-reopen census.
        start(second);
      }
    });
    h.deps.installSignals = (onAbort) => { interrupt = () => void onAbort("SIGINT"); };
    const exit = await probeMain({ E2E_LIVE: "1" }, {
      ...h.deps, probes: [p10], probedMd: join(mac.home, "probed.md"), catalogFile: join(mac.home, "catalog.ts"),
    });
    expect(exit).toBe(130);
    expect(reopened).toBe(true);
    const [runId] = readdirSync(mac.paths.done);
    const retired: RestoreDoc = JSON.parse(readFileSync(join(mac.paths.done, runId!, "restore.json"), "utf8"));
    const expected = openedBy === "owner" ? [first] : [first, second];
    expect(quits).toEqual(expected);
    expect(retired.entries.flatMap((e) => e.kind === "pid" ? [e.pid] : [])).toEqual(expected);
    expect(mac.processes.has(second)).toBe(openedBy === "owner");
  });
}
