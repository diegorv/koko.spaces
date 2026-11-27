import { describe, expect, test } from "bun:test";
import { existsSync } from "node:fs";
import { runScenarios } from "../dsl/runner";
import { nothing, scenario } from "../dsl/scenario";
import { FakeClock } from "../core/clock";
import { makeProc, type Proc, type RunResult } from "../core/proc";
import { sources } from "../static/scan";
import { createKh, KEY_MODIFIER_EVENTS, khBin, KhFailed, KhHarnessBug, KhRefused, type Kh } from "./kh";
import type { HotkeyArming, KhDisplay } from "./kh-types";

type Answer = { exit: number | null; stdout?: string; timedOut?: boolean };

/** Every argv a fake Proc in this file received, for the static check at the end. */
const received: string[][] = [];
/** Every argv a real Proc in this file ran: the relay may run kh selftest and nothing else that reaches the desk. */
const spawnedForReal: string[][] = [];

const json = (o: unknown): Answer => ({ exit: 0, stdout: `${JSON.stringify(o)}\n` });
const ok = json({ ok: true });

const mainDisplay: KhDisplay = { cgId: 1, uuid: "MAIN-UUID", main: true, name: "Built-in", frame: { x: 0, y: 0, w: 1470, h: 956 }, visible: { x: 0, y: 33, w: 1470, h: 923 } };
const aw: KhDisplay = { cgId: 2, uuid: "AW-UUID", main: false, name: "AW2724HF", frame: { x: -242, y: -1080, w: 1920, h: 1080 }, visible: { x: -242, y: -1050, w: 1920, h: 1050 } };
const element = { pid: 50, bundle: "dev.diegorv.koko-e2e-window", role: "AXWindow", subrole: null, window: 77, windowTitle: "sink" };
const posted = (combo: string) => json({ ok: true, combo, keyCode: 19, flags: ["ctrl", "alt", "cmd"], via: "hid", postedAt: 1, focused: element, manualAccessibilitySet: false, focusRead: "ax" });

/** A kh whose every answer comes from `answer(args)`, the argv after the binary. */
function setup(o: { answer?: (args: string[]) => Answer; arming?: HotkeyArming | null } = {}) {
  const clock = new FakeClock(1_000);
  const calls: { args: string[]; timeoutMs: number }[] = [];
  const answer = o.answer ?? (() => ok);
  let kh: Kh | null = null;
  const during: { inFlight: number }[] = [];
  const proc: Proc = {
    spawned: 0,
    async run(argv, ro) {
      received.push(argv);
      expect(argv[0]).toBe(khBin);
      const args = argv.slice(1);
      calls.push({ args, timeoutMs: ro.timeoutMs });
      during.push({ inFlight: kh?.inFlight ?? -1 });
      clock.advance(10);
      const a = answer(args);
      const r: RunResult = { argv, exit: a.exit, signal: null, stdout: a.stdout ?? "", stderr: "", ms: 10, timedOut: a.timedOut ?? false };
      return r;
    },
    start() {
      throw new Error("kh starts no long-lived child");
    },
  };
  kh = createKh({ proc, clock, arming: o.arming === undefined ? null : o.arming });
  return { kh, clock, calls, during, args: () => calls.map((c) => c.args) };
}

async function thrown(p: Promise<unknown>): Promise<Error> {
  try {
    await p;
  } catch (e) {
    return e as Error;
  }
  throw new Error("did not throw");
}

/** A fake arming: koko's pid from `pids` (the last one repeats), the sink on the main display, and lines the log shows. */
function fakeArming(o: { pids?: number[]; lines?: boolean[]; reassert?: { combo: string; line: RegExp } | null } = {}) {
  const pids = [...(o.pids ?? [4242])];
  const lines = [...(o.lines ?? [true])];
  const log: string[] = [];
  const waits: { line: string; afterMs: number; capMs: number }[] = [];
  const reassertedFor: KhDisplay[] = [];
  const arming: HotkeyArming = {
    async kokoPid() {
      return pids.length > 1 ? (pids.shift() as number) : (pids[0] as number);
    },
    async sink() {
      log.push("sink");
      return { id: 77, close: async () => void log.push("close") };
    },
    async reassert(display) {
      reassertedFor.push(display);
      return o.reassert === undefined ? { combo: "ctrl+alt+cmd+2", line: /^hotkey switchToNumber 2\b/ } : o.reassert;
    },
    async waitLine(line, afterMs, capMs) {
      waits.push({ line: line.source, afterMs, capMs });
      return lines.length > 1 ? (lines.shift() as boolean) : (lines[0] as boolean);
    },
  };
  return { arming, log, waits, reassertedFor };
}

