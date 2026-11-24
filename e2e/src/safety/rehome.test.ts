import { describe, expect, test } from "bun:test";
import type { AppKey } from "../drivers/app-catalog";
import { awKey, deskState, FakeDesk, mainKey } from "./fake-desk";
import { notRehomedLine, recordOwnerDesk, runRehome, type RehomeRecord } from "./rehome";

const term = { key: 1, windowID: 11, pid: 501, bundleId: "com.apple.Terminal", app: "Terminal", title: "secret-term-title" };
const code = { key: 41, windowID: 4100, pid: 700, bundleId: "com.microsoft.VSCode", app: "Visual Studio Code", title: "secret-a.swift" };
const chrome = { key: 50, windowID: 5000, pid: 800, bundleId: "com.google.Chrome", app: "Google Chrome", title: "secret-chrome-title" };
const whatsapp = { key: 60, windowID: 6000, pid: 900, bundleId: "net.whatsapp.WhatsApp", app: "WhatsApp", title: "secret-whatsapp" };

const record = (d: FakeDesk) => recordOwnerDesk(d.koko(), d.kh, d.mac.clock);
const rehome = (d: FakeDesk, r: RehomeRecord | null, relaunch: { app: AppKey; bundleId: string }[] = []) => runRehome({ koko: d.koko(), kh: d.kh, clock: d.mac.clock }, r, relaunch);

/** Empties every workspace's windows, as a relaunch that starts from the restored state.json would not. */
function clearWindows(d: FakeDesk): void {
  for (const w of d.state.workspaces) w.windows = [];
}

describe("the re-home record", () => {
  test("the record lists each owner window with workspace name and number, placement, zone number, display, windowID, pid, bundle id and title, and a free frame only for a shown free window", async () => {
    const d = new FakeDesk();
    d.put(1, { ...term, zoneNumber: 1, display: mainKey });
    d.put(3, { ...code, zoneNumber: 2 });
    d.put(2, { ...chrome, frame: { x: 100, y: -900, w: 800, h: 600 } });
    d.put(4, { ...whatsapp, frame: { x: 20000, y: 20000, w: 500, h: 700 } });
    const r = await record(d);
    expect(r).toEqual({
      schema: 1,
      takenAt: new Date(d.mac.clock.now()).toISOString(),
      revision: "68444:13",
      displays: [
        { key: mainKey, shownWorkspace: { id: 1, number: 1, name: "Code" } },
        { key: awKey, shownWorkspace: { id: 2, number: 2, name: "Web" } },
      ],
      windows: [
        { ...pick(term), workspace: { id: 1, number: 1, name: "Code" }, display: mainKey, placement: "zone", zoneNumber: 1, shown: true, freeFrame: null },
        { ...pick(chrome), workspace: { id: 2, number: 2, name: "Web" }, display: awKey, placement: "free", zoneNumber: null, shown: true, freeFrame: { x: 100, y: -900, w: 800, h: 600 } },
        { ...pick(code), workspace: { id: 3, number: 3, name: "Dev" }, display: awKey, placement: "zone", zoneNumber: 2, shown: false, freeFrame: null },
        { ...pick(whatsapp), workspace: { id: 4, number: null, name: "Notes" }, display: awKey, placement: "free", zoneNumber: null, shown: false, freeFrame: null },
      ],
    });
    // Only the shown free window's frame was read: a parked frame is the park point.
    expect(d.sent.filter((a) => a[0] === "kh")).toEqual([["kh", "windows", "frame", "5000"]]);
  });

  test("the record refuses a koko state read from the file", async () => {
    const d = new FakeDesk();
    const fromFile = { state: async () => ({ ...deskState(), source: "file" as const }) };
    await expect(recordOwnerDesk(fromFile, d.kh, d.mac.clock)).rejects.toThrow("state.json");
    expect(d.sent).toEqual([]);
  });
});

