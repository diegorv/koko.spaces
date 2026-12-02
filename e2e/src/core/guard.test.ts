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
    expect(refusedBy(["open", "-g", "-b", "com.google.Chrome", "--args", "--new-window", "data:text/html,<title>koko-e2e-c1</title>"], { backupHeld: true })).toBeNull();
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

  test("right-click on a Build mode ref and a Dock item click are allowed in probe mode only, and refused in a scenario run", () => {
    const probe: GuardContext = { backupHeld: true, probeMode: true };
    // The Dock item's ref comes only from a snapshot of the Dock surface, so refusing that snapshot refuses the click.
    const dock = ["agent-desktop", "snapshot", "--app", "Dock", "--surface", "dock", "-i"];
    expect(refusedBy(["agent-desktop", "right-click", "@s1:e4"], after)).toBe("agent-desktop-input");
    expect(refusedBy(dock, after)).toBe("agent-desktop-dock");
    expect(refusedBy(["agent-desktop", "snapshot", "--surface=dock"], after)).toBe("agent-desktop-dock");
    expect(refusedBy(["agent-desktop", "right-click", "@s1:e4"], probe)).toBeNull();
    expect(refusedBy(dock, probe)).toBeNull();
    expect(refusedBy(["agent-desktop", "click", "@s2:e9"], probe)).toBeNull();
    // Probe mode allows nothing else: no --headed right-click, no other input verb.
    expect(refusedBy(["agent-desktop", "right-click", "@s1:e4", "--headed"], probe)).toBe("agent-desktop-headed");
    expect(refusedBy(["agent-desktop", "right-click", "@s1:e4", "@s1:e5"], probe)).toBe("agent-desktop-input");
    expect(refusedBy(["agent-desktop", "type", "@s1:e4", "x"], probe)).toBe("agent-desktop-input");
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

  test("after the files are restored, only rehome's send --window, zone --window and switch --display are allowed, and any other koko mutation is refused", () => {
    const live: GuardContext = { backupHeld: true, ownerStateLive: true };
    for (const argv of [
      ["koko", "send", "--json", "3", "--window", "41"],
      ["koko", "send", "--json", "id:7", "--window", "41"],
      ["koko", "zone", "--json", "2", "--window", "41"],
      ["koko", "switch", "--json", "3", "--display", "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0"],
      ["koko", "switch", "--json", "id:7", "--display", "main"],
      ["koko", "ping"],
      ["koko", "state"],
      ["koko", "switch", "--json", "--dry-run", "1", "--display", "main"],
    ]) {
      expect({ argv, rule: refusedBy(argv, live) }).toEqual({ argv, rule: null });
    }
    for (const argv of [
      ["koko", "switch", "2"],
      ["koko", "send", "3", "--window", "41"],
      ["koko", "send", "--json", "Dev", "--window", "41"],
      ["koko", "send", "--json", "3"],
      ["koko", "zone", "--json", "2"],
      ["koko", "zone", "--json", "2", "--window", "41", "--display", "main"],
      ["koko", "switch", "--json", "3", "--display", "focused"],
      ["koko", "rename", "--json", "1", "Mine"],
      ["koko", "delete", "--json", "1", "--yes", "--display", "main"],
      ["koko", "show-all", "--json"],
      ["koko", "focus", "--json", "41"],
    ]) {
      expect({ argv, rule: refusedBy(argv, live) }).toEqual({ argv, rule: "koko-owner-state-live" });
    }
    // Before that phase the same mutations pass once the backup is held.
    expect(refusedBy(["koko", "rename", "--json", "1", "Mine"], after)).toBeNull();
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
      ...["list", "frame", "set-frame", "focus", "minimize", "unminimize", "title", "focused", "controls", "press", "texts", "grab"].map((s) => ["windows", s]),
      ["app", "list"],
      ["app", "activate", "--pid", "9"],
      ["app", "unsaved", "--pid", "9"],
      ["displays"],
      ["session"],
      ["release-all"],
      ["selftest"],
    ]) {
      expect(refusedBy([kh, ...sub], before)).toBeNull();
    }
    for (const sub of [[], ["nosuch"], ["keys"], ["keys", "type"], ["mouse", "scroll"], ["windows", "unsaved"], ["app"], ["app", "quit"], ["--help"]]) {
      expect(refusedBy([kh, ...sub], before)).toBe("kh-subcommand");
    }
    // windows close is known too, and closes only a window of the suite's (below).
    expect(refusedBy([kh, "windows", "close", "42"], { backupHeld: false, ownedWindows: [42] })).toBeNull();
  });

  test("the app driver's open, osascript, code, codesign and agent-desktop argv are classified, while open -a and a quit of a never app stay refused", () => {
    const root = "/w/koko/e2e";
    const runTmp = "/var/folders/x/T/koko-e2e-r1/";
    const ctx: GuardContext = { backupHeld: true, runTmp, ownedPids: [{ pid: 123, lstart: "x", lastRead: "x" }] };
    for (const argv of [
      ["open", "-b", "com.google.Chrome"],
      ["open", "-g", "-b", "net.whatsapp.WhatsApp"],
      ["open", "-g", "-b", "com.google.Chrome", "--args", "--new-window", "data:text/html,<title>koko-e2e-c1</title>"],
      ["open", "-n", "-g", "-b", "net.kovidgoyal.kitty", "--args", "--title", "koko-e2e-k1"],
      ["open", "-n", "-g", `${root}/.build/KokoE2EWindow.app`, "--args", "--title", "koko-e2e-sink", "--frame", "0,33,400,300"],
      ["open", "/Users/o/Applications/koko.spaces.app"],
      ["osascript", "-e", 'tell application id "net.whatsapp.WhatsApp" to quit'],
      ["osascript", "-e", 'tell application id "com.google.Chrome" to quit'],
      ["osascript", "-e", 'tell application id "dev.diegorv.koko-spaces" to quit'],
      ["osascript", "-e", 'tell application id "com.google.Chrome" to set titles to title of every window', "-e", "set text item delimiters to linefeed", "-e", "titles as text"],
      ["osascript", "-e", `tell application id "com.apple.finder" to make new Finder window to POSIX file "${runTmp}finder-f1"`],
      ["code", "-n", `${runTmp}vscode-c1`],
      ["codesign", "--force", "--sign", "-", `${root}/.build/KokoE2EWindow.app`],
      ["plutil", "-extract", "CFBundleIdentifier", "raw", `${root}/.build/KokoE2EWindow.app/Contents/Info.plist`],
      ["plutil", "-extract", "CFBundleVersion", "raw", "-o", "-", "/Users/o/Applications/koko.spaces.app/Contents/Info.plist"],
      ["plutil", "-convert", "xml1", "-o", "-", "/Users/o/Library/Application Support/koko-spaces-e2e/pending/backup/defaults.plist"],
      ["ps", "-A", "-o", "pid=,ppid=,comm="],
      ["ps", "-o", "args=", "-p", "123"],
      ...["snapshot", "find", "click", "screenshot", "status", "list-displays"].map((v) => ["agent-desktop", v]),
      ["swiftc", "-O", "-o", `${root}/.build/KokoE2EWindow.app/Contents/MacOS/KokoE2EWindow`, `${root}/native/KokoE2EWindow/main.swift`],
    ]) {
      expect(`${argv.join(" ")} -> ${refusedBy(argv, ctx)}`).toBe(`${argv.join(" ")} -> null`);
    }
    for (const [argv, rule] of [
      [["open", "-a", "Google Chrome"], "open-by-name"],
      [["open", "-na", "Google Chrome", "--args", "--new-window"], "open-by-name"],
      [["open", "-b", "com.example.unknown"], "open-shape"],
      [["open", "-b", "com.google.Chrome", "-F"], "open-shape"],
      [["open", "/Applications/Google Chrome.app"], "open-shape"],
      [["open", "-n", "/tmp/.build/KokoE2EWindow.app"], "open-shape"],
      [["open", "https://example.com"], "open-shape"],
      [["osascript", "-e", 'tell application id "com.apple.finder" to quit'], "osascript-never-quit"],
      [["osascript", "-e", 'tell application id "com.googlecode.iterm2" to quit'], "osascript-never-quit"],
      [["osascript", "-e", 'tell application id "dev.herdr.app" to quit'], "osascript-protected-app"],
      [["osascript", "-e", 'tell application id "com.apple.Safari" to quit'], "osascript-quit-unknown"],
      [["osascript", "-e", 'tell application id "com.apple.mail" to quit'], "osascript-quit-unknown"],
      [["osascript", "-e", 'tell application id "net.whatsapp.WhatsApp" to quit', "-e", 'tell application id "com.apple.mail" to quit'], "osascript-quit-unknown"],
      [["open", "-n", "-g", "-b", "com.google.Chrome", "--args", "--new-window"], "open-shape"],
      [["open", "-n", "-g", "-b", "com.google.Chrome", "--args", "--user-data-dir=/Users/o/Library/Application Support/Google/Chrome"], "open-shape"],
      [["code", "-n", "/Users/o/Dev/project"], "code-shape"],
      [["code", "-n", `${runTmp}../../escape`], "code-shape"],
      [["code", `${runTmp}vscode-c1`], "code-shape"],
      [["codesign", "--force", "--sign", "-", "/Applications/Google Chrome.app"], "codesign-shape"],
      [["codesign", "--remove-signature", `${root}/.build/KokoE2EWindow.app`], "codesign-shape"],
      [["plutil", "-replace", "CFBundleIdentifier", "-string", "x", `${root}/.build/KokoE2EWindow.app/Contents/Info.plist`], "plutil-write"],
      [["plutil", "-convert", "xml1", "/Users/o/Library/Preferences/dev.diegorv.koko-spaces.plist"], "plutil-write"],
      [["plutil", "-convert", "xml1", "-o", "/tmp/out.plist", "/Users/o/Library/Preferences/dev.diegorv.koko-spaces.plist"], "plutil-write"],
      [["agent-desktop", "launch", "Google Chrome"], "agent-desktop-verb"],
      [["agent-desktop", "close-app", "Herdr"], "agent-desktop-verb"],
      [["agent-desktop", "list-windows"], "agent-desktop-verb"],
      [["agent-desktop", "click", "@e1", "--headed"], "agent-desktop-headed"],
      [["swiftc", "-O", "-o", `${root}/.build/KokoE2EWindow.app/Contents/MacOS/kh`, `${root}/native/KokoE2EWindow/main.swift`], "swiftc-shape"],
    ] as const) {
      expect(`${argv.join(" ")} -> ${refusedBy([...argv], ctx)}`).toBe(`${argv.join(" ")} -> ${rule}`);
    }
    // Without the run's temp folder no code -n passes.
    expect(refusedBy(["code", "-n", `${runTmp}vscode-c1`], after)).toBe("code-shape");
  });

  test("the suite's Chrome window and Chrome's quit and reopen are allowed, and Herdr and T3 Code are still refused", () => {
    // The owner's Chrome: no suite pid and no run temp folder are needed (owner decision 12).
    const ctx: GuardContext = { backupHeld: true };
    const page = "data:text/html,<title>koko-e2e-c1</title>";
    for (const argv of [
      ["open", "-g", "-b", "com.google.Chrome", "--args", "--new-window", page],
      ["osascript", "-e", 'tell application id "com.google.Chrome"', "-e", "set w to make new window", "-e", `set URL of active tab of w to "${page}"`, "-e", "end tell"],
      ["osascript", "-e", 'tell application id "com.google.Chrome" to quit'],
      // The reopen of a reopen test, and the teardown's relaunch.
      ["open", "-b", "com.google.Chrome"],
      ["open", "-g", "-b", "com.google.Chrome"],
    ]) {
      expect(`${argv.join(" ")} -> ${refusedBy(argv, ctx)}`).toBe(`${argv.join(" ")} -> null`);
    }
    // Nothing else for Chrome: no second instance, no other profile, no other page or flag.
    for (const argv of [
      ["open", "-n", "-g", "-b", "com.google.Chrome", "--args", "--new-window", page],
      ["open", "-n", "-b", "com.google.Chrome"],
      ["open", "-g", "-b", "com.google.Chrome", "--args", "--user-data-dir=/tmp/koko-e2e-r1/chrome-profile", "--new-window", page],
      ["open", "-g", "-b", "com.google.Chrome", "--args", "--new-window", "https://example.com"],
      ["open", "-g", "-b", "com.google.Chrome", "--args", "--new-window"],
      ["open", "-g", "-b", "com.google.Chrome", "--args", "--new-window", page, "--incognito"],
    ]) {
      expect(`${argv.join(" ")} -> ${refusedBy(argv, ctx)}`).toBe(`${argv.join(" ")} -> open-shape`);
    }
    // Any other script for the owner's Chrome could close a window or tab of the owner's.
    const chrome = 'tell application id "com.google.Chrome"';
    for (const argv of [
      ["osascript", "-e", `${chrome} to close every window`],
      ["osascript", "-e", `${chrome} to close active tab of window 1`],
      ["osascript", "-e", `${chrome} to delete tab 1 of window 1`],
      ["osascript", "-e", `${chrome} to execute active tab of window 1 javascript "1"`],
      ["osascript", "-e", chrome, "-e", "close window 1", "-e", "end tell"],
      ["osascript", "-e", chrome, "-e", "set w to make new window", "-e", 'set URL of active tab of w to "https://example.com"', "-e", "end tell"],
      ["osascript", "-e", chrome, "-e", "set w to make new window", "-e", `set URL of active tab of w to "${page}"`, "-e", "close window 1", "-e", "end tell"],
      ["osascript", "-e", `${chrome} to quit`, "-e", `${chrome} to close every window`],
      // Bundle ids match without regard to case.
      ["osascript", "-e", 'tell application id "com.google.chrome" to close every window'],
    ]) {
      expect(`${argv.join(" ")} -> ${refusedBy(argv, ctx)}`).toBe(`${argv.join(" ")} -> osascript-chrome-shape`);
    }
    for (const [argv, rule] of [
      [["open", "-g", "-b", "dev.herdr.app"], "open-protected-app"],
      [["open", "-g", "-b", "com.t3tools.t3code", "--args", "--new-window", page], "open-protected-app"],
      [["osascript", "-e", 'tell application id "dev.herdr.app" to quit'], "osascript-protected-app"],
      [["osascript", "-e", 'tell application id "com.t3tools.t3code" to quit'], "osascript-protected-app"],
      [["osascript", "-e", 'tell application id "com.t3tools.t3code" to activate'], "osascript-protected-app"],
      [["osascript", "-e", 'tell application id "com.apple.systemevents" to keystroke "x"', "-e", "-- Herdr"], "osascript-protected-app"],
    ] as const) {
      expect(`${argv.join(" ")} -> ${refusedBy([...argv], ctx)}`).toBe(`${argv.join(" ")} -> ${rule}`);
    }
  });

  test("kh app activate, windows focus and windows close are refused for a protected app, and close for a window the registry does not hold", () => {
    const kh = "/w/koko/e2e/.build/kh";
    const ctx: GuardContext = { backupHeld: true, protectedPids: [300], protectedWindows: [408394], ownedWindows: [5001] };
    expect(refusedBy([kh, "app", "activate", "--pid", "300"], ctx)).toBe("kh-protected");
    expect(refusedBy([kh, "app", "activate", "--pid", "301", "--cap-ms", "2000"], ctx)).toBeNull();
    expect(refusedBy([kh, "windows", "focus", "408394", "--cap-ms", "2000"], ctx)).toBe("kh-protected");
    expect(refusedBy([kh, "windows", "close", "408394"], ctx)).toBe("kh-protected");
    expect(refusedBy([kh, "windows", "close", "5002"], ctx)).toBe("kh-close-unowned");
    expect(refusedBy([kh, "windows", "close", "5002"], after)).toBe("kh-close-unowned");
    expect(refusedBy([kh, "windows", "close", "5001"], ctx)).toBeNull();
    expect(refusedBy([kh, "windows", "focus", "5001"], ctx)).toBeNull();
  });

  test("kill -TERM is allowed only for a registered pid whose lstart matches, and every other kill stays refused", () => {
    const l = "Tue Nov 24 14:00:05 2026";
    const ctx: GuardContext = {
      backupHeld: true,
      ownedPids: [
        { pid: 700, lstart: l, lastRead: l },
        { pid: 701, lstart: l, lastRead: "Tue Nov 24 15:12:00 2026" },
        { pid: 702, lstart: l, lastRead: null },
      ],
    };
    expect(refusedBy(["kill", "-TERM", "700"], ctx)).toBeNull();
    expect(refusedBy(["/bin/kill", "-TERM", "700"], ctx)).toBeNull();
    for (const argv of [
      ["kill", "-TERM", "701"],
      ["kill", "-TERM", "702"],
      ["kill", "-TERM", "703"],
      ["kill", "-KILL", "700"],
      ["kill", "-9", "700"],
      ["kill", "700"],
      ["kill", "-TERM", "700", "701"],
      ["kill", "-TERM", "-700"],
      ["kill", "-TERM", "0"],
    ]) {
      expect(`${argv.join(" ")} -> ${refusedBy(argv, ctx)}`).toBe(`${argv.join(" ")} -> kill`);
    }
    expect(refusedBy(["kill", "-TERM", "700"], after)).toBe("kill");
  });

  test("kh mouse click --dock passes and an unknown click mode is refused", () => {
    const kh = "/w/koko/e2e/.build/kh";
    expect(refusedBy([kh, "mouse", "click", "--dock", "735,930", "--item", "GitHub Desktop"])).toBeNull();
    expect(refusedBy([kh, "mouse", "click", "--desktop", "-100,-500"])).toBeNull();
    for (const sub of [
      ["--right", "1,2"],
      ["--dock"],
      // A Dock click names the item kh must find at the point.
      ["--dock", "735,930"],
      ["--dock", "735,930", "--item", ""],
      ["--desktop", "1,2", "--item", "GitHub Desktop"],
      ["--dock", "1,2", "--desktop", "1,2"],
      ["--dock", "1,2", "3,4"],
      ["1,2"],
      [],
    ]) {
      expect(`${sub.join(" ")} -> ${refusedBy([kh, "mouse", "click", ...sub])}`).toBe(`${sub.join(" ")} -> kh-click-mode`);
    }
  });

  test("day-02's Chrome forms pass: a link to a page in the run's temp folder, 24 data: tabs into the suite's window, and closing the link's tab", () => {
    const ctx: GuardContext = { backupHeld: true, runTmp: "/tmp/koko-e2e-r1" };
    const chrome = 'tell application id "com.google.Chrome"';
    const tabs = ["osascript", "-e", chrome, "-e", 'set w to first window whose title is "koko-e2e-B"', "-e", "repeat 24 times", "-e", 'make new tab at end of tabs of w with properties {URL:"data:text/html,<title>koko-e2e-B.tab</title>"}', "-e", "end repeat", "-e", "end tell"];
    const closeLink = ["osascript", "-e", chrome, "-e", "repeat with w in windows", "-e", 'close (every tab of w whose title is "koko-e2e-link")', "-e", "end repeat", "-e", "end tell"];
    for (const argv of [["open", "-b", "com.google.Chrome", "file:///tmp/koko-e2e-r1/koko-e2e-link.html"], tabs, closeLink]) {
      expect(`${argv.join(" ")} -> ${refusedBy(argv, ctx)}`).toBe(`${argv.join(" ")} -> null`);
    }
    // A link outside the run's folder, another scheme, or no run folder at all.
    for (const [argv, c] of [
      [["open", "-b", "com.google.Chrome", "file:///Users/someone/secret.html"], ctx],
      [["open", "-b", "com.google.Chrome", "file:///tmp/koko-e2e-r1/../x.html"], ctx],
      // Chrome decodes %2e%2e as .., so an encoded traversal would leave the run's folder.
      [["open", "-b", "com.google.Chrome", "file:///tmp/koko-e2e-r1/%2e%2e/%2e%2e/Users/x/y.html"], ctx],
      [["open", "-b", "com.google.Chrome", "file:///tmp/koko-e2e-r1/koko-e2e-link.html?x=1.html"], ctx],
      [["open", "-b", "com.google.Chrome", "https://example.com"], ctx],
      [["open", "-n", "-b", "com.google.Chrome", "file:///tmp/koko-e2e-r1/koko-e2e-link.html"], ctx],
      [["open", "-b", "com.google.Chrome", "file:///tmp/koko-e2e-r1/koko-e2e-link.html"], after],
    ] as const) {
      expect(`${argv.join(" ")} -> ${refusedBy([...argv], c)}`).toBe(`${argv.join(" ")} -> open-shape`);
    }
    // Tabs only into a suite window, with the suite's page; a close only of the link's own tab.
    for (const argv of [
      tabs.map((a) => a.replace("koko-e2e-B", "Inbox")),
      tabs.map((a) => a.replace("data:text/html,<title>koko-e2e-B.tab</title>", "https://example.com")),
      // At most 99 tabs, and at least one.
      tabs.map((a) => a.replace("repeat 24 times", "repeat 999999 times")),
      tabs.map((a) => a.replace("repeat 24 times", "repeat 0 times")),
      closeLink.map((a) => a.replace("koko-e2e-link", "Inbox")),
      closeLink.map((a) => a.replace(' whose title is "koko-e2e-link"', "")),
    ]) {
      expect(`${argv.join(" ")} -> ${refusedBy(argv, ctx)}`).toBe(`${argv.join(" ")} -> osascript-chrome-shape`);
    }
  });

  test("a scenario run may read the Dock's item bounds in its own agent-desktop session, and nothing else runs in that session", () => {
    const read = ["agent-desktop", "snapshot", "--app", "Dock", "--surface", "dock", "--include-bounds", "--session", "koko-e2e-dock"];
    expect(refusedBy(read, after)).toBeNull();
    // Its refs live in that session only, so a click on one would need the session too.
    expect(refusedBy(["agent-desktop", "click", "@s1:e4", "--session", "koko-e2e-dock"], after)).toBe("agent-desktop-dock");
    expect(refusedBy(["agent-desktop", "snapshot", "--app", "Dock", "--surface", "dock", "--include-bounds"], after)).toBe("agent-desktop-dock");
    expect(refusedBy([...read, "-i"], after)).toBe("agent-desktop-dock");
    expect(refusedBy(["agent-desktop", "snapshot", "--app", "koko.spaces", "--session", "koko-e2e-dock"], after)).toBe("agent-desktop-dock");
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
