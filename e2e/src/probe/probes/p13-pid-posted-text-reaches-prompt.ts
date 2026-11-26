// P13: whether text kh posts to koko's pid reaches the "New workspace" prompt while another app stays in
// front (R2 F5), and both ways out (Cancel by AX, Esc by pid) leave no workspace behind.
import { until } from "../../core/poll";
import type { KhPrompt } from "../../drivers/kh-types";
import { closeProbeWindow, desk, errorText, noAnswer, sinkOn, type Probe, type ProbeContext } from "../kit";

const title = "New workspace";

/**
 * ⌃⌥⌘N, then the focus once koko's own read (`appElement`) shows its text field in the prompt (3 s). The
 * system-wide `element` is recorded beside it: R2 F5 asks whether it names the field too.
 */
async function openPrompt(ctx: ProbeContext, kokoPid: number) {
  await ctx.kh.press("ctrl+alt+cmd+n", { global: true });
  const r = await until(
    async () => {
      const f = await ctx.kh.focused(kokoPid);
      const field = f.appElement ?? null;
      return field?.pid === kokoPid && field.role === "AXTextField" && field.windowTitle === title ? f : undefined;
    },
    { everyMs: 100, capMs: 3_000, what: "koko's New workspace field to hold the focus", clock: ctx.clock },
  );
  return r.ok ? r.value : null;
}

export const p13: Probe = {
  id: "P13",
  question: "Pid-posted text reaching koko's prompt",
  records:
    '⌃⌥⌘N on a display, with whatever app is front (never Herdr). Whether `kh windows focused` shows koko\'s AXTextField in "New workspace" while the front app is not koko; the pre-fill and `AXSelectedTextRange`; `kh keys set-value` "probe-a" read back; `kh keys text` "b"; then Cancel by AX on one try and `kh keys prompt-key esc` on another; no workspace created',
  consumers: ["04", "08", "10", "13"],
  touches: ["suite-windows", "koko-state"],
  async run(ctx) {
    const { main } = await desk(ctx);
    if (main?.d === undefined) return noAnswer("no answer: koko and kh agree on no main display");
    const kokoPid = (await ctx.koko.ping()).pid;
    const prompt: KhPrompt = { kokoPid, title };
    const sink = await sinkOn(ctx, main.d, "koko-e2e-probe-p13");
    const facts: Record<string, unknown> = {};
    try {
      await ctx.kh.focus(sink.cg);
      const focused = await openPrompt(ctx, kokoPid);
      if (focused === null) return noAnswer(`no answer: ⌃⌥⌘N gave koko's ${title} field no focus within 3 s`, facts);
      facts.focused = { frontApp: focused.app, frontBundle: focused.bundle, element: focused.element, kokoElement: focused.appElement ?? null };
      facts.systemWideShowsField = focused.element?.pid === kokoPid && focused.element.role === "AXTextField";
      facts.frontIsNotKoko = focused.pid !== kokoPid;
      const tree = (await ctx.kh.controls(kokoPid)).find((w) => w.title === title);
      facts.promptTree = tree ?? null;
      ctx.shared.set("newWorkspacePrompt", tree ?? null);
      facts.prefill = tree?.fields[0] ?? null;
      facts.setValue = await ctx.kh.setValue("probe-a", prompt);
      await ctx.kh.type("b", prompt);
      facts.afterText = (await ctx.kh.controls(kokoPid)).find((w) => w.title === title)?.fields[0]?.value ?? null;
      await ctx.kh.pressButton(kokoPid, title, "Cancel");
      facts.cancelByAx = "pressed";
      try {
        if ((await openPrompt(ctx, kokoPid)) === null) facts.escByPid = "no answer: the second ⌃⌥⌘N gave the field no focus";
        else {
          await ctx.kh.promptKey("esc", prompt);
          facts.escByPid = "posted";
        }
      } catch (e) {
        facts.escByPid = `no answer: ${errorText(e)}`;
      }
      const left = (await ctx.koko.state()).workspaces.filter((w) => w.name.startsWith("probe-a")).map((w) => w.name);
      facts.workspacesCreated = left;
      return {
        answered: true,
        summary: `koko's field ${facts.frontIsNotKoko ? "held the focus with another app in front" : "held the focus with koko in front"}; text read back "${String(facts.afterText)}"; ${left.length === 0 ? "no workspace created" : `workspaces created: ${left.join(", ")}`}`,
        facts,
      };
    } finally {
      await closeProbeWindow(ctx, sink).catch(() => undefined);
    }
  },
};
