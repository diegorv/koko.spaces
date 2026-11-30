// P06: how many koko status items AX finds, where each sits, and whether an AXPress reaches "Rename…".
import { until } from "../../core/poll";
import { axLine, axRoot, axWalk, desktopCall, displayAt, errorText, noAnswer, type AxNode, type Probe, type ProbeContext } from "../kit";

const bar = ["snapshot", "--app", "koko.spaces", "--surface", "menu-bar-extras", "-i", "--include-bounds"];

/**
 * koko's status items in a menu-bar-extras snapshot: the root or its direct items with a status or menu-item
 * role and a size on screen. The rows of the menu under an item carry bounds too, so they are not walked.
 */
export function statusItems(root: AxNode): AxNode[] {
  const shown = (n: AxNode) => n.bounds !== undefined && n.bounds.width > 0 && n.bounds.height > 0;
  return [root, ...(root.children ?? [])].filter((n) => /menu ?(bar ?)?item|status/i.test(n.role ?? "") && shown(n));
}

/** Rename…'s row: its title names the workspace it renames, as `Rename “Code”…`, so match its ends only. */
const isRenameRow = (n: AxNode) => (n.name ?? "").startsWith("Rename") && (n.name ?? "").endsWith("…");

/** AXPress on the item, read the menu it opened for "Rename…", open the prompt and cancel it by AX. */
async function rename(ctx: ProbeContext, item: AxNode): Promise<Record<string, unknown>> {
  if (item.ref_id === undefined) return { rename: "no answer: the status item has no ref" };
  await desktopCall(ctx, ["click", item.ref_id]);
  const menu = axRoot(await desktopCall(ctx, ["snapshot", "--app", "koko.spaces", "--surface", "menu", "-i"]).catch(() => null));
  const row = menu === null ? undefined : [...axWalk(menu)].find(isRenameRow);
  if (row?.ref_id === undefined) return { renameReached: false, menu: menu === null ? [] : [...axWalk(menu)].map(axLine).slice(0, 30) };
  await desktopCall(ctx, ["click", row.ref_id]);
  const kokoPid = (await ctx.koko.ping()).pid;
  const prompt = await until(
    async () => (await ctx.kh.controls(kokoPid)).find((w) => w.buttons.includes("Cancel")),
    { everyMs: 200, capMs: 3_000, what: "the Rename prompt", clock: ctx.clock },
  );
  if (!prompt.ok) return { renameReached: true, prompt: "no answer: no window with a Cancel button appeared" };
  await ctx.kh.pressButton(kokoPid, prompt.value.title, "Cancel");
  return { renameReached: true, prompt: { title: prompt.value.title, fields: prompt.value.fields.length, buttons: prompt.value.buttons }, cancelledByAx: true };
}

export const p06: Probe = {
  id: "P06",
  question: "The status item on each display",
  records:
    '`desktop.menu()`: how many koko status items the snapshot finds, and their bounds and display as read. Whether an AXPress on the MacBook\'s item, or else the first one listed, reaches "Rename…" (opened, then cancelled by AX); an item off every display that does not is recorded as hidden',
  consumers: ["08", "11"],
  touches: ["koko-state"],
  async run(ctx) {
    const root = axRoot(await desktopCall(ctx, bar));
    if (root === null) return noAnswer("no answer: the menu-bar-extras snapshot was empty");
    const displays = await ctx.kh.displays();
    const items = statusItems(root);
    const placed = items.map((n) => {
      const b = n.bounds as NonNullable<AxNode["bounds"]>;
      return { item: axLine(n), bounds: b, display: displayAt(displays, { x: b.x, y: b.y, w: b.width, h: b.height })?.name ?? "none" };
    });
    const facts: Record<string, unknown> = { count: items.length, items: placed };
    const main = displays.find((d) => d.main);
    // An AXPress needs no point on screen, so an item whose bounds fall on no display is pressed too
    // (probe run 1c read the only item at x -4190).
    const i = Math.max(0, placed.findIndex((p) => p.display === main?.name));
    const target = items[i];
    if (target !== undefined) Object.assign(facts, await rename(ctx, target).catch((e: unknown) => ({ rename: `no answer: ${errorText(e)}` })));
    else facts.rename = "not exercised: the snapshot lists no status item";
    const hidden = target !== undefined && facts.renameReached === false && placed[i]?.display === "none";
    if (hidden) facts.hidden = 'the item is off every display, likely hidden in the menu bar: Issue 08 reaches "Rename…" by `koko rename`';
    return {
      answered: true,
      summary: `${items.length} koko status item(s): ${placed.map((p) => p.display).join(", ") || "none"}; Rename… ${facts.renameReached === true ? "reached" : "not reached"}${hidden ? "; the item is off every display" : ""}`,
      facts,
    };
  },
};
