# 04: kh, the Swift hands

**What to build:** One Swift binary, `kh` ("koko hands"), that makes every physical input the suite sends and every AX and CoreGraphics window read it needs. It replaces the four smoke helpers (`scripts/smoke/{probe,ax,drag,pointer}.swift`). It is built with `swiftc` by `bun run e2e:build`, outside `Package.swift` and `scripts/lint.sh`. It has a typed Bun wrapper, `src/drivers/kh.ts`, which is the only way the harness calls it.

`kh` has subcommands. Each one prints exactly one JSON object on stdout and exits 0 (ok), 1 (failed or not found), 3 (refused: a safety rule said no) or 64 (usage). A refusal also writes `kh: REFUSED <code>` on stderr. Coordinates are CG points, with the origin at the top-left of the main display. That is the space `koko state`, agent-desktop and the smoke helpers already use.

- `keys`: the combo parser, ANSI key codes for digits and letters by position, F1–F9 by key code, the ⇧ families, all posted at the HID tap. `--global` requires ⌃⌥⌘ and is allowed with any front app, because koko consumes its own hotkeys. Any other key is refused when the focused AX element belongs to Herdr or T3 Code. Text goes only to a koko prompt, as pid-posted text or as an AX value. Return and Esc are never posted through the HID tap.
- `mouse`: a paced drag. Held modifiers are real key events. It checks that the window follows after the first moves and aborts cleanly if it does not. Also a click on bare desktop, and a pointer move.
- `windows`: the CG window list; AX frame get and set by CG id; focus; a press of the close button; minimize; the focused element; AX controls and button presses; text reads for the HUD; and a grab-point finder that hit-tests by AX, refuses controls and tabs, and returns none rather than guessing.
- `displays`: the macOS frame and visible frame of each display.
- `session`: screen lock, display sleep, HID idle time, the TCC checks and the `com.apple.WindowManager` prefs, read only.
- `release-all`: key-up for ⌃⌥⌘⇧ and mouse-up, for cleanup after a crash or a timeout.
- `selftest`: pure tables. It posts no event and reads no window.

`src/drivers/kh.ts` wraps it. It builds the argv, parses the JSON and turns exit codes into typed outcomes. On a timeout it sends SIGTERM, then runs `kh release-all`. It holds the "hotkeys armed" gate: no key is posted after a koko launch until a canary hotkey has been seen in koko's events log.

**Files:** e2e/native/kh/main.swift, e2e/native/kh/Json.swift, e2e/native/kh/KeyCodes.swift, e2e/native/kh/Keys.swift, e2e/native/kh/Guard.swift, e2e/native/kh/Session.swift, e2e/native/kh/Release.swift, e2e/native/kh/DragPlan.swift, e2e/native/kh/Mouse.swift, e2e/native/kh/Windows.swift, e2e/native/kh/Grab.swift, e2e/native/kh/Displays.swift, e2e/native/kh/SelfTest.swift, e2e/src/build-native.ts, e2e/src/build-native.test.ts, e2e/src/drivers/kh.ts, e2e/src/drivers/kh.test.ts, e2e/src/drivers/kh-types.ts, e2e/package.json, e2e/src/run.ts, e2e/src/core/guard.ts, e2e/src/core/guard.test.ts, scripts/smoke/probe.swift, scripts/smoke/ax.swift, scripts/smoke/drag.swift, scripts/smoke/pointer.swift

**File notes:** Every file under `e2e/native/kh/` and the `build-native`, `kh` and `kh-types` files are new. `e2e/package.json` gains the script `"e2e:build": "bun src/build-native.ts"`. `e2e/src/run.ts` gains one call, `ensureNative()`, in the live path after the `E2E_LIVE` gate. `e2e/src/core/guard.ts` gains only the classification of the build and `kh` argv (see Notes, Guard). The four `scripts/smoke/*.swift` files get one marker line each and nothing else, because `scripts/smoke.sh` still uses them until Issue 20 deletes them.

**Blocked by:** 01

**Status:** resolved

**Notes:**

