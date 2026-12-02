// The harness's only way to call `kh`, the Swift hands (e2e/native/kh): it builds the argv, parses the one
// JSON object kh prints, and turns kh's exit into a typed outcome. It also holds the "hotkeys armed" gate
// (spec, Safety, third layer): no key is posted after a koko launch until a canary hotkey reached koko.
import { withCleanup } from "../safety/recovery-scope";
import type { OwnerWatch } from "../safety/owner";
import { join, resolve } from "node:path";
import { realClock, type Clock } from "../core/clock";
import { IncompleteOutputError, type Proc, type RunResult } from "../core/proc";
import type {
  HotkeyArming,
  KhActivated,
  KhApp,
  KhControls,
  KhDisplay,
  KhDrag,
  KhDragPlan,
  KhFocused,
  KhFrame,
  KhGrab,
  KhGrabKind,
  KhPoint,
  KhPost,
  KhPressTarget,
  KhPrompt,
  KhRect,
  KhSelftest,
  KhSession,
  KhSetValue,
  KhTexts,
  KhTyped,
  KhUnsaved,
  KhWindow,
} from "./kh-types";

export const khBin = join(resolve(import.meta.dir, "../.."), ".build", "kh");

/**
 * How `keys post` sends a combo's modifiers: on the key events only, or as flagsChanged events around the
 * key as well. R2 F1 expected flags-only to reach Carbon; on the owner's Mac it missed hotkeys, and probe
 * P01 picked flags-changed (`e2e/probed.md`, P01).
 */
export type ModifierEvents = "flags" | "flags-changed";
export const KEY_MODIFIER_EVENTS: ModifierEvents = "flags-changed";

/** A safety rule said no (kh exit 3), or the hotkeys are not armed. */
export class KhRefused extends Error {
  constructor(
    readonly code: string,
    readonly detail: unknown,
  ) {
    super(`kh refused (${code}): ${JSON.stringify(detail)}`);
    this.name = "KhRefused";
  }
}
export const isFatalKhRefusal = (e: unknown): e is KhRefused =>
  e instanceof KhRefused && (e.code === "owner_input" || e.code === "hotkeys_not_armed" || e.code === "screen_locked");

/** kh tried and it did not work, or the window was not there (exit 1); `timedOut` when kh was killed. */
export class KhFailed extends Error {
  constructor(
    message: string,
    readonly detail: unknown,
    readonly timedOut = false,
  ) {
    super(message);
    this.name = "KhFailed";
  }
}
/** The harness asked kh for something it does not take (exit 64), or could not read its answer. */
export class KhHarnessBug extends Error {
  constructor(message: string) {
    super(message);
    this.name = "KhHarnessBug";
  }
}

const keysMs = 2_000;
const readMs = 3_000;
const graceMs = 1_000;
const dragSlackMs = 2_000;
const lineCapMs = 2_000;
const focusCapMs = 2_000;
// koko's prompt check runs before each typed character.
const perCharacterMs = 50;
// kh's drag defaults (e2e/native/kh/DragPlan.swift), for the timeout.
const dragDefaults = { downMs: 150, firstStep: 6, maxStep: 8, stepMs: 16, dwellMs: 250, shiftUpMs: 200 };

const point = (p: KhPoint): string => `${p.x},${p.y}`;
const isReturnOrEsc = (combo: string): boolean => /(^|\+)(return|esc)$/.test(combo);
/** koko's global hotkeys all carry ⌃⌥⌘ (kh's `Combo.isGlobal`). */
const isKokoHotkey = (combo: string): boolean => {
  const mods = combo.split("+").slice(0, -1);
  return mods.includes("ctrl") && (mods.includes("alt") || mods.includes("opt")) && mods.includes("cmd");
};
/** koko's `hotkey <name>` line, whatever binding fired (EventLogLine.swift `hotkey`). */
const anyHotkeyLine = /^hotkey \S+/;

/** The display holding the centre of `frame`, or null. */
function displayOf(frame: KhRect, displays: KhDisplay[]): KhDisplay | null {
  const cx = frame.x + frame.w / 2;
  const cy = frame.y + frame.h / 2;
  return displays.find((d) => cx >= d.frame.x && cx < d.frame.x + d.frame.w && cy >= d.frame.y && cy < d.frame.y + d.frame.h) ?? null;
}