describe("re-homing", () => {
  test("a window whose binding survived and already sits where it was gets no command", async () => {
    const d = new FakeDesk();
    d.put(1, { ...term, zoneNumber: 1, display: mainKey });
    d.put(2, { ...chrome, frame: { x: 100, y: -900, w: 800, h: 600 } });
    d.put(3, { ...code, zoneNumber: 2 });
    const r = await record(d);
    const out = await rehome(d, r);
    expect(d.mutations()).toEqual([]);
    expect(d.sent.filter((a) => a[2] === "set-frame")).toEqual([]);
    expect(out.notRehomed).toEqual([]);
  });

  test("a window in another workspace is sent back with koko send <number> --window <key>, and an unnumbered workspace with id:<n> when its name still matches", async () => {
    const d = new FakeDesk();
    d.put(3, { ...code });
    d.put(4, { ...whatsapp });
    const r = await record(d);
    clearWindows(d);
    d.put(2, { ...code });
    d.put(2, { ...whatsapp });
    const out = await rehome(d, r);
    expect(d.mutations()).toEqual(["send 3 --window 41", "send id:4 --window 60"]);
    expect(out.notRehomed).toEqual([]);
    expect(out.teardown).toContain('send Visual Studio Code window 41 to "Dev": done');

    // The unnumbered workspace was renamed: its id now names another workspace, so nothing is sent.
    const renamed = new FakeDesk();
    renamed.put(4, { ...whatsapp });
    const r2 = await record(renamed);
    clearWindows(renamed);
    renamed.ws(4).name = "Scratch";
    renamed.put(2, { ...whatsapp });
    const out2 = await rehome(renamed, r2);
    expect(renamed.mutations()).toEqual([]);
    expect(out2.notRehomed).toEqual(["WhatsApp: want free in Notes, have free in Web (workspace Notes not found)"]);
  });

  test("a zoned window on a shown workspace goes back with koko zone <n> --window <key>", async () => {
    const d = new FakeDesk();
    d.put(1, { ...term, zoneNumber: 1, display: mainKey });
    const r = await record(d);
    clearWindows(d);
    d.put(1, { ...term, display: mainKey });
    const out = await rehome(d, r);
    expect(d.mutations()).toEqual(["zone 1 --window 1"]);
    expect(out.notRehomed).toEqual([]);
  });

  test("a zoned window of a hidden workspace is put back by switching that workspace onto its recorded display, zoning it, and switching the display back", async () => {
    const d = new FakeDesk();
    d.put(3, { ...code, zoneNumber: 2 });
    const r = await record(d);
    clearWindows(d);
    d.put(3, { ...code });
    const out = await rehome(d, r);
    expect(d.mutations()).toEqual([`switch 3 --display ${awKey}`, "zone 2 --window 41", `switch 2 --display ${awKey}`]);
    expect(out.notRehomed).toEqual([]);
  });

  test("a send that a seat already puts in the recorded zone gets no zone command", async () => {
    const d = new FakeDesk();
    d.put(3, { ...code, zoneNumber: 2 });
    const r = await record(d);
    clearWindows(d);
    d.put(2, { ...code });
    d.seats.push({ bundleId: code.bundleId, wsId: 3, zone: 2 });
    const out = await rehome(d, r);
    expect(d.mutations()).toEqual(["send 3 --window 41"]);
    expect(out.notRehomed).toEqual([]);
  });

  test("a free window on a shown workspace gets its recorded frame through AX when it is more than 2 pt off, and none when it is within 2 pt", async () => {
    const want = { x: 100, y: -900, w: 800, h: 600 };
    const off = new FakeDesk();
    off.put(2, { ...chrome, frame: want });
    const r = await record(off);
    off.frames.set(chrome.windowID, { ...want, x: 103 });
    const out = await rehome(off, r);
    expect(off.sent.filter((a) => a[2] === "set-frame")).toEqual([["kh", "windows", "set-frame", "5000", "100", "-900", "800", "600"]]);
    expect(off.frames.get(chrome.windowID)).toEqual(want);
    expect(out.notRehomed).toEqual([]);

    const near = new FakeDesk();
    near.put(2, { ...chrome, frame: want });
    const r2 = await record(near);
    near.frames.set(chrome.windowID, { ...want, x: 101.5, h: 598 });
    expect((await rehome(near, r2)).notRehomed).toEqual([]);
    expect(near.sent.filter((a) => a[2] === "set-frame")).toEqual([]);
  });

  test("a relaunched app's window joins by bundle id and title when its windowID is gone, a single-window app joins by bundle id alone, and two candidates leave it unmatched", async () => {
    const d = new FakeDesk();
    d.put(1, { ...code, zoneNumber: 2, display: mainKey });
    d.put(1, { ...code, key: 42, windowID: 4200, title: "secret-b.swift", zoneNumber: 1, display: mainKey });
    d.put(4, { ...whatsapp });
    const r = await record(d);
    clearWindows(d);
    // The relaunched apps: new pids and window ids, every window in Web.
    d.put(2, { ...code, key: 141, windowID: 14100, pid: 1700 });
    d.put(2, { ...code, key: 142, windowID: 14200, pid: 1700, title: "secret-b.swift" });
    d.put(2, { ...code, key: 143, windowID: 14300, pid: 1700, title: "secret-b.swift" });
    d.put(2, { ...whatsapp, key: 160, windowID: 16000, pid: 1900, title: "WhatsApp (3)" });
    const out = await rehome(d, r, [
      { app: "vscode", bundleId: code.bundleId },
      { app: "whatsapp", bundleId: whatsapp.bundleId },
    ]);
    expect(d.mutations()).toEqual(["send 1 --window 141", "send id:4 --window 160", "zone 2 --window 141"]);
    expect(out.teardown).toContain("info: WhatsApp joined by app (title changed)");
    expect(out.teardown).toContain("info: WhatsApp kept the frame it reopened at");
    expect(out.notRehomed).toEqual(["Visual Studio Code: want zone 1 of Code, have two windows like it (two candidates)"]);
  });

  test("a window of an app the suite did not relaunch whose windowID is gone is unmatched as window gone", async () => {
    const d = new FakeDesk();
    d.put(1, { ...term, zoneNumber: 1, display: mainKey });
    const r = await record(d);
    clearWindows(d);
    d.put(2, { ...term, key: 2, windowID: 12 });
    const out = await rehome(d, r);
    expect(d.mutations()).toEqual([]);
    expect(out.notRehomed).toEqual(["Terminal: want zone 1 of Code, have no window (window gone)"]);
  });

  test("each display shows the workspace it showed in the record at the end, with --display on every switch", async () => {
    const d = new FakeDesk();
    d.put(1, { ...term, zoneNumber: 1, display: mainKey });
    const r = await record(d);
    const [m, aw] = d.state.displays;
    if (m === undefined || aw === undefined) throw new Error("two displays");
    m.activeWorkspace = 4;
    aw.activeWorkspace = 3;
    await rehome(d, r);
    expect(d.mutations()).toEqual([`switch 1 --display ${mainKey}`, `switch 2 --display ${awKey}`]);
    expect(d.state.displays.map((x) => [x.id, x.activeWorkspace])).toEqual([
      [mainKey, 1],
      [awKey, 2],
    ]);

    // A switch koko refuses, and a recorded workspace that is gone, are leftovers too.
    const left = new FakeDesk();
    const r2 = await record(left);
    const [m2, aw2] = left.state.displays;
    if (m2 === undefined || aw2 === undefined) throw new Error("two displays");
    m2.activeWorkspace = 4;
    aw2.activeWorkspace = 3;
    left.ws(2).name = "Gone";
    left.refuse = (args) => (args[0] === "switch" ? { code: "refused", message: "The display is busy", exit: 4 } : null);
    const out = await rehome(left, r2);
    expect(left.mutations()).toEqual([`switch 1 --display ${mainKey}`]);
    expect(out.other).toEqual([`display ${mainKey}: want "Code" shown, have "Notes" shown (koko refused: The display is busy)`, `display ${awKey}: want "Web" shown, have "Dev" shown (workspace Web not found)`]);
    expect(out.teardown).toContain(`info: display ${awKey}: workspace Web not found, left as it is`);
  });

  test("a refused command lists that window with koko's message and re-homing goes on; not_trusted stops it and lists the rest", async () => {
    const setup = async () => {
      const d = new FakeDesk();
      d.put(1, { ...term, zoneNumber: 1, display: mainKey });
      d.put(1, { ...code, zoneNumber: 2, display: mainKey });
      const r = await record(d);
      clearWindows(d);
      d.put(1, { ...term, display: mainKey });
      d.put(1, { ...code, display: mainKey });
      return { d, r };
    };
    const refused = await setup();
    refused.d.refuse = (args) => (args[0] === "zone" && args.at(-1) === "1" ? { code: "refused", message: "Zone 1 is held", exit: 4 } : null);
    const out = await rehome(refused.d, refused.r);
    expect(refused.d.mutations()).toEqual(["zone 1 --window 1", "zone 2 --window 41"]);
    expect(out.notRehomed).toEqual(["Terminal: want zone 1 of Code, have free in Code (koko refused: Zone 1 is held)"]);

    const stopped = await setup();
    stopped.d.refuse = () => ({ code: "not_trusted", message: "koko lost Accessibility", exit: 4 });
    const out2 = await rehome(stopped.d, stopped.r);
    expect(stopped.d.mutations()).toEqual(["zone 1 --window 1"]);
    expect(out2.notRehomed).toEqual([
      "Terminal: want zone 1 of Code, have free in Code (koko stopped answering)",
      "Visual Studio Code: want zone 2 of Code, have free in Code (koko stopped answering)",
    ]);

    // A refusal before the stop keeps its window and koko's message.
    const both = await setup();
    both.d.refuse = (args) =>
      args[0] !== "zone" ? null : args.at(-1) === "1" ? { code: "refused", message: "Zone 1 is held", exit: 4 } : { code: "not_trusted", message: "koko lost Accessibility", exit: 4 };
    const out3 = await rehome(both.d, both.r);
    expect(both.d.mutations()).toEqual(["zone 1 --window 1", "zone 2 --window 41"]);
    expect(out3.notRehomed).toEqual([
      "Terminal: want zone 1 of Code, have free in Code (koko refused: Zone 1 is held)",
      "Visual Studio Code: want zone 2 of Code, have free in Code (koko stopped answering)",
    ]);
  });

  test("koko going down on the read after the steps lists every joined window and display as koko stopped answering", async () => {
    const d = new FakeDesk();
    d.put(1, { ...term, zoneNumber: 1, display: mainKey });
    const r = await record(d);
    clearWindows(d);
    d.put(1, { ...term, display: mainKey });
    // The zone lands; then koko is going and `koko state` falls back to state.json.
    d.refuse = () => {
      d.state.source = "file";
      return null;
    };
    const out = await rehome(d, r);
    expect(d.mutations()).toEqual(["zone 1 --window 1"]);
    expect(out.teardown).toContain("the check after re-homing: koko stopped answering: koko state fell back to state.json");
    expect(out.notRehomed).toEqual(["Terminal: want zone 1 of Code, have unknown (koko stopped answering)"]);
    expect(out.other).toEqual([`display ${mainKey}: want "Code" shown, have unknown (koko stopped answering)`, `display ${awKey}: want "Web" shown, have unknown (koko stopped answering)`]);
  });

  test("a window recorded free that a seat zoned on its send still differs", async () => {
    const d = new FakeDesk();
    d.put(4, { ...whatsapp });
    const r = await record(d);
    clearWindows(d);
    d.put(2, { ...whatsapp });
    d.seats.push({ bundleId: whatsapp.bundleId, wsId: 1, zone: 1 });
    // Notes has no zones, so the seat sits in Code: re-record the window as free in Code.
    const inCode = { ...r, windows: r.windows.map((w) => ({ ...w, workspace: { id: 1, number: 1, name: "Code" } })) };
    const out = await rehome(d, inCode);
    expect(d.mutations()).toEqual(["send 1 --window 60"]);
    expect(out.notRehomed).toEqual(["WhatsApp: want free in Code, have zone 1 of Code (still differs after re-homing)"]);
  });

  test("the 90 s cap counts the waits for koko and the apps, and lists what is left when it runs out", async () => {
    const d = new FakeDesk();
    d.put(3, { ...code });
    d.put(1, { ...term, zoneNumber: 1, display: mainKey });
    const r = await record(d);
    clearWindows(d);
    d.put(2, { ...code });
    d.put(2, { ...term });
    // WhatsApp never shows a window: its wait takes its 25 s. The first send then takes 70 s on re-homing's
    // clock (the proc's clock would time the send out).
    let late = 0;
    const clock = { now: () => d.mac.clock.now() + late, sleep: d.mac.clock.sleep.bind(d.mac.clock) };
    d.refuse = () => {
      late += 70_000;
      return null;
    };
    const out = await runRehome({ koko: d.koko(), kh: d.kh, clock }, r, [{ app: "whatsapp", bundleId: whatsapp.bundleId }]);
    expect(d.mutations()).toEqual(["send 1 --window 1"]);
    expect(out.teardown).toContain("WhatsApp showed no window in koko; its windows are skipped");
    expect(out.teardown).toContain("re-homing ran out of its 90 s with 4 steps left");
    expect(out.notRehomed).toEqual([
      "Terminal: want zone 1 of Code, have free in Code (re-homing ran out of its 90 s)",
      "Visual Studio Code: want free in Dev, have free in Web (re-homing ran out of its 90 s)",
    ]);
  });

  test("a frame that does not hold still after its write is reported as did not settle", async () => {
    const d = new FakeDesk();
    const want = { x: 100, y: -900, w: 800, h: 600 };
    d.put(2, { ...chrome, frame: want });
    const r = await record(d);
    d.frames.set(chrome.windowID, { ...want, x: 300 });
    // After the write the app keeps moving the window: no two reads agree.
    let moves = 0;
    const setFrame = d.kh.setFrame;
    d.kh.setFrame = async (id, rect) => {
      const at = await setFrame(id, rect);
      const frame = d.kh.frame;
      d.kh.frame = async (fid) => ({ ...(await frame(fid)), frame: { ...want, x: 400 + 10 * moves++ } });
      return at;
    };
    const out = await rehome(d, r);
    expect(out.teardown).toContain("put Google Chrome window 50 back at 100,-900 800×600: did not settle");
    expect(out.notRehomed).toHaveLength(1);
  });

  test("windows that still differ after the steps become ownerWindowsNotRehomed lines with app, want, have and reason, and no title", async () => {
    expect(notRehomedLine({ app: "Visual Studio Code", want: "zone 2 of Dev", have: "free in Web", reason: "koko refused: no" })).toBe("Visual Studio Code: want zone 2 of Dev, have free in Web (koko refused: no)");
    const d = new FakeDesk();
    d.put(2, { ...chrome, frame: { x: 100, y: -900, w: 800, h: 600 } });
    const r = await record(d);
    // The app holds its frame: the write lands, and AX reads the old frame again.
    d.frames.set(chrome.windowID, { x: 300, y: -900, w: 800, h: 600 });
    const setFrame = d.kh.setFrame;
    d.kh.setFrame = async (id, rect) => {
      await setFrame(id, rect);
      d.frames.set(id, { x: 300, y: -900, w: 800, h: 600 });
      return { x: 300, y: -900, w: 800, h: 600 };
    };
    const out = await rehome(d, r);
    expect(out.notRehomed).toEqual(["Google Chrome: want free in Web at 100,-900 800×600, have free in Web at 300,-900 800×600 (still differs after re-homing)"]);
    for (const line of [...out.notRehomed, ...out.teardown]) expect(line).not.toContain("secret");
  });

  test("no record gives one leftover line and no command", async () => {
    const d = new FakeDesk();
    d.put(1, { ...term, display: mainKey });
    expect(await rehome(d, null)).toEqual({ teardown: [], notRehomed: ["no re-home record"], other: [] });
    expect(d.sent).toEqual([]);
  });
});

function pick(w: { windowID: number; pid: number; bundleId: string; title: string; app: string }) {
  return { windowID: w.windowID, pid: w.pid, bundleId: w.bundleId, title: w.title, app: w.app };
}
