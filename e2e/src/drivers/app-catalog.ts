// The owner's apps the suite knows, one row each (research 07; D6 "Per-app recipes" and "Unsaved-work
// checks", with the review corrections of Issue 05). Every app is addressed by bundle id, never by name
// (R3 S2-9). The values Issue 07's probe measures come from `app-catalog.probed.ts`.
import { join } from "node:path";
import { probedApps, probedChrome } from "./app-catalog.probed";
import type { KhRect, KhUnsavedWindow } from "./kh-types";

export const appKeys = [
  "herdr",
  "t3",
  "finder",
  "iterm2",
  "chrome",
  "vscode",
  "github-desktop",
  "whatsapp",
  "claude",
  "chatgpt",
  "kokobrain",
  "todoist",
  "kitty",
  "koko-e2e-window",
] as const;
export type AppKey = (typeof appKeys)[number];

/**
 * `never`: no quit, close or activate, ever. `suite-only`: only instances the suite started exist or are
 * touched. `after-check`: a suite instance may be quit freely, an owner instance only when its check says clean.
 */
export type QuitPolicy = "never" | "suite-only" | "after-check";
/** Only `clean` allows the quit of an owner instance; the other two make the step a CHECK. */
export type CheckVerdict = { clean: true } | { cannotTell: string } | { dirty: string };
/** What a check reads: the app's windows (`kh app unsaved`), its descendant processes' names, and the suite's own windows of it. */
export type CheckInput = { windows: KhUnsavedWindow[]; descendants: string[]; suiteWindows: ReadonlySet<number> };
export type UnsavedCheck = (i: CheckInput) => CheckVerdict;

/** `running`: a process of the app runs now. */
export type RecipeArgs = { runTmp: string; name: string; codeOnPath: boolean; windowApp: string; running: boolean; frame?: KhRect };
/** The argv that launches the app or opens a window of it. */
export type Recipe = (a: RecipeArgs) => string[];

export type AppRow = {
  key: AppKey;
  name: string;
  bundleId: string;
  tech: "native" | "electron";
  singleWindow: boolean;
  quit: QuitPolicy;
  check: UnsavedCheck;
  /** null: the suite never launches it. */
  launch: Recipe | null;
  newWindow?: Recipe;
  /** The AX title a window opened for `name` carries (as a substring: apps add their own suffixes). */
  title(name: string): string;
  /** `term`: quit with `kill -TERM` on the registered pid, because several instances share the bundle id. */
  quitVia?: "term";
  settle: "normal" | "slow";
  /** Known from research 07; the probe fills the others. */
  minWidth?: number;
  protected?: true;
};

/** What `app-catalog.probed.ts` holds for every app, and what the probe adds for Chrome. */
export const PROBED_APP_FIELDS = ["minWidth", "reopensAt", "launchToStateMs", "editedAttr"] as const;
export const PROBED_CHROME_FIELDS = ["newWindowWithin10s", "appleScriptSees"] as const;
export type ProbedApp = { minWidth: number | null; reopensAt: string | null; launchToStateMs: number | null; editedAttr: string | null };
const probed: Record<AppKey, ProbedApp> = probedApps;
/** P11: whether the suite's new-window call gives one new window in the owner's Chrome within 10 s, and whether AppleScript sees it. */
export const chromeProbed: { newWindowWithin10s: boolean | null; appleScriptSees: boolean | null } = probedChrome;

const shells = new Set(["zsh", "bash", "sh", "fish"]);
/** `ps` writes a login shell as `-zsh` and some commands as a path. */
const commName = (comm: string): string => (comm.split("/").at(-1) ?? comm).replace(/^-/, "");

const noCheck =
  (why: string): UnsavedCheck =>
  () => ({ cannotTell: why });
const always = noCheck;

/** An edited mark, where the app sets one, is dirty whatever the app's own rule says. */
const withEdited =
  (rule: UnsavedCheck): UnsavedCheck =>
  (i) => {
    const edited = i.windows.find((w) => w.edited === true);
    return edited !== undefined ? { dirty: `a window has unsaved edits (${edited.editedAttr ?? "edited"})` } : rule(i);
  };
