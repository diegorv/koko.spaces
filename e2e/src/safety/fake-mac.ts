// Test-only: a Mac the safety self-tests drive through the real proc and guard. It plays koko, `defaults`,
// `plutil`, `ps`, `pgrep`, `displayplacer`, `caffeinate`, `log stream`, `git` and kh's `app list` and
// `windows frame` on a temp home, so no test touches the real desk.
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { FakeClock } from "../core/clock";
import type { GuardContext } from "../core/guard";
import type { KhDisplay, KhRect } from "../drivers/kh-types";
import { makeProc, type Proc, type SpawnRequest, type Spawned, type Spawner } from "../core/proc";
import { envelope } from "../fixtures/events";
import { mutationLine } from "../fixtures/koko-replies";
import { showAll } from "../fixtures/koko-state";
import { moveAside } from "./fs";
import { pathsOf, type Paths } from "./paths";

const body = (text: string) => new Response(text).body as ReadableStream<Uint8Array>;

export function answered(stdout: string, exit = 0, stderr = ""): Spawned {
  return { pid: 9000, stdout: body(stdout), stderr: body(stderr), exited: Promise.resolve(exit), exitCode: exit, signalCode: null, kill: () => {} };
}

/** A child that runs until it is signalled; `out` writes to its stdout. */
function lingering(pid: number, onStop: () => void, onOut?: (write: (line: string) => void) => void): Spawned {
  let resolveExit!: (code: number) => void;
  let out!: ReadableStreamDefaultController<Uint8Array>;
  const child = {
    pid,
    stdout: new ReadableStream<Uint8Array>({ start: (c) => void (out = c) }),
    stderr: body(""),
    exited: new Promise<number>((r) => (resolveExit = r)),
    exitCode: null as number | null,
    signalCode: null as string | null,
    kill(signal: "SIGTERM" | "SIGKILL") {
      if (child.signalCode !== null) return;
      child.signalCode = signal;
      out.close();
      onStop();
      resolveExit(143);
    },
  };
  onOut?.((line) => {
    if (child.signalCode === null) out.enqueue(new TextEncoder().encode(`${line}\n`));
  });
  return child;
}

/** A live schema-6 read model, on one line: the show-all fixture of ReadModelTests, as a running app gives it. */
const liveState = JSON.stringify({
  ...(JSON.parse(showAll.text) as object),
  focusedDisplay: "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
  pid: 68444,
  revision: "68444:13",
  source: "live",
  trust: "trusted",
});

/** The lines of `koko --help` the capability probe reads. */
const kokoHelp = ["koko send <workspace> [--window <key>] [--dry-run] [--if-rev <revision>] [--json]", "koko zone <n> [--window <key>] [--dry-run] [--if-rev <revision>] [--json]", ""].join("\n");

export const ownerState = '{"schemaVersion":6,"workspaces":["Ai","Code","Dev"]}\n';
export const ownerSettings = '{"schemaVersion":1,"barTopInset":54,"focusBorderColor":"#FF8800","templates":[{"name":"Mine","zones":[]}]}\n';
export const ownerSnapshot = '{"bar":"owner"}\n';
export const ownerDefaults = "<plist>owner defaults</plist>\n";
export const harnessPid = 4242;
/** A fake plist with one key per line, its keys in the reverse order. */
export const reversedKeys = (plist: string): string => `${plist.split("\n").filter(Boolean).reverse().join("\n")}\n`;

export const defaultsExportFailures = ["exit", "timeout", "timeout-zero", "signal", "spawn", "missing", "non-regular", "unreadable"] as const;
export type DefaultsExportFailure = (typeof defaultsExportFailures)[number];

