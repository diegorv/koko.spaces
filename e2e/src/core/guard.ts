// Classifies every argv core/proc.ts is asked to spawn (spec §Safety, Herdr guard, second layer; D1 §4;
// R3 S1-1 and S2-9). It has no state of its own and spawns nothing.
import { basename, dirname, join, normalize, resolve, sep } from "node:path";
import { catalog } from "../drivers/app-catalog";

export type GuardContext = {
  backupHeld: boolean;
  /** The run's first latched reason, used for final admission at both process entry points. */
  abortReason?: string | null;
  /** `<e2eRoot>/pending`: the only folder `defaults import` of koko's domain may read from. */
  pendingDir?: string;
  /** The `displayplacer` arguments of the restore file's `arrangement` entry, or null before one is saved. */
  arrangementArgs?: string[] | null;
  /** The suite's pids (drivers/registry.ts): the registered lstart and the one read right before its use. */
  ownedPids?: { pid: number; lstart: string; lastRead: string | null }[];
  /** The CG ids of the suite's own windows: the only ones `kh windows close` may close. */
  ownedWindows?: number[];
  /** Herdr's and T3 Code's pids and CG ids, as preflight found them. */
  protectedPids?: number[];
  protectedWindows?: number[];
  /** `<tmpdir>/koko-e2e-<runId>/`: the only folder `code -n` may open. */
  runTmp?: string;
  /**
   * The restore has started putting the owner's files back and `pending/` is not retired yet, as the restore
   * file says (safety/restore.ts `ownerStateLive`): only re-homing's own koko mutations may run.
   */
  ownerStateLive?: boolean;
  /**
   * `bun run e2e:probe` (Issue 07) built this guard: agent-desktop may right-click a Build mode ref and read
   * the Dock, which no scenario run may do.
   */
  probeMode?: boolean;
};
export type Classification = { allow: true } | { allow: false; rule: string; reason: string };

const protectedIds = ["dev.herdr.app", "dev.herdr.core", "com.t3tools.t3code"];
const protectedNames = ["herdr", "t3 code", "t3code"];

const namesProtected = (text: string): boolean => {
  const lower = text.toLowerCase();
  return protectedIds.some((id) => lower.includes(id)) || protectedNames.some((name) => lower.includes(name));
};

// `frontmost`, `click` and `perform` cover System Events bringing an app forward or pressing its controls.
const harmfulVerb = /\b(quit|close|kill|pkill|killall|delete|activate|reopen|frontmost|click|perform|keystroke|key\s+code)\b/i;
// `\s*` also matches JXA's `doShellScript`.
const shellString = /\bdo\s*shell\s*script\b/i;
// `tell application "Finder"` (or `app "…"`), as opposed to `application id "…"`.
const appByName = /\b(application|app)\s+"/i;

const deleters = new Set(["rm", "rmdir", "unlink", "trash", "srm"]);
const wrappers = new Set(["env", "xargs", "nohup", "sudo", "nice", "time", "timeout", "exec", "arch", "command"]);
const findRuns = new Set(["-exec", "-execdir", "-ok", "-okdir"]);
const shells = new Set(["sh", "bash", "zsh"]);
const defaultsWrites = new Set(["write", "delete", "import", "rename"]);
const desktopInput = new Set(["press", "type", "drag", "set-value", "right-click"]);
// The verbs drivers/desktop.ts builds; every other verb is refused.
const desktopVerbs = new Set(["snapshot", "find", "click", "screenshot", "status", "list-displays"]);
const catalogRows = Object.values(catalog);
// The catalog apps `open -b` may name: every one but Herdr and T3 Code.
const openableIds = new Set(catalogRows.filter((r) => r.protected !== true).map((r) => r.bundleId));
// No scenario quits these (Finder relaunches itself; iTerm2 restores the owner's windows).
const neverQuitIds = catalogRows.filter((r) => r.quit === "never").map((r) => r.bundleId);
const chromeId = "com.google.Chrome";
const plutilWrites = new Set(["-replace", "-insert", "-remove", "-convert", "-create"]);
const launchctlStops = new Set(["kill", "stop", "bootout", "remove"]);
const kokoReads = new Set(["ping", "state", "templates", "rules"]);
const kokoDomain = "dev.diegorv.koko-spaces";
// The only apps a script may quit: the catalog's quittable ones and koko itself (safety/koko-life.ts).
const quittableIds = new Set([...catalogRows.filter((r) => r.quit !== "never" && r.protected !== true).map((r) => r.bundleId), kokoDomain]);
const windowManager = "com.apple.WindowManager";
// The settings the drags need off (owner decision 10; D1 §4 preflight list); nothing else of macOS is written.
const windowManagerKeys = new Set(["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag", "EnableTilingOptionAccelerator", "EnableStandardClickToShowDesktop"]);