- Spec: `.scratch/real-e2e/spec.md`, sections Owner decisions (1, 6, 10), Architecture › "Drivers: who does what", Oracles (HUD text, frames), Safety (the Herdr guard's three layers, Typing, Owner input) and "Decisions the implementer takes" (typed text, ⌘Tab, owner input). Design: `work/design/D1-harness.md` §2b and §4 (Herdr guard). `work/design/D3-zones-resize-accordion.md`, section "Gestures the Swift helper must support": its items 1–3, 6, 7 and 9 are merged into `mouse` and `windows` here. Research: `work/research/04-current-smoke-harness.md` §1 and §5, and `work/research/06-agent-desktop.md` §2 (why agent-desktop cannot hold a modifier or drive Carbon hotkeys). Review: `work/review/R2-correctness.md` §3 (F1, F3, F4, F5, F6, F8, F10) and `work/review/R3-safety-quality-slicing.md` §1 S1-1, S2-6 and §3 "04".
- The relay build never posts an event. It runs `bun run e2e:build`, `e2e/.build/kh selftest` and `cd e2e && bun test && bun run typecheck`, and nothing else that reaches the desk. Never run `bun run e2e`, and never run a `kh` subcommand other than `selftest` and usage errors. `E2E_LIVE` is never set in the relay.
- Issue 01 delivers `src/core/proc.ts`, `src/core/guard.ts` and `src/core/poll.ts`. `proc.ts` is the only spawner: `Proc.run(argv, { timeoutMs })`. On a timeout it already sends SIGTERM, then SIGKILL after 1 s. `guard.ts` refuses every argv it cannot classify. Read their merged code first and use the names they shipped.
- Guard: add to `core/guard.ts` the classification of `swiftc -O -o e2e/.build/<name> e2e/native/<name>/*.swift` and of `e2e/.build/kh <subcommand> …` for every subcommand below. An unknown `kh` subcommand stays refused. The rules that need the registry (`close`, `minimize` and `set-frame` only for owned or allowed windows; R3 S2-9) are Issue 05's.

Review corrections to D1 §2b (the spec and the reviews win):
- No `--allow-protected` on keys (R3 S1-1). It stays on `mouse drag` only, because Herdr may be moved and snapped but never typed into (owner decision 1).
- D1's `--expect-koko` ("the front pid is koko") is wrong for koko's prompts. They are non-activating panels, so the front app stays Herdr while the prompt holds the keys (R2 F5). The check is on the AX system-wide focused element, not the front app.
- ⇧ during a drag must be a real shift key event. `.maskShift` on the mouse events, which `scripts/smoke/drag.swift:9` does, is not enough, because koko reads `CGEventSource.flagsState(.combinedSessionState)` (R2 F4).
- The lock check runs before every posted event, not only at preflight (R3 S1-1).
- D1's flat verbs become grouped subcommands. D1's `kh unsaved` moves to Issue 05 (`kh app unsaved`), because the unsaved-work rules are per app.

The binary (`e2e/native/kh/`):
- `main.swift`: dispatch on the first two arguments, one JSON object out (`Json.swift`: `JSONSerialization` with `.sortedKeys`). Usage errors exit 64 with `{"ok":false,"error":"usage","detail":"…"}`. Every refusal prints `{"ok":false,"refused":"<code>","detail":{…}}` and exits 3. Refusal codes: `protected_focus`, `focus_unreadable`, `focus_mismatch`, `not_global`, `not_prompt`, `hid_return_esc`, `protected_pid`, `screen_locked`, `owner_input`, `hits_window`, `click_wallpaper_on`, `window_not_following`, `no_resize`, `tear_off`, `protected_window`.
- Protected bundles (`Guard.swift`, one constant): `dev.herdr.app`, `dev.herdr.core`, `com.t3tools.t3code`.
- Signals (D3 item 9, R3 S1-1): `kh` installs handlers for SIGTERM and SIGINT, plus an `atexit`. Each one posts key-up for every modifier `kh` still holds and a left mouse-up if the button is down, then exits (143 for SIGTERM). SIGKILL skips all of them, which is why `kh.ts` runs `release-all`.
- Before every posted event (`Keys.swift`, `Mouse.swift`):
  - The lock check: `CGSessionCopyCurrentDictionary()`. Locked (`CGSSessionScreenIsLocked` true), or not on console, refuses with `screen_locked`. These key names are from memory; Issue 07's probe confirms them.
  - The owner check, inside one call's event sequence (R3 S2-6): `CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: kCGAnyInputEventType)`. If that is shorter than the time since `kh`'s own last post by more than 0.3 s, someone else touched the Mac. `kh` releases everything and refuses with `owner_input`. This holds whether or not synthetic events reset the counter (Issue 07 probes which). Between calls, Issue 02's owner watch applies.

`kh keys`:
- `kh keys post <combo> (--expect-window <cg> | --global) [--pid <pid>] [--mod-events flags|flags-changed]` posts at `.cghidEventTap` from a `.hidSystemState` source. Output: `{"ok":true,"combo","keyCode","flags":[…],"via":"hid"|"pid","postedAt":<epoch ms>,"focused":{"pid","bundle","role","window":<cg>|null}}`.
  - `--global` requires all three of ctrl, alt and cmd (shift optional), else `not_global`. It is allowed whatever is in front.
  - `--expect-window <cg>`: the focused AX element's window must be that CG id, else `focus_mismatch`. In every non-global case, a focused element whose pid belongs to a protected bundle refuses with `protected_focus`. If the focused element cannot be read, the key is refused with `focus_unreadable`.
  - `--pid <pid>`: for app shortcuts such as ⌘N and ⌘H (R2 F10). The event goes through `CGEventPostToPid`. It is refused for a protected pid (`protected_pid`) and for any combo that carries ⌃⌥⌘, because Carbon hotkeys never see pid-posted events.
  - `return` and `esc` are refused by `post` with `hid_return_esc` (spec, "Decisions the implementer takes").
  - The re-check runs in the same process right before `CGEventPost`, so no other process gets a turn in between (D1 §2b).
  - `--mod-events flags` (the default) sets the flags on keyDown and keyUp only. `flags-changed` also posts flagsChanged key-down for each modifier before the key and key-up after it. R2 F1 expects flags-only to reach Carbon. Issue 07's probe records whether it does. `kh.ts` passes the mode from one constant, `KEY_MODIFIER_EVENTS`, so a later Issue can change the default in one line.
- `kh keys text --koko-pid <pid> --prompt-title <title> <text>` types into a koko prompt. Each character goes as a pid-posted key event (`CGEventPostToPid(kokoPid, …)`) carrying `keyboardSetUnicodeString`, so it reaches only koko's process even if focus moves (R3 S1-1). Before each character it re-checks the prompt: the system-wide focused element is an `AXTextField` of `kokoPid`, in a window whose title is exactly `<title>`. The first mismatch stops with `not_prompt`, and nothing more is posted. Output: `{"ok":true,"typed":n,"focused":{…}}`.
- `kh keys set-value --koko-pid <pid> --prompt-title <title> <text>`: the same prompt check, then `AXUIElementSetAttributeValue(kAXValueAttribute)` on that field, read back. Output: `{"ok":true,"value","selected":{"location","length"}}`. Whether the SwiftUI binding sees an AX value is unverified (R2 F5); Issue 07 probes it.
- `kh keys prompt-key return|esc --koko-pid <pid> --prompt-title <title>`: the same prompt check, then a pid-posted key to koko only. Default taken: the spec forbids Return and Esc through the HID tap. A pid-posted Return or Esc to koko's own prompt, after the prompt check, is allowed. A scenario that only needs a button uses `kh windows press` instead.
- Combo grammar (`KeyCodes.swift`, pure): lower-case tokens joined by `+`. Modifiers: `ctrl`, `alt` (alias `opt`), `cmd`, `shift`, each at most once. Then exactly one key:
  - digits by ANSI position (1=18, 2=19, 3=20, 4=21, 5=23, 6=22, 7=26, 8=28, 9=25, 0=29, as `scripts/smoke/kk.py:35`);
  - letters by `kVK_ANSI_*`;
  - `f1`–`f9` = 122, 120, 99, 118, 96, 97, 98, 100, 101, so the MacBook's fn layer does not matter (D1 §2b);
  - `left` 123, `right` 124, `down` 125, `up` 126;
  - `grave` 50 (for ⌘` in day-02), `tab` 48, `space` 49, `esc` 53, `return` 36.
  - Anything else is usage (exit 64).

`kh mouse`:
- `kh mouse drag --window <cg> --from x,y --to x,y [--kind move|edge] [--shift none|hold|phases:<list>] [--watch-pid <pid>] [--allow-protected]`. Pacing flags, with these defaults: `--down-ms 150 --first-step 6 --max-step 8 --step-ms 16 --dwell-ms 250 --shift-up-ms 200 --follow-after 3`.
  - The sequence (D3 item 2): mouseMoved at `from`, wait `down-ms`, leftMouseDown. A first dragged step of `first-step` pt (past koko's 4 pt threshold), then steps of at most `max-step` pt every `step-ms`, ending exactly on `to`. Dwell `dwell-ms` over the target (koko's highlight needs a hover), leftMouseUp.
  - Verify-follow, for `--kind move`: after `follow-after` dragged steps, the window's CG origin must have moved by the cursor's delta ±2. If not, the cursor moves back to `from` and the button is released (koko ignores it, since the window never moved 4 pt), with `window_not_following`. A new window of the target's pid appearing during the drag (a Chrome tab tear-off) aborts the same way, with `tear_off`.
  - For `--kind edge` (D3 item 3): the CG width or height must change by more than 2 pt within `follow-after` steps, else `no_resize`. The output carries the CG frame read just before mouse-up (`droppedFrame`).
  - ⇧ (R2 F4): `hold` posts a shift flagsChanged key-down (kVK_Shift 56) before mouse-down, and the key-up `shift-up-ms` after mouse-up. `phases:down@0,up@0.4,down@0.75` toggles shift at those fractions of the dragged steps (D3 item 2). Each phase lasts at least 150 ms, because koko polls the modifier state at 30 Hz. A phase list that breaks this is usage.
  - A start point on a window of a protected bundle refuses with `protected_window`, unless `--allow-protected` is given (moving Herdr is allowed; owner decision 1).
  - `--watch-pid <koko pid>` adds, at each step, the windows of that pid (id, layer, bounds) to the timeline. That is the zone overlay at layer 1000 and the focus border at layer 3 (R2 F6, F8).
  - Output: `{"ok":true,"followed":true,"timeline":[{"t","x","y","frame":{…},"shift":bool,"koko":[…]}],"droppedFrame":{…},"shiftPhases":[…]}`.
- `kh mouse click --desktop x,y`: a port of `pointer.swift`. It refuses with `click_wallpaper_on` unless `com.apple.WindowManager EnableStandardClickToShowDesktop` reads 0 (`pointer.swift:8-19`). It refuses with `hits_window` when the topmost layer-0 CG window at the point exists. Then: move, wait 150 ms, down, wait 80 ms, up.
- `kh mouse move x,y`: a move only, so the HUD shows on the display under test (D3 item 8).
- Default taken: no click on a window, such as D3 item 5's accordion click-strip. The scenario Issue that needs it adds it, with a grab-point kind `click-strip`.

`kh windows` (a port of `probe.swift` and `ax.swift`, by CG id, never by an app's "window 1"):
- `list [--pid P] [--titles]` gives `{"windows":[{"id","pid","bundle","layer","onscreen","alpha","frame":{x,y,w,h},"title"?}]}`. It uses `CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements])`. Titles come from AX and are printed only with `--titles`.
- `frame <cg>` gives `{"id","frame","minimized","axFound"}`.
- `set-frame <cg> x y [w h]` sets AX position, then size, and reads them back: `{"ok","frame"}`.
- `focus <cg> [--cap-ms 2000]` does raise, then main, then frontmost (`ax.swift:46-49`). It waits until `focused` agrees, giving `{"ok","focused"}`. It refuses a protected bundle with `protected_window` (R3 S2-9: never focus Herdr or T3 Code).
- `close <cg>` presses the AX close button. `minimize <cg>` and `unminimize <cg>` set `AXMinimized`. `title <cg>` gives `{"title"}`. Each gives `{"ok"}` or exit 1 `not found`. Keep `ax.swift:27-31`'s fallback to the full list for a minimized window.
- `focused` gives `{"app","bundle","pid","window":<cg>|null,"element":{"pid","bundle","role","subrole","windowTitle"}|null}`. It reads the front app and the system-wide focused element (R2 F5).
- `controls --pid P` gives each window's title, frame, text fields (`value`, `selected`, `focused`) and buttons (a port of `ax <bundle>`).
- `press --pid P --window-title T --button B` presses that button by AX (`ax.swift` `press`). It refuses a protected pid. This is how koko's prompt and alert buttons are pressed when agent-desktop is not used.
- `texts --pid P [--watch-ms N --every-ms 50]` gives each window of the pid with its `id`, `layer`, `frame`, `title` and every `AXStaticText` value. With `--watch-ms`, it polls in-process and prints each distinct text with the time it was first seen. The HUD lives 2.2 s plus a 0.35 s fade (D3 flake list), too short for a spawn per read. This is the HUD oracle (spec, Oracles; R2 F6). Telling the HUD from the overlay, both at layer 1000, is the oracle's job, from `layer` and `frame`.
- `grab <cg> --kind titlebar|edge:left|edge:right|edge:top|edge:bottom [--electron]` gives `{"point":{x,y}|null,"role","subrole","tried":[{"x","y","role","subrole","topWindow","verdict"}],"manualAccessibilitySet":bool}`. It merges D1 §2b and D3 item 1:
  - Title-bar candidates: x at 50 %, 35 %, 65 %, 20 % and 80 % of the width. y is the AX close button's midY when the window has one, then +6, +12 and +20 below the top.
  - Edge candidates: 2 pt inside, at the middle of the edge's visible span.
  - For each candidate, the topmost layer-0 CG window at the point must be the target (a JankyBorders border or another app's window refuses it).
  - The `AXUIElementCopyElementAtPosition` element must be the window itself, its title, or a toolbar or group. Refused roles: AXButton, AXRadioButton, AXTab and AXTabGroup, AXPopUpButton, AXMenuButton, AXTextField, AXTextArea, AXCheckBox, AXLink, AXComboBox, AXSlider. Also refused: an element that offers AXPress, and an element with such an ancestor below the window.
  - The first safe point wins. None gives `point: null` and exit 0: the scenario takes the hotkey or CLI path and records CHECK. It never guesses.
  - `--electron` sets `AXManualAccessibility = true` on the app first, and the output says so, because that is a write to an owner app that the report must list (R3 S2-8).
- The pure part of `grab` (candidate order, the role and ancestor filter, the topmost check on given inputs) lives in `Grab.swift` functions that take plain values, so `selftest` covers it.

`kh displays` (a port of `probe.swift` screens): `{"displays":[{"cgId","uuid","main","name","frame":{x,y,w,h},"visible":{x,y,w,h}}]}`.
- CG coordinates, converted from `NSScreen` with the main screen's height.
- `_ = NSApplication.shared` comes first, as `probe.swift:5-7` explains (without it a non-main display's menu bar stays in its visible frame).
- `uuid` comes from `CGDisplayCreateUUIDFromDisplayID`, so the oracle can join it to koko's `<uuid>#<index>` display keys.
- This is macOS's own visible frame, without koko's `barTopInset`. The independent geometry oracle (Issue 03) starts from it.