export class FakeMac {
  readonly home = mkdtempSync(join(tmpdir(), "koko-e2e-mac-"));
  readonly applications = join(this.home, "Applications");
  readonly paths: Paths = pathsOf(this.home, this.applications);
  readonly clock = new FakeClock(new Date(2026, 10, 24, 10, 15, 0).getTime());
  readonly calls: string[][] = [];
  readonly koko = {
    running: true,
    pid: 501,
    version: "0.4.0",
    build: "57",
    ready: true,
    trust: "trusted",
    quitStderr: null as string | null,
    quitHangs: false,
    /** The run's koko writes its state on quit, as the real one does. */
    writesOnQuit: false,
    launches: 0,
    quits: 0,
    state: () => liveState,
    /** Commands this koko lacks: their `--help` is a usage error. */
    missing: [] as string[],
    /** The reply (stdout and exit) to a `koko <args>` call the fake does not answer otherwise. */
    reply: null as ((args: string[]) => { stdout: string; exit: number } | null) | null,
  };
  /** Every `log stream` started, and whether it was stopped. */
  readonly logStreams: { pid: number; stopped: boolean; write: (line: string) => void }[] = [];
  chromeRunning = false;
  /** Running catalog apps `kh app list` shows beside Chrome; an Apple Event quit of one's bundle ends it. */
  readonly apps: { pid: number; bundle: string }[] = [];
  /** `git rev-parse --short=7 HEAD`, or null for a failing git. */
  git = { head: "abc1234" as string | null, status: "" };
  /** koko's exported defaults domain; null when the domain does not exist. */
  kokoDefaults: string | null = ownerDefaults;
  /** Injected children/filesystem output, still handled by production makeProc and capture code. */
  defaultsExportFailure: DefaultsExportFailure | null = null;
  defaultsImportFailure = false;
  /** The real export after an import can list the domain's keys in another order: here, reversed. */
  defaultsImportReversesKeys = false;
  readonly wm = new Map<string, string>();
  displayplacer = { current: ['id:A res:1470x956 origin:(0,0) degree:0', 'id:B res:1920x1080 origin:(-242,-1080) degree:0'], applies: true };
  /** pid → `ps -o lstart=`. */
  readonly processes = new Map<number, string>([[harnessPid, "Tue Nov 24 10:00:00 2026"]]);
  readonly caffeinates: { pid: number; stopped: boolean }[] = [];
  /** The windows `kh windows list` shows, Chrome at 0,0 800 × 600 unless given; `kh windows close <id>` removes one. */
  readonly khWindows: { id: number; pid: number; bundle?: string; frame?: KhRect }[] = [];
  /** What `kh displays` answers: the MacBook alone. */
  khDisplays: KhDisplay[] = [{ cgId: 1, uuid: "MB", main: true, builtIn: true, name: "Built-in Retina Display", frame: { x: 0, y: 0, w: 1470, h: 956 }, visible: { x: 0, y: 33, w: 1470, h: 857 } }];
  /** What `ps -A -o args=` lists, one process per line. */
  psArgs: string[] = [];
  /** Called before each argv is answered, so a test can change the Mac mid-sequence. */
  onArgv?: (argv: string[]) => void;
  /** What `kh session` answers: an idle, unlocked Mac with the drag settings off. */
  khSession = {
    locked: false,
    onConsole: true,
    displayAsleep: { "1": false } as Record<string, boolean>,
    hidIdleS: 600,
    tcc: { accessibility: true, postEvent: true, screenCapture: true },
    wm: { EnableTilingByEdgeDrag: 0, EnableTopTilingByEdgeDrag: 0, EnableTilingOptionAccelerator: 0, EnableStandardClickToShowDesktop: 0 } as Record<string, number | null>,
  };
  private nextPid = 600;

  constructor() {
    this.install();
    this.writeOwnerFiles();
    if (this.koko.running) this.startKoko(false);
  }

  install(o: { version?: string; build?: string; binary?: string } = {}): void {
    this.koko.version = o.version ?? this.koko.version;
    this.koko.build = o.build ?? this.koko.build;
    const macos = dirname(this.paths.kokoBinary);
    mkdirSync(macos, { recursive: true });
    writeFileSync(join(this.paths.kokoApp, "Contents", "Info.plist"), "<plist/>");
    writeFileSync(this.paths.kokoBinary, o.binary ?? `binary ${this.koko.build}`);
    writeFileSync(join(macos, "koko"), "cli");
    if (!existsSync(this.paths.kokoCli)) {
      mkdirSync(dirname(this.paths.kokoCli), { recursive: true });
      symlinkSync(join(macos, "koko"), this.paths.kokoCli);
    }
  }

  writeOwnerFiles(): void {
    const f = this.paths.kokoFolder;
    mkdirSync(join(f, "socket"), { recursive: true });
    mkdirSync(join(f, "old"), { recursive: true });
    writeFileSync(join(f, "state.json"), ownerState);
    writeFileSync(join(f, "settings.json"), ownerSettings);
    writeFileSync(join(f, "snapshot.json"), ownerSnapshot);
    writeFileSync(join(f, "old", "state.json.bad"), "bad\n");
  }