// `kh`'s subcommands, as `e2e/native/kh/main.swift` lists them; null for a one-word subcommand. Any other
// argv is refused, so a subcommand kh does not have never reaches it.
const khSubcommands: Record<string, readonly string[] | null> = {
  keys: ["post", "text", "set-value", "prompt-key"],
  mouse: ["drag", "click", "move"],
  windows: ["list", "frame", "set-frame", "focus", "close", "minimize", "unminimize", "title", "focused", "controls", "press", "texts", "grab"],
  app: ["list", "activate", "unsaved"],
  displays: null,
  session: null,
  "release-all": null,
  selftest: null,
};

const refuse = (rule: string, reason: string): Classification => ({ allow: false, rule, reason });

const dockSession = "koko-e2e-dock";
const dockBoundsRead = ["snapshot", "--app", "Dock", "--surface", "dock", "--include-bounds", "--session", dockSession];

const clickPoint = /^-?[\d.]+,-?[\d.]+$/;
/** `--desktop x,y` or `--dock x,y --item <name>`, the two clicks kh makes. */
const clickMode = (rest: readonly string[]): boolean => {
  const [mode, at, flag, item, ...more] = rest;
  if (at === undefined || !clickPoint.test(at) || more.length > 0) return false;
  if (mode === "--desktop") return flag === undefined;
  return mode === "--dock" && flag === "--item" && item !== undefined && item !== "";
};

/** The first argument that is not an option; `skipValueOf` lists options whose next token is their value. */
function verbOf(args: readonly string[], skipValueOf: readonly string[] = []): string | undefined {
  for (let i = 0; i < args.length; i++) {
    const a = args[i] as string;
    if (skipValueOf.includes(a)) i++;
    else if (!a.startsWith("-")) return a;
  }
  return undefined;
}

/** The observation and release forms the harness actually uses; any other command needs admission. */
export function observedOrReleased(argv: readonly string[]): boolean {
  const [program, ...args] = argv;
  const [verb, sub] = args;
  switch (basename(program ?? "")) {
    case "kh":
      if (verb === "release-all" || verb === "session" || verb === "displays") return true;
      if (verb === "app") return sub === "list" || sub === "unsaved";
      return verb === "windows" && (["list", "frame", "title", "focused", "controls", "texts"].includes(sub ?? "") || (sub === "grab" && !args.includes("--electron")));
    case "koko":
      return kokoReads.has(verb ?? "") || sub === "--help" || verb === "--version" ||
        (sub === "--json" && (args[2] === "--dry-run" || (args[2] === "--if-rev" && args[4] === "--dry-run")));
    case "agent-desktop":
      return ["snapshot", "find", "screenshot", "status", "list-displays"].includes(verb ?? "");
    case "osascript":
      return (args.length === 2 && verb === "-e" && sub === `application id "${kokoDomain}" is running`) ||
        Bun.deepEquals(args, ["-e", `tell application id "${chromeId}" to set titles to title of every window`, "-e", "set text item delimiters to linefeed", "-e", "titles as text"]);
    case "defaults":
      return verb === "read" || (verb === "-currentHost" && sub === "read");
    case "displayplacer":
      return args.length === 1 && verb === "list";
    case "ps":
    case "pgrep":
      return true;
    case "plutil":
      return args.length === 6 && verb === "-extract" && args[2] === "raw" && args[3] === "-o" && args[4] === "-";
    case "log":
      return verb === "stream";
    default:
      return false;
  }
}