`kh session`: `{"locked","onConsole","displayAsleep":{"<cgId>":bool},"hidIdleS","tcc":{"accessibility","postEvent","screenCapture"},"wm":{"EnableTilingByEdgeDrag","EnableTopTilingByEdgeDrag","EnableTilingOptionAccelerator","GloballyEnabled","EnableStandardClickToShowDesktop"}}`.
- `tcc` comes from `AXIsProcessTrusted()`, `CGPreflightPostEventAccess()` and `CGPreflightScreenCaptureAccess()`.
- `wm` holds each key's raw number, or `null` when the key is missing, read with `CFPreferencesCopyAppValue(…, "com.apple.WindowManager")`. What a missing key means (tiling on) is Issue 02's preflight rule, not `kh`'s. The Stage Manager key name `GloballyEnabled` is from memory; Issue 07 confirms it.
- It only reads.

`kh release-all` posts flagsChanged key-up for control (59), option (58), command (55) and shift (56), and a left mouse-up at the current cursor position. Output: `{"ok":true,"released":[…]}`. It never refuses, not even when the screen is locked, because it only releases.

`kh selftest` runs the pure tables and prints `{"ok","cases","failed":[{"name","expected","actual"}]}`. It exits 0 when all pass, else 1.

Build (`e2e/src/build-native.ts`, `bun run e2e:build`):
- `swiftc -O -o e2e/.build/kh e2e/native/kh/*.swift` through `proc.ts`.
- Stamp: `e2e/.build/kh.sha` is the sha256 of the sources sorted by file name, each prefixed by its name. No change means no `swiftc` run, and the script says "kh up to date".
- Export `nativeStamp("kh")` (for the report header, D1 §6) and `ensureNative()`. `run.ts` calls `ensureNative()` in the live path, after the `E2E_LIVE` gate and before anything else, and that one line is the only `run.ts` change (`--list` never builds). Default taken: the build script is `build-native.ts`, not D1's `build-kh.ts`, because Issue 05 adds `KokoE2EWindow` to it.
- The repo's `.gitignore` rule `.build/` already covers `e2e/.build/`.
- `kh` is outside `Package.swift` and `scripts/lint.sh` (D1 §1), so nothing here changes either. Follow `docs/swift.md` where it applies to a command-line tool.

