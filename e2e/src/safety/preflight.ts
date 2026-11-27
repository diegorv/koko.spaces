// Read-only checks before a run takes the desk (spec §Safety; D1 §4). Every refusal names its fix, and a
// refused run prints them all and exits 2 with no report, because nothing has run yet.
import { existsSync, realpathSync } from "node:fs";
import { join } from "node:path";
import type { Proc } from "../core/proc";
import type { KhDisplay } from "../drivers/kh-types";
import type { DisplaySel } from "../drivers/koko";
import type { KDisplay } from "../oracles/state";
import type { PreflightLine } from "../drivers/apps";
import { installedBuild } from "./backup";
import { describeHolder, inspectLock } from "./lock";
import type { Paths } from "./paths";

export type PreflightResult = { ok: true; fact?: string } | { ok: false; refusal: string; fix: string };
export type PreflightCheck = { name: string; run(): Promise<PreflightResult> };

/** Issue 04's `kh session`. `wm` holds the raw `com.apple.WindowManager` values, null for a missing key. */
export type SessionReading = { locked: boolean; displayAsleep: boolean; hidIdleS: number; wm: Record<string, number | null> };
export type SessionProbe = { read(): Promise<SessionReading> };

/** Issue 05's app driver at preflight: owner decision 2's list. */
export type AppsPreflight = {
  skippedQuits(): Promise<PreflightLine[]>;
};

export async function preflight(checks: PreflightCheck[]): Promise<{ refusals: { name: string; refusal: string; fix: string }[]; facts: string[] }> {
  const refusals: { name: string; refusal: string; fix: string }[] = [];
  const facts: string[] = [];
  for (const c of checks) {
    let r: PreflightResult;
    try {
      r = await c.run();
    } catch (e) {
      r = no(`the ${c.name} check failed: ${e instanceof Error ? e.message : String(e)}`, "fix the cause above, then start the run again");
    }
    if (r.ok) {
      if (r.fact !== undefined) facts.push(r.fact);
    } else refusals.push({ name: c.name, refusal: r.refusal, fix: r.fix });
  }
  return { refusals, facts };
}

/** The keys the drags need off (owner decision 10; D1 §4); a missing key means on. */
export const wmKeys = ["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag", "EnableTilingOptionAccelerator", "EnableStandardClickToShowDesktop"] as const;

export function wmChanges(wm: Record<string, number | null | undefined>): { key: string; prior: number | null; want: 0 }[] {
  return wmKeys.flatMap((key) => {
    const v = wm[key] ?? null;
    return v === 0 ? [] : [{ key, prior: v, want: 0 as const }];
  });
}

const ok = (fact?: string): PreflightResult => (fact === undefined ? { ok: true } : { ok: true, fact });
const no = (refusal: string, fix: string): PreflightResult => ({ ok: false, refusal, fix });
const restoreFix = "run `bun run e2e:restore`";

/** The catalogue's arrangement A. The display UUID joins the independent macOS and Koko readings. */
export function arrangementA(koko: KDisplay[], mac: KhDisplay[]) {
  const primary = mac.filter((d) => d.main);
  const mb = primary[0];
  const aw = mac.find((d) => !d.main && /AW2724HF/i.test(d.name));
  const actual = primary.map((d) => d.name).join(", ") || "unknown";
  const preparation = "Use arrangement A: set the MacBook built-in display as main with the AW2724HF above it.";
  const above = mb && aw && aw.frame.y + aw.frame.h === mb.frame.y &&
    aw.frame.x < mb.frame.x + mb.frame.w && mb.frame.x < aw.frame.x + aw.frame.w;
  if (mac.length !== 2 || primary.length !== 1 || mb?.builtIn !== true || !mb.uuid ||
      !aw?.uuid || aw.builtIn === true || mb.uuid === aw.uuid || !above) {
    throw new Error(`main display: ${actual}. ${preparation}`);
  }
  function joinDisplay(d: KhDisplay, role: string) {
    const matches = koko.filter((k) => k.id.startsWith(`${d.uuid}#`) && k.isMain === d.main);
    if (matches.length !== 1) throw new Error(`koko and kh agree on no ${role} (main display: ${actual}). ${preparation}`);
    const k = matches[0]!;
    return { key: k.id as DisplaySel, k, d };
  }
  const roles = { MB: joinDisplay(mb, "main display"), AW: joinDisplay(aw, "second display") };
  if (koko.length !== 2) throw new Error(`Koko reports ${koko.length} displays (main display: ${actual}). ${preparation}`);
  return roles;
}

