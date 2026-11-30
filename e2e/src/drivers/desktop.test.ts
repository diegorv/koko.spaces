import { describe, expect, test } from "bun:test";
import { existsSync, mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { classify } from "../core/guard";
import type { Proc, ProcLogRecord, RunResult } from "../core/proc";
import { allowedVerbs, createDesktop, DesktopError, DesktopHarnessBug, parseMenu } from "./desktop";
import type { KhDisplay } from "./kh-types";

/** Every argv a fake Proc in this file received. */
const received: string[][] = [];

type Answer = { exit: number; envelope?: unknown };
const ok = (command: string, data: unknown): Answer => ({ exit: 0, envelope: { version: "2.6", ok: true, command, data } });
const err = (command: string, code: string, retry: "safe" | "unsafe" | null): Answer => ({
  exit: 1,
  envelope: { version: "2.6", ok: false, command, error: { code, message: code.toLowerCase(), disposition: retry === null ? undefined : { delivery: retry === "safe" ? "not_delivered" : "uncertain", retry } } },
});

function setup(answer: (args: string[], n: number) => Answer) {
  const calls: string[][] = [];
  const log: ProcLogRecord[] = [];
  const proc: Proc = {
    spawned: 0,
    async run(argv) {
      received.push(argv);
      calls.push(argv.slice(1));
      const a = answer(argv.slice(1), calls.length);
      log.push({ argv, exit: a.exit, ms: 1, timedOut: false });
      const r: RunResult = { argv, exit: a.exit, signal: null, stdout: a.envelope === undefined ? "" : `${JSON.stringify(a.envelope)}\n`, stderr: "", ms: 1, timedOut: false };
      return r;
    },
    start() {
      throw new Error("agent-desktop runs no long-lived child");
    },
  };
  const runsDir = mkdtempSync(join(tmpdir(), "desktop-"));
  const displays: KhDisplay[] = [
    { cgId: 1, uuid: "M", main: true, name: "Built-in", frame: { x: 0, y: 0, w: 1470, h: 956 }, visible: { x: 0, y: 33, w: 1470, h: 923 } },
    { cgId: 2, uuid: "A", main: false, name: "AW2724HF", frame: { x: -242, y: -1080, w: 1920, h: 1080 }, visible: { x: -242, y: -1050, w: 1920, h: 1050 } },
  ];
  const desktop = createDesktop({ proc, runsDir, runId: "r1" });
  return { desktop, calls, log, runsDir, displays };
}

/** A build panel snapshot whose refs carry `id`. */
const panelTree = (id: string) => ({
  tree: {
    role: "application",
    name: "koko.spaces",
    children: [
      {
        role: "window",
        name: "Build mode",
        children: [
          { ref_id: `@${id}:e1`, role: "button", name: "New variant…" },
          { ref_id: `@${id}:e2`, role: "button", name: "Done" },
        ],
      },
      { role: "window", name: "New workspace", children: [{ ref_id: `@${id}:e3`, role: "button", name: "Done" }] },
    ],
  },
});

const menuTree = {
  tree: {
    role: "menu",
    name: "koko.spaces, 1",
    children: [
      { ref_id: "@m1:e1", role: "menuitem", name: "Mail · 1 window", shortcut: "ctrl+alt+cmd+1" },
      { ref_id: "@m1:e2", role: "menuitem", name: "Workspace 2 · 2 windows    on Alienware", shortcut: "ctrl+alt+cmd+2" },
      { ref_id: "@m1:e3", role: "menuitem", name: "Workspace 4 · empty", shortcut: "ctrl+alt+cmd+4" },
      { ref_id: "@m1:e4", role: "menuitem", name: "Plan Q1 · 1 window    on Built-in" },
      { ref_id: "@m1:e5", role: "menuitem", name: "New Workspace" },
      { role: "menuitem", name: "Workspace 2 · on Alienware" },
      { ref_id: "@m1:e6", role: "menuitem", name: "Arrange on Screen…", shortcut: "ctrl+alt+cmd+m" },
      { ref_id: "@m1:e7", role: "menuitem", name: "Rename…" },
      { ref_id: "@m1:e8", role: "menuitem", name: "Delete…" },
      { ref_id: "@m1:e13", role: "menuitem", name: "Show All Windows" },
      {
        ref_id: "@m1:e9",
        role: "menuitem",
        name: "Debug",
        children: [
          { role: "menuitem", name: "Tracked windows" },
          { ref_id: "@m1:e10", role: "menuitem", name: "com.google.Chrome · Secret · plan · 408394 · Workspace 1" },
          { ref_id: "@m1:e11", role: "menuitem", name: "net.whatsapp.WhatsApp · (no title) · 77 · Mail" },
        ],
      },
      { ref_id: "@m1:e12", role: "menuitem", name: "Quit koko.spaces" },
    ],
  },
};

async function thrown(p: Promise<unknown>): Promise<Error> {
  try {
    await p;
  } catch (e) {
    return e as Error;
  }
  throw new Error("did not throw");
}

describe("drivers/desktop", () => {
  test("every agent-desktop argv is one of snapshot, find, click, screenshot, status or list-displays, and none has --headed", async () => {
    let snaps = 0;
    const h = setup((args) => {
      if (args[0] === "snapshot") return ok("snapshot", args.includes("menu-bar-extras") ? menuTree : panelTree(`s${++snaps}`));
      if (args[0] === "list-displays") return ok("list-displays", [{ id: "1", is_primary: true, scale: 2, bounds: { x: 0, y: 0, width: 1470, height: 956 } }]);
      if (args[0] === "status") return ok("status", { accessibility: "granted", screen_recording: "granted", automation: "unknown" });
      return ok(args[0] as string, { matches: [] });
    });
    await h.desktop.menu();
    await h.desktop.panel("Build mode");
    await h.desktop.press("Done", "Build mode");
    await h.desktop.find({ role: "button", name: "Done", exact: true, first: true });
    await h.desktop.shot("day01-c4", h.displays[0] as KhDisplay);
    await h.desktop.dockItem("GitHub Desktop");
    expect(await h.desktop.status()).toEqual({ accessibility: "granted", screenRecording: "granted", automation: "unknown" });
    expect(allowedVerbs).toEqual(["snapshot", "find", "click", "screenshot", "status", "list-displays"]);
    for (const argv of h.calls) {
      expect(allowedVerbs).toContain(argv[0] as (typeof allowedVerbs)[number]);
      expect(argv.some((a) => a.startsWith("--head"))).toBe(false);
    }
    expect(h.calls).toContainEqual(["snapshot", "--app", "koko.spaces", "--surface", "menu-bar-extras", "-i"]);
    expect(h.calls).toContainEqual(["find", "--app", "koko.spaces", "--role", "button", "--name", "Done", "--exact", "--first"]);
    // An input verb cannot be asked for: the driver has no method that builds one.
    expect(Object.keys(h.desktop).sort()).toEqual(["dockItem", "find", "menu", "panel", "press", "shot", "status"]);
  });

  test("press clicks only a ref from a koko.spaces snapshot of this call, re-snapshots once on STALE_REF and repeats only retry-safe errors, at most twice", async () => {
    // A stale ref: one fresh snapshot, then the click of its ref.
    let snaps = 0;
    let clicks = 0;
    const stale = setup((args) => {
      if (args[0] === "snapshot") return ok("snapshot", panelTree(`s${++snaps}`));
      clicks++;
      return clicks === 1 ? err("click", "STALE_REF", "safe") : ok("click", {});
    });
    await stale.desktop.press("Done", "Build mode");
    expect(stale.calls).toEqual([
      ["snapshot", "--app", "koko.spaces", "-i"],
      ["click", "@s1:e2"],
      ["snapshot", "--app", "koko.spaces", "-i"],
      ["click", "@s2:e2"],
    ]);

    // A second STALE_REF is not re-snapshotted again.
    snaps = 0;
    const twice = setup((args) => (args[0] === "snapshot" ? ok("snapshot", panelTree(`t${++snaps}`)) : err("click", "STALE_REF", "safe")));
    expect(((await thrown(twice.desktop.press("Done", "Build mode"))) as DesktopError).code).toBe("STALE_REF");
    expect(twice.calls.filter((c) => c[0] === "snapshot")).toHaveLength(2);

    // Retry-safe errors repeat at most twice, so three clicks in all.
    snaps = 0;
    const busy = setup((args) => (args[0] === "snapshot" ? ok("snapshot", panelTree(`b${++snaps}`)) : err("click", "APP_UNRESPONSIVE", "safe")));
    expect(((await thrown(busy.desktop.press("Done", "Build mode"))) as DesktopError).code).toBe("APP_UNRESPONSIVE");
    expect(busy.calls.filter((c) => c[0] === "click")).toHaveLength(3);

    // An error that may have been delivered is never repeated.
    const unsafe = setup((args) => (args[0] === "snapshot" ? ok("snapshot", panelTree("u")) : err("click", "TIMEOUT", "unsafe")));
    expect(((await thrown(unsafe.desktop.press("Done", "Build mode"))) as DesktopError).code).toBe("TIMEOUT");
    expect(unsafe.calls.filter((c) => c[0] === "click")).toHaveLength(1);

    // The ref is the one inside the named window, never the same name in another window.
    const other = setup((args) => (args[0] === "snapshot" ? ok("snapshot", panelTree("o")) : ok("click", {})));
    await other.desktop.press("Done", "New workspace");
    expect(other.calls.at(-1)).toEqual(["click", "@o:e3"]);
    // No such control, or no such window: nothing is clicked.
    const none = setup((args) => (args[0] === "snapshot" ? ok("snapshot", panelTree("n")) : ok("click", {})));
    expect(await thrown(none.desktop.press("Cancel", "Build mode"))).toBeInstanceOf(DesktopError);
    expect(await thrown(none.desktop.press("Done", "Settings"))).toBeInstanceOf(DesktopError);
    expect(none.calls.filter((c) => c[0] === "click")).toEqual([]);
    // Exit 2 is an argument error: a harness bug.
    const bug = setup(() => ({ exit: 2 }));
    expect(await thrown(bug.desktop.panel("Build mode"))).toBeInstanceOf(DesktopHarnessBug);
  });

  test("menu rows parse as name, window count (empty reads 0) and display, with the number taken from the shortcut", () => {
    const m = parseMenu(menuTree);
    expect(m.workspaces).toEqual([
      { name: "Mail", windows: 1, number: 1, display: null },
      { name: "Workspace 2", windows: 2, number: 2, display: "Alienware" },
      { name: "Workspace 4", windows: 0, number: 4, display: null },
      { name: "Plan Q1", windows: 1, number: null, display: "Built-in" },
    ]);
  });

  test("the section parses as its workspace, its display and its rows, Delete… among them, with no Delete Workspace submenu", () => {
    const m = parseMenu(menuTree);
    expect(m.section).toEqual({ workspace: "Workspace 2", display: "Alienware", rows: ["Arrange on Screen…", "Rename…", "Delete…"] });
    expect(m.deleteSubmenu).toBe(false);
  });

  test("press with a group clicks the control of that name inside the named group only, as the ↕ segment of Zone 2", async () => {
    const pickers = {
      tree: {
        role: "window",
        name: "Build mode",
        children: ["Zone 1", "Zone 2"].map((zone, z) => ({
          role: "radiogroup",
          name: zone,
          children: ["Off", "↔", "↕"].map((seg, i) => ({ ref_id: `@p:z${z + 1}s${i}`, role: "radiobutton", name: seg })),
        })),
      },
    };
    const h = setup((args) => (args[0] === "snapshot" ? ok("snapshot", pickers) : ok("click", {})));
    await h.desktop.press("↕", "Build mode", "Zone 2");
    await h.desktop.press("↔", "Build mode", "Zone 1");
    expect(h.calls.filter((c) => c[0] === "click")).toEqual([["click", "@p:z2s2"], ["click", "@p:z1s1"]]);
    expect(await thrown(h.desktop.press("↕", "Build mode", "Zone 3"))).toBeInstanceOf(DesktopError);
  });

  test("the status item's AX label is read from the same snapshot, app name first", () => {
    expect(parseMenu(menuTree).labels).toEqual(["koko.spaces, 1"]);
    expect(parseMenu({ tree: { role: "group", children: [{ role: "menuitem", name: "koko.spaces, 1 | 2" }, { role: "menuitem", name: "Workspace 1 · 1 window" }] } }).labels).toEqual(["koko.spaces, 1 | 2"]);
    expect(parseMenu(null).labels).toEqual([]);
  });

  test("section rows nested under the header parse the same, a menu with no header has no section, and a Delete Workspace submenu is seen", () => {
    const nested = {
      tree: {
        role: "menu",
        children: [
          {
            role: "menuitem",
            name: "Mail · on Built-in",
            children: [
              {
                role: "menu",
                children: [
                  { ref_id: "@m1:e6", role: "menuitem", name: "Rename…" },
                  { ref_id: "@m1:e7", role: "menuitem", name: "Delete…" },
                ],
              },
            ],
          },
        ],
      },
    };
    expect(parseMenu(nested).section).toEqual({ workspace: "Mail", display: "Built-in", rows: ["Rename…", "Delete…"] });
    expect(parseMenu(nested).workspaces).toEqual([]);
    const stale = {
      tree: {
        role: "menu",
        children: [
          { role: "menuitem", name: "Delete…" },
          { role: "menuitem", name: "Delete Workspace", children: [{ role: "menuitem", name: "Workspace 1" }] },
        ],
      },
    };
    expect(parseMenu(stale).section).toBeNull();
    expect(parseMenu(stale).deleteSubmenu).toBe(true);
    expect(parseMenu(stale).workspaces).toEqual([]);
  });

  test("Debug rows keep app, window id and workspace name, and no title reaches the report or the harness log", async () => {
    const h = setup(() => ok("snapshot", menuTree));
    const m = await h.desktop.menu();
    expect(m.tracked).toEqual([
      { app: "com.google.Chrome", windowID: 408394, workspace: "Workspace 1" },
      { app: "net.whatsapp.WhatsApp", windowID: 77, workspace: "Mail" },
    ]);
    const out = JSON.stringify(m);
    expect(out).not.toContain("Secret");
    expect(out).not.toContain("(no title)");
    // The harness log holds argv and exits only, never agent-desktop's output.
    expect(JSON.stringify(h.log)).not.toContain("Secret");
  });

  test("a screenshot goes to the run's shots folder under Application Support, with the display's list-displays index", async () => {
    const h = setup((args) =>
      args[0] === "list-displays"
        ? ok("list-displays", [
            { id: "1", is_primary: true, scale: 2, bounds: { x: 0, y: 0, width: 1470, height: 956 } },
            { id: "2", is_primary: false, scale: 1, bounds: { x: -242, y: -1080, width: 1920, height: 1080 } },
          ])
        : ok("screenshot", { path: args[1] }),
    );
    const aw = await h.desktop.shot("displays01-c2", h.displays[1] as KhDisplay);
    expect(aw).toBe(join(h.runsDir, "r1", "shots", "displays01-c2.png"));
    expect(h.calls.at(-1)).toEqual(["screenshot", aw, "--screen", "1"]);
    expect(existsSync(join(h.runsDir, "r1", "shots"))).toBe(true);
    const main = await h.desktop.shot("day01-c4", h.displays[0] as KhDisplay);
    expect(h.calls.at(-1)).toEqual(["screenshot", main, "--screen", "0"]);
    // A display agent-desktop does not list fails the shot instead of capturing another screen.
    const gone: KhDisplay = { ...(h.displays[1] as KhDisplay), frame: { x: 1470, y: 0, w: 1920, h: 1080 } };
    expect(await thrown(h.desktop.shot("x", gone))).toBeInstanceOf(DesktopError);
  });

  test("a Dock item's frame comes from a bounds snapshot of the Dock in the suite's own session, the guard's one shape", async () => {
    const dock = {
      tree: {
        role: "application",
        name: "Dock",
        children: [
          { role: "list", children: [{ ref_id: "@d1:e1", role: "dock item", name: "GitHub Desktop", bounds: { x: 610, y: 905, width: 48, height: 49 } }, { role: "dock item", name: "Finder" }] },
        ],
      },
    };
    const h = setup(() => ok("snapshot", dock));
    expect(await h.desktop.dockItem("GitHub Desktop")).toEqual({ x: 610, y: 905, w: 48, h: 49 });
    // No item, or one without bounds: null.
    expect(await h.desktop.dockItem("Finder")).toBeNull();
    expect(await h.desktop.dockItem("Herdr")).toBeNull();
    expect(h.calls[0]).toEqual(["snapshot", "--app", "Dock", "--surface", "dock", "--include-bounds", "--session", "koko-e2e-dock"]);
    expect(classify(["agent-desktop", ...(h.calls[0] as string[])], { backupHeld: true })).toEqual({ allow: true });
  });

  test("bun test never spawns agent-desktop for real", () => {
    expect(received.length).toBeGreaterThan(0);
    for (const argv of received) expect(argv[0]).toBe("agent-desktop");
  });
});
