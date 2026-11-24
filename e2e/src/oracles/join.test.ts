import { describe, expect, test } from "bun:test";
import { twoDisplays } from "../fixtures/koko-state";
import { join, type MacWindow } from "./join";
import { parseState } from "./state";

// twoDisplays: Notes key 1 (window 11, pid 501), Unnamed key 2 (12, 502), Terminal key 3 (13, 503).
const state = () => parseState(twoDisplays.text);
const mac = (id: number, pid: number, o: Partial<MacWindow> = {}): MacWindow => ({ id, pid, bundle: null, layer: 0, onscreen: true, frame: { x: 40, y: 60, width: 800, height: 500 }, ...o });

describe("oracles/join", () => {
  test("koko windows join macOS windows by windowID", () => {
    const j = join(state(), [mac(13, 503), mac(11, 501), mac(12, 502)]);
    expect([...j.byKey.entries()].map(([k, v]) => [k, v.status, v.mac?.id, v.workspace])).toEqual([
      [1, "joined", 11, 1],
      [3, "joined", 13, 1],
      [2, "joined", 12, 2],
    ]);
    expect(j.unmanaged).toEqual([]);
  });

  test("a window whose pid differs from macOS's is a pid mismatch, and one macOS does not list is missing", () => {
    const j = join(state(), [mac(11, 9999), mac(13, 503)]);
    expect(j.byKey.get(1)?.status).toBe("pid-mismatch");
    expect(j.byKey.get(1)?.mac?.pid).toBe(9999);
    expect(j.byKey.get(2)).toMatchObject({ status: "missing", mac: null });
    expect(j.byKey.get(3)?.status).toBe("joined");
  });

  test("two koko windows with one windowID make the join unsure", () => {
    const s = state();
    const unnamed = s.workspaces[2]?.windows[0];
    if (unnamed === undefined) throw new Error("no window");
    unnamed.windowID = 11;
    const j = join(s, [mac(11, 501), mac(13, 503)]);
    expect(j.byKey.get(1)?.status).toBe("unsure");
    expect(j.byKey.get(2)?.status).toBe("unsure");
    expect(j.byKey.get(3)?.status).toBe("joined");
  });

  test("macOS windows no koko window names are listed as unmanaged", () => {
    const herdr = mac(40, 700, { bundle: "dev.herdr.app" });
    const menuBar = mac(41, 701, { layer: 25 });
    const j = join(state(), [mac(11, 501), herdr, menuBar]);
    expect(j.unmanaged).toEqual([herdr]);
  });
});