export function classify(argv: readonly string[], ctx: GuardContext): Classification {
  const first = argv[0];
  if (first === undefined || first === "") return refuse("empty-argv", "an empty argv names no program");
  const program = basename(first);
  const args = argv.slice(1);

  if (program === "pkill" || program === "killall") {
    return refuse("kill-by-name", `${program} matches processes by name, and the harness never kills by name`);
  }
  if (program === "kill") {
    return killAllowed(args, ctx) ? { allow: true } : refuse("kill", "kill is refused but kill -TERM of a pid the registry holds whose lstart still matches");
  }

  if (program === "osascript") {
    const script: string[] = [];
    for (let i = 0; i < args.length; i++) {
      if (args[i] === "-e" && args[i + 1] !== undefined) script.push(args[++i] as string);
    }
    if (script.length === 0) return refuse("osascript-no-inline-script", "an osascript with no -e runs a file or stdin the guard cannot read");
    const text = script.join("\n");
    if (shellString.test(text)) return refuse("osascript-shell-string", "do shell script runs a command string whose argv cannot be classified");
    if (harmfulVerb.test(text) && namesProtected(text)) {
      return refuse("osascript-protected-app", "the script could quit, close, kill, activate or type into Herdr or T3 Code");
    }
    if (appByName.test(text)) return refuse("osascript-app-by-name", 'the script addresses an app by name; use application id "…"');
    // Bundle ids match without regard to case, so `com.google.chrome` reaches the owner's Chrome too.
    if (text.toLowerCase().includes(chromeId.toLowerCase()) && !chromeScriptAllowed(script)) {
      return refuse("osascript-chrome-shape", "a script for the owner's Chrome may only quit it, open the suite's data: window, or read the window titles");
    }
    if (/\bquit\b/i.test(text)) {
      if (neverQuitIds.some((id) => text.includes(`application id "${id}"`))) {
        return refuse("osascript-never-quit", "the script quits an app whose catalog policy is never");
      }
      const ids = [...text.matchAll(/application\s+id\s+"([^"]*)"/gi)].map((m) => m[1] as string);
      if (ids.length === 0 || ids.some((id) => !quittableIds.has(id))) {
        return refuse("osascript-quit-unknown", "a script may quit only a catalog app whose policy is not never, or koko");
      }
    }
    return { allow: true };
  }

  if (program === "open") {
    if (args.some(namesProtected)) return refuse("open-protected-app", "opening Herdr or T3 Code would activate it and hand it the keyboard");
    if (args.some((a) => /^-[a-zA-Z]*a[a-zA-Z]*$/.test(a))) return refuse("open-by-name", "open -a picks an app by name; the suite opens by bundle id");
    return openAllowed(args, ctx) ? { allow: true } : refuse("open-shape", "open runs only -b <catalog bundle>, the suite's KokoE2EWindow.app or koko");
  }
  if (program === "code") {
    const [flag, path, ...rest] = args;
    const ok = flag === "-n" && path !== undefined && rest.length === 0 && ctx.runTmp !== undefined && isUnder(path, ctx.runTmp);
    return ok ? { allow: true } : refuse("code-shape", "code runs only as code -n <a folder in the run's temp folder>");
  }
  if (program === "codesign") {
    const [force, sign, identity, target, ...rest] = args;
    const ok = force === "--force" && sign === "--sign" && identity === "-" && target !== undefined && rest.length === 0 && target.endsWith(".app") && inE2eBuild(target);
    return ok ? { allow: true } : refuse("codesign-shape", "codesign only ad-hoc signs an app bundle in e2e/.build");
  }
  // The two -convert forms write to stdout: the JSON of a plist on stdin, and the XML of a plist file.
  const plutilReads = Bun.deepEquals(args, ["-convert", "json", "-o", "-", "-"]) || (args.length === 5 && Bun.deepEquals(args.slice(0, 4), ["-convert", "xml1", "-o", "-"]));
  if (program === "plutil" && args.some((a) => plutilWrites.has(a)) && !plutilReads) return refuse("plutil-write", "plutil may only read a plist");

  if (shells.has(program) && args.some((a) => /^-[a-zA-Z]*c[a-zA-Z]*$/.test(a))) {
    return refuse("shell-string", `${program} -c runs a command string whose argv cannot be classified`);
  }
  if (wrappers.has(program) || (program === "find" && args.some((a) => findRuns.has(a)))) {
    return refuse("unclassifiable-wrapper", `${program} runs another argv the guard cannot classify`);
  }
  // caffeinate's -t and -w take a value; any other operand is a utility it runs.
  if (program === "caffeinate" && verbOf(args, ["-t", "-w"]) !== undefined) {
    return refuse("unclassifiable-wrapper", "caffeinate with a utility runs another argv the guard cannot classify");
  }
  if (program === "launchctl") {
    const verb = verbOf(args);
    if (verb === "reboot") return refuse("launchctl-domain", "launchctl reboot tears down Herdr and T3 Code with everything else");
    // `bootout <domain>` with nothing after it stops every service in the domain, Herdr and T3 Code included.
    if (verb === "bootout") {
      const operands = args.slice(args.indexOf(verb) + 1).filter((a) => !a.startsWith("-"));
      if (operands.length === 1 && /^(system|(gui|user)\/\d+)$/.test(operands[0] as string)) {
        return refuse("launchctl-domain", `launchctl bootout ${operands[0]} would stop every service in that domain`);
      }
    }
    if (verb !== undefined && launchctlStops.has(verb) && args.some(namesProtected)) {
      return refuse("launchctl-protected", `launchctl ${verb} would stop Herdr or T3 Code`);
    }
    return { allow: true };
  }

  if (program === "swiftc") {
    return swiftcBuild(args) ? { allow: true } : refuse("swiftc-shape", "swiftc only builds e2e/native/<name>/*.swift into e2e/.build/<name>");
  }
  if (program === "kh") {
    if (!inE2eBuild(first)) return refuse("kh-path", "kh runs only as <e2e>/.build/kh, the binary build-native.ts builds");
    const [group = "", sub] = args;
    const subs = khSubcommands[group];
    const known = subs !== undefined && (subs === null || (sub !== undefined && subs.includes(sub)));
    if (!known) return refuse("kh-subcommand", `kh has no subcommand ${[group, sub].filter(Boolean).join(" ") || "(none)"}`);
    if (group === "mouse" && sub === "click" && !clickMode(args.slice(2))) {
      return refuse("kh-click-mode", "kh mouse click takes one point, as --desktop x,y or --dock x,y --item <name>");
    }
    return khTargetAllowed(group, sub, args.slice(2), ctx);
  }

  if (deleters.has(program)) return refuse("delete-file", "files are deleted in-process only, never by a spawned program");

  if (program === "defaults") {
    const verb = verbOf(args, ["-host"]);
    if (verb !== undefined && defaultsWrites.has(verb)) {
      return defaultsWriteAllowed(args, ctx) ? { allow: true } : refuse("defaults-write", `defaults ${verb} changes a preference`);
    }
    return { allow: true };
  }

  if (program === "displayplacer") {
    if (args.length === 1 && args[0] === "list") return { allow: true };
    const saved = ctx.arrangementArgs ?? null;
    const same = saved !== null && saved.length === args.length && saved.every((a, i) => a === args[i]);
    return same ? { allow: true } : refuse("displayplacer-arrangement", "displayplacer may only list, or put back the arrangement saved in the restore file");
  }

  if (program === "agent-desktop") {
    if (args.includes("--headed")) return refuse("agent-desktop-headed", "agent-desktop --headed moves the real cursor and takes focus");
    const verb = verbOf(args);
    // The Dock items' bounds for `kh mouse click --dock` (day-02): read in a session of its own, so no other
    // call, and so no press of the refs it hands out, runs there.
    if (Bun.deepEquals(args, dockBoundsRead)) return { allow: true };
    if (args.some((a, i) => a === "--session" && args[i + 1] === dockSession)) return refuse("agent-desktop-dock", `agent-desktop runs only the Dock bounds read in session ${dockSession}`);
    // AXShowMenu on one ref, headless: the probe of the build panel's tile menus (P04).
    if (verb === "right-click" && ctx.probeMode === true && args.length === 2) return { allow: true };
    // A Dock item's ref comes only from a snapshot of the Dock; the probe of open -b against a Dock press (P08).
    if (verb === "snapshot" && args.some((a, i) => a === "--surface=dock" || (a === "--surface" && args[i + 1] === "dock")) && ctx.probeMode !== true) {
      return refuse("agent-desktop-dock", "agent-desktop reads the Dock only in the probe run");
    }
    if (verb !== undefined && (desktopInput.has(verb) || verb.startsWith("key") || verb.startsWith("mouse"))) {
      return refuse("agent-desktop-input", `agent-desktop ${verb} posts input; the harness's input goes through kh`);
    }
    if (verb === undefined || !desktopVerbs.has(verb)) return refuse("agent-desktop-verb", `agent-desktop ${verb ?? "(no verb)"} is not one drivers/desktop.ts uses`);
    return { allow: true };
  }

  if (program === "koko" && (!ctx.backupHeld || ctx.ownerStateLive === true)) {
    // A flag after `--` is an operand, so it cannot make a mutation look read-only.
    const sep = args.indexOf("--");
    const flags = sep === -1 ? args : args.slice(0, sep);
    const readOnly =
      kokoReads.has(args[0] ?? "") || flags.includes("--help") || flags.includes("--version") || flags.includes("--dry-run");
    if (!readOnly && !ctx.backupHeld) return refuse("koko-before-backup", "a koko mutation before the backup is held would change the owner's real state");
    if (!readOnly && !rehomeMutation(args)) {
      return refuse("koko-owner-state-live", "the owner's files are back; only re-homing's send --window, zone --window and switch --display may run");
    }
  }

  return { allow: true };
}

