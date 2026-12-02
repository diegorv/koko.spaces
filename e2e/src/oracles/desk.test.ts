import { describe, expect, test } from "bun:test";
import { twoDisplays } from "../fixtures/koko-state";
import { createDesk, type DeskInputs } from "./desk";
import type { MacDisplay } from "./frames";
import type { MacWindow } from "./join";
import { parseState, type Rect } from "./state";

const r = (x: number, y: number, width: number, height: number): Rect => ({ x, y, width, height });
const main: MacDisplay = { uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", cgId: 1, main: true, name: null, frame: r(0, 0, 1512, 982), visible: r(0, 33, 1512, 949) };
const side: MacDisplay = { uuid: "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21", cgId: 2, main: false, name: null, frame: r(1512, 0, 2560, 1440), visible: r(1512, 0, 2560, 1415) };
const win = (id: number, pid: number, bundle: string | null, frame: Rect, o: Partial<MacWindow> = {}): MacWindow => ({ id, pid, bundle, layer: 0, onscreen: true, frame, ...o });

// twoDisplays: "Code" (shown on main) holds Notes (window 11) and Terminal (13); the hidden "Overflow" holds
// org.example.Unnamed (window 12), parked from the side display.
const parked = r(4071, 1414, 800, 500);
const desk0 = () => [win(11, 501, "com.apple.Notes", r(40, 60, 800, 500)), win(13, 503, "com.apple.Terminal", r(40, 60, 800, 500)), win(12, 502, "org.example.Unnamed", parked), win(40, 700, "dev.herdr.app", r(800, 100, 700, 800))];

function inputs(o: Partial<DeskInputs> = {}): DeskInputs {
  return {
    state: parseState(twoDisplays.text),
    displays: [main, side],
    windows: desk0(),
    owned: new Set(),
    mayMove: [],
    protectedApps: [
      { bundleId: "dev.herdr.app", pid: 700, lstart: "Tue Nov 24 09:00:00 2026" },
      { bundleId: "com.t3tools.t3code", pid: 710, lstart: "Tue Nov 24 09:01:00 2026" },
    ],
    alive: async () => true,
    ...o,
  };
}

async function verdictOf(name: string, i: DeskInputs, desk = createDesk()) {
  const v = (await desk.check(i)).find((x) => x.name === name)?.verdict;
  if (v === undefined) throw new Error(`no ${name}`);
  return v;
}

const moved = (id: number, frame: Rect) => desk0().map((w) => (w.id === id ? { ...w, frame } : w));

describe("oracles/desk", () => {
  test("a visible window of a hidden workspace breaks parked-not-visible, while minimized and left-alone windows and show all are exempt", async () => {
    const name = "desk.parked-not-visible";
    expect((await verdictOf(name, inputs())).status).toBe("PASS");
    const shown = moved(12, r(1600, 100, 800, 500));
    const v = await verdictOf(name, inputs({ windows: shown }));
    expect(v.status).toBe("FAIL");
    expect(v.actual).toBe("org.example.Unnamed (org.example.Unnamed) window 12 is visible at x 1600, y 100, 800 × 500");
    const minimized = shown.map((w) => (w.id === 12 ? { ...w, onscreen: false } : w));
    expect((await verdictOf(name, inputs({ windows: minimized }))).status).toBe("PASS");
    const leftAlone = inputs({ windows: shown });
    const unnamed = leftAlone.state.workspaces[2]?.windows[0];
    if (unnamed === undefined) throw new Error("no window");
    unnamed.leftAlone = true;
    expect((await verdictOf(name, leftAlone)).status).toBe("PASS");
    const all = inputs({ windows: shown });
    all.state.showingAll = true;
    expect((await verdictOf(name, all)).status).toBe("PASS");
  });

  test("a window off every display breaks on-some-display", async () => {
    const name = "desk.on-some-display";
    expect((await verdictOf(name, inputs())).status).toBe("PASS");
    const lost = [...desk0(), win(50, 800, "com.google.Chrome", r(5000, 5000, 400, 300))];
    const v = await verdictOf(name, inputs({ windows: lost }));
    expect(v.status).toBe("FAIL");
    expect(v.actual).toBe("com.google.Chrome (com.google.Chrome) window 50 is off every display at x 5000, y 5000, 400 × 300");
    // A sliver of 2 pt on a display is off it; a parked window of a hidden workspace is not judged here.
    expect((await verdictOf(name, inputs({ windows: [...desk0(), win(51, 800, null, r(-398, 100, 400, 300))] }))).status).toBe("FAIL");
    expect((await verdictOf(name, inputs({ windows: moved(12, r(9000, 9000, 10, 10)) }))).status).toBe("PASS");
  });

  test("Herdr or T3 Code gone, or a pid whose start time changed, breaks protected-apps-running", async () => {
    const name = "desk.protected-apps-running";
    expect((await verdictOf(name, inputs())).status).toBe("PASS");
    const asked: [number, string][] = [];
    const gone = await verdictOf(name, inputs({ alive: async (pid, lstart) => (asked.push([pid, lstart]), pid !== 710) }));
    expect(asked).toEqual([
      [700, "Tue Nov 24 09:00:00 2026"],
      [710, "Tue Nov 24 09:01:00 2026"],
    ]);
    expect(gone.status).toBe("FAIL");
    expect(gone.actual).toBe("T3 Code (com.t3tools.t3code) pid 710 is not running with its start time Tue Nov 24 09:01:00 2026");
    const restarted = await verdictOf(name, inputs({ alive: async (pid, lstart) => !(pid === 700 && lstart === "Tue Nov 24 09:00:00 2026") }));
    expect(restarted.actual).toContain("Herdr (dev.herdr.app) pid 700");
  });

  test("an owner window of a shown workspace that moved more than 2 pt breaks owner-windows-still, unless its app is in mayMove or the window is the suite's", async () => {
    const name = "desk.owner-windows-still";
    const desk = createDesk();
    expect((await verdictOf(name, inputs(), desk)).status).toBe("PASS");
    expect((await verdictOf(name, inputs({ windows: moved(11, r(41, 61, 800, 500)) }), desk)).status).toBe("PASS");
    const v = await verdictOf(name, inputs({ windows: moved(11, r(46, 61, 800, 500)) }), desk);
    expect(v.status).toBe("FAIL");
    expect(v.actual).toBe("Notes (com.apple.Notes) window 11 moved: x 46, y 61, 800 × 500: x +5 pt");
    // Unmanaged owner windows are judged too: Herdr is in no koko workspace.
    const herdr = createDesk();
    await herdr.check(inputs());
    expect((await verdictOf(name, inputs({ windows: moved(40, r(900, 100, 700, 800)) }), herdr)).status).toBe("FAIL");
    const free = createDesk();
    await free.check(inputs());
    expect((await verdictOf(name, inputs({ windows: moved(11, r(400, 60, 800, 500)), mayMove: ["com.apple.Notes"] }), free)).status).toBe("PASS");
    const suites = createDesk();
    await suites.check(inputs());
    expect((await verdictOf(name, inputs({ windows: moved(13, r(400, 60, 800, 500)), owned: new Set([13]) }), suites)).status).toBe("PASS");
    // koko's own windows are never the owner's: its focus border sits at the normal level and follows the focused window.
    const border = win(90, 800, "dev.diegorv.koko-spaces", r(37, 57, 806, 506));
    const own = createDesk();
    await own.check(inputs({ windows: [...desk0(), border] }));
    expect((await verdictOf(name, inputs({ windows: [...desk0(), { ...border, frame: r(397, 57, 806, 506) }] }), own)).status).toBe("PASS");
    // A hidden workspace's window parks on purpose; parked-not-visible judges it instead.
    const parking = createDesk();
    await parking.check(inputs({ windows: moved(12, r(1600, 100, 800, 500)) }));
    expect((await verdictOf(name, inputs(), parking)).status).toBe("PASS");
  });

  test("failures name windows by app, bundle id and window id, never by title", async () => {
    const i = inputs({
      windows: [...moved(12, r(1600, 100, 800, 500)), win(50, 800, null, r(5000, 5000, 10, 10))],
      alive: async () => false,
    });
    const desk = createDesk();
    await desk.check(inputs());
    const text = JSON.stringify(await desk.check({ ...i, windows: i.windows.map((w) => (w.id === 11 ? { ...w, frame: r(300, 300, 800, 500) } : w)) }));
    expect(text).toContain("FAIL");
    for (const title of i.state.workspaces.flatMap((w) => w.windows).map((w) => w.title)) if (title !== null) expect(text).not.toContain(title);
    expect(text).toContain("Notes (com.apple.Notes) window 11");
    expect(text).toContain("an unknown app (no bundle id) window 50");
  });
});