  file(name: string): string | null {
    const p = join(this.paths.kokoFolder, name);
    return existsSync(p) ? readFileSync(p, "utf8") : null;
  }

  proc(guard: () => GuardContext = () => ({ backupHeld: false, pendingDir: this.paths.pending })): Proc {
    return makeProc({ guardContext: guard, spawn: this.spawner, clock: this.clock });
  }

  private startKoko(launched = true): void {
    this.koko.running = true;
    if (launched) {
      this.koko.pid = this.nextPid++;
      this.koko.launches++;
    }
    this.processes.set(this.koko.pid, `Tue Nov 24 10:0${this.koko.launches}:00 2026`);
    mkdirSync(join(this.paths.kokoFolder, "socket"), { recursive: true });
    writeFileSync(this.paths.kokoSocket, "");
    if (this.file("state.json") === null) writeFileSync(join(this.paths.kokoFolder, "state.json"), '{"fresh":true}\n');
    if (this.file("settings.json") === null) writeFileSync(join(this.paths.kokoFolder, "settings.json"), '{"schemaVersion":1}\n');
  }

  private stopKoko(): void {
    this.koko.running = false;
    this.koko.quits++;
    this.processes.delete(this.koko.pid);
    if (this.koko.writesOnQuit) writeFileSync(join(this.paths.kokoFolder, "state.json"), `{"runState":${this.koko.quits}}\n`);
    if (existsSync(this.paths.kokoSocket)) moveAside(this.paths.kokoSocket, join(this.home, ".gone"));
  }