const chromePage = '"data:text/html,<title>koko-e2e-[\\w.-]+</title>"';
const chromeScripts: RegExp[] = [
  new RegExp(`^tell application id "${chromeId}" to quit$`),
  new RegExp(`^tell application id "${chromeId}" to set titles to title of every window\\nset text item delimiters to linefeed\\ntitles as text$`),
  new RegExp(`^tell application id "${chromeId}"\\nset w to make new window\\nset URL of active tab of w to ${chromePage}\\nend tell$`),
  // Tabs of the suite's page into the suite's window, found by its title (day-02's maximized docs window).
  new RegExp(
    `^tell application id "${chromeId}"\\nset w to first window whose title is "koko-e2e-[\\w.-]+"\\nrepeat [1-9]\\d? times\\nmake new tab at end of tabs of w with properties \\{URL:${chromePage}\\}\\nend repeat\\nend tell$`,
  ),
  // The tab of the suite's link page, opened in whichever window Chrome chose (day-02 step 13).
  new RegExp(`^tell application id "${chromeId}"\\nrepeat with w in windows\\nclose \\(every tab of w whose title is "koko-e2e-link"\\)\\nend repeat\\nend tell$`),
];

/**
 * The only scripts the suite sends to the owner's Chrome (drivers/apps.ts, drivers/app-catalog.ts): quit, the
 * `make new window` block with the suite's data: page, the window titles read, tabs of the suite's page into a
 * suite window, and the close of the suite's link tab. Anything else (another close, delete, execute, another
 * page) could touch an owner window or tab.
 */
