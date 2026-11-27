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

/** The physical screens, their actual primary flag and first-launch workspace numbers. */
export function catalogueDisplays(koko: KDisplay[], mac: KhDisplay[]) {
  const panels = mac.filter(d => d.builtIn === true);
  const externals = mac.filter(d => d.builtIn === false && /AW2724HF/i.test(d.name));
  const mb = panels[0], aw = externals[0];
  const actual = mac.filter(d => d.main).map(d => d.name).join(", ") || "unknown";
  const refuse = () => new Error(`Unsupported catalogue displays (main display: ${actual}). Connect the MacBook built-in display and AW2724HF as two separate, extended screens.`);
  if (mac.length !== 2 || koko.length !== 2 || panels.length !== 1 || externals.length !== 1 ||
      !mb?.uuid || !aw?.uuid || mb.uuid === aw.uuid || mb.main === aw.main) throw refuse();

  // Mirrored or overlapping frames cannot identify the screen under a physical click.
  if (!mac.every(({frame: f}) => [f.x, f.y, f.w, f.h].every(Number.isFinite) && f.w > 0 && f.h > 0)) throw refuse();
  const a = mb.frame, b = aw.frame;
  if (a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h) throw refuse();

  function screen(d: KhDisplay) {
    const matches = koko.filter(k => k.id.startsWith(`${d.uuid}#`) && k.isMain === d.main);
    const k = matches[0];
    if (matches.length !== 1 || !k || k.frame.x !== d.frame.x || k.frame.y !== d.frame.y ||
        k.frame.width !== d.frame.w || k.frame.height !== d.frame.h) throw refuse();
    return { key: k.id as DisplaySel, k, d };
  }
  const main: "MB" | "AW" = mb.main ? "MB" : "AW";
  return { MB: screen(mb), AW: screen(aw), main, ai: mb.main ? 1 : 2, spare: aw.main ? 1 : 2 };
}

export type CatalogueDisplays = ReturnType<typeof catalogueDisplays>;

declare module "../dsl/scenario" {
  interface Ports {
    /** The run's preflight identity: never silently retarget an ongoing scenario. */
    catalogueDisplays?: CatalogueDisplays;
    onDisplayMismatch?: (reason: string) => void;
  }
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
