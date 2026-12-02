// The JSON `kh` prints (e2e/native/kh), one type per reply. Every coordinate is a CG point, origin at the
// top-left of the main display.

export type KhRect = { x: number; y: number; w: number; h: number };
export type KhPoint = { x: number; y: number };

/** `kh displays`: macOS's own frames, without koko's `barTopInset`. */
export type KhDisplay = { cgId: number | null; uuid: string | null; main: boolean; builtIn?: boolean; name: string; frame: KhRect; visible: KhRect };

/** `kh windows list`; `title` only with `titles: true`. */
export type KhWindow = {
  id: number;
  pid: number;
  bundle: string | null;
  layer: number;
  onscreen: boolean;
  alpha: number;
  frame: KhRect;
  title?: string | null;
};

/** `kh windows frame`: the AX frame when AX finds the window, else the CG bounds. */
export type KhFrame = { id: number; frame: KhRect; minimized: boolean | null; axFound: boolean };

/** The AX system-wide focused element. */
export type KhElement = { pid: number; bundle: string | null; role: string | null; subrole: string | null; window: number | null; windowTitle: string | null };

/** `kh windows focused`: the front app, its focused window, and the focused element, which a koko prompt holds while another app stays in front. */
export type KhFocused = { app: string | null; bundle: string | null; pid: number | null; window: number | null; element: KhElement | null; appElement?: KhElement | null };

export type KhGrabKind = "titlebar" | "edge:left" | "edge:right" | "edge:top" | "edge:bottom";
/** `point: null` means no safe point: the scenario takes the hotkey or CLI path and records CHECK. */
export type KhGrab = {
  point: KhPoint | null;
  role: string | null;
  subrole: string | null;
  tried: { x: number; y: number; role: string | null; subrole: string | null; topWindow: number | null; verdict: string }[];
  manualAccessibilitySet: boolean;
};

/** `kh mouse drag`'s flags; every pacing field left out takes kh's default. */
export type KhDragPlan = {
  window: number;
  from: KhPoint;
  to: KhPoint;
  kind?: "move" | "edge";
  shift?: "none" | "hold" | `phases:${string}`;
  watchPid?: number;
  allowProtected?: boolean;
  downMs?: number;
  firstStep?: number;
  maxStep?: number;
  stepMs?: number;
  dwellMs?: number;
  shiftUpMs?: number;
  followAfter?: number;
};
export type KhDrag = {
  ok: true;
  followed: boolean;
  /** Set when an edge drag read no resize at its check and the window resized within the wait, ms after the check. */
  lateResizeMs?: number | null;
  /** `near`, on an edge drag only: the other windows within 6 pt of the press, which may take it as their resize. */
  timeline: {
    t: number;
    x: number;
    y: number;
    frame: KhRect | null;
    shift: boolean;
    koko: { id: number; layer: number; frame: KhRect }[] | null;
    near?: { id: number; frame: KhRect }[];
  }[];
  droppedFrame: KhRect | null;
  shiftPhases: { shift: "down" | "up"; t: number }[];
};

/** `kh session`, read only. `wm` holds raw `com.apple.WindowManager` numbers, null for a missing key. */
export type KhSession = {
  locked: boolean;
  onConsole: boolean;
  displayAsleep: Record<string, boolean>;
  hidIdleS: number;
  tcc: { accessibility: boolean; postEvent: boolean; screenCapture: boolean };
  wm: Record<string, number | null>;
};

/**
 * `kh keys post`. `manualAccessibilitySet`: kh set AXManualAccessibility on the target's app (a write to it) because
 * AX named no focus first. `focusRead`: "cg" when the CG list's front window stood in for the AX focus.
 */
export type KhPost = {
  ok: true;
  combo: string;
  keyCode: number;
  flags: string[];
  via: "hid" | "pid";
  postedAt: number;
  focused: KhElement | null;
  manualAccessibilitySet: boolean;
  focusRead: "ax" | "cg" | null;
};

export type KhControls = { title: string; frame: KhRect | null; fields: { value: string; selected: string; focused: boolean }[]; buttons: string[] };

/** `kh windows texts`; `seen` only with a watch: each distinct text with the epoch ms it was first seen. */
export type KhTexts = {
  windows: { id: number | null; layer: number | null; frame: KhRect | null; title: string; texts: string[] }[];
  seen?: { text: string; at: number; window: number | null; layer: number | null; frame: KhRect | null }[];
};

export type KhTyped = { ok: true; typed: number; focused: KhElement | null };
export type KhSetValue = { ok: true; value: string; selected: { location: number; length: number } };
export type KhSelftest = { ok: boolean; cases: number; failed: { name: string; expected: string; actual: string }[] };

/** `kh app list`: `NSWorkspace.shared.runningApplications`. */
export type KhApp = { pid: number; bundle: string | null; name: string | null; activationPolicy: "regular" | "accessory" | "prohibited" };
/** `kh app activate`: the app in front once `activate()` took. */
export type KhActivated = { ok: true; frontmost: { pid: number; bundle: string | null } };
/**
 * One window of `kh app unsaved`. `sheet` is an `AXSheet` child, `dialog` a subrole of `AXDialog` or
 * `AXSystemDialog`; `edited` is null when no AX attribute kh tries answers, and `editedAttr` names the one that did.
 */
export type KhUnsavedWindow = { id: number | null; subrole: string | null; sheet: boolean; dialog: boolean; edited: boolean | null; editedAttr: string | null };
export type KhUnsaved = { pid: number; windows: KhUnsavedWindow[] };

/** One of koko's prompts: text and keys go to this pid only, after kh confirms the prompt holds the focus. */
export type KhPrompt = { kokoPid: number; title: string };

/**
 * Where `press` sends a combo: the focused window must be `id`; a koko ⌃⌥⌘ hotkey; or an app shortcut to one pid,
 * with `window` also checked as the focused one.
 */
export type KhPressTarget = { window: { id: number } } | { global: true; expectLine?: RegExp } | { pid: number; window?: { id: number } };

/**
 * The "hotkeys armed" gate's wiring (spec, Safety, third layer): koko's pid and the events oracle's
 * `waitLine` (Issue 03), and a sink window (Issue 05). `reassert` gives the ⌃⌥⌘ digit of the numbered
 * workspace the sink's display already shows, a re-assert that moves no window, or null when that
 * workspace has no number.
 */
export type HotkeyArming = {
  kokoPid(): Promise<number>;
  sink(): Promise<{ id: number; close(): Promise<void> }>;
  reassert(sinkDisplay: KhDisplay): Promise<{ combo: string; line: RegExp } | null>;
  waitLine(line: RegExp, afterMs: number, capMs: number): Promise<boolean>;
};
