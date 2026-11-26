// P05: whether AX can read koko's HUD text ("No zone 5", "Doesn't fit"), and how to tell the HUD from the
// overlay at layer 1000; when it cannot, the spec's fallback (a screenshot and the `announce on` line) applies.
import { withCleanup } from "../../safety/recovery-scope";
import type { KhTexts } from "../../drivers/kh-types";
import { shownWorkspace } from "../../oracles/state";
import { catalog } from "../../drivers/app-catalog";
import { parseMessage } from "../../oracles/events";
import { quitProbeApp, closeProbeWindow, desk, errorText, keyOf, linesSince, noAnswer, sinkOn, suiteLaunchable, waitMs, type Probe, type ProbeContext } from "../kit";

/**
 * Watches koko's texts for 3 s while `act` runs 300 ms in, and what the events log says over the same time:
 * koko's `hotkey` and processed lines for the act (`kind`), so an act that never reached koko is told from
 * one koko took without announcing, and the `announce on` lines the screenshot fallback needs.
 */
export async function watch(
  ctx: Pick<ProbeContext, "kh" | "events" | "clock">,
  kokoPid: number,
  want: RegExp,
  act: () => Promise<unknown>,
  kind: RegExp,
): Promise<Record<string, unknown>> {
  const mark = ctx.events.mark();
  let actedAt = 0;
  const [texts] = await Promise.all([
    ctx.kh.texts(kokoPid, 3_000),
    (async () => {
      await waitMs(ctx, 300);
      actedAt = ctx.clock.now();
      await act();
    })(),
  ]);
  const seen = ((texts as KhTexts).seen ?? []).filter((s) => want.test(s.text));
  const lines = linesSince(ctx, mark);
  const logged = lines.filter((l) => (l.event.type === "hotkey" || l.event.type === "processed") && kind.test(l.message)).map((l) => l.message);
  return {
    seenByAx: seen.length > 0,
    seen: seen.map((s) => ({ text: s.text, delayMs: s.at - actedAt, layer: s.layer, frame: s.frame })),
    toldFromOverlay: seen.length > 0 && seen.every((s) => s.layer !== 1000),
    reachedKoko: logged.length > 0,
    logged,
    announced: lines.filter((l) => l.event.type === "announce").map((l) => l.message),
  };
}

/** One HUD half of the summary: a watch's facts, or the reason it did not run. */
export function hudAnswer(v: unknown): string {
  if (typeof v === "string") return v;
  const w = (v ?? {}) as { seenByAx?: boolean; reachedKoko?: boolean; announced?: string[] };
  if (w.seenByAx === true) return "read by AX";
  const screens = (w.announced ?? []).map((m) => {
    const e = parseMessage(m);
    return e.type === "announce" ? e.screen : m;
  });
  if (screens.length === 0 && w.reachedKoko === false) return "not read by AX: koko logged no line for it, so it never reached koko";
  if (screens.length === 0) return "not read by AX: koko took it and announced nothing";
  return `not read by AX; announced on ${screens.join(", ")} (the screenshot fallback applies)`;
}

/**
 * "Doesn't fit" on the owner's own GitHub Desktop (owner decisions 2 and 13: it may be moved, and it is
 * re-homed after the run): sent by key to the workspace the MacBook shows, `zone 2` watched, then sent back
 * to its workspace and zone in the same probe. No app is launched or quit, and no key reaches it.
 */
export async function doesNotFitOnOwnerWindow(
  ctx: Pick<ProbeContext, "koko" | "ownerMoves">,
  mainId: string,
  watchFit: (act: () => Promise<unknown>) => Promise<Record<string, unknown>>,
): Promise<Record<string, unknown> | string> {
  const s = await ctx.koko.state();
  const bundle = catalog["github-desktop"].bundleId;
  const home = s.workspaces.find((w) => w.windows.some((x) => x.bundleId === bundle));
  const win = home?.windows.find((x) => x.bundleId === bundle);
  if (home === undefined || win === undefined) return "not exercised: koko tracks no GitHub Desktop window";
  const target = shownWorkspace(s, mainId)?.number;
  if (target === undefined || target === null) return "no answer: the MacBook shows no numbered workspace";
  if (home.number === null) return "no answer: GitHub Desktop's workspace has no number to send it back to";
  const zoneBack = win.zone === null ? null : (home.zones.find((z) => z.id === win.zone)?.number ?? null);
  await ctx.koko.send(target, win.key);
  const homeNumber = home.number;
  return withCleanup(() => watchFit(() => ctx.koko.zone(2, win.key)), async () => {
    await ctx.koko.send(homeNumber, win.key);
    if (zoneBack !== null) await ctx.koko.zone(zoneBack, win.key);
    ctx.ownerMoves.push(`GitHub Desktop (key ${win.key}): sent to workspace ${target} for "Doesn't fit", then back to workspace ${home.number}${zoneBack === null ? "" : `, zone ${zoneBack}`}`);
  });
}

