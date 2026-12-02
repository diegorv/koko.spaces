import { describe, expect, test } from "bun:test";
import { fileArrangementA, liveArrangementA, showAll, twoDisplays } from "../fixtures/koko-state";
import { activeVariant, ContractDrift, mainDisplay, parseState, shownWorkspace, windowByKey, windowsOf, workspaceByName, workspaceByNumber, zoneByNumber } from "./state";

const macBook = "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0";
const aw = "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0";

/** The fixture as an object, changed by `edit`, back to text. */
function edited(text: string, edit: (o: Record<string, any>) => void): string {
  const o = JSON.parse(text) as Record<string, any>;
  edit(o);
  return JSON.stringify(o);
}

function driftOf(text: string): string {
  try {
    parseState(text);
  } catch (e) {
    expect(e).toBeInstanceOf(ContractDrift);
    return (e as Error).message;
  }
  throw new Error("parseState did not throw");
}

describe("oracles/state", () => {
  test("the live fixture parses to schema 11 with source, revision, focused display, workspace numbers, window keys, window ids, pids, visibility and zone numbers", () => {
    const s = parseState(liveArrangementA.text);
    expect(s.schemaVersion).toBe(11);
    expect(s.source).toBe("live");
    expect(s.revision).toBe("68444:13");
    expect(s.pid).toBe(68444);
    expect(s.trust).toBe("trusted");
    expect(s.ready).toBe(true);
    expect(s.focusedDisplay).toBe(aw);
    expect(s.displays.map((d) => [d.id, d.isMain, d.activeWorkspace, d.activeWorkspaceNumber])).toEqual([
      [macBook, true, 1, 1],
      [aw, false, 2, 2],
    ]);
    expect(s.displays[1]?.visibleFrame).toEqual({ x: -242, y: -1050, width: 1920, height: 1050 });
    expect(s.workspaces.map((ws) => ws.preferredDisplay)).toEqual([null, null]);
    const [w] = s.workspaces[0]?.windows ?? [];
    expect(w).toEqual({ app: "Terminal", bundleId: "com.apple.Terminal", display: macBook, visibility: "shown", title: "~", placement: "zone", zone: 1, zoneNumber: 1, key: 1, windowID: 11, pid: 501, leftAlone: false });
    expect(s.workspaces[0]?.zones.map((z) => [z.id, z.number, z.display, z.x, z.width])).toEqual([
      [1, 1, macBook, 0, 0.5],
      [2, 2, macBook, 0.5, 0.5],
    ]);
    expect(s.workspaces[1]?.variants).toEqual([{ active: true, name: "Variant 1", number: 1, zones: [] }]);
    expect(s.workspaces.map((ws) => ws.waiting)).toEqual([[], []]);
  });

  test("a workspace's waiting places parse with app, bundle id and title, app and title null when unknown", () => {
    const place = { app: null, bundleId: "com.apple.TextEdit", title: null };
    const named = { app: "Terminal", bundleId: "com.apple.Terminal", title: "~" };
    const s = parseState(edited(liveArrangementA.text, (o) => (o.workspaces[1].waiting = [named, place])));
    expect(s.workspaces[1]?.waiting).toEqual([named, place]);
  });

  test("the file fixture parses with null revision, pid, trust and focused display", () => {
    const s = parseState(fileArrangementA.text);
    expect([s.source, s.revision, s.pid, s.trust, s.focusedDisplay, s.ready]).toEqual(["file", null, null, null, null, true]);
    // The other file-source fixtures parse too: a hidden workspace's zones have no display, show all is on.
    const two = parseState(twoDisplays.text);
    expect(two.workspaces.map((ws) => [ws.name, ws.number])).toEqual([
      ["Code", 1],
      ["Empty", 2],
      ["Overflow", null],
    ]);
    expect(two.workspaces[2]?.zones[0]?.display).toBeNull();
    expect(two.workspaces[2]?.windows[0]?.app).toBeNull();
    expect(two.workspaces[0]?.zones[1]?.accordion).toBe("vertical");
    expect(two.workspaces[0]?.zones[1]?.apps).toEqual(["com.apple.Terminal", "com.apple.Notes"]);
    const all = parseState(showAll.text);
    expect(all.showingAll).toBe(true);
    expect(all.workspaces[0]?.windows[0]?.leftAlone).toBe(true);
  });

  test("an unsupported schema version, a missing key or a wrong type throws ContractDrift naming the key path", () => {
    expect(driftOf(edited(liveArrangementA.text, (o) => (o.schemaVersion = 5)))).toContain("schemaVersion 5");
    expect(driftOf(edited(twoDisplays.text, (o) => delete o.workspaces[0].preferredDisplay))).toContain("workspaces[0].preferredDisplay is missing");
    expect(driftOf(edited(twoDisplays.text, (o) => (o.workspaces[2].windows[0].visibility = "maybe")))).toContain("workspaces[2].windows[0].visibility");
    expect(driftOf(edited(twoDisplays.text, (o) => delete o.workspaces[2].windows[0].windowID))).toContain("workspaces[2].windows[0].windowID is missing");
    expect(driftOf(edited(twoDisplays.text, (o) => (o.workspaces[0].windows[1].pid = "503")))).toContain("workspaces[0].windows[1].pid");
    expect(driftOf(edited(liveArrangementA.text, (o) => (o.displays[1].visibleFrame.y = null)))).toContain("displays[1].visibleFrame.y");
    expect(driftOf(edited(liveArrangementA.text, (o) => (o.trust = "maybe")))).toContain("trust");
    expect(driftOf(edited(liveArrangementA.text, (o) => (o.workspaces[0].zones[0].accordion = "diagonal")))).toContain("workspaces[0].zones[0].accordion");
    expect(driftOf(edited(twoDisplays.text, (o) => delete o.workspaces[1].waiting))).toContain("workspaces[1].waiting is missing");
    expect(driftOf(edited(twoDisplays.text, (o) => (o.workspaces[0].waiting = [{ app: null, title: null }])))).toContain("workspaces[0].waiting[0].bundleId is missing");
    expect(driftOf("not json")).toContain("not JSON");
    // Unknown keys are ignored.
    expect(parseState(edited(liveArrangementA.text, (o) => (o.newKey = { any: 1 }))).revision).toBe("68444:13");
  });

  test("queries find the workspace a display shows, a window by key, a zone by number and the active variant", () => {
    const s = parseState(twoDisplays.text);
    expect(mainDisplay(s)?.id).toBe("37D8832A-2D66-02CA-B9F7-8F30A301B230#0");
    // activeWorkspace is an id: the side display shows id 3, which is number 2.
    expect(shownWorkspace(s, "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21#0")?.name).toBe("Empty");
    expect(shownWorkspace(s, "nope#0")).toBeUndefined();
    expect(workspaceByNumber(s, 2)?.id).toBe(3);
    expect(workspaceByName(s, "overflow")?.id).toBe(2);
    expect(windowByKey(s, 3)?.bundleId).toBe("com.apple.Terminal");
    expect(windowByKey(s, 9)).toBeUndefined();
    expect(windowsOf(s, "com.apple.Notes").map((w) => w.key)).toEqual([1]);
    const code = workspaceByNumber(s, 1);
    if (code === undefined) throw new Error("no workspace 1");
    // A window's `zone` is the zone's id; the number is its place in layout order.
    expect(zoneByNumber(code, 2)?.id).toBe(windowByKey(s, 3)?.zone ?? -1);
    expect(zoneByNumber(code, 3)).toBeUndefined();
    const all = parseState(showAll.text);
    const ws = all.workspaces[0];
    if (ws === undefined) throw new Error("no workspace");
    expect(activeVariant(ws)?.name).toBe("Wide");
  });
});
