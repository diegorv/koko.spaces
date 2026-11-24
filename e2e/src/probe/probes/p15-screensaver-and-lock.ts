// P15: whether the screen locks, a display sleeps or the screensaver starts while `caffeinate -d -i -w <pid>`
// holds the run. It samples `kh session` at every probe boundary and answers after the other probes.
import { errorText, type Probe, type ProbeContext } from "../kit";

type Sample = { at: number; boundary: string; locked: boolean; displayAsleep: boolean } | { at: number; boundary: string; error: string };

const samplesOf = (ctx: ProbeContext): Sample[] => {
  const s = (ctx.shared.get("p15.samples") as Sample[] | undefined) ?? [];
  ctx.shared.set("p15.samples", s);
  return s;
};

export const p15: Probe = {
  id: "P15",
  question: "Screensaver and lock under `caffeinate`",
  records:
    "With `caffeinate -d -i -w <pid>` registered: `kh session` `locked` and `displayAsleep` at every probe boundary; the screensaver idle time (`defaults -currentHost read com.apple.screensaver idleTime`, read only); whether a lock or sleep ever happened; the run's length. A run shorter than the idle time answers \"not exercised\", and live run 2 (Issue 09) records it again",
  consumers: ["02", "04", "18"],
  touches: ["owner-read"],
  last: true,
  async atBoundary(ctx, boundary) {
    const samples = samplesOf(ctx);
    try {
      const s = await ctx.kh.session();
      samples.push({ at: ctx.clock.now(), boundary, locked: s.locked, displayAsleep: Object.values(s.displayAsleep).some(Boolean) });
    } catch (e) {
      samples.push({ at: ctx.clock.now(), boundary, error: errorText(e) });
    }
  },
  async run(ctx) {
    const samples = samplesOf(ctx);
    const r = await ctx.proc.run(["defaults", "-currentHost", "read", "com.apple.screensaver", "idleTime"], { timeoutMs: 5_000 });
    const idleTimeS = r.exit === 0 ? Number(r.stdout.trim()) : null;
    const runS = samples.length === 0 ? 0 : Math.round((ctx.clock.now() - (samples[0] as Sample).at) / 1000);
    const locked = samples.some((s) => "locked" in s && s.locked);
    const asleep = samples.some((s) => "displayAsleep" in s && s.displayAsleep);
    const exercised = idleTimeS !== null && idleTimeS > 0 && runS >= idleTimeS;
    const facts = { samples: samples.length, locked, displayAsleep: asleep, screensaverIdleTimeS: idleTimeS, runS, exercised, caffeinate: "caffeinate -d -i -w <harness pid>, started by the session" };
    const verdict = locked || asleep ? `a ${locked ? "lock" : "display sleep"} happened` : "no lock or display sleep";
    return {
      answered: true,
      summary: exercised ? `${verdict} over ${runS} s, past the ${idleTimeS} s screensaver idle time` : `not exercised: the run (${runS} s) was shorter than the screensaver idle time (${idleTimeS ?? "unknown"} s); ${verdict}`,
      facts,
    };
  },
};