export const p05: Probe = {
  id: "P05",
  question: "HUD text by AX",
  records:
    '"No zone 5": ⌃⌥⌘F5 on a focused `KokoE2EWindow` in a Halves workspace. "Doesn\'t fit": `koko send` GitHub Desktop to the MacBook\'s Halves workspace, then `koko zone 2 --window`. For each: whether `kh windows texts --pid <koko> --watch-ms 3000` saw the text, its delay, the HUD\'s frame and layer, whether it can be told apart from the overlay at layer 1000, and koko\'s events-log lines for the act and its `announce on` lines',
  consumers: ["08–15"],
  touches: ["suite-windows", "koko-state", "owner-window-move"],
  async run(ctx) {
    const { aw, main } = await desk(ctx);
    if (aw?.d === undefined) return noAnswer("no answer: no AW2724HF that koko and kh agree on");
    const kokoPid = (await ctx.koko.ping()).pid;
    const facts: Record<string, unknown> = {};
    const awShown = shownWorkspace(await ctx.koko.state(), aw.k.id);
    if (awShown === undefined) return noAnswer("no answer: the AW2724HF shows no workspace");
    await ctx.koko.template("Halves", `id:${awShown.id}`);
    const sink = await sinkOn(ctx, aw.d, "koko-e2e-probe-p05");
    try {
      await ctx.kh.focus(sink.cg);
      facts.noZone5 = await watch(ctx, kokoPid, /zone 5/i, () => ctx.kh.press("ctrl+alt+cmd+f5", { global: true }), /putFrontWindowInZone 5\b/);
    } catch (e) {
      facts.noZone5 = `no answer: ${errorText(e)}`;
    } finally {
      await closeProbeWindow(ctx, sink).catch(() => undefined);
    }
    const zone2 = /putWindowInZone \d+ zone 2\b/;
    // GitHub Desktop is 960 pt at least, so zone 2 of the MacBook's Halves (735 pt) cannot hold it.
    if (main === undefined) {
      facts.doesNotFit = "no answer: no MacBook display that koko and kh agree on";
    } else if (suiteLaunchable(ctx, ["github-desktop"]).length === 0) {
      facts.doesNotFit = await doesNotFitOnOwnerWindow(ctx, main.k.id, (act) => watch(ctx, kokoPid, /fit/i, act, zone2)).catch((e: unknown) => `no answer: ${errorText(e)}`);
    } else {
      const gh = await ctx.apps.launch("github-desktop", "probe-p05");
      try {
        const mainShown = shownWorkspace(await ctx.koko.state(), main.k.id);
        if (mainShown !== undefined) await ctx.koko.template("Halves", `id:${mainShown.id}`);
        const key = await keyOf(ctx, gh.windows[0]?.cg ?? -1);
        const n = shownWorkspace(await ctx.koko.state(), main.k.id)?.number;
        if (key === null || n === undefined || n === null) facts.doesNotFit = "no answer: koko did not track GitHub Desktop's window, or the MacBook shows no numbered workspace";
        else {
          await ctx.koko.send(n, key);
          facts.doesNotFit = await watch(ctx, kokoPid, /fit/i, () => ctx.koko.zone(2, key), zone2);
        }
      } catch (e) {
        facts.doesNotFit = `no answer: ${errorText(e)}`;
      } finally {
        await quitProbeApp(ctx, gh.app).catch(() => undefined);
      }
    }
    return {
      answered: typeof facts.noZone5 === "object",
      summary: `"No zone 5" ${hudAnswer(facts.noZone5)}; "Doesn't fit" ${hudAnswer(facts.doesNotFit)}`,
      facts,
    };
  },
};
