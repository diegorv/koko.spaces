// P04: the build panel as AX shows it, so build-mode steps press controls by name and never by position.
import { until } from "../../core/poll";
import type { DisplaySel } from "../../drivers/koko";
import { shownWorkspace } from "../../oracles/state";
import { closeProbeWindow, axLine, axRoot, axWalk, desk, desktopCall, errorText, noAnswer, sinkOn, type AxNode, type Probe } from "../kit";

const controls = ["New variant…", "Save as template…", "Done"];

/** The Delete alert for the AW's workspace, from the menu section's Delete…, read and cancelled by AX; nothing is deleted. */
async function deleteAlert(ctx: Parameters<Probe["run"]>[0], workspace: string): Promise<Record<string, unknown>> {
  const menu = axRoot(await desktopCall(ctx, ["snapshot", "--app", "koko.spaces", "--surface", "menu-bar-extras", "-i"]));
  const nodes = menu === null ? [] : [...axWalk(menu)];
  // The section is the focused display's workspace: its header, then its rows.
  const header = nodes.findIndex((n) => (n.name ?? "").startsWith(`${workspace} · on `));
  const row = header < 0 ? undefined : nodes.slice(header).find((n) => n.name === "Delete…" && n.ref_id !== undefined);
  if (row?.ref_id === undefined) return { deleteAlert: `no answer: no menu section with Delete… for ${workspace}` };
  await desktopCall(ctx, ["click", row.ref_id]);
  const alert = await until(
    async () => {
      const a = axRoot(await desktopCall(ctx, ["snapshot", "--app", "koko.spaces", "--surface", "alert", "-i"]).catch(() => null));
      return a !== null && [...axWalk(a)].some((n) => n.name === "Cancel") ? a : undefined;
    },
    { everyMs: 250, capMs: 3_000, what: "the Delete alert", clock: ctx.clock },
  );
  if (!alert.ok) return { deleteAlert: "no answer: no alert with a Cancel button appeared" };
  const tree = [...axWalk(alert.value)].filter((n) => n.name !== undefined && n.name !== "").map(axLine);
  const cancel = [...axWalk(alert.value)].find((n) => n.name === "Cancel")?.ref_id;
  if (cancel !== undefined) await desktopCall(ctx, ["click", cancel]);
  const still = (await ctx.koko.state()).workspaces.some((w) => w.name === workspace);
  return { deleteAlert: tree, deleteCancelledByAx: cancel !== undefined, workspaceStillThere: still };
}

export const p04: Probe = {
  id: "P04",
  question: "The build panel's AX tree (tiles, ↕/↔ segments, variant buttons, tile context menus, prompts, alerts)",
  records:
    '⌃⌥⌘M on the AW\'s workspace, then a `desktop.panel("Build mode")` snapshot: tile names and roles; each "Zone N" picker with its Off/↔/↕ segments; variant buttons, "New variant…", "Save as template…", "Done"; whether a tile or variant answers AXShowMenu; leave by AX-pressing "Done". The "New workspace" prompt tree is P13\'s; the Delete alert tree is read and cancelled by AX, nothing deleted',
  consumers: ["08", "12", "13", "15"],
  touches: ["suite-windows", "koko-state"],
  async run(ctx) {
    const { state, aw } = await desk(ctx);
    if (aw?.d === undefined) return noAnswer("no answer: no AW2724HF (or second display) that koko and kh agree on");
    const workspace = shownWorkspace(state, aw.k.id)?.name ?? null;
    const sink = await sinkOn(ctx, aw.d, "koko-e2e-probe-p04");
    const facts: Record<string, unknown> = { display: aw.k.name, workspace };
    try {
      await ctx.kh.focus(sink.cg);
      await ctx.kh.press("ctrl+alt+cmd+m", { global: true });
      const opened = await until(async () => (await ctx.desktop.panel("Build mode")) ?? undefined, { everyMs: 250, capMs: 5_000, what: "the Build mode panel", clock: ctx.clock });
      if (!opened.ok) return noAnswer('no answer: ⌃⌥⌘M opened no window titled "Build mode" within 5 s', facts);
      const nodes = [...axWalk(opened.value as AxNode)];
      const roles: Record<string, number> = {};
      for (const n of nodes) roles[n.role ?? "?"] = (roles[n.role ?? "?"] ?? 0) + 1;
      const pickers = nodes.filter((n) => /^Zone \d+/.test(n.name ?? ""));
      const inPicker = new Set(pickers.flatMap((p) => [...axWalk(p)]));
      facts.roles = roles;
      facts.zonePickers = pickers.map((p) => ({ name: p.name, segments: [...axWalk(p)].slice(1).map((c) => c.name).filter((x) => x !== undefined && x !== "") }));
      facts.controls = Object.fromEntries(controls.map((c) => [c, nodes.some((n) => n.name === c)]));
      const others = nodes.filter((n) => n.ref_id !== undefined && n.name !== undefined && n.name !== "" && !controls.includes(n.name) && !inPicker.has(n));
      facts.otherControls = others.slice(0, 40).map(axLine);
      // AXShowMenu on the first tile or variant control, headless (probe mode only).
      const target = others.find((n) => /button|cell|group/i.test(n.role ?? ""));
      if (target?.ref_id !== undefined) {
        try {
          await desktopCall(ctx, ["right-click", target.ref_id]);
          const menu = axRoot(await desktopCall(ctx, ["snapshot", "--app", "koko.spaces", "--surface", "menu", "-i"]).catch(() => null));
          facts.contextMenu = { on: axLine(target), items: menu === null ? [] : [...axWalk(menu)].map((n) => n.name).filter((x) => x !== undefined && x !== "") };
        } catch (e) {
          facts.contextMenu = { on: axLine(target), answered: false, why: errorText(e) };
        }
      }
      await ctx.desktop.press("Done", "Build mode");
      const closed = await until(async () => ((await ctx.desktop.panel("Build mode")) === null ? true : undefined), { everyMs: 250, capMs: 3_000, what: "the panel to close", clock: ctx.clock });
      facts.leftByDone = closed.ok;
      facts.newWorkspacePrompt = "recorded by P13";
      if (workspace !== null) Object.assign(facts, await deleteAlert(ctx, workspace).catch((e: unknown) => ({ deleteAlert: `no answer: ${errorText(e)}` })));
      return { answered: true, summary: `Build mode panel: ${pickers.length} zone pickers, ${others.length} other named controls, Done ${closed.ok ? "closed it" : "did not close it"}`, facts };
    } finally {
      await closeProbeWindow(ctx, sink).catch(() => undefined);
    }
  },
};
