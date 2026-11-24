// Classifies every argv core/proc.ts is asked to spawn (spec §Safety, Herdr guard, second layer; D1 §4;
// R3 S1-1 and S2-9). It has no state of its own and spawns nothing.
import { basename, dirname, join, normalize, resolve, sep } from "node:path";

export type GuardContext = {
  backupHeld: boolean;
  /** `<e2eRoot>/pending`: the only folder `defaults import` of koko's domain may read from. */
  pendingDir?: string;
  /** The `displayplacer` arguments of the restore file's `arrangement` entry, or null before one is saved. */
  arrangementArgs?: string[] | null;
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
const launchctlStops = new Set(["kill", "stop", "bootout", "remove"]);
const kokoReads = new Set(["ping", "state", "templates", "rules"]);
const kokoDomain = "dev.diegorv.koko-spaces";
const windowManager = "com.apple.WindowManager";
// The settings the drags need off (owner decision 10; D1 §4 preflight list); nothing else of macOS is written.
const windowManagerKeys = new Set(["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag", "EnableTilingOptionAccelerator", "EnableStandardClickToShowDesktop"]);

// `kh`'s subcommands, as `e2e/native/kh/main.swift` lists them; null for a one-word subcommand. Any other
// argv is refused, so a subcommand kh does not have never reaches it.
const khSubcommands: Record<string, readonly string[] | null> = {
  keys: ["post", "text", "set-value", "prompt-key"],
  mouse: ["drag", "click", "move"],
  windows: ["list", "frame", "set-frame", "focus", "close", "minimize", "unminimize", "title", "focused", "controls", "press", "texts", "grab"],
  displays: null,
  session: null,
  "release-all": null,
  selftest: null,
};

const refuse = (rule: string, reason: string): Classification => ({ allow: false, rule, reason });

/** The first argument that is not an option; `skipValueOf` lists options whose next token is their value. */
function verbOf(args: readonly string[], skipValueOf: readonly string[] = []): string | undefined {
  for (let i = 0; i < args.length; i++) {
    const a = args[i] as string;
    if (skipValueOf.includes(a)) i++;
    else if (!a.startsWith("-")) return a;
  }
  return undefined;
}

export function classify(argv: readonly string[], ctx: GuardContext): Classification {
  const first = argv[0];
  if (first === undefined || first === "") return refuse("empty-argv", "an empty argv names no program");
  const program = basename(first);
  const args = argv.slice(1);

  if (program === "pkill" || program === "killall") {
    return refuse("kill-by-name", `${program} matches processes by name, and the harness never kills by name`);
  }
  if (program === "kill") return refuse("kill", "kill is refused: the guard cannot yet check a pid against one the harness started");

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
    return { allow: true };
  }

  if (program === "open" && args.some(namesProtected)) {
    return refuse("open-protected-app", "opening Herdr or T3 Code would activate it and hand it the keyboard");
  }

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
    return known ? { allow: true } : refuse("kh-subcommand", `kh has no subcommand ${[group, sub].filter(Boolean).join(" ") || "(none)"}`);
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
    if (verb !== undefined && (desktopInput.has(verb) || verb.startsWith("key") || verb.startsWith("mouse"))) {
      return refuse("agent-desktop-input", `agent-desktop ${verb} posts input; the harness's input goes through kh`);
    }
    return { allow: true };
  }

  if (program === "koko" && !ctx.backupHeld) {
    // A flag after `--` is an operand, so it cannot make a mutation look read-only.
    const sep = args.indexOf("--");
    const flags = sep === -1 ? args : args.slice(0, sep);
    const readOnly =
      kokoReads.has(args[0] ?? "") || flags.includes("--help") || flags.includes("--version") || flags.includes("--dry-run");
    if (!readOnly) return refuse("koko-before-backup", "a koko mutation before the backup is held would change the owner's real state");
  }

  return { allow: true };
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
  if (!inE2eBuild(out) || !/^[A-Za-z0-9-]+$/.test(name)) return false;
  const native = join(dirname(dirname(out)), "native", name);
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