/** kh's dragged step count: one first step, then steps of at most `maxStep` (DragPlan.swift `dragSteps`). */
function dragSteps(plan: KhDragPlan): number {
  const first = plan.firstStep ?? dragDefaults.firstStep;
  const distance = Math.hypot(plan.to.x - plan.from.x, plan.to.y - plan.from.y);
  return distance <= first ? 1 : 1 + Math.ceil((distance - first) / (plan.maxStep ?? dragDefaults.maxStep));
}

function dragArgv(plan: KhDragPlan): string[] {
  const argv = ["mouse", "drag", "--window", String(plan.window), "--from", point(plan.from), "--to", point(plan.to)];
  if (plan.kind !== undefined) argv.push("--kind", plan.kind);
  if (plan.shift !== undefined) argv.push("--shift", plan.shift);
  if (plan.watchPid !== undefined) argv.push("--watch-pid", String(plan.watchPid));
  if (plan.allowProtected === true) argv.push("--allow-protected");
  const pacing: [keyof KhDragPlan, string][] = [
    ["downMs", "--down-ms"],
    ["firstStep", "--first-step"],
    ["maxStep", "--max-step"],
    ["stepMs", "--step-ms"],
    ["dwellMs", "--dwell-ms"],
    ["shiftUpMs", "--shift-up-ms"],
    ["followAfter", "--follow-after"],
  ];
  for (const [field, flag] of pacing) if (plan[field] !== undefined) argv.push(flag, String(plan[field]));
  return argv;
}

const promptArgv = (p: KhPrompt): string[] => ["--koko-pid", String(p.kokoPid), "--prompt-title", p.title];

export type Kh = ReturnType<typeof createKh>;