  /** `log stream`'s timestamp for `ms`, in local time with its offset. */
  logTimestamp(ms: number): string {
    const d = new Date(ms);
    const p = (n: number, w = 2) => String(n).padStart(w, "0");
    const off = -d.getTimezoneOffset();
    const sign = off < 0 ? "-" : "+";
    return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())} ${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())}.${p(d.getMilliseconds(), 3)}000${sign}${p(Math.floor(Math.abs(off) / 60))}${p(Math.abs(off) % 60)}`;
  }

  /** koko writes `message` to its events log now. */
  logLine(message: string): void {
    for (const s of this.logStreams) s.write(envelope(message, this.logTimestamp(this.clock.now())));
  }

  /** The CLI symlink or the app binary it resolves to. */
  private isKokoCli(program: string | undefined): boolean {
    if (program === undefined) return false;
    if (program === this.paths.kokoCli) return true;
    return existsSync(program) && existsSync(this.paths.kokoCli) && realpathSync(program) === realpathSync(this.paths.kokoCli);
  }

  readonly spawner: Spawner = (req: SpawnRequest) => {
    const argv = req.cmd;
    this.calls.push(argv);
    this.onArgv?.(argv);
    if (argv.join(" ") === "plutil -convert json -o - -") return answered(req.stdin ?? "");
    // The real XML form sorts a dictionary's keys; a fake plist holds one key per line.
    if (argv.length === 6 && argv.slice(0, 5).join(" ") === "plutil -convert xml1 -o -") {
      const path = argv[5] as string;
      if (!existsSync(path)) return answered("", 1, `${path}: file does not exist or is not readable\n`);
      return answered(readFileSync(path, "utf8").split("\n").filter(Boolean).sort().join("\n"));
    }
    return this.answer(argv);
  };

  private answer(argv: string[]): Spawned {
    const [program, ...args] = argv;
    const a = args.join(" ");
    // Of the catalog's apps only Chrome and the ones a test puts in `apps` run, and every window keeps one frame.
    if (program?.endsWith("/kh") === true && a === "app list") {
      const chrome = this.chromeRunning ? [{ pid: 777, bundle: "com.google.Chrome", name: "Google Chrome", activationPolicy: "regular" }] : [];
      const apps = [...chrome, ...this.apps.map((x) => ({ ...x, name: null, activationPolicy: "regular" }))];
      return answered(`${JSON.stringify({ apps })}\n`);
    }
    if (program?.endsWith("/kh") === true && args[0] === "windows" && args[1] === "list") {
      const at = args.indexOf("--pid");
      const pid = at === -1 ? undefined : Number(args[at + 1]);
      const windows = this.khWindows.filter((w) => pid === undefined || w.pid === pid).map((w) => ({ bundle: "com.google.Chrome", layer: 0, onscreen: true, alpha: 1, frame: { x: 0, y: 0, w: 800, h: 600 }, ...w }));
      return answered(`${JSON.stringify({ windows })}\n`);
    }
    if (program?.endsWith("/kh") === true && a === "displays") return answered(`${JSON.stringify({ displays: this.khDisplays })}\n`);
    if (program?.endsWith("/kh") === true && args[0] === "windows" && args[1] === "close") {
      const at = this.khWindows.findIndex((w) => w.id === Number(args[2]));
      if (at !== -1) this.khWindows.splice(at, 1);
      return answered(`${JSON.stringify({ closed: Number(args[2]) })}\n`);
    }
    if (program?.endsWith("/kh") === true && args[0] === "windows" && args[1] === "frame") {
      return answered(`${JSON.stringify({ id: Number(args[2]), frame: { x: 40, y: 80, w: 800, h: 600 }, minimized: false, axFound: true })}\n`);
    }
    if (program?.endsWith("/kh") === true && a === "session") return answered(`${JSON.stringify(this.khSession)}\n`);
    if (program?.endsWith("/kh") === true && a === "release-all") return answered(`${JSON.stringify({ released: ["ctrl", "alt", "cmd", "shift", "mouse"] })}\n`);
    if (program === "ps" && args[0] === "-A") return answered(this.psArgs.map((l) => `${l}\n`).join(""));
    if (program === "osascript") {
      const script = args[1] ?? "";
      const running = /application id "([^"]+)" is running/.exec(script);
      if (running) return answered(`${running[1] === "dev.diegorv.koko-spaces" ? this.koko.running : running[1] === "com.google.Chrome" ? this.chromeRunning : false}\n`);
      if (script === 'tell application id "dev.diegorv.koko-spaces" to quit') {
        if (this.koko.quitHangs) return lingering(9001, () => {});
        if (this.koko.quitStderr !== null) return answered("", 1, this.koko.quitStderr);
        if (this.koko.running) this.stopKoko();
        return answered("");
      }
      const quit = /^tell application id "([^"]+)" to quit$/.exec(script);
      const app = this.apps.find((x) => x.bundle === quit?.[1]);
      if (app !== undefined) {
        this.apps.splice(this.apps.indexOf(app), 1);
        this.processes.delete(app.pid);
        return answered("");
      }
    }
    if (program === "kill" && args[0] === "-TERM" && args.length === 2) {
      this.processes.delete(Number(args[1]));
      return answered("");
    }
    if (program === "git" && args[0] === "rev-parse") return this.git.head === null ? answered("", 128, "fatal: not a git repository\n") : answered(`${this.git.head}\n`);
    if (program === "git" && args[0] === "status") return answered(this.git.status);
    if (program === "pgrep" && a === "-x KokoSpaces") return this.koko.running ? answered(`${this.koko.pid}\n`) : answered("", 1);
    if (program === "ps" && args[0] === "-o" && args[1] === "lstart=" && args[2] === "-p") {
      const lstart = this.processes.get(Number(args[3]));
      return lstart === undefined ? answered("", 1) : answered(`${lstart}\n`);
    }
    if (program === "open" && a === this.paths.kokoApp) {
      this.startKoko();
      return answered("");
    }
    if (this.isKokoCli(program) && a === "ping") {
      if (!this.koko.running) return answered("", 69, "koko: koko is not running\n");
      const app = `${this.koko.version} (${this.koko.build})`;
      return answered(`${JSON.stringify({ app, ok: true, pid: this.koko.pid, protocol: 1, ready: this.koko.ready, revision: `${this.koko.pid}:1`, trust: this.koko.trust })}\n`);
    }
    if (this.isKokoCli(program) && a === "state") return this.koko.running ? answered(this.koko.state()) : answered('{"source":"file"}', 0);
    if (this.isKokoCli(program) && args.length === 2 && args[1] === "--help") return this.koko.missing.includes(args[0] ?? "") ? answered("", 2, "koko: unknown arguments\n") : answered(kokoHelp);
    if (this.isKokoCli(program) && a === "switch --json --dry-run 1 --display main") {
      if (!this.koko.running) return answered('{"error":{"choices":[],"code":"not_running","message":"koko is not running"},"ok":false}\n', 69);
      return answered(`${mutationLine.text.replace('"dryRun":false', '"dryRun":true').replace('"changed":true', '"changed":false')}\n`);
    }
    const replied = this.isKokoCli(program) ? this.koko.reply?.(args) : null;
    if (replied) return answered(replied.stdout, replied.exit);
    if (program === "log" && args[0] === "stream") {
      const entry = { pid: this.nextPid++, stopped: false, write: (_line: string) => {} };
      this.logStreams.push(entry);
      return lingering(
        entry.pid,
        () => void (entry.stopped = true),
        (write) => {
          entry.write = write;
          write("Filtering the log data using \"subsystem == \\\"dev.diegorv.koko-spaces\\\"\"");
        },
      );
    }
    if (program === "plutil" && args[0] === "-extract") {
      const key = args[1];
      return answered(`${key === "CFBundleShortVersionString" ? this.koko.version : this.koko.build}\n`);
    }
    if (program === "defaults") return this.defaults(args);
    if (program === "displayplacer") {
      if (a === "list") {
        const line = `displayplacer ${this.displayplacer.current.map((x) => `"${x}"`).join(" ")}`;
        return answered(`Persistent screen id: A\n...\nExecute the command below to set your screens to the current arrangement:\n\n${line}\n`);
      }
      if (this.displayplacer.applies) this.displayplacer.current = args;
      return answered("");
    }
    if (program === "caffeinate") {
      const pid = this.nextPid++;
      const entry = { pid, stopped: false };
      this.caffeinates.push(entry);
      this.processes.set(pid, "Tue Nov 24 10:00:05 2026");
      return lingering(pid, () => {
        entry.stopped = true;
        this.processes.delete(pid);
      });
    }
    return answered("", 127, `fake mac: unknown argv ${argv.join(" ")}\n`);
  }

  private defaults(args: string[]): Spawned {
    const [verb, domain, key, type, value] = args;
    if (domain === "dev.diegorv.koko-spaces") {
      if (verb === "export") {
        switch (this.defaultsExportFailure) {
          case "exit": return answered("", 1, "export destination failed\n");
          case "timeout": return lingering(9002, () => {});
          case "timeout-zero":
            this.clock.advance(10_000);
            writeFileSync(key as string, this.kokoDefaults ?? "<plist/>");
            return answered("");
          case "signal": return { ...answered("", 143, "interrupted"), signalCode: "SIGTERM" };
          case "spawn": throw new Error("defaults spawn failed: EACCES");
          case "missing": return answered("");
          case "non-regular":
            mkdirSync(key as string);
            return answered("");
          case "unreadable":
            writeFileSync(key as string, this.kokoDefaults ?? "<plist/>");
            chmodSync(key as string, 0o000);
            return answered("");
        }
        if (this.kokoDefaults === null) return answered("", 1, "Domain dev.diegorv.koko-spaces does not exist\n");
        if (key === "-") return answered(this.kokoDefaults);
        writeFileSync(key as string, this.kokoDefaults);
        return answered("");
      }
      if (verb === "import") {
        if (this.defaultsImportFailure) return answered("", 1, "import refused by preferences service");
        const imported = readFileSync(key as string, "utf8");
        this.kokoDefaults = this.defaultsImportReversesKeys ? reversedKeys(imported) : imported;
        return answered("");
      }
      if (verb === "delete") {
        this.kokoDefaults = null;
        return answered("");
      }
    }
    if (domain === "com.apple.WindowManager" && key !== undefined) {
      if (verb === "export" && key === "-") return answered(JSON.stringify(Object.fromEntries(this.wm)));
      if (verb === "read") {
        const v = this.wm.get(key);
        return v === undefined ? answered("", 1, `The domain/default pair of (com.apple.WindowManager, ${key}) does not exist\n`) : answered(`${v}\n`);
      }
      if (verb === "write") {
        this.wm.set(key, type === "-bool" ? (value === "true" ? "1" : "0") : (value as string));
        return answered("");
      }
      if (verb === "delete") {
        this.wm.delete(key);
        return answered("");
      }
    }
    return answered("", 1, `fake mac: unknown defaults ${args.join(" ")}\n`);
  }
}