/** With the app driver wired, the skipped quits become a header fact. A running Chrome is the owner's test app (owner decision 12). */
export function defaultChecks(o: { paths: Paths; proc: Proc; session: SessionProbe | null; apps?: AppsPreflight }): PreflightCheck[] {
  const { paths, proc, session, apps } = o;
  const skipped: PreflightCheck[] =
    apps === undefined
      ? []
      : [
          {
            name: "skipped-quits",
            async run() {
              const lines = await apps.skippedQuits();
              return lines.length === 0 ? ok() : ok(`quit steps that will be skipped unless you quit these apps first: ${lines.map((l) => `${l.name} (pid ${l.pid}): ${l.reason}`).join("; ")}`);
            },
          },
        ];
  return [
    {
      name: "pending",
      async run() {
        const lock = await inspectLock(paths, proc);
        if (lock.state === "none") return ok();
        if (lock.state === "alive") return no(describeHolder(lock.info), "wait for that run to finish, or touch its STOP file");
        const runId = lock.state === "crashed" ? `run ${lock.info.runId}` : "an unknown run";
        return no(`a backup from ${runId} was never restored`, restoreFix);
      },
    },
    {
      name: "koko-cli",
      async run() {
        const want = join(paths.kokoApp, "Contents", "MacOS", "koko");
        let target: string;
        try {
          target = realpathSync(paths.kokoCli);
        } catch {
          return no(`${paths.kokoCli} does not exist`, "run scripts/install.sh, which links it to the installed app");
        }
        if (!existsSync(want) || target !== realpathSync(want)) return no(`${paths.kokoCli} points at ${target}, not into ${paths.kokoApp}`, "run scripts/install.sh, which links it to the installed app");
        const build = await installedBuild(proc, paths);
        return ok(`koko ${build.version} (${build.build}) at ${paths.kokoApp}`);
      },
    },
    {
      name: "session",
      async run() {
        if (session === null) return no("no session probe", "build kh (Issue 04)");
        const s = await session.read();
        if (s.locked) return no("the screen is locked", "unlock the Mac, then start the run and leave it");
        if (s.displayAsleep) return no("a display is asleep", "wake every display, then start the run and leave it");
        if (s.hidIdleS < 60) {
          return no(`the Mac was used ${Math.round(s.hidIdleS)} s ago; an AFK run needs 60 s without input`, "leave the Mac alone for a minute and start the run from the Herdr session");
        }
        return ok();
      },
    },
    {
      name: "macos-settings",
      async run() {
        if (session === null) return ok();
        const { wm } = await session.read();
        // `GloballyEnabled` is Stage Manager; the key name is unverified until live run 1.
        const stage = wm.GloballyEnabled ?? null;
        if (stage !== null && stage !== 0) return no("Stage Manager is on", "turn Stage Manager off");
        const changes = wmChanges(wm);
        return changes.length === 0 ? ok() : ok(`the run turns off: ${changes.map((c) => `${c.key} (now ${c.prior ?? "missing"})`).join(", ")}`);
      },
    },
    ...skipped,
    {
      name: "stop",
      async run() {
        return existsSync(paths.stop) ? no("a STOP file is waiting", `remove ${paths.stop}`) : ok();
      },
    },
  ];
}
