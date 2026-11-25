import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { appKeys, catalog, PROBED_APP_FIELDS, PROBED_CHROME_FIELDS, spec, type CheckInput } from "./app-catalog";
import { probedApps, probedChrome } from "./app-catalog.probed";
import type { KhUnsavedWindow } from "./kh-types";

const win = (id: number, o: Partial<KhUnsavedWindow> = {}): KhUnsavedWindow => ({
  id,
  subrole: "AXStandardWindow",
  sheet: false,
  dialog: false,
  edited: null,
  editedAttr: null,
  ...o,
});
const input = (o: Partial<CheckInput> = {}): CheckInput => ({ windows: [], descendants: [], suiteWindows: new Set(), ...o });

describe("drivers/app-catalog", () => {
  test("every catalog row has a bundle id, a quit policy and an unsaved check, and herdr, t3, finder and iterm2 are never", () => {
    expect(Object.keys(catalog).sort()).toEqual([...appKeys].sort());
    for (const key of appKeys) {
      const row = catalog[key];
      expect(row.key).toBe(key);
      expect(row.bundleId).toMatch(/^[a-z0-9-]+(\.[A-Za-z0-9-]+)+$/);
      expect(["never", "suite-only", "after-check"]).toContain(row.quit);
      const verdict = row.check(input());
      expect("clean" in verdict || "cannotTell" in verdict || "dirty" in verdict).toBe(true);
    }
    for (const key of ["herdr", "t3", "finder", "iterm2"] as const) expect(catalog[key].quit).toBe("never");
    expect(catalog.herdr.protected).toBe(true);
    expect(catalog.t3.protected).toBe(true);
    expect(appKeys.filter((k) => catalog[k].protected === true).sort()).toEqual(["herdr", "t3"]);
    // The owner's Chrome may be quit by Apple Event like the other owner apps (owner decision 12).
    expect(catalog.chrome.quit).toBe("after-check");
    expect(catalog.chrome.quitVia).toBeUndefined();
    expect(catalog["koko-e2e-window"].quit).toBe("suite-only");
    // A never or suite-only app has no check of an owner instance, so nothing ever reads it as clean.
    for (const key of appKeys.filter((k) => catalog[k].quit !== "after-check")) expect("cannotTell" in catalog[key].check(input())).toBe(true);
    // TextEdit and Calculator are not used (spec, Decisions the implementer takes).
    expect(Object.values(catalog).map((r) => r.bundleId)).not.toContain("com.apple.TextEdit");
    expect(Object.values(catalog).map((r) => r.bundleId)).not.toContain("com.apple.calculator");
  });

  test("the unsaved checks follow D6: window counts, sheets, dialogs and descendant processes, and the Electron apps cannot tell", () => {
    const vscode = catalog.vscode.check;
    expect(vscode(input({ windows: [win(5)], suiteWindows: new Set([5]) }))).toEqual({ clean: true });
    expect("cannotTell" in vscode(input({ windows: [win(5), win(6)], suiteWindows: new Set([5]) }))).toBe(true);
    expect("cannotTell" in vscode(input({ windows: [win(5)], suiteWindows: new Set([5]), descendants: ["Code Helper", "-zsh"] }))).toBe(true);
    expect("cannotTell" in vscode(input({ descendants: ["/bin/fish"] }))).toBe(true);

    const gh = catalog["github-desktop"].check;
    expect(gh(input({ windows: [win(1)] }))).toEqual({ clean: true });
    expect("cannotTell" in gh(input({ windows: [win(1)], descendants: ["git"] }))).toBe(true);
    expect("cannotTell" in gh(input({ windows: [win(1, { sheet: true })] }))).toBe(true);
    expect("cannotTell" in gh(input({ windows: [win(1), win(2)] }))).toBe(true);

    const wa = catalog.whatsapp.check;
    expect(wa(input({ windows: [win(1)] }))).toEqual({ clean: true });
    expect("cannotTell" in wa(input({ windows: [win(1), win(2)] }))).toBe(true);
    expect("cannotTell" in wa(input({ windows: [win(1, { dialog: true })] }))).toBe(true);

    const todoist = catalog.todoist.check;
    expect(todoist(input({ windows: [win(1)] }))).toEqual({ clean: true });
    expect("cannotTell" in todoist(input({ windows: [win(1, { subrole: "AXFloatingWindow" })] }))).toBe(true);

    // The owner accepts that a quit may lose a form Chrome does not restore; an open sheet or dialog cannot tell.
    const chrome = catalog.chrome.check;
    expect(chrome(input({ windows: [win(1), win(2), win(3)] }))).toEqual({ clean: true });
    expect("cannotTell" in chrome(input({ windows: [win(1), win(2, { sheet: true })] }))).toBe(true);
    expect("cannotTell" in chrome(input({ windows: [win(1, { dialog: true })] }))).toBe(true);

    for (const key of ["claude", "chatgpt", "kokobrain", "kitty"] as const) {
      expect("cannotTell" in catalog[key].check(input({ windows: [win(1)] }))).toBe(true);
    }
    // An edited mark, where an app sets one, makes any check dirty.
    expect("dirty" in wa(input({ windows: [win(1, { edited: true, editedAttr: "AXDocumentEdited" })] }))).toBe(true);
  });

  test("every app is addressed by bundle id, and a Chrome window opened while Chrome runs comes from Chrome itself, without a throwaway profile", () => {
    const args = { runTmp: "/tmp/koko-e2e-r1", name: "c1", codeOnPath: false, windowApp: "/w/e2e/.build/KokoE2EWindow.app", running: false };
    for (const key of appKeys) {
      const row = catalog[key];
      for (const recipe of [row.launch, row.newWindow]) {
        if (recipe === null || recipe === undefined) continue;
        for (const running of [false, true]) {
          const argv = recipe({ ...args, running });
          expect(argv).not.toContain("-a");
          expect(argv.join(" ")).not.toContain('tell application "');
        }
      }
    }
    // Chrome not running: it starts in the owner's profile, one window for the run.
    const start = catalog.chrome.newWindow?.(args) ?? [];
    expect(start).toEqual(["open", "-g", "-b", "com.google.Chrome", "--args", "--new-window", "data:text/html,<title>koko-e2e-c1</title>"]);
    expect(catalog.chrome.launch?.(args)).toEqual(start);
    // Chrome running ignores `open --args`, so the window comes from Chrome's own AppleScript.
    const running = catalog.chrome.newWindow?.({ ...args, running: true }) ?? [];
    expect(running).toEqual([
      "osascript",
      "-e", 'tell application id "com.google.Chrome"',
      "-e", "set w to make new window",
      "-e", 'set URL of active tab of w to "data:text/html,<title>koko-e2e-c1</title>"',
      "-e", "end tell",
    ]);
    for (const argv of [start, running]) {
      for (const gone of ["--user-data-dir", "--no-first-run", "--no-default-browser-check", "chrome-profile"]) expect(argv.join(" ")).not.toContain(gone);
      expect(argv).not.toContain("-n");
    }
    expect(catalog.vscode.newWindow?.({ ...args, codeOnPath: true })).toEqual(["code", "-n", "/tmp/koko-e2e-r1/vscode-c1"]);
    expect(catalog.vscode.newWindow?.(args)).toEqual(["open", "-n", "-g", "-b", "com.microsoft.VSCode", "--args", "-n", "/tmp/koko-e2e-r1/vscode-c1"]);
    expect(catalog["koko-e2e-window"].newWindow?.({ ...args, frame: { x: -242, y: -1050, w: 300, h: 200 } })).toEqual([
      "open", "-n", "-g", "/w/e2e/.build/KokoE2EWindow.app", "--args", "--title", "c1", "--frame", "-242,-1050,300,200",
    ]);
    expect(catalog.herdr.launch).toBeNull();
    expect(catalog.t3.launch).toBeNull();
  });

  test("the probed file has a key for every value the catalog reads, each null or of its type, and spec() merges it under the rows", () => {
    const kinds: Record<(typeof PROBED_APP_FIELDS)[number], "number" | "string"> = { minWidth: "number", reopensAt: "string", launchToStateMs: "number", editedAttr: "string" };
    expect(Object.keys(probedApps).sort()).toEqual([...appKeys].sort());
    for (const key of appKeys) {
      const values = probedApps[key] as Record<string, unknown>;
      expect(Object.keys(values).sort()).toEqual([...PROBED_APP_FIELDS].sort());
      for (const field of PROBED_APP_FIELDS) if (values[field] !== null) expect(typeof values[field]).toBe(kinds[field]);
    }
    expect(Object.keys(probedChrome).sort()).toEqual([...PROBED_CHROME_FIELDS].sort());
    expect([...PROBED_CHROME_FIELDS].sort()).toEqual(["appleScriptSees", "newWindowWithin10s"]);
    for (const v of Object.values(probedChrome)) if (v !== null) expect(typeof v).toBe("boolean");
    const text = readFileSync(join(import.meta.dir, "app-catalog.probed.ts"), "utf8");
    expect(text.split("\n")[0]).toContain("bun run e2e:probe");
    // Known minimum widths live in the rows (research 07) and win; the probe fills the rest.
    expect(spec("github-desktop").minWidth).toBe(960);
    expect(spec("kokobrain").minWidth).toBe(800);
    expect(spec("claude").minWidth).toBe(600);
    expect(spec("chrome").minWidth).toBe(probedApps.chrome.minWidth);
  });
});