const hasSheetOrDialog = (i: CheckInput): boolean => i.windows.some((w) => w.sheet || w.dialog);
const oneWindowNoSheet = (i: CheckInput): string | null => {
  if (i.windows.length !== 1) return `${i.windows.length} windows, not one`;
  return hasSheetOrDialog(i) ? "a sheet or dialog is open" : null;
};
const verdict = (why: string | null): CheckVerdict => (why === null ? { clean: true } : { cannotTell: why });

const openBundle =
  (bundleId: string): Recipe =>
  () => ["open", "-g", "-b", bundleId];
// The owner's own Chrome and profile (owner decision 12). A running Chrome ignores `open --args`, so its
// window comes from Chrome's AppleScript `make new window`.
const chromeWindow: Recipe = (a) => {
  const page = `data:text/html,<title>koko-e2e-${a.name}</title>`;
  if (!a.running) return ["open", "-g", "-b", "com.google.Chrome", "--args", "--new-window", page];
  return ["osascript", "-e", 'tell application id "com.google.Chrome"', "-e", "set w to make new window", "-e", `set URL of active tab of w to "${page}"`, "-e", "end tell"];
};
const vscodeWindow: Recipe = (a) => {
  const folder = join(a.runTmp, `vscode-${a.name}`);
  return a.codeOnPath ? ["code", "-n", folder] : ["open", "-n", "-g", "-b", "com.microsoft.VSCode", "--args", "-n", folder];
};
const kittyWindow: Recipe = (a) => ["open", "-n", "-g", "-b", "net.kovidgoyal.kitty", "--args", "--title", `koko-e2e-${a.name}`];
const throwawayWindow: Recipe = (a) => [
  "open", "-n", "-g", a.windowApp, "--args", "--title", a.name,
  ...(a.frame === undefined ? [] : ["--frame", `${a.frame.x},${a.frame.y},${a.frame.w},${a.frame.h}`]),
];
const koko = (name: string): string => `koko-e2e-${name}`;
const same = (name: string): string => name;

