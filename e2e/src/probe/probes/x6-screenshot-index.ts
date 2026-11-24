// X6: agent-desktop's screenshot index per display, checked by the image size against the display's frame.
import { readFileSync } from "node:fs";
import { errorText, type Probe } from "../kit";

/** Width and height from a PNG's IHDR chunk. */
function pngSize(path: string): { w: number; h: number } {
  const b = readFileSync(path);
  return { w: b.readUInt32BE(16), h: b.readUInt32BE(20) };
}

export const x6: Probe = {
  id: "X6",
  question: "Screenshot index (Issue 05 `shot`)",
  records: "One `agent-desktop screenshot --screen <index>` per display, with the image size matching that display",
  consumers: ["05"],
  touches: ["owner-read"],
  async run(ctx) {
    const displays = await ctx.kh.displays();
    const per: Record<string, unknown>[] = [];
    for (const [i, d] of displays.entries()) {
      try {
        const path = await ctx.desktop.shot(`probe-x6-${i}`, d);
        const size = pngSize(path);
        const sx = size.w / d.frame.w;
        const sy = size.h / d.frame.h;
        per.push({ display: d.name, frame: `${d.frame.w}×${d.frame.h}`, image: `${size.w}×${size.h}`, matches: Math.abs(sx - sy) < 0.01 && Math.abs(sx - Math.round(sx)) < 0.01, scale: Math.round(sx * 100) / 100, shot: path });
      } catch (e) {
        per.push({ display: d.name, answer: `no answer: ${errorText(e)}` });
      }
    }
    const ok = per.filter((p) => p.matches === true).length;
    return { answered: per.some((p) => p.matches !== undefined), summary: `${ok} of ${displays.length} display screenshots match their display's size`, facts: { displays: per } };
  },
};