/** The answers arming needs: the sink focuses, sits on the AW, and the displays read. */
function armingAnswers(args: string[]): Answer {
  if (args[0] === "windows" && args[1] === "focus") return json({ ok: true, focused: { app: "KokoE2EWindow", bundle: null, pid: 50, window: 77, element } });
  if (args[0] === "windows" && args[1] === "frame") return json({ id: 77, frame: { x: 100, y: -900, w: 200, h: 100 }, minimized: false, axFound: true });
  if (args[0] === "displays") return json({ displays: [mainDisplay, aw] });
  if (args[0] === "keys" && args[1] === "post") return posted(args[2] as string);
  return ok;
}

const postArgv = (combo: string, ...target: string[]) => ["keys", "post", combo, ...target, "--mod-events", KEY_MODIFIER_EVENTS];
const armingArgv = [["windows", "focus", "77", "--cap-ms", "2000"], ["windows", "frame", "77"], ["displays"], postArgv("ctrl+alt+cmd+2", "--global")];
/** The re-focus of window 5 that follows arming when the press targets that window. */
const refocusArgv = [["windows", "focus", "5", "--cap-ms", "2000"]];

describe("drivers/kh", () => {
  test("each kh method builds the argv of its subcommand and parses its JSON", async () => {
    const replies: Record<string, unknown> = {
      displays: { displays: [mainDisplay] },
      "windows list": { windows: [{ id: 5, pid: 9, bundle: "com.google.Chrome", layer: 0, onscreen: true, alpha: 1, frame: { x: 0, y: 0, w: 10, h: 10 }, title: "a" }] },
      "windows frame": { id: 5, frame: { x: 1, y: 2, w: 3, h: 4 }, minimized: false, axFound: true },
      "windows set-frame": { ok: true, frame: { x: 10, y: 20, w: 300, h: 400 } },
      "windows focus": { ok: true, focused: { app: "Chrome", bundle: "com.google.Chrome", pid: 9, window: 5, element: null } },
      "windows title": { title: "Inbox" },
      "windows focused": { app: "Herdr", bundle: "dev.herdr.app", pid: 3, window: 8, element },
      "windows controls": { windows: [{ title: "Name", frame: null, fields: [{ value: "x", selected: "", focused: true }], buttons: ["OK"] }] },
      "windows texts": { windows: [{ id: 6, layer: 1000, frame: null, title: "", texts: ["2 · Mail"] }], seen: [{ text: "2 · Mail", at: 5, window: 6, layer: 1000, frame: null }] },
      "windows grab": { point: { x: 50, y: 12 }, role: "AXToolbar", subrole: null, tried: [], manualAccessibilitySet: true },
      "keys text": { ok: true, typed: 4, focused: element },
      "keys set-value": { ok: true, value: "Mail", selected: { location: 4, length: 0 } },
      "mouse drag": { ok: true, followed: true, timeline: [], droppedFrame: null, shiftPhases: [] },
      session: { locked: false, onConsole: true, displayAsleep: { "1": false }, hidIdleS: 90, tcc: { accessibility: true, postEvent: true, screenCapture: true }, wm: { GloballyEnabled: null } },
      "release-all": { ok: true, released: ["ctrl", "alt", "cmd", "shift", "mouse"] },
      selftest: { ok: true, cases: 190, failed: [] },
      "app list": { apps: [{ pid: 9, bundle: "com.google.Chrome", name: "Google Chrome", activationPolicy: "regular" }] },
      "app activate": { ok: true, frontmost: { pid: 9, bundle: "com.google.Chrome" } },
      "app unsaved": { pid: 9, windows: [{ id: 5, subrole: "AXStandardWindow", sheet: false, dialog: false, edited: null, editedAttr: null }] },
    };
    const h = setup({
      answer: (args) => {
        const key = [args[0], args[1]].join(" ");
        const reply = replies[key] ?? replies[args[0] as string];
        return reply === undefined ? ok : json(reply);
      },
    });
    const k = h.kh;
    const prompt = { kokoPid: 900, title: "Name this workspace" };
    const runs: [() => Promise<unknown>, string[], unknown][] = [
      [() => k.displays(), ["displays"], [mainDisplay]],
      [() => k.windows({ pid: 9, titles: true }), ["windows", "list", "--pid", "9", "--titles"], (replies["windows list"] as { windows: unknown }).windows],
      [() => k.windows(), ["windows", "list"], (replies["windows list"] as { windows: unknown }).windows],
      [() => k.frame(5), ["windows", "frame", "5"], replies["windows frame"]],
      [() => k.setFrame(5, { x: 10, y: 20, w: 300, h: 400 }), ["windows", "set-frame", "5", "10", "20", "300", "400"], { x: 10, y: 20, w: 300, h: 400 }],
      [() => k.setFrame(5, { x: -1200, y: 20 }), ["windows", "set-frame", "5", "-1200", "20"], { x: 10, y: 20, w: 300, h: 400 }],
      [() => k.focus(5, 1500), ["windows", "focus", "5", "--cap-ms", "1500"], (replies["windows focus"] as { focused: unknown }).focused],
      [() => k.close(5), ["windows", "close", "5"], undefined],
      [() => k.minimize(5), ["windows", "minimize", "5"], undefined],
      [() => k.unminimize(5), ["windows", "unminimize", "5"], undefined],
      [() => k.title(5), ["windows", "title", "5"], "Inbox"],
      [() => k.focused(), ["windows", "focused"], replies["windows focused"]],
      [() => k.focused(900), ["windows", "focused", "--pid", "900"], replies["windows focused"]],
      [() => k.controls(900), ["windows", "controls", "--pid", "900"], (replies["windows controls"] as { windows: unknown }).windows],
      [() => k.pressButton(900, "Name this workspace", "OK"), ["windows", "press", "--pid", "900", "--window-title", "Name this workspace", "--button", "OK"], undefined],
      [() => k.texts(900), ["windows", "texts", "--pid", "900"], replies["windows texts"]],
      [() => k.texts(900, 3000), ["windows", "texts", "--pid", "900", "--watch-ms", "3000", "--every-ms", "50"], replies["windows texts"]],
      [() => k.grab(5, "titlebar", true), ["windows", "grab", "5", "--kind", "titlebar", "--electron"], replies["windows grab"]],
      [() => k.grab(5, "edge:right"), ["windows", "grab", "5", "--kind", "edge:right"], replies["windows grab"]],
      [() => k.type("Mail", prompt), ["keys", "text", "--koko-pid", "900", "--prompt-title", "Name this workspace", "--", "Mail"], replies["keys text"]],
      [() => k.setValue("--Mail", prompt), ["keys", "set-value", "--koko-pid", "900", "--prompt-title", "Name this workspace", "--", "--Mail"], replies["keys set-value"]],
      [() => k.promptKey("return", prompt), ["keys", "prompt-key", "return", "--koko-pid", "900", "--prompt-title", "Name this workspace"], undefined],
      [
        () => k.drag({ window: 5, from: { x: 10, y: 5 }, to: { x: 400, y: 300 }, kind: "move", shift: "phases:down@0,up@0.5", watchPid: 900, allowProtected: true, stepMs: 20 }),
        ["mouse", "drag", "--window", "5", "--from", "10,5", "--to", "400,300", "--kind", "move", "--shift", "phases:down@0,up@0.5", "--watch-pid", "900", "--allow-protected", "--step-ms", "20"],
        replies["mouse drag"],
      ],
      [() => k.drag({ window: 5, from: { x: 10, y: 5 }, to: { x: 60, y: 5 } }), ["mouse", "drag", "--window", "5", "--from", "10,5", "--to", "60,5"], replies["mouse drag"]],
      [() => k.clickDesktop({ x: -100, y: -500 }), ["mouse", "click", "--desktop", "-100,-500"], undefined],
      [() => k.movePointer({ x: 700, y: -500 }), ["mouse", "move", "700,-500"], undefined],
      [() => k.session(), ["session"], replies.session],
      [() => k.releaseAll(), ["release-all"], ["ctrl", "alt", "cmd", "shift", "mouse"]],
      [() => k.selftest(), ["selftest"], replies.selftest],
      [() => k.appList(), ["app", "list"], (replies["app list"] as { apps: unknown }).apps],
      [() => k.appActivate(9), ["app", "activate", "--pid", "9", "--cap-ms", "2000"], replies["app activate"]],
      [() => k.appUnsaved(9), ["app", "unsaved", "--pid", "9"], replies["app unsaved"]],
    ];
    for (const [call, argv, want] of runs) {
      const before = h.calls.length;
      expect(await call()).toEqual(want as never);
      expect(h.args().slice(before)).toEqual([argv]);
    }
  });

  test("click --dock builds the argv with the expected item and maps not_dock to a refusal", async () => {
    const h = setup({
      answer: (args) =>
        args[0] === "release-all"
          ? json({ ok: true, released: [] })
          : args[3] === "1,1"
            ? { exit: 3, stdout: `${JSON.stringify({ ok: false, refused: "not_dock", detail: { window: 42, bundle: "com.google.Chrome" } })}\n` }
            : ok,
    });
    await h.kh.clickDock({ x: 735.5, y: 930 }, "GitHub Desktop");
    expect(h.args()).toEqual([["mouse", "click", "--dock", "735.5,930", "--item", "GitHub Desktop"]]);
    const e = await thrown(h.kh.clickDock({ x: 1, y: 1 }, "GitHub Desktop"));
    expect(e).toBeInstanceOf(KhRefused);
    expect([(e as KhRefused).code, (e as KhRefused).detail]).toEqual(["not_dock", { window: 42, bundle: "com.google.Chrome" }]);
    // A refused click is input: kh releases everything after it.
    expect(h.args().slice(1).map((a) => a[0])).toEqual(["mouse", "release-all"]);
  });

  test("press builds keys post for a window, a global hotkey and a pid, with the modifier-event mode", async () => {
    const a = fakeArming();
    const h = setup({ arming: a.arming, answer: armingAnswers });
    await h.kh.press("cmd+n", { window: { id: 5 } });
    await h.kh.press("ctrl+alt+cmd+3", { global: true });
    await h.kh.press("cmd+h", { pid: 9 });
    await h.kh.press("cmd+w", { window: { id: 5 } });
    // ⌘` to one app's pid, checked against the window in front (day-02 steps 11 and 13).
    await h.kh.press("cmd+grave", { pid: 9, window: { id: 5 } });
    expect(h.args().slice(armingArgv.length + refocusArgv.length)).toEqual([
      postArgv("cmd+n", "--expect-window", "5"),
      postArgv("ctrl+alt+cmd+3", "--global"),
      postArgv("cmd+h", "--pid", "9"),
      postArgv("cmd+w", "--expect-window", "5"),
      postArgv("cmd+grave", "--pid", "9", "--expect-window", "5"),
    ]);
    expect(KEY_MODIFIER_EVENTS).toBe("flags-changed");
  });

  test("a press to an Electron window returns how kh read the focus, and a focus_unreadable refusal keeps it in the detail", async () => {
    // Live run 2, run 5 (Issue 09): AX named no focus for VS Code until kh set AXManualAccessibility.
    const vscode = { pid: 600, bundle: "com.microsoft.VSCode", role: null, subrole: null, window: 5, windowTitle: null };
    const standIn = { ok: true, combo: "ctrl+alt+cmd+f2", keyCode: 120, flags: ["ctrl", "alt", "cmd"], via: "hid", postedAt: 1, focused: vscode, manualAccessibilitySet: true, focusRead: "cg" };
    const unreadable = { combo: "ctrl+alt+cmd+f2", focused: null, pidBundle: null, manualAccessibilitySet: true, focusRead: null };
    let refuse = false;
    const a = fakeArming();
    const h = setup({
      arming: a.arming,
      answer: (args) => {
        if (args[0] !== "keys" || args[1] !== "post" || args[2] !== "ctrl+alt+cmd+f2") return armingAnswers(args);
        return refuse ? { exit: 3, stdout: `${JSON.stringify({ ok: false, refused: "focus_unreadable", detail: unreadable })}\n` } : json(standIn);
      },
    });
    const r = await h.kh.press("ctrl+alt+cmd+f2", { window: { id: 5 } });
    expect(r).toEqual(standIn as never);
    expect([r.manualAccessibilitySet, r.focusRead]).toEqual([true, "cg"]);
    refuse = true;
    const e = await thrown(h.kh.press("ctrl+alt+cmd+f2", { window: { id: 5 } }));
    expect((e as KhRefused).code).toBe("focus_unreadable");
    expect((e as KhRefused).detail).toEqual(unreadable);
  });

  test("arming took the focus to the sink, so a press to a window right after it focuses that window again", async () => {
    const a = fakeArming({ pids: [4242, 4242, 5151] });
    const h = setup({ arming: a.arming, answer: armingAnswers });
    await h.kh.press("cmd+n", { window: { id: 5 } });
    expect(h.args()).toEqual([...armingArgv, ...refocusArgv, postArgv("cmd+n", "--expect-window", "5")]);
    // Armed already: the caller's focus stands.
    await h.kh.press("cmd+w", { window: { id: 5 } });
    expect(h.args().slice(armingArgv.length + refocusArgv.length + 1)).toEqual([postArgv("cmd+w", "--expect-window", "5")]);
    // A new koko pid arms again, and the window is focused again after it.
    await h.kh.press("cmd+n", { window: { id: 6 } });
    expect(h.args().slice(armingArgv.length + refocusArgv.length + 2)).toEqual([...armingArgv, ["windows", "focus", "6", "--cap-ms", "2000"], postArgv("cmd+n", "--expect-window", "6")]);
  });

  test("ensureArmed arms once per koko pid and says whether it armed, so the caller can set its focus again before a key", async () => {
    const none = setup();
    expect(((await thrown(none.kh.ensureArmed())) as KhRefused).code).toBe("hotkeys_not_armed");

    const a = fakeArming({ pids: [4242, 4242, 4242, 5151] });
    const h = setup({ arming: a.arming, answer: armingAnswers });
    expect(await h.kh.ensureArmed()).toBe(true);
    expect(h.args()).toEqual(armingArgv);
    expect(await h.kh.ensureArmed()).toBe(false);
    // Armed already: the press arms nothing and posts as is.
    await h.kh.press("ctrl+alt+cmd+n", { global: true });
    expect(h.args().slice(armingArgv.length)).toEqual([postArgv("ctrl+alt+cmd+n", "--global")]);
    // A new koko pid arms again.
    expect(await h.kh.ensureArmed()).toBe(true);
    expect(h.kh.armedFor).toBe(5151);
  });

  test("a failed focus publishes only numeric target and foreground evidence in the scenario result", async () => {
    const detail = { targetPID: 101, currentTargetPID: 101, frontPID: 101, axWindow: null, cgWindow: 77, ownerTitle: "private document" };
    const h = setup({ answer: () => ({ exit: 1, stdout: JSON.stringify({ error: "failed", detail }) }) });
    const [result] = await runScenarios([scenario({
      id: "focus", title: "Focus an owned window", story: "", catches: "", tags: [], start: nothing(),
      mayMove: [], context: () => ({}), never: [], leaves: "",
      steps: [{ text: "Focus the registered window", why: "Verify focus", driver: "cli", run: async () => { await h.kh.focus(77); }, checks: [] }],
    })], { clock: h.clock, ports: {}, spawns: () => 0, runDir: "/tmp" });
    expect(result?.steps[0]?.reason).toContain("target PID 101, current target PID 101, front PID 101, AX window unknown, front app CG window 77");
    expect(JSON.stringify(result)).not.toContain("private document");
  });

  test("exit 3 throws KhRefused with the code, exit 1 KhFailed, exit 64 and bad JSON a harness bug", async () => {
    const replies: Record<string, Answer> = {
      "1": { exit: 3, stdout: '{"ok":false,"refused":"protected_window","detail":{"bundle":"dev.herdr.app"}}\n' },
      "2": { exit: 1, stdout: '{"ok":false,"error":"not found","detail":{"id":2}}\n' },
      "3": { exit: 64, stdout: '{"ok":false,"error":"usage","detail":"unknown option --x"}\n' },
      "4": { exit: 0, stdout: "not json" },
      "5": { exit: 3, stdout: "" },
      "6": { exit: 2, stdout: "{}" },
      "7": { exit: 0, stdout: "[1]" },
    };
    const h = setup({ answer: (args) => replies[args[2] as string] as Answer });
    const refused = await thrown(h.kh.close(1));
    expect(refused).toBeInstanceOf(KhRefused);
    expect((refused as KhRefused).code).toBe("protected_window");
    expect((refused as KhRefused).detail).toEqual({ bundle: "dev.herdr.app" });
    const failed = await thrown(h.kh.close(2));
    expect(failed).toBeInstanceOf(KhFailed);
    expect(failed.message).toContain("not found");
    for (const id of [3, 4, 5, 6, 7]) expect(await thrown(h.kh.close(id))).toBeInstanceOf(KhHarnessBug);
  });

  test("an input call that timed out or did not exit 0 is followed by release-all before the error is thrown", async () => {
    const outcomes: Answer[] = [
      { exit: null, timedOut: true },
      { exit: 3, stdout: '{"ok":false,"refused":"window_not_following","detail":{}}\n' },
      { exit: 1, stdout: '{"ok":false,"error":"failed","detail":null}\n' },
      { exit: 143, stdout: "" },
    ];
    for (const outcome of outcomes) {
      const h = setup({ answer: (args) => (args[0] === "release-all" ? json({ ok: true, released: [] }) : outcome) });
      const prompt = { kokoPid: 900, title: "Name" };
      const calls: [() => Promise<unknown>, string][] = [
        [() => h.kh.drag({ window: 5, from: { x: 0, y: 0 }, to: { x: 50, y: 0 } }), "mouse"],
        [() => h.kh.type("x", prompt), "keys"],
        [() => h.kh.setValue("x", prompt), "keys"],
        [() => h.kh.promptKey("esc", prompt), "keys"],
        [() => h.kh.clickDesktop({ x: 1, y: 1 }), "mouse"],
        [() => h.kh.movePointer({ x: 1, y: 1 }), "mouse"],
      ];
      for (const [call, group] of calls) {
        const before = h.calls.length;
        const e = await thrown(call());
        expect(e instanceof KhRefused || e instanceof KhFailed).toBe(true);
        if (outcome.timedOut === true || outcome.exit === 143) expect((e as KhFailed).timedOut).toBe(true);
        expect(h.args().slice(before).map((a) => a[0])).toEqual([group, "release-all"]);
      }
    }
    // A read that fails releases nothing: it posted nothing.
    const h = setup({ answer: () => ({ exit: null, timedOut: true }) });
    await thrown(h.kh.frame(5));
    expect(h.args()).toEqual([["windows", "frame", "5"]]);
  });

  test("timeouts: keys 2 s, reads 3 s, focus its cap plus 1 s, a drag its steps and holds plus 2 s, a watch plus 1 s", async () => {
    const a = fakeArming();
    const h = setup({ arming: a.arming, answer: armingAnswers });
    await h.kh.press("cmd+n", { window: { id: 5 } });
    await h.kh.displays();
    await h.kh.focus(5, 1500);
    // 50 pt: one 6 pt step, then ceil(44 / 8) = 6 steps; 7 × 16 + 150 + 250 + 200 + 2000.
    await h.kh.drag({ window: 5, from: { x: 0, y: 0 }, to: { x: 50, y: 0 } });
    await h.kh.drag({ window: 5, from: { x: 0, y: 0 }, to: { x: 0, y: 3 }, stepMs: 20, downMs: 0, dwellMs: 0, shiftUpMs: 0 });
    await h.kh.texts(9, 3000);
    await h.kh.session();
    const tail = h.calls.slice(armingArgv.length + refocusArgv.length).map((c) => c.timeoutMs);
    expect(h.calls.slice(0, armingArgv.length + refocusArgv.length).map((c) => c.timeoutMs)).toEqual([3_000, 3_000, 3_000, 2_000, 3_000]);
    expect(tail).toEqual([2_000, 3_000, 2_500, 7 * 16 + 600 + 2_000, 20 + 2_000, 4_000, 3_000]);
  });

  test("no key is posted until the canary passed for the koko pid that runs now, and a new koko pid disarms the hotkeys", async () => {
    const none = setup();
    const e = await thrown(none.kh.press("ctrl+alt+cmd+2", { global: true }));
    expect(e).toBeInstanceOf(KhRefused);
    expect((e as KhRefused).code).toBe("hotkeys_not_armed");
    expect(none.calls).toEqual([]);

    const a = fakeArming({ pids: [4242, 4242, 5151] });
    const h = setup({ arming: a.arming, answer: armingAnswers });
    await h.kh.press("ctrl+alt+cmd+3", { global: true });
    expect(h.args()).toEqual([...armingArgv, postArgv("ctrl+alt+cmd+3", "--global")]);
    expect(h.kh.armedFor).toBe(4242);
    await h.kh.press("ctrl+alt+cmd+4", { global: true });
    expect(h.args().slice(armingArgv.length + 1)).toEqual([postArgv("ctrl+alt+cmd+4", "--global")]);
    // koko relaunched: a new pid arms again before the key.
    await h.kh.press("cmd+n", { pid: 9 });
    expect(h.args().slice(armingArgv.length + 2)).toEqual([...armingArgv, postArgv("cmd+n", "--pid", "9")]);
    expect(h.kh.armedFor).toBe(5151);
  });

  test("the probe run posts a global key with the modifier-event mode it names, as suite input and without the canary, and useModifierEvents sets the mode of every later post and disarms", async () => {
    const h = setup({ answer: armingAnswers });
    await h.kh.postGlobalWith("ctrl+alt+cmd+2", "flags-changed");
    expect(h.args()).toEqual([["keys", "post", "ctrl+alt+cmd+2", "--global", "--mod-events", "flags-changed"]]);
    expect(h.during[0]?.inFlight).toBe(1);
    expect(h.kh.lastOwnInputEnd).toBe(h.clock.now());

    const a = fakeArming({ pids: [4242, 4242] });
    const armed = setup({ arming: a.arming, answer: armingAnswers });
    await armed.kh.press("ctrl+alt+cmd+3", { global: true });
    armed.kh.useModifierEvents("flags-changed");
    expect(armed.kh.armedFor).toBeNull();
    armed.calls.length = 0;
    await armed.kh.press("ctrl+alt+cmd+4", { global: true });
    // The canary runs again, and it and the key post with the new mode.
    const posts = armed.args().filter((x) => x[0] === "keys");
    expect(posts.map((x) => x.at(-1))).toEqual(["flags-changed", "flags-changed"]);
  });

  test("the canary posts its re-assert once more when koko logged no line for the first, and arms when the second is seen", async () => {
    // Probe run 1e: a re-assert press in each modifier-event mode reached no `hotkey switchToNumber` line within 2 s.
    const a = fakeArming({ lines: [false, true] });
    const h = setup({ arming: a.arming, answer: armingAnswers });
    await h.kh.press("cmd+n", { window: { id: 5 } });
    expect(h.args()).toEqual([...armingArgv, postArgv("ctrl+alt+cmd+2", "--global"), ...refocusArgv, postArgv("cmd+n", "--expect-window", "5")]);
    // The second wait starts from the moment before the second post.
    expect(a.waits).toEqual([
      { line: "^hotkey switchToNumber 2\\b", afterMs: 1_030, capMs: 2_000 },
      { line: "^hotkey switchToNumber 2\\b", afterMs: 1_040, capMs: 2_000 },
    ]);
    expect(a.log).toEqual(["sink", "close"]);
    expect(h.kh.armedFor).toBe(4242);
  });

  test("arming focuses the sink, posts the re-assert digit of the workspace the sink's display shows, waits for its hotkey line and closes the sink; no line for two posts throws hotkeys_not_armed", async () => {
    const a = fakeArming();
    const h = setup({ arming: a.arming, answer: armingAnswers });
    await h.kh.press("cmd+n", { window: { id: 5 } });
    expect(a.log).toEqual(["sink", "close"]);
    // The sink's frame (100, -900) is on the AW, above the MacBook.
    expect(a.reassertedFor).toEqual([aw]);
    // The wait starts from the moment before the re-assert was posted: the four arming calls took 10 ms each.
    expect(a.waits).toEqual([{ line: "^hotkey switchToNumber 2\\b", afterMs: 1_030, capMs: 2_000 }]);

    const silent = fakeArming({ lines: [false] });
    const s = setup({ arming: silent.arming, answer: armingAnswers });
    const e = await thrown(s.kh.press("cmd+n", { window: { id: 5 } }));
    expect((e as KhRefused).code).toBe("hotkeys_not_armed");
    expect(silent.log).toEqual(["sink", "close"]);
    expect(s.args()).toEqual([...armingArgv, postArgv("ctrl+alt+cmd+2", "--global")]);
    expect(silent.waits).toHaveLength(2);
    expect(s.kh.armedFor).toBeNull();

    const unnumbered = fakeArming({ reassert: null });
    const u = setup({ arming: unnumbered.arming, answer: armingAnswers });
    expect(((await thrown(u.kh.press("cmd+n", { window: { id: 5 } }))) as KhRefused).code).toBe("hotkeys_not_armed");
    expect(u.args()).toEqual(armingArgv.slice(0, 3));
    expect(unnumbered.log).toEqual(["sink", "close"]);
  });

  test("a global press that expects a hotkey line and sees none within 2 s aborts the run", async () => {
    const a = fakeArming({ lines: [true, true, false] });
    const h = setup({ arming: a.arming, answer: armingAnswers });
    const line = /^hotkey switchToNumber 3\b/;
    await h.kh.press("ctrl+alt+cmd+3", { global: true, expectLine: line });
    expect(a.waits[1]).toEqual({ line: line.source, afterMs: h.clock.now() - 10, capMs: 2_000 });
    const e = await thrown(h.kh.press("ctrl+alt+cmd+3", { global: true, expectLine: line }));
    expect(e).toBeInstanceOf(KhRefused);
    expect((e as KhRefused).code).toBe("hotkeys_not_armed");
    expect(h.kh.armedFor).toBeNull();
  });

  test("a koko hotkey pressed to a window waits for koko's hotkey line and stops the step when it never comes; an app shortcut waits for nothing", async () => {
    // Live run 2, run 6 (Issue 09): ⌃⌥⌘F2 to VS Code exited 0, koko logged nothing, and the step went on.
    const a = fakeArming({ lines: [true, true, false] });
    const h = setup({ arming: a.arming, answer: armingAnswers });
    await h.kh.press("ctrl+alt+cmd+f2", { window: { id: 5 } });
    // The wait starts from the moment before the post.
    expect(a.waits[1]).toEqual({ line: "^hotkey \\S+", afterMs: h.clock.now() - 10, capMs: 2_000 });
    await h.kh.press("cmd+n", { window: { id: 5 } });
    expect(a.waits).toHaveLength(2);
    const e = await thrown(h.kh.press("ctrl+alt+cmd+f2", { window: { id: 5 } }));
    expect(e).toBeInstanceOf(KhRefused);
    expect((e as KhRefused).code).toBe("hotkeys_not_armed");
    expect((e as KhRefused).detail).toEqual({ reason: "koko logged no hotkey line for ctrl+alt+cmd+f2 within 2 s" });
    expect(h.kh.armedFor).toBeNull();
  });

  test("every input call sets inFlight while it runs and stamps lastOwnInputEnd when it returns", async () => {
    const a = fakeArming();
    const h = setup({ arming: a.arming, answer: armingAnswers });
    expect(h.kh.inFlight).toBe(0);
    expect(h.kh.lastOwnInputEnd).toBeNull();
    const prompt = { kokoPid: 900, title: "Name" };
    const inputs: (() => Promise<unknown>)[] = [
      () => h.kh.press("cmd+n", { window: { id: 5 } }),
      () => h.kh.type("x", prompt),
      () => h.kh.setValue("x", prompt),
      () => h.kh.promptKey("return", prompt),
      () => h.kh.drag({ window: 5, from: { x: 0, y: 0 }, to: { x: 50, y: 0 } }),
      () => h.kh.clickDesktop({ x: 1, y: 1 }),
      () => h.kh.movePointer({ x: 1, y: 1 }),
    ];
    for (const call of inputs) {
      const before = h.during.length;
      await call();
      expect(h.during[h.during.length - 1]?.inFlight).toBe(1);
      expect(h.during.length).toBeGreaterThan(before);
      expect(h.kh.inFlight).toBe(0);
      expect(h.kh.lastOwnInputEnd).toBe(h.clock.now());
    }
    // A read is not input.
    const stamp = h.kh.lastOwnInputEnd;
    h.clock.advance(100);
    await h.kh.displays();
    expect(h.during[h.during.length - 1]?.inFlight).toBe(0);
    expect(h.kh.lastOwnInputEnd).toBe(stamp);
  });

  test("text, set-value and prompt keys go only to koko's pid with a prompt title, and press never carries return or esc", async () => {
    // No arming wired: the prompt calls need none, since they are pid-targeted at koko.
    const h = setup();
    const prompt = { kokoPid: 900, title: "Name" };
    await h.kh.type("Mail", prompt);
    await h.kh.setValue("Mail", prompt);
    await h.kh.promptKey("esc", prompt);
    for (const args of h.args()) {
      expect(args.slice(0, 1)).toEqual(["keys"]);
      expect(args[args.indexOf("--koko-pid") + 1]).toBe("900");
      expect(args[args.indexOf("--prompt-title") + 1]).toBe("Name");
    }
    const a = fakeArming();
    const p = setup({ arming: a.arming, answer: armingAnswers });
    for (const combo of ["return", "esc", "cmd+return", "ctrl+alt+cmd+esc"]) {
      const e = await thrown(p.kh.press(combo, { global: true }));
      expect((e as KhRefused).code).toBe("hid_return_esc");
    }
    expect(p.calls).toEqual([]);
  });

  const built = existsSync(khBin);
  if (!built) console.log(`kh selftest through the binary skipped: ${khBin} is not built (bun run e2e:build builds it)`);
  test.skipIf(!built)("kh selftest passes through the compiled binary", async () => {
    // proc.ts's own spawner; the log records every argv it ran.
    const proc = makeProc({ guardContext: () => ({ backupHeld: false }), log: (r) => void spawnedForReal.push(r.argv) });
    const r = await createKh({ proc, arming: null }).selftest();
    expect(r.failed).toEqual([]);
    expect(r.ok).toBe(true);
    expect(r.cases).toBeGreaterThan(100);
  });

  test("no test runs a kh subcommand other than selftest", () => {
    // Every kh call in this file went to the kh fake, which spawns nothing, or was kh selftest.
    for (const argv of received) expect(argv[0]).toBe(khBin);
    for (const argv of spawnedForReal) expect(argv).toEqual([khBin, "selftest"]);
    // The selftest's is the one real Proc here, and it logs every argv it runs.
    const self = sources().find((f) => f.path === "src/drivers/kh.test.ts")?.text ?? "";
    expect(self.match(/\bmakeProc\(/g)?.length).toBe(1);
    // And no other test file can reach kh: only this one makes a kh driver or names its binary. These name a
    // kh path but never spawn it: guard.test.ts only classifies argvs, proc.test.ts runs kh argvs through a
    // fake spawner under a made-up root, build-native.test.ts gives swiftc's -o to a fake Proc, and
    // wire.test.ts drives the wired kh through a fake Proc (apps.test.ts checks no driver test but this one makes a real Proc).
    const namePathOnly = ["src/core/guard.test.ts", "src/core/proc.test.ts", "src/build-native.test.ts", "src/drivers/wire.test.ts"];
    const reaches = /\bcreateKh\(|\bkhBin\b|\.build\/kh\b|"\.build",\s*"kh"/;
    const others = sources().filter((f) => f.path.endsWith(".test.ts") && f.path !== "src/drivers/kh.test.ts" && !namePathOnly.includes(f.path) && reaches.test(f.text));
    expect(others.map((f) => f.path)).toEqual([]);
  });
});
