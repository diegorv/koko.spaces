# agent-desktop as the koko.spaces E2E driver

Checked on this Mac, 2026-11-23, read-only commands only (no input was sent).
Sources: `agent-desktop --help`, `skills get desktop|platform|desktop commands-interaction|workflows|commands-system`,
per-command `--help`, live `list-*`/`snapshot` runs. Repo: https://github.com/vercel-labs/agent-desktop (not fetched; the docs ship inside the binary).

## 1. Version, model, JSON shapes
- `agent-desktop 1.3.1` (Homebrew, /opt/homebrew/bin). Envelope version "2.6". `status`: accessibility=granted, screen_recording=granted, automation=unknown, state root `~/.agent-desktop`.
- One JSON envelope per command on stdout: `{"version","ok","command","data"|"error"}`. Errors carry `error.code` (STALE_REF, AMBIGUOUS_TARGET, POLICY_DENIED, TIMEOUT, ACTION_NOT_SUPPORTED, APP_UNRESPONSIVE, WINDOW_NOT_FOUND...) and `error.disposition {delivery, retry}`. Only `retry: safe` (`not_delivered`) may be repeated.
- Exit codes: 0 ok, 1 structured error, 2 argument error. No `--json` flag needed; JSON is always the output.
- Loop: `snapshot` (AX tree, `-i` interactive only, `--skeleton`, `--root @ref`, `--surface menu|menubar|menu-bar-extras|dock|sheet|...`) -> refs `@<snapshot_id>:eN` -> act on a ref -> re-snapshot. Refs die on any UI change (STALE_REF). `find`/`get`/`is` read one element. `wait` (ms, element, text, window-opened events), `batch` (JSON array, one process, not atomic), `session start` + `trace` for JSONL traces.
- Window ids are the CoreGraphics window numbers prefixed `w-` (iTerm2 `w-408394` equals the number in koko's own Debug > Tracked windows menu, "-zsh · 408394"). That lines up with koko's identity model (ADR 0004).

list-displays (real, from this Mac):
```json
{"ok":true,"command":"list-displays","data":[
 {"id":"1","is_primary":true, "scale":2.0,"bounds":{"x":0.0,   "y":0.0,    "width":1470.0,"height":956.0}},
 {"id":"2","is_primary":false,"scale":1.0,"bounds":{"x":-242.0,"y":-1080.0,"width":1920.0,"height":1080.0}}]}
```
list-windows (real, one entry of 101 total, all apps incl. hidden/offscreen ones):
```json
{"id":"w-408394","app_name":"iTerm2","title":"-zsh","pid":52852,
 "bounds":{"x":-242.0,"y":-996.0,"width":1002.0,"height":996.0},
 "is_focused":false,"visible":true,"accessible":true,
 "process_instance":"macos-proc-v1:1795461615:289090"}
```
list-apps entry: `{"name":"koko.spaces","bundle_id":"dev.diegorv.koko-spaces","pid":41673,"presentation":"background","process_instance":"..."}`.

## 2. Physical input, policy, drag, keys
- Default mode is strict headless (semantic AX actions only; no focus, no cursor, no synthetic keys). `--headed` is a global flag that permits physical input.
- Need `--headed`: `drag`, `hover`, `mouse-move`, `mouse-click`, `mouse-wheel`, `double-click`, `triple-click`. `click`/`type`/`scroll`/`right-click` are physical-first under `--headed`, semantic (AXPress) otherwise. `press` is always physical keyboard input.
- `POLICY_DENIED` = a physical/headed path was blocked (add `--headed`), or a dangerous key combo (cmd+q, cmd+shift+q, cmd+alt+esc, ctrl+cmd+q, cmd+shift+delete; `--force` overrides), or a headless notification/menu surface that is closed.
- "Stateless mode" = each CLI call is a fresh process that cannot own held input. So `key-down`, `key-up`, `mouse-down`, `mouse-up` are reserved and never deliver (ACTION_NOT_SUPPORTED / POLICY_DENIED). Consequence: no press-hold-then-do-something-else sequences, no held modifier across calls, no hold-and-inspect during a drag.
- `drag`: `--from @ref | --from-xy x,y`, `--to @ref | --to-xy x,y` (refs and points mixable), `--duration ms`, `--drop-delay ms` (default 500, hover before release), `--timeout-ms` (default 5000, covers whole gesture), `--wait-for`. Ref endpoints focus their window first and need visible/stable/hit-test to pass; raw xy never focuses. Docs: "Native cross-app drag and drop may not start from synthetic events"; same-view and web drags work.
  - There is NO modifier option on `drag` (checked `drag --help`). `mouse-click` has `--modifiers`, `drag` does not. So a Shift-drag (koko's modifier drag) is not expressible. Unknown whether a drag's synthetic events start a window-server title-bar move (koko listens via CGEventTap, so probably yes, but unverified; I did not send any).
  - Coordinates for xy are screen points (the top-left-origin space of list-displays). Negative values need `--from-xy=-100,50`.
- `press <combo>`: modifiers `cmd|meta`, `ctrl`, `alt`, `shift`; keys return, escape, tab, space, delete, arrows, `f1`..`f12`, letters, punctuation. Digits are presumably supported but the docs only show letters/punctuation/f-keys explicitly. So `ctrl+alt+cmd+1` and `ctrl+alt+cmd+f1` should parse, but UNVERIFIED (cannot test without sending input). `--app` delivers to a process without focusing it; with `--headed` it focuses the window first. Risk: "keys go to its process" (posted to a pid) may NOT trigger a global Carbon/CGEventTap hotkey, which listens at session level; need a real trial. Whatever happens, `press` cannot be proven safe on this Mac right now.

## 3. Can it see koko?
koko.spaces is running (pid 41673, bundle dev.diegorv.koko-spaces, `presentation: background`, i.e. LSUIElement).
- `list-apps`: yes. `list-windows --app koko.spaces`: `[]` (0.17 s). `list-surfaces --app koko.spaces`: `[]`. `snapshot --app koko.spaces`: just `{"role":"application","name":"koko.spaces"}`, ref_count 0. Expected: no build panel or HUD was on screen. I could NOT confirm the build-mode panel or HUDs are visible; the docs say a background app is observable through `snapshot --app`, and windows appear in `list-windows` when shown. HUD windows that are non-activating NSPanels with ignoresMouseEvents may or may not be `accessible`. Needs a test with the panel open (the owner must open it; I did not).
- Menu-bar extra: YES, read-only. `snapshot --app koko.spaces --surface menu-bar-extras -i` returned the full status menu tree without clicking (41 refs): "Workspace N · K windows" items, New Workspace, Rename…, Delete Workspace (submenu), Arrange This Workspace, Show All Windows, Settings…, Debug (submenu with Tracked windows, `bundle · title · cgid · Workspace N`), Quit koko.spaces. Each item has `ref_id`, role, name, `available_actions:["Click"]`. Note the status item title reads "koko.spaces, 1" (workspace badge). It is a very good state oracle: window counts per workspace, active workspace, tracked windows with CG ids. Clicking an item (`click @ref`, headless AXPress) would be semantic and focus-free; I did not run it.
- `open-system-surface --surface menu-bar-extras` help: "Open a shell surface ... and return the window it presents". It is an opener, so treat as mutating; I did not run it. The snapshot variant above already works.
- `screenshot --app koko.spaces` returned PNG base64 of the app (0 windows, so probably blank/zero-size); `screenshot [PATH] --screen N --window-id w-...` captures a display or window (Screen Recording granted).

## 4. Displays vs CoreGraphics
Identical. agent-desktop reports points, top-left origin of the primary display, global space with the external at negative y: primary (0,0,1470x956, scale 2.0), external (-242,-1080,1920x1080, scale 1.0). `CGDisplayBounds` (checked via swift) gives the same rects, and `CGDisplayPixelsWide` 1470 (mode, not native pixels). Window `bounds` are in the same space (iTerm2 at -242,-996 sits on the external display). No conversion needed relative to koko's CG-coordinate smoke scripts. Caveats: `list-windows` returns ALL windows including offscreen/parked ones (101 entries; e.g. Code has `visible:false` slivers at y=-1080 height 30) and `visible` is the only filter; koko parks windows off-screen (ADR 0003), so "parked" must be asserted from bounds, not visibility.

## 5. Limits and risks for a harness
- Speed: `list-windows` all apps ~0.5 s, with `--app` ~0.17 s; `list-displays` and `status` are fast. Snapshots scale with tree size. Physical drag adds duration + 500 ms default drop-delay + 5 s budget. Each command is a new process (use `batch` to save starts). Fine for an E2E suite, not for sub-100 ms timing assertions.
- Permissions: Accessibility for the launching terminal (granted now), Screen Recording for screenshots (granted), Automation only where reported. TCC is per launching app (iTerm2/VS Code/T3 Code each need their own grant; `permissions --guide`).
- Scriptable: yes. JSON on stdout, exit codes 0/1/2, `batch '[...]'`, `--stop-on-error`, `--trace file.jsonl`, `wait` for window/element events (use it rather than sleeps). Python/Swift test code can shell out and parse.
- Flakiness notes in the docs: `ok` is not proof of delivery on physical actions ("confirm the drop by reading the destination state, not the command's ok"); refs go stale; `delivery_uncertain` results must not be blindly retried; headed ref actions focus the window (steals focus: this Mac is shared, herdr must not be raised); a drag may not start from synthetic events across apps; drop targets need dwell.
- Safety for a shared desk: any `--headed` drag/press moves the real cursor and posts real keys to the frontmost app. Run the physical suite only on a dedicated/idle desk, or in the `sandbox` macOS VM (agent-desktop has `sandbox create/start/exec`, Apple-silicon VM; koko's multi-display and hotkeys in a VM are untested).
- The Debug menu leaks window titles of the user's apps (e.g. Herdr); a harness reading it should log only what it needs.

## 6. Recommendation (agent-desktop vs scripts/smoke Swift helpers)
Existing helpers: `drag.swift` (CGEvent left-drag in 40 steps, optional `shift` flag, 150/200/300 ms pauses), `pointer.swift` (move+click on a display wallpaper, checks the WindowManager click-to-reveal pref), `ax.swift` (window frames, `window <cgid> move|close|focus|minimize|title`, `focused` query via private `_AXUIElementGetWindow`), `probe.swift` (displays + windows JSON incl. visible frames in CG coords), plus python wrappers.

Give agent-desktop (observation + semantic UI):
- Reading state: `list-windows` (frames, ids = CG numbers, focus, visible), `list-displays`, `list-apps`, `screenshot --window-id/--screen` for artifacts. Replaces much of probe/ax read paths (but verify it exposes the same window set koko tracks; it lists everything, filter by app/id).
- The status menu: `snapshot --surface menu-bar-extras` as the oracle for workspace counts/active workspace/tracked windows, and `click @ref` (headless AXPress) to drive menu commands (New Workspace, Arrange, Show All, Settings). Low risk, no focus steal.
- Build-mode panel / Settings window: `snapshot`, `find`, `click`, `get`, `is` on its AX tree, `wait --element/--event window-opened` instead of sleeps, IF the panel is in the AX tree (needs a live check).
- `status`/`permissions` as a preflight, `session` + `--trace` for run logs.

Keep as small Swift helpers (physical, timing-sensitive, modifier-bearing):
- Title-bar drags and zone-edge drags, especially anything with Shift held: agent-desktop `drag` has no modifier option and stateless mode rules out key-down/mouse-down. `drag.swift` already does this with flags and controllable step pacing (koko's event tap needs a realistic mouseDragged stream).
- Global hotkeys (ctrl+alt+cmd+N): `press` is process-targeted and unverified against Carbon/event-tap hotkeys; a CGEvent post at `.cghidEventTap` (as drag.swift does) is the known-good path. Try `agent-desktop --headed press ctrl+alt+cmd+1` once on a quiet desk; if koko reacts, it can take over, otherwise a 20-line `key.swift`.
- Window setup/teardown that must not raise apps or Spaces (`ax.swift window <id> move/focus`), pointer parking/display focus (`pointer.swift`), and anything needing exact CG frames from the private AX id API.
- Precise, repeatable timing (drop delays, drag pacing) belongs in code you control.

Suggested split: Swift helpers = input injection ("hands"); agent-desktop = eyes + menus + panels ("read and press buttons"); python/test runner orchestrates. A thin adapter around each lets the harness swap one for the other later.

## Not verified
- No input command was run: `press` with ctrl+alt+cmd+digit, headed drag title-bar behavior, shift-drag, and whether the build panel/HUDs show in list-windows/snapshot are all untested (nothing was open).
- Whether `snapshot --surface menu-bar-extras` ever opens/flickers the status menu on screen: I saw no sign, but not observed visually.
- Upstream GitHub README was not fetched; facts come from the bundled docs of 1.3.1.
