// The suite's way to talk to koko: the cli-evolution CLI (`.scratch/cli-evolution/spec.md`, Contract).
// Every reply is parsed, and a failure is judged by its error `code`, never by the exit alone: exit 4 holds
// `refused`, which a scenario may expect, and `not_trusted`, which ends the run (R2 C1).
import { existsSync, realpathSync } from "node:fs";
import { join } from "node:path";
import { realClock, type Clock } from "../core/clock";
import { until, type Settled } from "../core/poll";
import type { Proc, RunResult } from "../core/proc";
import { accordion, arr, bool, ContractDrift, json, nullable, num, obj, oneOf, optional, parseState, readAs, str, type KokoState, type Read } from "../oracles/state";
import type { Paths } from "../safety/paths";

declare module "../dsl/scenario" {
  interface Ports {
    koko?: Koko;
  }
}

export type ExitCode = 0 | 1 | 2 | 3 | 4 | 5 | 69;

/** The Contract's exit table: every raw value of `CommandErrorCode`, then the client-decided codes. */
export const EXIT_OF = {
  no_such_workspace: 3,
  no_such_display: 3,
  no_such_zone: 3,
  no_such_template: 3,
  no_such_variant: 3,
  no_such_window: 3,
  ambiguous: 3,
  not_trusted: 4,
  not_ready: 4,
  refused: 4,
  shutting_down: 4,
  revision_conflict: 5,
  protocol_mismatch: 69,
  usage: 2,
  not_running: 69,
  not_responding: 69,
  path_too_long: 69,
} as const satisfies Record<string, ExitCode>;
export type ErrorCode = keyof typeof EXIT_OF;
const errorCodes = Object.keys(EXIT_OF) as ErrorCode[];
const exitCodes: readonly number[] = [0, 1, 2, 3, 4, 5, 69];

export type KokoError = { code: ErrorCode; message: string; choices: string[] };
export type ReplyWorkspace = { id: number; number: number | null; name: string };
/** What a mutation acted on (explicit-cli Issue 06): each key only when the command has one. */
export type Acted = { workspace?: ReplyWorkspace; window?: { key: number; app: string }; variant?: { number: number; name: string } };
/** A mode or prompt a mutation ended (modes-and-show-all Issue 04), in the order the reply lists them. */
export type Ended = "showAll" | "buildMode" | "namePrompt" | "templatePrompt" | "variantPrompt";
export type Reply = {
  ok: boolean;
  app?: string;
  protocol?: number;
  revision?: string;
  changed?: boolean;
  dryRun?: boolean;
  display?: string | null;
  focusOnly?: boolean;
  messages?: string[];
  workspace?: ReplyWorkspace | null;
  acted?: Acted;
  ended?: Ended[];
  error?: KokoError;
};
export type KokoResult = { argv: string[]; exit: ExitCode; reply: Reply; ms: number; notes: string[] };
export type Ping = { app: string; ok: true; pid: number; protocol: number; ready: boolean; revision: string; trust: "trusted" | "untrusted" | "revoked" };
export type Template = { builtIn: boolean; name: string; zones: { accordion: "horizontal" | "vertical" | null; height: number; number: number; width: number; x: number; y: number }[] };
export type Rules = { appRules: { app: string; workspace: number }[]; preferredDisplays: { slot: string; workspace: number }[] };
/** `main` or the stable `<uuid>#<index>` key: `focused` and reading-order numbers move mid-run (R2 C6). */
export type DisplaySel = "main" | `${string}#${number}`;
export type WsSel = number | `id:${number}` | string;
export type MutateOpts = { ifRev?: string; dryRun?: boolean };

/** The harness asked koko for something the Contract does not allow, or could not read its answer. */
export class HarnessBug extends Error {
  constructor(message: string) {
    super(message);
    this.name = "HarnessBug";
  }
}
/** koko cannot run scenarios at all (trust lost, not launched, quitting): the run stops (D1 §2a). */
export class KokoAbort extends Error {
  constructor(
    readonly code: ErrorCode,
    message: string,
  ) {
    super(`koko cannot go on (${code}): ${message}`);
    this.name = "KokoAbort";
  }
}
/** koko stopped answering; `code` is null when the CLI printed no JSON to say why. */
export class KokoDown extends Error {
  constructor(
    readonly code: ErrorCode | null,
    detail: string,
  ) {
    super(`koko stopped answering${code === null ? "" : ` (${code})`}: ${detail}`);
    this.name = "KokoDown";
  }
}

