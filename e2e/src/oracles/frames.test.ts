import { describe, expect, test } from "bun:test";
import { FakeClock } from "../core/clock";
import { liveArrangementA } from "../fixtures/koko-state";
import { accordionRect, cutInset, displayGeometry, expectFrame, isParked, mapFrame, stableFrames, zoneRect, type Frames, type MacDisplay } from "./frames";
import { parseState, type Rect } from "./state";

const r = (x: number, y: number, width: number, height: number): Rect => ({ x, y, width, height });

// Arrangement A as macOS gives it: the MacBook below, the AW2724HF above and to the left.
const macBook: MacDisplay = { uuid: "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13", cgId: 1, main: true, name: "Built-in Retina Display", frame: r(0, 0, 1470, 956), visible: r(0, 33, 1470, 857) };
const aw: MacDisplay = { uuid: "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21", cgId: 2, main: false, name: "AW2724HF", frame: r(-242, -1080, 1920, 1080), visible: r(-242, -1050, 1920, 1050) };
const left = { x: 0, y: 0, w: 0.5, h: 1 };
const right = { x: 0.5, y: 0, w: 0.5, h: 1 };
const native = { tech: "native" as const, what: "Chrome", where: "the AW2724HF", seenBy: "kh windows" };

describe("oracles/frames", () => {
  test("a zone's expected rect is the macOS visible frame with its top cut by the seeded inset, times the zone fractions", () => {
    expect(cutInset(r(0, 33, 1470, 857), 54)).toEqual(r(0, 87, 1470, 803));
    expect(cutInset(r(0, 33, 1470, 857), -5)).toEqual(r(0, 33, 1470, 857));
    expect(cutInset(r(0, 33, 1470, 857), 900)).toEqual(r(0, 890, 1470, 0));
    expect(zoneRect(macBook, 54, { x: 0.25, y: 0.5, w: 0.5, h: 0.5 })).toEqual(r(367.5, 488.5, 735, 401.5));
    expect(zoneRect(macBook, 0, { x: 0, y: 0, w: 1, h: 1 })).toEqual(macBook.visible);
  });

  test("on arrangement A, Halves comes out at the owner's numbers on the MacBook and the AW", () => {
    expect(zoneRect(macBook, 54, left)).toEqual(r(0, 87, 735, 803));
    expect(zoneRect(aw, 54, left)).toEqual(r(-242, -996, 960, 996));
    const half = zoneRect(aw, 54, right);
    expect(half).toEqual(r(718, -996, 960, 996));
    // Two windows stacked ↕ in the AW's right half (D7 day01.c4, c7, c9).
    expect(accordionRect(half, 0, 2, "vertical")).toEqual(r(718, -996, 960, 966));
    expect(accordionRect(half, 1, 2, "vertical")).toEqual(r(718, -966, 960, 966));
  });

  describe("mapFrame, a frame from another display mapped proportionally (docs/spec/displays.md)", () => {
    const vMB = cutInset(macBook.visible, 54);
    const vAW = cutInset(aw.visible, 54);
    const near = (got: Rect, want: Rect) => {
      for (const k of ["x", "y", "width", "height"] as const) expect({ k, off: Math.abs(got[k] - want[k]) < 0.5 }).toEqual({ k, off: true });
    };

    test("an AW zone maps onto the MacBook proportionally", () => {
      expect(mapFrame(zoneRect(aw, 54, left), vAW, vMB)).toEqual(r(0, 87, 735, 803));
    });

    test("a 735 × 803 frame at (300,−880) maps to about (415,181,563,647)", () => {
      near(mapFrame(r(300, -880, 735, 803), vAW, vMB), r(415, 180.5, 562.7, 647.4));
    });

    test("a centre that lands off the target is centred in it", () => {
      // A frame in the AW's menu-bar band: its mapped centre is above V(MB), so it is centred at its mapped size.
      const h = 20 * (803 / 996);
      near(mapFrame(r(100, -1040, 400, 20), vAW, vMB), r((1470 - 306.25) / 2, 87 + (803 - h) / 2, 306.25, h));
      // A centre that lands on the target stays where the mapping puts it.
      expect(mapFrame(vAW, vAW, vMB)).toEqual(vMB);
    });
  });

  test("a koko visibleFrame that differs from the macOS visible frame less the inset fails the display-geometry check", () => {
    const state = parseState(liveArrangementA.text);
    // The fixture's visible frames have no inset in them: right for inset 0, off by the bar for 54.
    expect(displayGeometry(state, [macBook, aw], 0).status).toBe("PASS");
    const off = displayGeometry(state, [macBook, aw], 54);
    expect(off.status).toBe("FAIL");
    expect(off.expected).toBe(
      "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0 at x 0, y 87, 1470 × 803; D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0 at x -242, y -996, 1920 × 996, ±1 pt",
    );
    expect(off.actual).toBe(
      "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0 x 0, y 33, 1470 × 857: y -54 pt, height +54 pt; D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0 x -242, y -1050, 1920 × 1050: y -54 pt, height +54 pt",
    );
    expect(displayGeometry(state, [macBook], 0).actual).toContain("D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0: macOS lists no display with that uuid");
    // koko's belief never feeds the expected rect: a wrong visibleFrame leaves it as it was.
    const before = zoneRect(aw, 54, right);
    const aw2 = state.displays[1];
    if (aw2 === undefined) throw new Error("no AW");
    aw2.visibleFrame = r(0, 0, 10, 10);
    expect(displayGeometry(state, [macBook, aw], 0).status).toBe("FAIL");
    expect(zoneRect(aw, 54, right)).toEqual(before);
  });

  test("accordion frames step by the padding and shrink the step so each window keeps 120 pt", () => {
    const zone = r(0, 0, 400, 300);
    expect([0, 1, 2].map((i) => accordionRect(zone, i, 3, "horizontal"))).toEqual([r(0, 0, 340, 300), r(30, 0, 340, 300), r(60, 0, 340, 300)]);
    // 200 pt across 3 windows: the step shrinks from the padding of 50 to (200 − 120) / 2 = 40.
    expect(accordionRect(r(0, 0, 200, 300), 2, 3, "horizontal", 50)).toEqual(r(80, 0, 120, 300));
    // A zone narrower than 120 pt gets no step at all.
    expect(accordionRect(r(0, 0, 100, 300), 1, 2, "horizontal")).toEqual(r(0, 0, 100, 300));
    expect(accordionRect(zone, 0, 1, "vertical")).toEqual(zone);
    expect(accordionRect(zone, 1, 2, "vertical", 0)).toEqual(zone);
  });

  test("a window within ±2 pt native or ±4 pt Electron passes, and a miss lists each field off and by how much", () => {
    const want = r(718, -996, 960, 996);
    const near = expectFrame(r(719.5, -995, 958, 997), want, native);
    expect(near.status).toBe("PASS");
    expect(near.expected).toBe("Chrome at x 718, y -996, 960 × 996 on the AW2724HF, ±2 pt");
    expect(near.actual).toBe("x 719.5, y -995, 958 × 997");
    expect(near.tolerance).toBe("±2 pt");
    expect(near.seenBy).toBe("kh windows");
    const miss = expectFrame(r(718, -966, 960, 966), want, native);
    expect(miss.status).toBe("FAIL");
    expect(miss.actual).toBe("x 718, y -966, 960 × 966: y +30 pt, height -30 pt");
    expect(expectFrame(r(721, -993, 963, 993), want, native).actual).toBe("x 721, y -993, 963 × 993: x +3 pt, y +3 pt, width +3 pt, height -3 pt");
    expect(expectFrame(r(721, -993, 963, 993), want, { ...native, tech: "electron" }).status).toBe("PASS");
    expect(expectFrame(r(723, -996, 960, 996), want, { ...native, tech: "electron" }).actual).toBe("x 723, y -996, 960 × 996: x +5 pt");
  });

  test("an app wider than its zone is expected at the zone's left edge with its own width, recorded as a fact", () => {
    const zone = r(718, -996, 930, 996);
    const v = expectFrame(r(718, -996, 960, 996), zone, { ...native, what: "GitHub Desktop", minWidth: 960 });
    expect(v.status).toBe("PASS");
    expect(v.expected).toBe("GitHub Desktop at x 718, y -996, 960 × 996 on the AW2724HF, ±2 pt");
    expect(v.facts).toEqual(["GitHub Desktop is 960 wide in a 930 zone, spills 30 pt"]);
    expect(expectFrame(r(718, -996, 930, 996), zone, { ...native, minWidth: 800 }).facts).toEqual([]);
  });

  test("a window that overlaps a visible frame by the one-point park sliver is parked, and one 3 pt inside is visible", () => {
    // koko parks at the bottom-right corner less one point: a one-point sliver stays inside.
    expect(isParked(r(1469, 889, 800, 600), [macBook, aw])).toBe(true);
    expect(isParked(r(1467, 500, 800, 600), [macBook, aw])).toBe(false);
    expect(isParked(r(5000, 5000, 100, 100), [macBook, aw])).toBe(true);
    expect(isParked(r(-300, -60, 59, 100), [macBook, aw])).toBe(true);
    expect(isParked(r(-300, -100, 100, 100), [macBook, aw])).toBe(false);
  });

  test("stableFrames returns after the reads agree within 1 pt, and gives the last frames at the cap", async () => {
    const clock = new FakeClock();
    let reads = 0;
    const settling: Frames = {
      displays: async () => [],
      windows: async () => [],
      frame: async (id) => {
        reads++;
        const x = Math.min(reads, 3) * 100 + (reads % 2) * 0.5;
        return id === 9 ? null : { frame: r(x, 0, 500, 400), minimized: false };
      },
    };
    const ok = await stableFrames(settling, [7], { tech: "native", clock });
    expect(ok.ok).toBe(true);
    expect(ok.ok && ok.value.get(7)?.frame.x).toBe(300);
    expect(ok.ms).toBe(450);

    let n = 0;
    const moving: Frames = { ...settling, frame: async () => ({ frame: r(n++ * 10, 0, 500, 400), minimized: false }) };
    const capped = await stableFrames(moving, [7, 9], { tech: "electron", clock });
    expect([capped.ok, capped.ms]).toEqual([false, 8_000]);
    expect(!capped.ok && capped.last?.get(9)?.frame.x).toBeGreaterThan(0);
    expect(!capped.ok && capped.what).toBe("windows 7, 9 to hold still");
  });
});