const chromeScriptAllowed = (script: readonly string[]): boolean => chromeScripts.some((re) => re.test(script.join("\n")));

const wsSel = /^(\d+|id:\d+)$/;
const count = /^\d+$/;
const displaySel = /^(main|[^#\s]+#\d+)$/;

/** The three shapes safety/rehome.ts builds through the koko driver, `--json` right after the command. */
function rehomeMutation(args: readonly string[]): boolean {
  const [cmd, json, target, flag, value, ...rest] = args;
  if (json !== "--json" || target === undefined || value === undefined || rest.length > 0) return false;
  if (cmd === "send") return wsSel.test(target) && flag === "--window" && count.test(value);
  if (cmd === "zone") return count.test(target) && flag === "--window" && count.test(value);
  if (cmd === "switch") return wsSel.test(target) && flag === "--display" && displaySel.test(value);
  return false;
}

/** `app activate`, `windows focus` and `windows close` never reach Herdr or T3 Code, and `close` only the suite's windows. */
function khTargetAllowed(group: string, sub: string | undefined, rest: readonly string[], ctx: GuardContext): Classification {
  if (group === "app" && sub === "activate") {
    const at = rest.indexOf("--pid");
    const pid = at === -1 ? Number.NaN : Number(rest[at + 1]);
    if (ctx.protectedPids?.includes(pid)) return refuse("kh-protected", "kh app activate would bring Herdr or T3 Code forward");
  }
  if (group === "windows" && (sub === "focus" || sub === "close")) {
    const id = Number(rest[0]);
    if (ctx.protectedWindows?.includes(id)) return refuse("kh-protected", `kh windows ${sub} of a Herdr or T3 Code window`);
    if (sub === "close" && !(ctx.ownedWindows ?? []).includes(id)) return refuse("kh-close-unowned", "kh windows close of a window the registry does not hold");
  }
  return { allow: true };
}

/** `kill -TERM <pid>`, the pid registered and its lstart read right before matching the registered one. */
function killAllowed(args: readonly string[], ctx: GuardContext): boolean {
  const [signal, pid, ...rest] = args;
  if (signal !== "-TERM" || pid === undefined || rest.length > 0 || !/^[1-9]\d*$/.test(pid)) return false;
  const owned = ctx.ownedPids?.find((p) => p.pid === Number(pid));
  return owned !== undefined && owned.lastRead === owned.lstart;
}

/**
 * `open [-n] [-g] -b <bundle> [--args …]` for a catalog bundle, or `open [-n] [-g] <app> [--args …]` for the
 * suite's KokoE2EWindow.app or koko's own app. Chrome is the owner's own (owner decision 12): `open [-g] -b`
 * reopens or relaunches it, `--args --new-window <data: page>` starts it with the suite's window, and
 * `open -b <chrome> file://<page in the run's temp folder>` opens a link as a click does; never `-n`, another
 * profile or another flag.
 */
function openAllowed(args: readonly string[], ctx: GuardContext): boolean {
  const end = args.indexOf("--args");
  const head = end === -1 ? args : args.slice(0, end);
  const flags = head.filter((a) => a === "-n" || a === "-g");
  const rest = head.filter((a) => a !== "-n" && a !== "-g");
  if (flags.length !== new Set(flags).size) return false;
  if (rest[0] === "-b" && rest[1] === chromeId && rest.length === 3 && end === -1 && flags.length === 0) {
    const url = rest[2] as string;
    // Chrome decodes the URL (`%2e%2e` is `..`) and reads a query or fragment: only plain path characters pass.
    return /^file:\/\/\/[\w./-]+\.html$/.test(url) && ctx.runTmp !== undefined && isUnder(url.slice("file://".length), ctx.runTmp);
  }
  if (rest[0] === "-b" && rest[1] === chromeId && rest.length === 2) {
    if (flags.includes("-n")) return false;
    if (end === -1) return true;
    const [flag, page, ...more] = args.slice(end + 1);
    return flag === "--new-window" && page !== undefined && page.startsWith("data:text/html,") && more.length === 0;
  }
  if (rest[0] === "-b") return rest.length === 2 && openableIds.has(rest[1] as string);
  if (rest.length !== 1) return false;
  const target = normalize(rest[0] as string);
  if (basename(target) === "koko.spaces.app") return true;
  return basename(target) === "KokoE2EWindow.app" && inE2eBuild(target);
}

/** A file directly in an `e2e/.build` directory. */
function inE2eBuild(path: string): boolean {
  const dir = dirname(normalize(path));
  return basename(dir) === ".build" && basename(dirname(dir)) === "e2e";
}

/** `-O -o <e2e>/.build/<name> <e2e>/native/<name>/*.swift`, the one build `build-native.ts` runs. */
function swiftcBuild(args: readonly string[]): boolean {
  const [optimize, flag, output, ...sources] = args;
  if (optimize !== "-O" || flag !== "-o" || output === undefined || sources.length === 0) return false;
  const out = normalize(output);
  const name = basename(out);
  if (!/^[A-Za-z0-9-]+$/.test(name)) return false;
  // `<e2e>/.build/<name>`, or the executable of `<e2e>/.build/<name>.app`.
  const bundle = dirname(dirname(dirname(out)));
  const inApp = out.endsWith(join(`${name}.app`, "Contents", "MacOS", name)) && inE2eBuild(bundle);
  if (!inE2eBuild(out) && !inApp) return false;
  const build = inApp ? dirname(bundle) : dirname(out);
  const native = join(dirname(build), "native", name);
  return sources.every((s) => s.endsWith(".swift") && dirname(normalize(s)) === native);
}

/** Inside `dir`, after resolving `..`. */
const isUnder = (path: string, dir: string): boolean => resolve(normalize(path)).startsWith(resolve(dir) + sep);

/**
 * The writes the restore needs, each in one exact shape with no options: koko's domain imported from
 * `pending/` or deleted whole, only while the backup is held, and the four WindowManager keys written as a
 * bool or an int, or deleted.
 */
function defaultsWriteAllowed(args: readonly string[], ctx: GuardContext): boolean {
  const [verb, domain, key, type, value] = args;
  if (domain === kokoDomain) {
    if (!ctx.backupHeld) return false;
    if (verb === "import") return args.length === 3 && ctx.pendingDir !== undefined && key !== undefined && isUnder(key, ctx.pendingDir);
    return verb === "delete" && args.length === 2;
  }
  if (domain !== windowManager || key === undefined || !windowManagerKeys.has(key)) return false;
  if (verb === "delete") return args.length === 3;
  return verb === "write" && args.length === 5 && (type === "-bool" || type === "-int") && value !== undefined && value !== "";
}