/** Every Contract command with the Issue that adds it: a number is a cli-evolution Issue (D1 §8, R2 C9). */
export const contractCommands = {
  ping: "01",
  state: "03",
  switch: "04",
  send: "05 with 09",
  zone: "05 with 09",
  rename: "06",
  delete: "06",
  "show-all": "06",
  new: "07",
  template: "08",
  variant: "08",
  save: "08",
  templates: "08",
  rules: "11",
  "rule-set": "11",
  "rule-remove": "11",
  prefer: "11",
  "variant-add": "12",
  "variant-rename": "12",
  "variant-delete": "12",
  seat: "13",
  unseat: "13",
  focus: "14",
  "move-workspace": "15",
  swap: "workspace-move-swap Issue 01",
  renumber: "workspace-move-swap Issue 04",
  "focus-display": "explicit-cli Issue 03",
} as const;
type Command = keyof typeof contractCommands;
const hardRequirements: Command[] = ["ping", "state", "switch", "new", "send", "zone"];
/** Present only with `--window` (cli-evolution Issue 09). */
const windowed = new Set<string>(["send", "zone"]);
const displayScoped = new Set(["switch", "delete", "new", "move-workspace", "swap"]);
/** They name a workspace, shown or hidden, and take no `--display` (explicit-cli Issue 07). */
const workspaceScoped = new Set(["template", "variant", "save", "variant-add", "variant-rename", "variant-delete", "seat", "unseat"]);
const displayKey = /^[^#\s]+#\d+$/;

// The client's own deadline is 5 s; proc's is a little later, so the client always speaks first.
const timeoutMs = 7_000;
const installFix = "install a build that has it";

const errorRead: Read<KokoError> = obj({ code: oneOf(...errorCodes), message: str, choices: arr(str) });
const workspaceRead: Read<ReplyWorkspace> = obj({ id: num, number: nullable(num), name: str });
const actedRead: Read<Acted> = obj({
  workspace: optional(workspaceRead),
  window: optional(obj({ key: num, app: str })),
  variant: optional(obj({ number: num, name: str })),
});
const replyRead: Read<Reply> = obj({
  ok: bool,
  app: optional(str),
  protocol: optional(num),
  revision: optional(str),
  changed: optional(bool),
  dryRun: optional(bool),
  display: optional(nullable(str)),
  focusOnly: optional(bool),
  messages: optional(arr(str)),
  workspace: optional(nullable(workspaceRead)),
  acted: optional(actedRead),
  ended: optional(arr(oneOf("showAll", "buildMode", "namePrompt", "templatePrompt", "variantPrompt"))),
  error: optional(errorRead),
});
const pingRead = obj({ app: str, ok: bool, pid: num, protocol: num, ready: bool, revision: str, trust: oneOf("trusted", "untrusted", "revoked") });
const templatesRead: Read<Template[]> = arr(obj({ builtIn: bool, name: str, zones: arr(obj({ accordion, height: num, number: num, width: num, x: num, y: num })) }));
const rulesRead: Read<Rules> = obj({ appRules: arr(obj({ app: str, workspace: num })), preferredDisplays: arr(obj({ slot: str, workspace: num })) });

export type Koko = ReturnType<typeof createKoko>;

/** `koko seat` (cli-evolution Issue 13). */
function named(cmd: string): string {
  const issue = (contractCommands as Record<string, string>)[cmd];
  if (issue === undefined) return `\`koko ${cmd}\``;
  return `\`koko ${cmd}\` (${/^\d/.test(issue) ? `cli-evolution Issue ${issue}` : issue})`;
}

export function createKoko(d: { proc: Proc; clock?: Clock; onFatal?: (reason: string) => void; paths: Pick<Paths, "kokoCli" | "kokoApp"> }) {
  const clock = d.clock ?? realClock;
  let binary: string | null = null;
  let present: Map<string, boolean> | null = null;
  // The runner turns a step's throw into that step's FAIL, so the run reads the abort here to stop (D1 §2a).
  let abort: KokoAbort | null = null;

  /** `<home>/.local/bin/koko`, resolved once, and required to be the installed app's own binary (research 10 §3). */
  function bin(): string {
    if (binary !== null) return binary;
    const want = join(d.paths.kokoApp, "Contents", "MacOS", "koko");
    let target: string;
    try {
      target = realpathSync(d.paths.kokoCli);
    } catch {
      throw new HarnessBug(`${d.paths.kokoCli} does not exist`);
    }
    if (!existsSync(want) || target !== realpathSync(want)) throw new HarnessBug(`${d.paths.kokoCli} points at ${target}, not into ${d.paths.kokoApp}`);
    binary = target;
    return binary;
  }

  async function run(args: string[]): Promise<RunResult> {
    const r = await d.proc.run([bin(), ...args], { timeoutMs });
    if (r.timedOut) throw new KokoDown(null, `koko ${args.join(" ")} did not exit within ${timeoutMs / 1000} s`);
    return r;
  }

  function replyOf(r: RunResult, args: string[]): Reply {
    let v: unknown;
    try {
      v = JSON.parse(r.stdout);
    } catch {
      v = undefined;
    }
    if (typeof v !== "object" || v === null || Array.isArray(v)) {
      throw new HarnessBug(`koko ${args.join(" ")} printed no single JSON object; stdout: ${JSON.stringify(r.stdout)}; stderr: ${JSON.stringify(r.stderr)}`);
    }
    const reply = readAs(replyRead, v, `koko ${args[0]} --json`);
    if (reply.ok === (reply.error !== undefined)) throw new ContractDrift(`koko ${args[0]} --json replied ok ${reply.ok} ${reply.error === undefined ? "with no error" : "with an error"}`);
    return reply;
  }

  /** One call, judged by its code; a revision conflict is returned for `mutate` to retry. */
  async function call(args: string[]): Promise<KokoResult> {
    const started = clock.now();
    const r = await run(args);
    const reply = replyOf(r, args);
    const code = reply.error?.code;
    const want = code === undefined ? 0 : EXIT_OF[code];
    if (r.exit !== want) throw new ContractDrift(`koko ${args.join(" ")} exited ${r.exit}, but ${code ?? "a success"} exits ${want}`);
    const result: KokoResult = { argv: [bin(), ...args], exit: r.exit as ExitCode, reply, ms: clock.now() - started, notes: [] };
    const message = reply.error?.message ?? "";
    switch (code) {
      case undefined:
      case "no_such_workspace":
      case "no_such_display":
      case "no_such_zone":
      case "no_such_template":
      case "no_such_variant":
      case "no_such_window":
      case "ambiguous":
      case "refused":
      case "revision_conflict":
        return result;
      case "not_trusted":
      case "not_ready":
      case "shutting_down": {
        const e = new KokoAbort(code, message);
        abort ??= e;
        d.onFatal?.(abort.message);
        throw e;
      }
      case "not_running":
      case "not_responding":
      case "protocol_mismatch":
      case "path_too_long":
        throw new KokoDown(code, message);
      case "usage":
        throw new HarnessBug(`koko ${args.join(" ")} is a usage error: ${message}`);
    }
  }

  function checkWorkspace(args: string[]): void {
    const [cmd] = args;
    if (cmd === undefined || !workspaceScoped.has(cmd)) return;
    const flags = args.includes("--") ? args.slice(0, args.indexOf("--")) : args;
    if (flags.includes("--display")) throw new HarnessBug(`koko ${args.join(" ")} has --display: a workspace-scoped command takes --workspace instead`);
    if (!flags.includes("--workspace")) throw new HarnessBug(`koko ${args.join(" ")} has no --workspace: koko refuses it`);
  }

  function checkDisplay(args: string[]): void {
    const [cmd] = args;
    if (cmd === undefined || !displayScoped.has(cmd)) return;
    const at = args.indexOf("--display");
    if (at === -1) throw new HarnessBug(`koko ${args.join(" ")} has no --display: the suite always names a display, and never targets the focused display, which activations move mid-run`);
    const value = args[at + 1] ?? "";
    if (value !== "main" && !displayKey.test(value)) throw new HarnessBug(`koko ${cmd} --display ${value}: the suite names a display only by main or its <uuid>#<index> key`);
  }

  /** `--json` (and `--if-rev`, `--dry-run`) go right after the command name, ahead of any `--`. */
  async function mutate(args: string[], o: MutateOpts = {}): Promise<KokoResult> {
    checkDisplay(args);
    checkWorkspace(args);
    const withFlags = (rev: string | undefined) => [
      args[0] ?? "",
      "--json",
      ...(rev === undefined ? [] : ["--if-rev", rev]),
      ...(o.dryRun === true ? ["--dry-run"] : []),
      ...args.slice(1),
    ];
    const first = await call(withFlags(o.ifRev));
    if (first.reply.error?.code !== "revision_conflict" || o.ifRev === undefined) return first;
    const moved = first.reply.revision;
    if (moved === undefined) throw new ContractDrift(`koko ${args[0]} replied revision_conflict with no revision`);
    // A settle, not an assertion retry (D1 §5): the step's checkpoints judge the desk.
    const second = await call(withFlags(moved));
    second.notes.push(`the revision moved from ${o.ifRev} to ${moved} between reading and acting; retried once`);
    return second;
  }

  /**
   * A read prints JSON with no `--json` (a usage error there): exit 0 is its answer, 69 and 1 mean koko is not there.
   * No read is gated on trust or readiness, so its exit 4 is the Engine's `shutting_down`, printed with no JSON.
   */
  async function read<T>(cmd: "ping" | "state" | "templates" | "rules", r: (text: string) => T): Promise<T> {
    const out = await run([cmd]);
    if (out.exit === 0) return r(out.stdout);
    if (out.exit === 69 || out.exit === 1) throw new KokoDown(null, `koko ${cmd} exited ${out.exit}: ${out.stderr.trim()}`);
    if (out.exit === 4) throw new KokoDown("shutting_down", `koko ${cmd} exited 4: ${out.stderr.trim()}`);
    throw new HarnessBug(`koko ${cmd} exited ${out.exit}: ${out.stderr.trim()}`);
  }

  async function ping(): Promise<Ping> {
    return read("ping", (text) => {
      const p = readAs(pingRead, json(text, "koko ping"), "koko ping");
      if (!p.ok) throw new ContractDrift("koko ping exited 0 with ok false");
      return { ...p, ok: true };
    });
  }

  async function state(): Promise<KokoState> {
    const s = await read("state", parseState);
    // The suite judges only the live desk while a scenario runs (D1 §2a).
    if (s.source === "file") throw new KokoDown(null, "koko state fell back to state.json");
    return s;
  }

  const lackText = (cmd: string): string => `the installed koko lacks ${named(cmd)}`;

  function has(cmd: string): boolean {
    if (present === null) throw new HarnessBug("koko.has() before koko.probe()");
    return present.get(cmd) ?? false;
  }

  const sel = (ws: WsSel): string => String(ws);
  const on = (display: DisplaySel): string[] => ["--display", display];
  const of = (ws: WsSel): string[] => ["--workspace", sel(ws)];

  return {
    mutate,
    switchTo: (ws: WsSel, display: DisplaySel, o?: MutateOpts) => mutate(["switch", sel(ws), ...on(display)], o),
    newWorkspace: (name: string, display: DisplaySel, o?: MutateOpts) => mutate(["new", "--name", name, ...on(display)], o),
    template: (name: string, ws: WsSel, o?: MutateOpts) => mutate(["template", name, ...of(ws)], o),
    variant: (v: string | number, ws: WsSel, o?: MutateOpts) => mutate(["variant", String(v), ...of(ws)], o),
    save: (name: string, ws: WsSel, o: MutateOpts & { overwrite?: boolean } = {}) => mutate(["save", name, ...(o.overwrite === true ? ["--overwrite"] : []), ...of(ws)], o),
    /** `seat` also seats the window's app in that zone of the active variant; without it, outside build mode, no seat changes. */
    zone: (n: number, windowKey: number, o: MutateOpts & { seat?: boolean } = {}) =>
      mutate(["zone", String(n), "--window", String(windowKey), ...(o.seat === true ? ["--seat"] : [])], o),
    send: (ws: WsSel, windowKey: number, o?: MutateOpts) => mutate(["send", sel(ws), "--window", String(windowKey)], o),
    focus: (windowKey: number, o?: MutateOpts) => mutate(["focus", String(windowKey)], o),
    /** The display is the operand, not `--display`. */
    focusDisplay: (display: DisplaySel, o?: MutateOpts) => mutate(["focus-display", display], o),
    rename: (ws: WsSel, name: string, o?: MutateOpts) => mutate(["rename", sel(ws), name], o),
    /** `off` ends show all (`--off`); while show all is on, commands that would move windows are refused. */
    showAll: (o: MutateOpts & { off?: boolean } = {}) => mutate(["show-all", ...(o.off === true ? ["--off"] : [])], o),
    /** `into` is the workspace the deleted one's windows join. */
    deleteWorkspace: (ws: WsSel, into: WsSel, display: DisplaySel, o?: MutateOpts) =>
      mutate(["delete", sel(ws), "--yes", "--into", sel(into), ...on(display)], o),
    variantAdd: (name: string, ws: WsSel, o?: MutateOpts) => mutate(["variant-add", name, ...of(ws)], o),
    variantRename: (v: string | number, name: string, ws: WsSel, o?: MutateOpts) => mutate(["variant-rename", String(v), name, ...of(ws)], o),
    variantDelete: (v: string | number, ws: WsSel, o?: MutateOpts) => mutate(["variant-delete", String(v), "--yes", ...of(ws)], o),
    seat: (bundleId: string, zone: number, ws: WsSel, o: MutateOpts & { variant?: string | number } = {}) =>
      mutate(["seat", bundleId, String(zone), ...(o.variant === undefined ? [] : ["--variant", String(o.variant)]), ...of(ws)], o),
    unseat: (bundleId: string, ws: WsSel, o: MutateOpts & { variant?: string | number } = {}) =>
      mutate(["unseat", bundleId, ...(o.variant === undefined ? [] : ["--variant", String(o.variant)]), ...of(ws)], o),
    ruleSet: (bundleId: string, ws: WsSel, o?: MutateOpts) => mutate(["rule-set", bundleId, sel(ws)], o),
    ruleRemove: (bundleId: string, o?: MutateOpts) => mutate(["rule-remove", bundleId], o),
    /** A slot of the active profile; `null` clears the preference. */
    prefer: (ws: WsSel, slot: string | null, o?: MutateOpts) => mutate(["prefer", sel(ws), slot ?? "--clear"], o),
    moveWorkspace: (ws: WsSel, display: DisplaySel, o?: MutateOpts) => mutate(["move-workspace", sel(ws), ...on(display)], o),
    swap: (ws: WsSel, display: DisplaySel, o?: MutateOpts) => mutate(["swap", sel(ws), ...on(display)], o),
    /** The number belongs to the workspace, so there is no display. */
    renumber: (ws: WsSel, n: number, o?: MutateOpts) => mutate(["renumber", sel(ws), String(n)], o),

    ping,
    state,
    templates: () => read("templates", (text) => readAs(templatesRead, json(text, "koko templates"), "koko templates")),
    rules: () => read("rules", (text) => readAs(rulesRead, json(text, "koko rules"), "koko rules")),

    waitRevision(from: string, capMs = 3_000): Promise<Settled<Ping>> {
      return until(
        async () => {
          const p = await ping();
          return p.revision === from ? undefined : p;
        },
        { everyMs: 100, capMs, what: `the revision to move from ${from}`, clock },
      );
    },
    /** koko not answering yet counts as not ready: it is starting. */
    waitReady(capMs = 15_000): Promise<Settled<Ping>> {
      return until(
        async () => {
          const p = await ping().catch((e: unknown) => {
            if (e instanceof KokoDown) return undefined;
            throw e;
          });
          return p?.ready === true && p.trust === "trusted" ? p : undefined;
        },
        { everyMs: 200, capMs, what: "koko ping to say ready and trusted", clock },
      );
    },
    waitState(predicate: (s: KokoState) => boolean, what: string, capMs = 3_000): Promise<Settled<KokoState>> {
      return until(
        async () => {
          const s = await state();
          return predicate(s) ? s : undefined;
        },
        { everyMs: 150, capMs, what, clock },
      );
    },

    /** `koko <cmd> --help` for every Contract command: exit 0 is present, exit 2 (an unknown command) missing. */
    async probe(): Promise<void> {
      const found = new Map<string, boolean>();
      for (const cmd of Object.keys(contractCommands)) {
        const r = await run([cmd, "--help"]);
        if (r.exit === 2) found.set(cmd, false);
        else if (r.exit !== 0) throw new HarnessBug(`koko ${cmd} --help exited ${r.exit}: ${r.stderr.trim()}`);
        else found.set(cmd, !windowed.has(cmd) || r.stdout.split("\n").some((l) => l.includes(`koko ${cmd} `) && l.includes("--window")));
      }
      present = found;
    },
    has,
    /** The message of the first `KokoAbort` this driver threw, or null. */
    aborted: (): string | null => abort?.message ?? null,
    /** The reason a scenario whose `needs.cli` names `cli` cannot run, or null. */
    unmet(cli: string[] | undefined): string | null {
      const missing = (cli ?? []).find((c) => !has(c));
      return missing === undefined ? null : `${lackText(missing)}; ${installFix}`;
    },
    missing(): { hard: string[]; soft: string[] } {
      const all = Object.keys(contractCommands).filter((c) => !has(c));
      return { hard: all.filter((c) => (hardRequirements as string[]).includes(c)), soft: all.filter((c) => !(hardRequirements as string[]).includes(c)) };
    },
    lackText,
  };
}

/** Shaped like Issue 02's `PreflightCheck`, structurally. */
type Check = { name: string; run(): Promise<{ ok: true; fact?: string } | { ok: false; refusal: string; fix: string }> };

const readyFix = "grant koko.spaces Accessibility in System Settings › Privacy & Security, then wait until it is ready";

export function kokoPreflight(koko: Koko): Check[] {
  const down = (e: unknown) => {
    if (e instanceof KokoDown) return { ok: false as const, refusal: e.message, fix: "start koko.spaces and wait until it is ready" };
    throw e;
  };
  return [
    {
      name: "koko-ping",
      async run() {
        const p = await koko.ping().catch(down);
        if (!("app" in p)) return p;
        if (!p.ready || p.trust !== "trusted") return { ok: false, refusal: `koko ping says ready ${p.ready}, trust ${p.trust}`, fix: readyFix };
        return { ok: true, fact: `koko ping: app ${p.app}, protocol ${p.protocol}` };
      },
    },
    {
      name: "koko-state",
      async run() {
        try {
          await koko.state();
          return { ok: true };
        } catch (e) {
          if (e instanceof ContractDrift) return { ok: false, refusal: e.message, fix: "install a koko build whose 'koko state' output matches the schema this suite expects" };
          return down(e);
        }
      },
    },
    {
      name: "koko-capabilities",
      async run() {
        await koko.probe();
        const { hard, soft } = koko.missing();
        if (hard.length > 0) return { ok: false, refusal: hard.map(koko.lackText).join("; "), fix: installFix };
        if (soft.length === 0) return { ok: true };
        return { ok: true, fact: `koko lacks ${soft.map(named).join(", ")}; the scenarios that need ${soft.length === 1 ? "it" : "them"} SKIP` };
      },
    },
    {
      name: "koko-dry-run",
      async run() {
        // The guard lets a --dry-run through before the backup is held.
        const r = await koko.mutate(["switch", "1", "--display", "main"], { dryRun: true }).catch(down);
        if (!("reply" in r)) return r;
        return r.reply.ok ? { ok: true } : { ok: false, refusal: `koko switch 1 --display main --dry-run answered ${r.reply.error?.code}: ${r.reply.error?.message}`, fix: "fix the cause koko names, then start the run again" };
      },
    },
  ];
}
