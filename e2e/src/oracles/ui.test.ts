import { describe, expect, test } from "bun:test";
import { hudLine, menuRow, panelTop, placementMisses, promptTop, statusLabel } from "./ui";

// The sanity frames of the Issue's notation: macOS's visible frames, uncut by koko's inset.
const mb = { x: 0, y: 33, width: 1470, height: 857 };
const aw = { x: -242, y: -1050, width: 1920, height: 1050 };

describe("koko's own UI", () => {
  test("the prompt sits a quarter down the uncut visible frame and the panel 12 pt below its top", () => {
    expect(promptTop(mb)).toBe(247.25);
    expect(panelTop(mb)).toBe(45);
    expect(promptTop(aw)).toBe(-787.5);
    expect(panelTop(aw)).toBe(-1038);
    const prompt = { x: 735 - 156, y: 247.25, width: 312, height: 152 };
    expect(placementMisses(prompt, mb, "prompt")).toEqual([]);
    expect(placementMisses({ ...prompt, x: prompt.x + 3 }, mb, "prompt")).toEqual(["centre x +3 pt"]);
    expect(placementMisses({ ...prompt, y: 45 }, mb, "prompt")).toEqual(["top -202.3 pt"]);
    expect(placementMisses({ x: 718 - 200, y: -1038, width: 400, height: 300 }, aw, "panel")).toEqual([]);
  });

  test("the label lists both workspaces and falls back to numbers past 12 characters", () => {
    expect(statusLabel([{ number: 1, name: "Ai" }, { number: 3, name: "Dev" }])).toBe("1 Ai | 3 Dev");
    expect(statusLabel([{ number: 1, name: "Workspace 1" }, { number: 2, name: "Workspace 2" }])).toBe("1 | 2");
    expect(statusLabel([{ number: 1, name: "Ai" }, { number: 2, name: "Workspace 2" }])).toBe("1 | 2");
    expect(statusLabel([{ number: 1, name: "Workspace 1" }])).toBe("Workspace 1");
    expect(statusLabel([{ number: 1, name: "A very long name" }])).toBe("A very long…");
    expect(statusLabel([{ number: 1, name: "Ai" }, { number: null, name: "Overflowing" }])).toBe("1 | Overflo…");
  });

  test("the label counts characters as Swift does: an emoji or a letter with a combining mark is one", () => {
    // "e" + U+0301 is one character in Swift but two code points; the family emoji is one character, five code points.
    expect(statusLabel([{ number: 1, name: "Café Bistros" }])).toBe("Café Bistros");
    expect(statusLabel([{ number: 1, name: "Café workspace" }])).toBe("Café worksp…");
    expect(statusLabel([{ number: 1, name: "👩‍👩‍👧" }, { number: 2, name: "Ai" }])).toBe("1 👩‍👩‍👧 | 2 Ai");
  });

  test("a menu row reads name · n window, windows or empty, and a shown one adds four spaces and on <display>", () => {
    expect(menuRow("Workspace 1", 1)).toBe("Workspace 1 · 1 window");
    expect(menuRow("Dev", 3)).toBe("Dev · 3 windows");
    expect(menuRow("Ai", 0)).toBe("Ai · empty");
    expect(menuRow("Workspace 2", 2, "Alienware")).toBe("Workspace 2 · 2 windows    on Alienware");
    expect(menuRow("Workspace 5", 1, "Built-in")).toBe("Workspace 5 · 1 window    on Built-in");
  });

  test("hudLine rounds to whole points with ×", () => {
    expect(hudLine("GitHub Desktop", { width: 960.4, height: 995.6 }, { width: 930, height: 996 })).toBe("GitHub Desktop doesn't fit its zone: 960 × 996 pt in 930 × 996");
    expect(hudLine("GitHub Desktop", { width: 960, height: 996 }, { width: 930, height: 996 })).toContain("×");
  });
});