export const catalog: Record<AppKey, AppRow> = {
  herdr: {
    key: "herdr", name: "Herdr", bundleId: "dev.herdr.app", tech: "native", singleWindow: true, quit: "never",
    check: noCheck("Herdr is never quit"), launch: null, title: same, settle: "normal", protected: true,
  },
  t3: {
    key: "t3", name: "T3 Code", bundleId: "com.t3tools.t3code", tech: "electron", singleWindow: true, quit: "never",
    check: noCheck("T3 Code is never quit"), launch: null, title: same, settle: "slow", protected: true,
  },
  finder: {
    key: "finder", name: "Finder", bundleId: "com.apple.finder", tech: "native", singleWindow: false, quit: "never",
    check: noCheck("Finder is never quit"), launch: null,
    newWindow: (a) => ["osascript", "-e", `tell application id "com.apple.finder" to make new Finder window to POSIX file "${join(a.runTmp, `finder-${a.name}`)}"`],
    title: (name) => `finder-${name}`, settle: "normal",
  },
  // Not used by any scenario; listed so the guard knows it, because a launch restores the owner's windows (D6).
  iterm2: {
    key: "iterm2", name: "iTerm2", bundleId: "com.googlecode.iterm2", tech: "native", singleWindow: false, quit: "never",
    check: noCheck("iTerm2 is never quit"), launch: null, title: same, settle: "normal",
  },
  chrome: {
    key: "chrome", name: "Google Chrome", bundleId: "com.google.Chrome", tech: "native", singleWindow: false, quit: "after-check",
    // The owner accepts that a quit may lose a form or a session Chrome does not restore (owner decision 12).
    check: (i) => verdict(hasSheetOrDialog(i) ? "a sheet or dialog is open" : null), launch: chromeWindow, newWindow: chromeWindow,
    title: koko, settle: "normal",
  },
  vscode: {
    key: "vscode", name: "Visual Studio Code", bundleId: "com.microsoft.VSCode", tech: "electron", singleWindow: false, quit: "after-check",
    check: withEdited((i) => {
      if (i.windows.some((w) => w.id === null || !i.suiteWindows.has(w.id))) return { cannotTell: "it has windows the suite did not open" };
      const shell = i.descendants.map(commName).find((c) => shells.has(c));
      return shell === undefined ? { clean: true } : { cannotTell: `a ${shell} runs in its terminal` };
    }),
    // A launch without a folder would reopen the owner's recent windows (R3 S4), so it opens the run's folder.
    launch: vscodeWindow, newWindow: vscodeWindow, title: (name) => `vscode-${name}`, settle: "slow",
  },
  "github-desktop": {
    key: "github-desktop", name: "GitHub Desktop", bundleId: "com.github.GitHubClient", tech: "electron", singleWindow: true, quit: "after-check",
    check: withEdited((i) => verdict(oneWindowNoSheet(i) ?? (i.descendants.map(commName).includes("git") ? "a git process runs" : null))),
    launch: openBundle("com.github.GitHubClient"), title: same, settle: "slow", minWidth: 960,
  },
  whatsapp: {
    key: "whatsapp", name: "WhatsApp", bundleId: "net.whatsapp.WhatsApp", tech: "native", singleWindow: true, quit: "after-check",
    // A call opens a second window.
    check: withEdited((i) => verdict(oneWindowNoSheet(i))),
    launch: openBundle("net.whatsapp.WhatsApp"), title: same, settle: "normal",
  },
  claude: {
    key: "claude", name: "Claude", bundleId: "com.anthropic.claudefordesktop", tech: "electron", singleWindow: true, quit: "after-check",
    check: always("may be answering or running a task"), launch: openBundle("com.anthropic.claudefordesktop"), title: same, settle: "slow", minWidth: 600,
  },
  chatgpt: {
    key: "chatgpt", name: "ChatGPT", bundleId: "com.openai.codex", tech: "native", singleWindow: true, quit: "after-check",
    check: always("may be running an agent task"), launch: openBundle("com.openai.codex"), title: same, settle: "normal",
  },
  kokobrain: {
    key: "kokobrain", name: "KokoBrain", bundleId: "com.diegorv.kokobrain", tech: "native", singleWindow: true, quit: "after-check",
    check: always("save model unknown"), launch: openBundle("com.diegorv.kokobrain"), title: same, settle: "normal", minWidth: 800,
  },
  todoist: {
    key: "todoist", name: "Todoist", bundleId: "com.todoist.mac.Todoist", tech: "electron", singleWindow: true, quit: "after-check",
    // The quick-add panel is not a standard window; ⌘N opens it, so it is never sent.
    check: withEdited((i) =>
      verdict(i.windows.length !== 1 ? `${i.windows.length} windows, not one` : i.windows.every((w) => w.subrole === "AXStandardWindow") ? null : "a quick-add panel is open"),
    ),
    launch: openBundle("com.todoist.mac.Todoist"), title: same, settle: "slow",
  },
  kitty: {
    key: "kitty", name: "kitty", bundleId: "net.kovidgoyal.kitty", tech: "native", singleWindow: false, quit: "after-check",
    check: always("shells and jobs"), launch: kittyWindow, newWindow: kittyWindow, title: koko, quitVia: "term", settle: "slow",
  },
  "koko-e2e-window": {
    key: "koko-e2e-window", name: "KokoE2EWindow", bundleId: "dev.diegorv.koko-e2e.window", tech: "native", singleWindow: true, quit: "suite-only",
    check: noCheck("the suite's own window app"), launch: throwawayWindow, newWindow: throwawayWindow, title: same, quitVia: "term", settle: "normal",
  },
};

export const protectedBundles: readonly string[] = ["dev.herdr.app", "dev.herdr.core", "com.t3tools.t3code"];
export const rowOfBundle = (bundleId: string): AppRow | undefined => Object.values(catalog).find((r) => r.bundleId === bundleId);

/** A row with the probe's values merged in: a value the row knows wins. */
export function spec(key: AppKey): Omit<AppRow, "minWidth"> & ProbedApp {
  const row = catalog[key];
  const p = probed[key];
  return { ...p, ...row, minWidth: row.minWidth ?? p.minWidth };
}