`src/drivers/kh.ts`:
- Types live in `kh-types.ts`: `KhDisplay`, `KhWindow`, `KhFrame`, `KhFocused`, `KhGrab`, `KhDrag`, `KhSession`, `KhPost`.
- Outcomes: exit 0 parses the JSON. Exit 3 throws `KhRefused { code, detail }`. Exit 1 throws `KhFailed`. Exit 64 or JSON that does not parse throws `KhHarnessBug`.
- Methods: `displays()`, `windows(o)`, `frame(id)`, `setFrame(id, rect)`, `focus(id, capMs)`, `close(id)`, `minimize(id)`, `unminimize(id)`, `title(id)`, `focused()`, `controls(pid)`, `pressButton(pid, windowTitle, button)`, `texts(pid, watchMs?)`, `grab(id, kind, electron)`, `press(combo, target)`, `type(text, prompt)`, `setValue(text, prompt)`, `promptKey(key, prompt)`, `drag(plan)`, `clickDesktop(point)`, `movePointer(point)`, `session()`, `releaseAll()`, `selftest()`.
- `press` targets are `{ window: { id } }`, `{ global: true, expectLine?: RegExp }` or `{ pid }`.
- Timeouts: keys 2 s, windows, displays and session 3 s (focus: its cap plus 1 s), drags `steps × step-ms` plus the holds plus 2 s, texts with watch: `watchMs` plus 1 s. Timeouts and release (R3 S1-1): on a timeout, Issue 01's `proc.ts` sends SIGTERM, then SIGKILL after 1 s, and `kh` releases on SIGTERM. After any input call (`press`, `type`, `setValue`, `promptKey`, `drag`, `clickDesktop`) that did not exit 0, `kh.ts` runs `releaseAll()` before it throws.
- Owner-watch hooks for Issue 02's `safety/owner.ts`: every input call sets `inFlight` while it runs and stamps `lastOwnInputEnd` (epoch ms) when it returns.
- The "hotkeys armed" gate (R3 S1-1; spec, Safety, third layer). `kh.ts` takes a `HotkeyArming` at construction:
  `{ kokoPid(): Promise<number>; sink(): Promise<{ id: number; close(): Promise<void> }>; reassert(sinkDisplay): Promise<{ combo: string; line: RegExp }>; waitLine(line: RegExp, afterMs: number, capMs: number): Promise<boolean> }`.
  - `kh.ts` keeps `armedFor: number | null`, the koko pid the canary last passed for. Every `press` first compares it with `kokoPid()`. A koko relaunch gives a new pid, so the hotkeys are disarmed with no call from anyone.
  - To arm: get the sink window and `focus` it. Read which display it is on. Post `reassert(display).combo` with `--global`: ⌃⌥⌘ plus the digit of the numbered workspace that display already shows, a re-assert that moves no window (R3 S1-1). Then `waitLine` for `hotkey switchToNumber <n>` (format: `docs/spec/persistence-and-recovery.md`, events log; `EventLogLine.swift:28-29`), cap 2 s. Close the sink.
  - No line: `armedFor` stays null and `press` throws `KhRefused("hotkeys_not_armed")`, which aborts the run (D1 §4: a key may have reached an app). A sink on a display whose workspace has no number also refuses arming.
  - After arming, a `{ global: true, expectLine }` press waits for that line (cap 2 s). Without it, the run aborts the same way.
  - `type`, `setValue` and `promptKey` need no arming, since they are pid-targeted at koko.
  - Wiring: the koko pid and `waitLine` come from Issue 03 (the koko driver's `ping` and the events oracle). The sink comes from Issue 05. Issue 05 builds the real `HotkeyArming`. Here, tests pass fakes, and a missing arming makes every `press` refuse with `hotkeys_not_armed`.

Where each smoke helper's capability goes (the port list; Issue 20 deletes the originals):
- `probe.swift` screens become `kh displays`, and its windows become `kh windows list`.
- `ax.swift`:
  - `focused` becomes `kh windows focused`.
  - `window <id> move` becomes `kh windows set-frame <id> x y`.
  - `close`, `focus`, `minimize`, `unminimize`, `minimized` and `title` become `kh windows close`, `focus`, `minimize`, `unminimize`, `frame` (its `minimized` field) and `title`.
  - `ax <bundle>` becomes `kh windows controls --pid`, and `press` becomes `kh windows press`.
- `drag.swift` becomes `kh mouse drag`, with a real ⇧ key instead of `.maskShift`.
- `pointer.swift` becomes `kh mouse click --desktop`, and `pointer check` becomes `kh session` `wm.EnableStandardClickToShowDesktop`.
- Each of the four files gets one first line, `// Ported to e2e/native/kh (real-e2e Issue 04); deleted with the smoke in real-e2e Issue 20.`, and nothing else changes. `scripts/smoke.sh` still builds and uses them.

Test first (each fails before the change):
- `kh selftest` tables (Swift, pure):
  - `"combos parse to the ANSI key code and flags: digits by position, F1–F9 by key code, arrows and grave"`: `ctrl+alt+cmd+2` → 19 with ctrl, alt and cmd; `ctrl+alt+cmd+shift+3` → 20 with shift; `ctrl+alt+cmd+f2` → 120; `ctrl+alt+cmd+right` → 124; `ctrl+alt+cmd+0` → 29; `cmd+grave` → 50.
  - `"a combo with an unknown key, a repeated modifier or no key is a usage error"`: `ctrl+alt+cmd+f10`, `ctrl+ctrl+1`, `cmd+`, `hyper+1`.
  - `"--global accepts a combo only when it carries ctrl, alt and cmd"`: `ctrl+alt+cmd+shift+4` yes, `alt+cmd+2` no.
  - `"keys post refuses return and esc, and prompt-key accepts only them"`.
  - `"a focused element of a protected bundle refuses a non-global key, an unreadable focused element refuses it too, and a global key passes either way"`.
  - `"the prompt check passes only for an AXTextField of koko's pid in a window with the given title"`.
  - `"a pid-posted combo is refused for a protected pid and for any combo with ctrl, alt and cmd"`.
  - `"grab candidates come in order, and a control, a tab, an element with AXPress or another window on top is refused; no safe candidate gives no point"`.
  - `"a drag plan steps 6 pt first, then at most 8 pt, and ends exactly on the target"`.
  - `"the window follows when its origin moved by the cursor's delta ±2 after 3 steps, and an edge drag needs a size change over 2 pt"`.
  - `"owner input is seen when HID idle is shorter than the time since kh's own last post by more than 0.3 s, and never when it is longer"`.
  - `"a shift phase list parses, and a phase shorter than 150 ms is a usage error"`.
- `e2e/src/drivers/kh.test.ts` (fake `Proc`, no binary):
  - `"each kh method builds the argv of its subcommand and parses its JSON"`: one case per method, with canned stdout.
  - `"exit 3 throws KhRefused with the code, exit 1 KhFailed, exit 64 and bad JSON a harness bug"`.
  - `"an input call that timed out or did not exit 0 is followed by release-all before the error is thrown"`.
  - `"no key is posted until the canary passed for the koko pid that runs now, and a new koko pid disarms the hotkeys"`.
  - `"arming focuses the sink, posts the re-assert digit of the workspace the sink's display shows, waits for its hotkey line and closes the sink; no line throws hotkeys_not_armed"`.
  - `"a global press that expects a hotkey line and sees none within 2 s aborts the run"`.
  - `"every input call sets inFlight while it runs and stamps lastOwnInputEnd when it returns"`.
  - `"text, set-value and prompt keys go only to koko's pid with a prompt title, and press never carries return or esc"`.
  - `"kh selftest passes through the compiled binary"`: it runs `e2e/.build/kh selftest` through `proc.ts` when the binary exists, and is skipped with a printed reason when it does not.
- `e2e/src/core/guard.test.ts`:
  - `"swiftc for e2e/native and every kh subcommand are classified, and an unknown kh subcommand is refused"`.
- `e2e/src/build-native.test.ts` (a temp dir and a fake `Proc`):
  - `"the kh stamp is the sha256 of the sources sorted by name, and a changed source makes the build stale"`.
  - `"an up-to-date build runs no swiftc"`.

If the build gets too big, split it at this line:
- (a) keys and session: `main.swift`, `Json.swift`, `KeyCodes.swift`, `Keys.swift`, `Guard.swift`, `Session.swift`, `Release.swift`, `SelfTest.swift` (keys and guard tables), `build-native.ts`, and in `kh.ts` the `press`, `type`, `setValue`, `promptKey`, `session`, `releaseAll` and `selftest` methods with the armed gate.
- (b) mouse and windows: `DragPlan.swift`, `Mouse.swift`, `Windows.swift`, `Grab.swift`, `Displays.swift`, their selftest tables, the rest of `kh.ts`, and the smoke marker lines.
- (a) first. Try one Issue first.

- [x] Test first: every case named under Test first fails before the change and passes after.
- [x] `bun run e2e:build` builds `e2e/.build/kh` and writes `e2e/.build/kh.sha`. A second run with no source change runs no `swiftc`.
- [x] `e2e/.build/kh selftest` exits 0 and prints `"ok":true`. `e2e/.build/kh nosuch` exits 64 with a usage JSON.
- [x] Guard: no test in `bun test` runs a `kh` subcommand other than `selftest` (a static check in `kh.test.ts` over the argv every fake `Proc` received).
- [x] Guard: `--allow-protected` is accepted by `mouse drag` only; `keys post --allow-protected` is a usage error (a selftest case).
- [x] Each of the four `scripts/smoke/*.swift` starts with the marker line, and the rest of each file is unchanged (`git diff` shows one added line per file). `swiftc -typecheck scripts/smoke/<tool>.swift` still passes for each of the four.
- [x] Every capability in the port list above has its `kh` subcommand, and `kh` with no arguments prints a usage text (exit 64) that lists every subcommand.
- [x] `cd e2e && bun test && bun run typecheck` passes, and so do the typecheck check and the full suite of `.agent-relay-lite/config.json`.

## Comments

- 2026-11-24, from Issue 02 review (finding 8, a nit): `e2e/src/safety/owner.ts:52` gives the owner-input reason as "you used the Mac at HH:MM:SS", without the spec's "during <scenario> step <n>", because the runner does not expose the running step. Add the scenario and step when this Issue wires the input driver.
- 2026-11-24, branch `issue/04-kh-the-swift-hands`: delivered `kh`, the Swift hands (subcommands, build with sha cache, selftest, guards, smoke markers). Review round 1 CHANGES_REQUESTED, fixed; round 2 APPROVED with no findings. Full suite passed: swift test 1129 tests in 80 suites, bun test 211 pass 0 fail, typecheck clean.
