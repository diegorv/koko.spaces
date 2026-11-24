import { describe, expect, test } from "bun:test";
import { classify, type GuardContext } from "./guard";

const before = { backupHeld: false };
const after = { backupHeld: true };

function refusedBy(argv: string[], ctx: GuardContext = after): string | null {
  const r = classify(argv, ctx);
  return r.allow ? null : r.rule;
}

describe("guard", () => {
  test("pkill and killall are refused whatever their arguments", () => {
    for (const argv of [["pkill"], ["pkill", "-f", "kitty"], ["/usr/bin/killall", "Finder"], ["killall", "-0", "x"]]) {
      expect(refusedBy(argv)).toBe("kill-by-name");
    }
  });

  test("kill is refused", () => {
    expect(refusedBy(["kill", "1234"])).toBe("kill");
    expect(refusedBy(["/bin/kill", "-TERM", "1234"])).toBe("kill");
  });

  test("an osascript that quits, closes, kills or activates Herdr or T3 Code is refused, by bundle id or by name", () => {
    const scripts = [
      'tell application id "dev.herdr.app" to quit',
      'tell application id "dev.herdr.core" to close every window',
      'tell application id "com.t3tools.t3code" to activate',
      'tell application id "com.t3tools.t3code" to reopen',
      'tell application id "com.apple.systemevents" to kill process "Herdr"',
      'tell application id "com.apple.systemevents" to tell process "T3 Code" to keystroke "q" using command down',
      'tell application id "com.apple.systemevents" to tell process "t3code" to key code 12',
      'tell application id "com.apple.systemevents" to delete process "HERDR"',
    ];
    for (const script of scripts) expect(refusedBy(["osascript", "-e", script])).toBe("osascript-protected-app");
    expect(refusedBy(["osascript", "-e", 'tell application id "dev.herdr.app"', "-e", "QUIT", "-e", "end tell"])).toBe(
      "osascript-protected-app",
    );
  });

  test("an osascript that runs a shell string is refused, whatever the string holds", () => {
    expect(refusedBy(["osascript", "-e", 'do shell script "pkill -x Herdr"'])).toBe("osascript-shell-string");
    expect(refusedBy(["osascript", "-e", 'do shell script "killall T3\\ Code"'])).toBe("osascript-shell-string");
    expect(refusedBy(["osascript", "-e", 'do shell script "echo hi"'])).toBe("osascript-shell-string");
    expect(refusedBy(["osascript", "-e", "DO  SHELL\nSCRIPT \"echo hi\""])).toBe("osascript-shell-string");
    expect(
      refusedBy(["osascript", "-l", "JavaScript", "-e", 'Application.currentApplication().doShellScript("killall T3\\ Code")']),
    ).toBe("osascript-shell-string");
  });

  test("an osascript that pkills, killalls, brings forward, clicks or performs an action on Herdr or T3 Code is refused", () => {
    const scripts = [
      'tell application id "com.apple.systemevents" to pkill process "Herdr"',
      'tell application id "com.apple.systemevents" to killall process "T3 Code"',
      'tell application id "com.apple.systemevents" to set frontmost of process "Herdr" to true',
      'tell application id "com.apple.systemevents" to click button 1 of window 1 of process "T3 Code"',
      'tell application id "com.apple.systemevents" to perform action "AXRaise" of window 1 of process "Herdr"',
    ];
    for (const script of scripts) expect(refusedBy(["osascript", "-e", script])).toBe("osascript-protected-app");
  });

  test("an osascript that addresses an app by name instead of by id is refused", () => {
    expect(refusedBy(["osascript", "-e", 'tell application "Finder" to get name of every window'])).toBe("osascript-app-by-name");
    expect(refusedBy(["osascript", "-e", 'tell app "System Events" to get name of every process'])).toBe("osascript-app-by-name");
  });

  test("an osascript with no -e script is refused because its text cannot be read", () => {
    expect(refusedBy(["osascript", "/tmp/x.scpt"])).toBe("osascript-no-inline-script");
  });

  test("open of Herdr or T3 Code is refused", () => {
    for (const argv of [
      ["open", "-a", "Herdr"],
      ["open", "-a", "T3 Code"],
      ["open", "-b", "dev.herdr.app"],
      ["open", "-b", "com.t3tools.t3code"],
      ["open", "/Applications/Herdr.app"],
      ["/usr/bin/open", "/Applications/T3Code.app"],
    ]) {
      expect(refusedBy(argv)).toBe("open-protected-app");
    }
    expect(refusedBy(["open", "-b", "com.google.Chrome", "--args", "--user-data-dir=/tmp/x"])).toBeNull();
  });

  test("a shell -c string, env, xargs, nohup and sudo are refused because their argv cannot be classified", () => {
    expect(refusedBy(["sh", "-c", "echo hi"])).toBe("shell-string");
    expect(refusedBy(["/bin/bash", "-lc", "echo hi"])).toBe("shell-string");
    expect(refusedBy(["zsh", "-c", "echo hi"])).toBe("shell-string");
    for (const program of ["env", "xargs", "nohup", "sudo", "/usr/bin/env"]) {
      expect(refusedBy([program, "pkill", "Herdr"])).toBe("unclassifiable-wrapper");
    }
  });

  test("nice, time, timeout and exec are refused, and caffeinate is refused when it is given a utility to run", () => {
    for (const argv of [
      ["nice", "pkill", "Herdr"],
      ["nice", "-n", "10", "pkill", "Herdr"],
      ["time", "killall", "Herdr"],
      ["/usr/bin/time", "killall", "Herdr"],
      ["timeout", "5", "pkill", "Herdr"],
      ["exec", "pkill", "Herdr"],
      ["caffeinate", "-i", "pkill", "Herdr"],
      ["caffeinate", "-t", "60", "pkill", "Herdr"],
      ["/usr/bin/caffeinate", "pkill", "Herdr"],
    ]) {
      expect(refusedBy(argv)).toBe("unclassifiable-wrapper");
    }
    expect(refusedBy(["caffeinate", "-dimsu"])).toBeNull();
    expect(refusedBy(["caffeinate", "-i", "-w", "1234"])).toBeNull();
    expect(refusedBy(["caffeinate", "-t", "60"])).toBeNull();
  });

  test("arch and command are refused, and find is refused when it runs a command", () => {
    expect(refusedBy(["arch", "-arm64", "pkill", "Herdr"])).toBe("unclassifiable-wrapper");
    expect(refusedBy(["command", "pkill", "Herdr"])).toBe("unclassifiable-wrapper");
    for (const flag of ["-exec", "-execdir", "-ok", "-okdir"]) {
      expect(refusedBy(["find", "/tmp", flag, "pkill", "Herdr", ";"])).toBe("unclassifiable-wrapper");
    }
    expect(refusedBy(["find", "/tmp", "-name", "*.json"])).toBeNull();
  });

  test("launchctl kill, stop, bootout and remove of Herdr or T3 Code are refused, and other launchctl calls pass", () => {
    for (const argv of [
      ["launchctl", "kill", "SIGTERM", "gui/501/dev.herdr.app"],
      ["launchctl", "stop", "dev.herdr.core"],
      ["launchctl", "bootout", "gui/501/com.t3tools.t3code"],
      ["/bin/launchctl", "remove", "dev.herdr.app"],
    ]) {
      expect(refusedBy(argv)).toBe("launchctl-protected");
    }
    expect(refusedBy(["launchctl", "kill", "SIGTERM", "gui/501/com.example.other"])).toBeNull();
    expect(refusedBy(["launchctl", "print", "gui/501/dev.herdr.app"])).toBeNull();
  });

  test("launchctl bootout of a whole domain and launchctl reboot are refused", () => {
    for (const argv of [
      ["launchctl", "bootout", "gui/501"],
      ["launchctl", "bootout", "user/501"],
      ["launchctl", "bootout", "system"],
      ["launchctl", "reboot"],
      ["launchctl", "reboot", "userspace"],
    ]) {
      expect(refusedBy(argv)).toBe("launchctl-domain");
    }
    expect(refusedBy(["launchctl", "bootout", "gui/501/com.example.other"])).toBeNull();
    expect(refusedBy(["launchctl", "bootout", "gui/501", "/tmp/com.example.other.plist"])).toBeNull();
  });

  test("rm, rmdir, unlink and trash are refused", () => {
    for (const program of ["rm", "rmdir", "unlink", "trash", "srm", "/bin/rm"]) expect(refusedBy([program, "/tmp/x"])).toBe("delete-file");
  });

  test("defaults write, delete, import and rename are refused, and defaults read and export pass", () => {
    for (const verb of ["write", "delete", "import", "rename"]) expect(refusedBy(["defaults", verb, "com.apple.dock", "x"])).toBe("defaults-write");
    expect(refusedBy(["defaults", "-currentHost", "write", "com.apple.dock", "x", "1"])).toBe("defaults-write");
    expect(refusedBy(["defaults", "-host", "mac2", "delete", "d"])).toBe("defaults-write");
    expect(refusedBy(["defaults", "read", "com.apple.WindowManager"])).toBeNull();
    expect(refusedBy(["defaults", "export", "dev.diegorv.koko-spaces", "-"])).toBeNull();
  });

  test("defaults import and delete pass only for koko's domain from pending, and defaults write and delete pass only for the four WindowManager keys", () => {
    const pendingDir = "/Users/o/Library/Application Support/koko-spaces-e2e/pending";
    const ctx = { backupHeld: true, pendingDir };
    const koko = "dev.diegorv.koko-spaces";
    expect(refusedBy(["defaults", "import", koko, `${pendingDir}/backup/defaults.plist`], ctx)).toBeNull();
    expect(refusedBy(["defaults", "import", koko, "/tmp/defaults.plist"], ctx)).toBe("defaults-write");
    expect(refusedBy(["defaults", "import", koko, `${pendingDir}/../x.plist`], ctx)).toBe("defaults-write");
    expect(refusedBy(["defaults", "import", koko, `${pendingDir}/backup/defaults.plist`])).toBe("defaults-write");
    expect(refusedBy(["defaults", "import", "com.apple.dock", `${pendingDir}/backup/defaults.plist`], ctx)).toBe("defaults-write");
    expect(refusedBy(["defaults", "delete", koko], ctx)).toBeNull();
    expect(refusedBy(["defaults", "delete", koko, "barTopInset"], ctx)).toBe("defaults-write");
    expect(refusedBy(["defaults", "write", koko, "barTopInset", "-int", "0"], ctx)).toBe("defaults-write");
    // Before the backup is held there is no copy of koko's domain, so neither write may run.
    expect(refusedBy(["defaults", "delete", koko], { backupHeld: false, pendingDir })).toBe("defaults-write");
    expect(refusedBy(["defaults", "import", koko, `${pendingDir}/backup/defaults.plist`], { backupHeld: false, pendingDir })).toBe("defaults-write");

    const wm = "com.apple.WindowManager";
    for (const key of ["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag", "EnableTilingOptionAccelerator", "EnableStandardClickToShowDesktop"]) {
      expect(refusedBy(["defaults", "write", wm, key, "-bool", "false"], ctx)).toBeNull();
      expect(refusedBy(["defaults", "write", wm, key, "-int", "0"], ctx)).toBeNull();
      expect(refusedBy(["defaults", "delete", wm, key], ctx)).toBeNull();
      expect(refusedBy(["defaults", "write", wm, key, "-string", "x"], ctx)).toBe("defaults-write");
      expect(refusedBy(["defaults", "write", wm, key, "-bool"], ctx)).toBe("defaults-write");
    }
    expect(refusedBy(["defaults", "write", wm, "GloballyEnabled", "-bool", "false"], ctx)).toBe("defaults-write");
    expect(refusedBy(["defaults", "delete", wm], ctx)).toBe("defaults-write");
    expect(refusedBy(["defaults", "-currentHost", "write", wm, "EnableTilingByEdgeDrag", "-bool", "false"], ctx)).toBe("defaults-write");
    expect(refusedBy(["defaults", "rename", wm, "EnableTilingByEdgeDrag", "x"], ctx)).toBe("defaults-write");
  });

  test("displayplacer passes for list and for the saved arrangement only", () => {
    const saved = ['id:A res:1470x956 origin:(0,0) degree:0', 'id:B res:1920x1080 origin:(-242,-1080) degree:0'];
    expect(refusedBy(["displayplacer", "list"])).toBeNull();
    expect(refusedBy(["displayplacer", ...saved])).toBe("displayplacer-arrangement");
    expect(refusedBy(["displayplacer", ...saved], { backupHeld: true, arrangementArgs: saved })).toBeNull();
    expect(refusedBy(["/opt/homebrew/bin/displayplacer", ...saved], { backupHeld: true, arrangementArgs: saved })).toBeNull();
    expect(refusedBy(["displayplacer", saved[0] as string], { backupHeld: true, arrangementArgs: saved })).toBe("displayplacer-arrangement");
    expect(refusedBy(["displayplacer", "list", "x"], { backupHeld: true, arrangementArgs: saved })).toBe("displayplacer-arrangement");
  });

  test("agent-desktop --headed and its input verbs are refused", () => {
    expect(refusedBy(["agent-desktop", "snapshot", "--headed"])).toBe("agent-desktop-headed");
    for (const verb of ["press", "type", "drag", "set-value", "right-click", "key", "keypress", "mouse", "mouse-move"]) {
      expect(refusedBy(["agent-desktop", verb, "@e1"])).toBe("agent-desktop-input");
    }
    expect(refusedBy(["agent-desktop", "click", "@e1"])).toBeNull();
    expect(refusedBy(["agent-desktop", "snapshot"])).toBeNull();
    expect(refusedBy(["agent-desktop", "screenshot", "/tmp/x.png"])).toBeNull();
  });

  test("a koko mutation is refused until the backup is held, and ping, state, templates, rules, --help, --version and --dry-run pass", () => {
    expect(refusedBy(["koko", "switch", "2"], before)).toBe("koko-before-backup");
    expect(refusedBy(["/usr/local/bin/koko", "zone", "1", "--window", "w1"], before)).toBe("koko-before-backup");
    expect(refusedBy(["koko"], before)).toBe("koko-before-backup");
    expect(refusedBy(["koko", "rename", "1", "--", "--dry-run"], before)).toBe("koko-before-backup");
    expect(refusedBy(["koko", "switch", "2"], after)).toBeNull();
    for (const argv of [
      ["koko", "ping"],
      ["koko", "state"],
      ["koko", "state", "--json"],
      ["koko", "templates"],
      ["koko", "rules"],
      ["koko", "--help"],
      ["koko", "switch", "--help"],
      ["koko", "--version"],
      ["koko", "switch", "2", "--dry-run"],
    ]) {
      expect(refusedBy(argv, before)).toBeNull();
    }
  });

  test("git, ps and an osascript that asks whether an app id is running pass", () => {
    expect(classify(["git", "rev-parse", "--short=7", "HEAD"], before)).toEqual({ allow: true });
    expect(classify(["ps", "-o", "lstart=", "-p", "1"], before)).toEqual({ allow: true });
    expect(classify(["osascript", "-e", 'application id "dev.herdr.app" is running'], before)).toEqual({ allow: true });
    expect(classify(["/bin/echo", "hi"], before)).toEqual({ allow: true });
  });

  test("swiftc for e2e/native and every kh subcommand are classified, and an unknown kh subcommand is refused", () => {
    const root = "/w/koko/e2e";
    const build = (out: string, ...sources: string[]) => ["swiftc", "-O", "-o", out, ...sources];
    expect(refusedBy(build(`${root}/.build/kh`, `${root}/native/kh/main.swift`, `${root}/native/kh/Keys.swift`), before)).toBeNull();
    expect(refusedBy(build("e2e/.build/kh", "e2e/native/kh/main.swift"), before)).toBeNull();
    expect(refusedBy(["/usr/bin/swiftc", "-O", "-o", `${root}/.build/KokoE2EWindow`, `${root}/native/KokoE2EWindow/main.swift`], before)).toBeNull();
    for (const argv of [
      build(`${root}/.build/kh`, `${root}/native/other/main.swift`),
      build(`${root}/.build/kh`, `${root}/native/kh/../../../x.swift`),
      build(`${root}/.build/kh`, `${root}/native/kh/main.c`),
      build(`${root}/.build/kh`),
      build("/tmp/.build/kh", "/tmp/native/kh/main.swift"),
      build(`${root}/bin/kh`, `${root}/native/kh/main.swift`),
      ["swiftc", "-o", `${root}/.build/kh`, `${root}/native/kh/main.swift`],
      ["swiftc", "-O", "-o", `${root}/.build/kh`, `${root}/native/kh/main.swift`, "-Xlinker", "x"],
      ["swiftc", "-typecheck", "scripts/smoke/ax.swift"],
    ]) {
      expect(refusedBy(argv, before)).toBe("swiftc-shape");
    }

    const kh = `${root}/.build/kh`;
    for (const sub of [
      ["keys", "post", "ctrl+alt+cmd+2", "--global"],
      ["keys", "text", "--koko-pid", "9", "--prompt-title", "Name", "Mail"],
      ["keys", "set-value", "--koko-pid", "9", "--prompt-title", "Name", "Mail"],
      ["keys", "prompt-key", "return", "--koko-pid", "9", "--prompt-title", "Name"],
      ["mouse", "drag", "--window", "42", "--from", "1,2", "--to", "3,4"],
      ["mouse", "click", "--desktop", "1,2"],
      ["mouse", "move", "1,2"],
      ...["list", "frame", "set-frame", "focus", "close", "minimize", "unminimize", "title", "focused", "controls", "press", "texts", "grab"].map((s) => ["windows", s]),
      ["displays"],
      ["session"],
      ["release-all"],
      ["selftest"],
    ]) {
      expect(refusedBy([kh, ...sub], before)).toBeNull();
    }
    for (const sub of [[], ["nosuch"], ["keys"], ["keys", "type"], ["mouse", "scroll"], ["windows", "unsaved"], ["app", "unsaved"], ["--help"]]) {
      expect(refusedBy([kh, ...sub], before)).toBe("kh-subcommand");
    }
  });

  test("kh runs only from an e2e/.build directory", () => {
    expect(refusedBy(["e2e/.build/kh", "selftest"], before)).toBeNull();
    for (const program of ["kh", "/tmp/kh", "/tmp/.build/kh", "/w/koko/e2e/bin/kh", "/w/koko/e2e/.build/sub/kh"]) {
      expect(refusedBy([program, "keys", "post", "ctrl+alt+cmd+2", "--global"], before)).toBe("kh-path");
    }
  });

  test("an empty argv is refused", () => {
    expect(refusedBy([])).toBe("empty-argv");
  });

  test("every refusal names its rule and gives a reason", () => {
    const r = classify(["pkill", "x"], after);
    expect(r.allow).toBe(false);
    if (!r.allow) expect(r.reason.length).toBeGreaterThan(0);
  });
});