/** `arming` is null until Issue 05 wires the real one; every `press` then refuses with `hotkeys_not_armed`. */
export function createKh(o: { proc: Proc; clock?: Clock; bin?: string; arming: HotkeyArming | null; owner?: Pick<OwnerWatch, "abort" | "assertMayPost" | "assertActive"> }) {
  const clock = o.clock ?? realClock;
  const bin = o.bin ?? khBin;
  // The koko pid the canary last passed for; a koko relaunch gives a new pid, which disarms the hotkeys.
  let armedFor: number | null = null;
  // The owner watch's hooks (safety/owner.ts): input in flight, and when the suite's last input ended.
  let inFlight = 0;
  let lastOwnInputEnd: number | null = null;
  // The probe run sets P01's answer here for the rest of its run; every other run keeps the constant.
  let modEvents: ModifierEvents = KEY_MODIFIER_EVENTS;

  function parsed(r: RunResult): Record<string, unknown> | null {
    try {
      const v: unknown = JSON.parse(r.stdout);
      return typeof v === "object" && v !== null && !Array.isArray(v) ? (v as Record<string, unknown>) : null;
    } catch {
      return null;
    }
  }

  function focusFailure(detail: unknown): string {
    if (!detail || typeof detail !== "object" || !("targetPID" in detail)) return "";
    // Only numeric observations enter the report, even if a helper adds other fields.
    const id = (key: string) => {
      const value = (detail as Record<string, unknown>)[key];
      return typeof value === "number" && Number.isSafeInteger(value) && value > 0 ? value : "unknown";
    };
    return ` (target PID ${id("targetPID")}, current target PID ${id("currentTargetPID")}, front PID ${id("frontPID")}, AX window ${id("axWindow")}, front app CG window ${id("cgWindow")})`;
  }

  function refusal(code: string, detail: unknown): KhRefused {
    const e = new KhRefused(code, detail);
    if (isFatalKhRefusal(e)) o.owner?.abort(e.message);
    return e;
  }

  /** kh's exit as a typed outcome: the JSON for 0, a throw for anything else. */
  function outcome<T>(r: RunResult): T {
    const what = `kh ${r.argv.slice(1).join(" ")}`;
    // proc.ts sends SIGTERM at the timeout, and kh exits 143 (130 for SIGINT) after releasing.
    if (r.timedOut || r.signal !== null || r.exit === 143 || r.exit === 130) {
      throw new KhFailed(`${what} did not finish in time (exit ${r.exit}, signal ${r.signal})`, null, true);
    }
    const out = parsed(r);
    if (out === null) throw new KhHarnessBug(`${what} exited ${r.exit} with no JSON object: ${r.stdout.slice(0, 200)}`);
    switch (r.exit) {
      case 0:
        return out as T;
      case 1: {
        const focus = r.argv[1] === "windows" && r.argv[2] === "focus" ? focusFailure(out.detail) : "";
        throw new KhFailed(`${what} failed: ${String(out.error)}${focus}`, out.detail ?? null);
      }
      case 3:
        if (typeof out.refused !== "string") throw new KhHarnessBug(`${what} exited 3 without a refusal code`);
        throw refusal(out.refused, out.detail ?? null);
      case 64:
        throw new KhHarnessBug(`${what} is a usage error: ${String(out.detail)}`);
      default:
        throw new KhHarnessBug(`${what} exited ${r.exit}, which kh never does`);
    }
  }

  const read = async <T>(args: string[], timeoutMs = readMs): Promise<T> => outcome<T>(await o.proc.run([bin, ...args], { timeoutMs }));

  /** A call that posts or writes: in flight while it runs, and followed by `release-all` unless it exited 0. */
  async function input<T>(args: string[], timeoutMs: number): Promise<T> {
    if (o.owner) await o.owner.assertMayPost();
    inFlight++;
    let needsRelease = false;
    try {
      const r = await o.proc.run([bin, ...args], { timeoutMs });
      needsRelease = r.exit !== 0 || r.timedOut;
      return outcome<T>(r);
    } catch (e) {
      if (e instanceof IncompleteOutputError) needsRelease = true;
      throw e;
    } finally {
      if (needsRelease) await releaseAll().catch(() => undefined);
      inFlight--;
      lastOwnInputEnd = clock.now();
    }
  }

  async function releaseAll(): Promise<string[]> {
    const { released } = await read<{ released: string[] }>(["release-all"]);
    const required = ["ctrl", "alt", "cmd", "shift", "mouse"];
    const missing = required.filter((target) => !Array.isArray(released) || !released.includes(target));
    if (missing.length > 0) throw new KhFailed(`input release unconfirmed for ${missing.join(", ")}`, null);
    return released;
  }

  async function displays(): Promise<KhDisplay[]> {
    return (await read<{ displays: KhDisplay[] }>(["displays"])).displays;
  }

  async function frame(id: number): Promise<KhFrame> {
    return read<KhFrame>(["windows", "frame", String(id)]);
  }

  async function focus(id: number, capMs = focusCapMs): Promise<KhFocused> {
    return (await read<{ focused: KhFocused }>(["windows", "focus", String(id), "--cap-ms", String(capMs)], capMs + graceMs)).focused;
  }

  const post = (combo: string, target: string[], mode: ModifierEvents = modEvents): Promise<KhPost> =>
    input<KhPost>(["keys", "post", combo, ...target, "--mod-events", mode], keysMs);

  const notArmed = (reason: string): KhRefused => refusal("hotkeys_not_armed", { reason });

  /**
   * The canary: focus the suite's sink window, post the ⌃⌥⌘ digit of the workspace its display already
   * shows (a re-assert that moves no window, R3 S1-1; it does move the pointer onto that display, ADR-0017, so no step may depend on where the pointer was before an arm), and wait for koko's `hotkey switchToNumber` line.
   * A re-assert moves nothing, so a lost one is posted once more (probe run 1e lost a press in each mode, P01).
   */
  async function arm(arming: HotkeyArming, pid: number): Promise<void> {
    const sink = await arming.sink();
    await withCleanup(async () => {
      await focus(sink.id);
      const at = await frame(sink.id);
      const display = displayOf(at.frame, await displays());
      const reassert = display === null ? null : await arming.reassert(display);
      if (reassert === null) throw notArmed("the sink's display shows no numbered workspace to re-assert");
      let seen = false;
      for (let i = 0; i < 2 && !seen; i++) {
        const mark = clock.now();
        await post(reassert.combo, ["--global"]);
        seen = await arming.waitLine(reassert.line, mark, lineCapMs);
      }
      if (!seen) throw notArmed(`koko logged no ${reassert.line.source} within ${lineCapMs} ms of either of two posts: its hotkeys may not be registered`);
      armedFor = pid;
    }, () => sink.close());
  }

  /** Arms unless the canary passed for the koko that runs now; true when it armed, which moved the focus. */
  async function armedNow(arming: HotkeyArming): Promise<boolean> {
    o.owner?.assertActive();
    const pid = await arming.kokoPid();
    o.owner?.assertActive();
    if (armedFor === pid) return false;
    armedFor = null;
    await arm(arming, pid);
    return true;
  }

  return {
    get armedFor() {
      return armedFor;
    },
    get inFlight() {
      return inFlight;
    },
    get lastOwnInputEnd() {
      return lastOwnInputEnd;
    },

    displays,
    async windows(w: { pid?: number; titles?: boolean } = {}): Promise<KhWindow[]> {
      const args = ["windows", "list"];
      if (w.pid !== undefined) args.push("--pid", String(w.pid));
      if (w.titles === true) args.push("--titles");
      return (await read<{ windows: KhWindow[] }>(args)).windows;
    },
    frame,
    async setFrame(id: number, rect: { x: number; y: number; w?: number; h?: number }): Promise<KhRect> {
      const args = ["windows", "set-frame", String(id), String(rect.x), String(rect.y)];
      if (rect.w !== undefined && rect.h !== undefined) args.push(String(rect.w), String(rect.h));
      return (await read<{ frame: KhRect }>(args)).frame;
    },
    focus,
    async close(id: number): Promise<void> {
      await read(["windows", "close", String(id)]);
    },
    async minimize(id: number): Promise<void> {
      await read(["windows", "minimize", String(id)]);
    },
    async unminimize(id: number): Promise<void> {
      await read(["windows", "unminimize", String(id)]);
    },
    async title(id: number): Promise<string> {
      return (await read<{ title: string }>(["windows", "title", String(id)])).title;
    },
    /** With `pid`, `appElement` is that app's own focused element: koko's non-activating prompt shows there only. */
    focused: (pid?: number) => read<KhFocused>(["windows", "focused", ...(pid === undefined ? [] : ["--pid", String(pid)])]),
    async controls(pid: number): Promise<KhControls[]> {
      return (await read<{ windows: KhControls[] }>(["windows", "controls", "--pid", String(pid)])).windows;
    },
    async pressButton(pid: number, windowTitle: string, button: string): Promise<void> {
      await read(["windows", "press", "--pid", String(pid), "--window-title", windowTitle, "--button", button]);
    },
    texts(pid: number, watchMs?: number): Promise<KhTexts> {
      const args = ["windows", "texts", "--pid", String(pid)];
      if (watchMs === undefined) return read<KhTexts>(args);
      return read<KhTexts>([...args, "--watch-ms", String(watchMs), "--every-ms", "50"], watchMs + graceMs);
    },
    grab(id: number, kind: KhGrabKind, electron = false): Promise<KhGrab> {
      return read<KhGrab>(["windows", "grab", String(id), "--kind", kind, ...(electron ? ["--electron"] : [])]);
    },

    /**
     * The canary, when it has not passed for the koko that runs now. True when it ran: its sink took the focus
     * and closed, so the focus is wherever macOS put it next, and a caller that needs a display focused sets it again.
     */
    async ensureArmed(): Promise<boolean> {
      if (o.arming === null) throw notArmed("no hotkey arming is wired");
      return armedNow(o.arming);
    },
    /** A hotkey or an app shortcut, after the canary passed for the koko that runs now. Never Return or Esc. */
    async press(combo: string, target: KhPressTarget): Promise<KhPost> {
      if (isReturnOrEsc(combo)) throw new KhRefused("hid_return_esc", { combo });
      const arming = o.arming;
      if (arming === null) throw notArmed("no hotkey arming is wired");
      // Arming focused the sink and closed it, so the focus is wherever macOS put it next. A global post goes out
      // as is: a caller that needs a display focused arms first (ensureArmed) and sets its focus, as postKey does;
      // probes P04, P05, P08, P13 and build-01's direct press do not, and post wherever macOS left the focus.
      if ((await armedNow(arming)) && "window" in target && target.window !== undefined) await focus(target.window.id);
      const expect = "window" in target && target.window !== undefined ? ["--expect-window", String(target.window.id)] : [];
      const args = "pid" in target ? ["--pid", String(target.pid), ...expect] : "window" in target ? expect : ["--global"];
      const mark = clock.now();
      const r = await post(combo, args);
      if ("global" in target && target.expectLine !== undefined && !(await arming.waitLine(target.expectLine, mark, lineCapMs))) {
        // The key may have reached an app instead of koko (D1 §4), so the run stops.
        armedFor = null;
        throw notArmed(`koko logged no ${target.expectLine.source} within ${lineCapMs} ms after ${combo}`);
      }
      // A koko hotkey to a window that koko never logged fails here, not as a seat missing steps later
      // (live run 2, run 6: ⌃⌥⌘F2 exited 0 and koko logged nothing).
      if ("window" in target && isKokoHotkey(combo) && !(await arming.waitLine(anyHotkeyLine, mark, lineCapMs))) {
        armedFor = null;
        throw notArmed(`koko logged no hotkey line for ${combo} within ${lineCapMs / 1000} s`);
      }
      return r;
    },
    /**
     * The probe run's P01 only: a global post with the mode it names, without the canary, because the canary
     * itself posts with the mode P01 is checking.
     */
    postGlobalWith(combo: string, mode: ModifierEvents): Promise<KhPost> {
      return post(combo, ["--global"], mode);
    },
    /** The mode every later post and canary use; the hotkeys are armed again with it. */
    useModifierEvents(mode: ModifierEvents): void {
      modEvents = mode;
      armedFor = null;
    },
    type(text: string, prompt: KhPrompt): Promise<KhTyped> {
      return input<KhTyped>(["keys", "text", ...promptArgv(prompt), "--", text], keysMs + perCharacterMs * text.length);
    },
    setValue(text: string, prompt: KhPrompt): Promise<KhSetValue> {
      return input<KhSetValue>(["keys", "set-value", ...promptArgv(prompt), "--", text], keysMs);
    },
    async promptKey(key: "return" | "esc", prompt: KhPrompt): Promise<void> {
      await input(["keys", "prompt-key", key, ...promptArgv(prompt)], keysMs);
    },
    drag(plan: KhDragPlan): Promise<KhDrag> {
      const holds = (plan.downMs ?? dragDefaults.downMs) + (plan.dwellMs ?? dragDefaults.dwellMs) + (plan.shiftUpMs ?? dragDefaults.shiftUpMs);
      return input<KhDrag>(dragArgv(plan), dragSteps(plan) * (plan.stepMs ?? dragDefaults.stepMs) + holds + dragSlackMs);
    },
    async clickDesktop(p: KhPoint): Promise<void> {
      await input(["mouse", "click", "--desktop", point(p)], keysMs);
    },
    /**
     * A real click on the Dock item `item`: kh refuses `not_dock` unless the Dock's window is topmost at the point,
     * and `wrong_item` or `protected_item` unless the Dock item there is `item` and not Herdr's or T3 Code's.
     */
    async clickDock(p: KhPoint, item: string): Promise<void> {
      await input(["mouse", "click", "--dock", point(p), "--item", item], keysMs);
    },
    async movePointer(p: KhPoint): Promise<void> {
      await input(["mouse", "move", point(p)], keysMs);
    },

    async appList(): Promise<KhApp[]> {
      return (await read<{ apps: KhApp[] }>(["app", "list"])).apps;
    },
    /** `NSRunningApplication.activate`, the suite's ⌘Tab stand-in; kh waits until the app is in front. */
    appActivate(pid: number, capMs = focusCapMs): Promise<KhActivated> {
      return read<KhActivated>(["app", "activate", "--pid", String(pid), "--cap-ms", String(capMs)], capMs + graceMs);
    },
    appUnsaved: (pid: number) => read<KhUnsaved>(["app", "unsaved", "--pid", String(pid)]),

    session: () => read<KhSession>(["session"]),
    releaseAll,
    /** kh exits 1 when a table fails; the failures are in the reply either way. */
    async selftest(): Promise<KhSelftest> {
      const r = await o.proc.run([bin, "selftest"], { timeoutMs: readMs });
      if (r.exit === 1 && parsed(r) !== null) return parsed(r) as KhSelftest;
      return outcome<KhSelftest>(r);
    },
  };
}
