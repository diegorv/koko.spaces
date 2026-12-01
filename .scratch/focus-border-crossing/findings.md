# Focus border crossing other windows: findings

Temporary working notes. Delete or fold into an Issue once the fix lands.

## The report

The owner sometimes sees the focus border "cross" other apps' windows: it looks drawn on top of windows that should cover it. No reproduction steps were known.

## How this was investigated

- Code reading only, against `main` at `a1682097`. Nothing in the repo was built, run or edited. Nobody touched the owner's real windows or apps.
- Six agents:
  - Three Sonnet agents: the focus pipeline, recorded-frame staleness, and hide/minimize/Spaces/displays.
  - One Opus agent on the panel design, with web research.
  - Two Opus agents on the local JankyBorders copy, `../references/felixkratz-jankyborders`: one on drawing and ordering, one on events and focus.
- The main session re-checked the key code claims itself (marked **verified** below).
- Two read-only probes ran on the owner's Mac. Their scripts are in `probes/`:
  - `window-layers.swift` lists on-screen windows with their CG layer.
  - `order-relative.swift` opens an invisible 8×8 click-through panel for about 0.6 s and orders it relative to another process's window. It never activates and touches no other window.
- koko's event log (`~/Library/Application Support/dev.diegorv.koko-spaces/events-*.jsonl`) was checked and does not help: it records workspace changes, not the focused window.

Status labels used below:
- **verified**: re-read in the code by the main session, or measured on the Mac.
- **code reading**: one agent's reading of the code, not re-checked.
- **unverified**: depends on macOS or app behaviour nobody observed.

## Root cause: the border panel is above every normal window

**Verified (code and probe).**

- `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift`:
  - `:38` sets `panel.level = .floating`, which is CG layer 3.
  - `:86` calls `panel.orderFrontRegardless()` on every draw.
  - `:42` sets `collectionBehavior = [.canJoinAllSpaces, .transient]`.
- `window-layers.swift` on the owner's Mac (two displays) showed the koko panel at layer 3 around a Chrome window. Every app window was at layer 0.
- WindowServer draws a higher layer over a lower one whatever their order. So whenever any window sits in front of the outlined window and overlaps its edge, the border is painted across it.
- This is the one mechanism behind every scenario below. Each stale-state gap only becomes visible because of it.

Why koko chose layer 3: `windowUnderCursor` and `windowsNearCursor` (`Sources/KokoCore/Drag/WindowUnderCursor.swift:13-24`) take the first layer-0 window with no pid filter (**verified**). A layer-0 border would be grabbed as the window under the cursor. That was the owner's old problem with JankyBorders, recorded in `docs/spec/focus-border.md` under "The border never gets in the way".

Two further facts about the panel (**code reading**):
- The `guard drawing != drawn` dedup (`FocusBorder.swift:71`) means even `orderFrontRegardless` runs only when the frame or style changes.
- The panel frame is centred on the window edge, so `width / 2` lies outside the window and can overlap a neighbour when the zone gap is small. This is geometry, not z-order.

## Windows a layer-3 border crosses even when koko's state is right

**Code reading and Chromium/Electron source.** The levels of the specific apps on the owner's Mac are **unverified**.

- **The focused app's own child windows at layer 0 that reach the edge.**
  - In Chrome/Chromium, only `TYPE_MENU` gets level 101 and `TYPE_DRAG` 500. Everything else is level 0:
    - bubbles: permission, download, extension, profile, bookmark;
    - the omnibox popup (`TYPE_POPUP`).
  - They are AppKit child windows ordered above the browser window.
  - Sources: `ui/views/widget/native_widget_mac.mm` (`CGWindowLevelForZOrderLevel`), `ui/views/widget/widget.cc`, `ui/views/bubble/bubble_dialog_delegate_view.cc`, `chrome/browser/ui/views/omnibox/omnibox_popup_view_views.cc`.
- **Level-3 peers.** Chrome video picture-in-picture uses `kFloatingWindow` (level 3; `chrome/browser/ui/views/overlay/video_overlay_window_views.cc`). Electron `setAlwaysOnTop` "floating" maps to `NSFloatingWindowLevel` (`shell/browser/native_window_mac.mm`). `orderFrontRegardless` puts the border in front of them.
- **Free windows, windows of untracked apps, and same-app secondary windows** in front of the focused zoned window.
- **Accordion zones.** The outer half of the border lies over the visible edges of the stack windows behind. That is by design, but it can read as crossing.
- Not crossed, because they sit above layer 3: native menus (101), the Dock (20), the menu bar (24/25), Control Center (25/500). Spotlight, notification banners and the app switcher are probably above 3 too (**unverified**).

Level constants measured on this Mac with `CGWindowLevelForKey`: normal 0, floating 3, modalPanel 8, utility 19, dock 20, mainMenu 24, status 25, popUpMenu 101, overlay 102, help 200, dragging 500, screenSaver 1000.

## Scenarios where koko's state is stale

Ranked by how likely each is to cause the "sometimes" in daily use.

### H1. App activation waits for a full scan

**Verified path; the duration is unverified.**

- `NSWorkspace.didActivateApplicationNotification` yields `.appActivated`, which only calls `requestScan(after:)` (`LiveObservationTriggers.swift:114-117`, `Engine+Observing.swift:21-25`). There is no immediate apply. The spec says so too.
- Until that scan ends, `focusedWindow` is the old window. The border stays over the newly activated app's window.
- The scan lasts up to the slowest app's answer: `WindowScan.answerTimeout` = 3 s, plus up to 1 s for the focused-window read.
- Every new scan request cancels the one in flight (`Engine+Observing.swift:73`), so a burst of AX moved/resized/created notifications pushes the activation back further.
- The immediate AX path (`focusChanged`) covers this only if the app also posts a focused- or main-window-changed notification on activation. **Unverified** per app.
- A test for this exists in the `codex/focus-border-debug` worktree: `EngineObservingTests.staleFocusBorderWhileScanning(lateBackgroundAX: false)`, which holds the scan and expects no border. **Not run.**

### H2. A scan never clears the focus when the front window is untracked

**Verified.**

- `takeFrontmostFocus` (`WorkspaceState+Observed.swift:781-789`) adopts the frontmost window only if it is tracked, shown, and not already focused. An untracked, parked or nil frontmost window changes nothing.
- It runs only when `isSettled` (`:322`).
- Only an `.activated` event clears the focus. Those come from scans requested with `thenActivate` (AX focus notifications and NSWorkspace activations).
- Scans triggered by window creation, moves, resizes, the 2 s window-id check, screen changes, hide/unhide and wake can never clear a stale focus.
- Ways an untracked window gets in front with no event:
  - a dialog that is not an `AXStandardWindow`, a panel, or a window under 100×50 (`Eligibility.swift:53-60`);
  - an accessory/LSUIElement app's window. koko only watches `.regular` apps (`LiveWindowSystem.swift:29`);
  - a window ordered front without activation;
  - a new window that does not become key.
- A test for this exists in the `codex/focus-border-debug` worktree: `Tests/KokoCoreTests/FocusBorderObservationTests.swift`, "a scan finding another app's dialog in front removes the previous window's border". It expects the border to go. **Not run;** two agents expect it to fail on current code.

### H3. A background app's AX focus notification moves the border at once

**Verified path; whether apps send it is partly observed.**

- `AccessibilityWatcher.swift:100-104` forwards `kAXFocusedWindowChanged` and `kAXMainWindowChanged` from any app.
- `LiveObservationTriggers.swift:109-113` sends `.activated(pid, window)` at once, with no check that the app is frontmost.
- `activate` (`WorkspaceState+Activated.swift:40-45`) sets `focusedWindow` and also rewrites `lastFocused` and `focusHistory`.
- So the border jumps to a window behind the real front window. The post-scan activation corrects it, with H1's latency.
- The spec's Open points list this, and Finder was seen sending a nil one. `docs/spec/send-and-hotkeys.md:133` records Chrome posting a focus change while Finder was in front (**code reading**; the line was not re-checked).
- Possible triggers (**unverified**): koko's own raise during a switch, a chat app opening a window, Chrome changing tabs.
- Test: the `lateBackgroundAX: true` case of `staleFocusBorderWhileScanning` (codex worktree, **not run**). A pure core test can show the move with no frontmost check (`ActivatedTests`).

### H4. macOS Space change: no event, and the panel is on every Space

**Verified that no Space observer exists; the effect is unverified.**

- The NSWorkspace observers (`LiveObservationTriggers.swift:47-68`) do not include `activeSpaceDidChangeNotification`.
- The 2 s window-id check compares id sets, not their order or Space (**code reading**).
- The panel has `.canJoinAllSpaces`.
- If the frontmost app does not change when the Space changes, `focusedWindow` stays, and the border draws over the other Space's windows. A tracked window absent from its app's AX answer, because it is on another Space, also stays "shown" at its old frame (**code reading**, `WorkspaceState+Observed.swift:145-149`).
- The spec lists this as an Open point.
- Only testable live. Whether the owner uses macOS Spaces or fullscreen apps much is unknown.

### H5. The recorded frame is ahead of, or different from, the real window

**Code reading.**

- Every writer of `.shown(frame:)` records an intended frame (a zone frame, restore target or mapped frame) and queues a `.restore` in the same step.
- Nothing rolls it back when the restore fails or is refused. `EffectDispatcher.carryOut` only logs.
- The only correction is the next scan's `refresh`, which skips windows in `windowsBeingMoved` and apps that do not answer.
- There is no periodic frame check.
- Sub-cases:
  - **Queued restore:** the border is at the zone while the window is still elsewhere. Short, documented in the spec, and longer with slow apps or many windows.
  - **Refused or clamped size:** fixed-size windows, minimum sizes, aspect ratios. The border is the zone's size, over the neighbours, until the next scan. Eligibility does not require a settable size (`Eligibility.swift:55-59`).
  - **Failed or timed-out restore** (1 s `messagingTimeout`): if the window is still at its park point, `refresh` keeps `.stays`, and the border outlines an empty zone.
  - **A scan discarded by `windowsBeingMoved`** while no later notification comes. Low confidence; it depends on actor ordering.
- Core-testable sketch:
  1. `Fixtures.launchedState`, then `.putWindowInZone` and `.activated`.
  2. `.observed` with the window answering a clamped frame, and assert the border frame.
  3. A variant with `windowsBeingMoved = [key]`.

### H6. koko's own focus effect: raise, then activate, with activation refused or slow

**Code reading; macOS behaviour unverified.**

- `.focus` raises, then calls `NSRunningApplication.activate()` (`AccessibilityPlan.swift:58`, `AccessibilityElement.swift:114-122`).
- `focusWindow` changes no state, so `focusedWindow` waits for the reported activation.
- If AXRaise puts the new window on top but macOS 14+ cooperative activation refuses or delays the activation, the old window keeps the border over the raised window.
- `Activated.swift:46-51` (the sibling branch) and `bringIntoActiveWorkspace` (`:146`) set `focusedWindow` before the effect lands. If the raise throws, the border sits on a sibling that may be covered.

### H7. `activate` returns early for a parked member of a shown workspace

**Verified that the line exists; behaviour documented.**

- `WorkspaceState+Activated.swift:52`: `guard let owner = owner(of:), isHidden(...) else { return [] }` leaves `focusedWindow` unchanged.
- This is the documented Issue 02 wontfix (spec, "Not covered"). It is pinned by `ActivatedTests."activating a parked member of the active workspace, left alone while its app is hidden, changes nothing"`.
- **The agents disagree on whether ⌘H then ⌘Tab reaches it:**
  - The hide/Spaces agent says branch 1 runs while the window is still `.shown` (left alone), so focus moves and `isLeftAlone` hides the border. Only a race where the window is already parked would leave it on the old window.
  - The focus-pipeline agent says it can be hit for a minimized or hidden member.
  - **Not settled.**

### H8. Other gaps (low)

**Code reading.**

- **AX observer registration:** `AXObserverAddNotification` results are ignored (`AccessibilityWatcher.swift:51`, `:90`). If `AXObserverCreate` fails, the slot stays nil with no retry (`AccessibilityWorker.swift:48-52`). Such an app sends no focus events for its whole life.
- **Same-app window switch:** clicking another window of the same app fires no NSWorkspace activation. Only AX `focusedWindowChanged` can update the focus, and an app with its AX tree off may not post it. The border then stays on the other window of the same app.
- **Hide or minimize of the focused window:** the border goes one scan late, with a short ghost during the animation.
- **Spill onto the neighbouring display:** the outer half-width is drawn over the adjacent display's edge, constant and unclipped. The spec already lists it. `window-layers.swift` showed the panel at x = -2 on the AW2724HF with the MacBook to the left.

Checked and ruled out (**code reading**):
- A plain workspace switch or send: the old window is `.parked` at once and the model returns nil.
- App quit and window close.
- A drag end, apart from a flicker if mouse-up beats the focus event.
- A display change.
- The uncommitted fill/give-back diff, since committed as `a1682097`. It adds no new frame divergence.
- `482da515`, the enhanced-user-interface flag: park plan only.

## JankyBorders comparison

Source: `../references/felixkratz-jankyborders`; the upstream `a7297ca` was also read (**code reading**).

| | JankyBorders | koko |
|---|---|---|
| Level | Copies the target's level and sub-level on every update (`border.c:195-196`, `:237-238`) | `.floating`, layer 3 |
| Ordering | `SLSTransactionOrderWindow(tx, border, order, target_wid)`, default below the target (`border.c:223-243`, `main.c:43`) | `orderFrontRegardless()` |
| Frame | Live `SLSGetWindowBounds` (`border.c:36`, `:318`) | Recorded state frame |
| Spaces | Moved to the target's Space; sticky only if the target is (`border.c:171-185`, `:249-252`) | `.canJoinAllSpaces` |
| Triggers | WindowServer notifications: move, resize, reorder (808), level, hide/unhide, create/destroy, Space change (1401), front-app change (1508) (`events.c:110-127`) | koko state changes only |
| Focus source | Queried live each time: `_SLPSGetFrontProcess` plus the window list, or the AX focused window of the front process (`windows.c:240-255`, `misc/window.h:49-96`) | Event-driven state, applied after scans |
| Count | One border window per suitable window; the inactive colour is transparent by default | One panel for the focused zoned window |
| Child windows | `window_suitable` rejects windows with a parent, sheets, and windows that ignore the cycle (`misc/window.h:13-26`) | Eligibility: layer 0 `AXStandardWindow` |

Because a JankyBorders border is stacked with its target, a window in front of the target is also in front of the border. A JankyBorders border cannot cross a window even when focus tracking is wrong.

Other tools (**web, primary sources**):
- **yabai** removed borders in koekeishiya/yabai#1889, citing z-ordering, animations, topmost windows, focus lag and Mission Control jank since Ventura.
- **AeroSpace** declined borders (nikitabobko/AeroSpace#85).
- **Hammerspoon** `hs.window.highlight` draws with `hs.canvas`, which defaults to screen-saver level and has no z-order awareness.
- **Public `order(_:relativeTo:)` against another app's window** is used by open-computer-use (`SoftwareCursorOverlay.swift`), Topit and QuickRecorder.

## Probe: public relative ordering works across processes

**Measured on this Mac (macOS 26, Darwin 25.6)** with `probes/order-relative.swift`.

- The panel's `windowNumber` (727, 728) appeared as the same id in `CGWindowList`.
- At `.normal`, `order(.above, relativeTo: <Spotify window id>)` put the panel directly in front of that window, and `.below` directly behind it. The same held with a KokoBrain window as the target.
- At `.floating`, the same call left the panel at the top of layer 3, so relative ordering is meaningless across levels. The panel has to be at the target's level, 0.
- Apple's docs do not cover other processes' windows. The `windowNumber` docs even say it "isn't the same as the global window number". This is undocumented behaviour to re-check on each macOS major.

## Fix options

### A (recommended): public relative ordering at layer 0

- Set `panel.level = .normal` and replace `orderFrontRegardless()` with `panel.order(.above, relativeTo: Int(windowID))`.
  - Ordering above the target, rather than JankyBorders' default below, keeps the inner half visible.
  - Child windows ordered above the target, PiP, free windows and other apps' windows then stay in front of the border.
- `FocusBorderModel` must also carry `state.windows[key].binding.windowID` (the CG id, ADR-0004).
- `windowUnderCursor` / `windowsNearCursor` must skip koko's own pid (`WindowListEntry` has `pid`); otherwise the JankyBorders grab problem comes back. Also check `WorkspaceState+Relaunch.swift:157`, which iterates the window list.
- Re-order:
  - on every draw, even when the drawing has not changed (the `drawn` dedup must not skip the ordering);
  - after `didActivateApplication`;
  - after AX focused- or main-window changes, with a short delayed second re-order to win the race with the WindowServer's raise;
  - after koko's own focus or raise;
  - on `activeSpaceDidChange`.
- A missed re-order after the target is raised hides the inner half until the next re-order: thinner, but never crossing.
- Revisit `.canJoinAllSpaces` at layer 0. Mission Control, Stage Manager and Space behaviour of a layer-0 panel are **unverified**.
- No private API, so no new ADR.

### B: keep layer 3 and mask out covering windows

- On each draw, list the on-screen windows in front of the target (`CGWindowListCopyWindowInfo(.optionOnScreenAboveWindow, target)`, already used in `WindowListReader.swift`), and hide the border or cut their rects out of it.
- Public API, but it needs polling to catch bubbles and popups, it lags, and it is the most code. Not recommended.

### C: SkyLight, as JankyBorders does

- `SLSTransactionOrderWindow` plus level mirroring, with `SLSRegisterNotifyProc` reorder events for exact timing.
- It closes A's raise race properly.
- Costs:
  - a new private-API ADR beyond ADR-0004;
  - JankyBorders' sub-level read is a raw mach message whose ids changed on macOS 26;
  - it inherits yabai #1889's maintenance risk.
- Only if A's delayed re-order proves visibly laggy.

### Independent follow-ups to the stale-state gaps

These matter less once A is in.

- **H1:** apply an NSWorkspace activation at once from the frontmost app's focused window, instead of only after the scan.
- **H3:** drop or defer AX focus events whose pid is not frontmost.
- **H2:** let a plain scan clear `focusedWindow` when the frontmost window is untracked. This needs care with the Issue 21 reasoning in `takeFrontmostFocus`'s doc comment.
- **H4:** observe `activeSpaceDidChange` (scan, or hide the border).
- **H5:** draw from the live frame (CG window list bounds for the window id) instead of the recorded frame, as JankyBorders does.

## Tests

Existing, not run, in the `codex/focus-border-debug` worktree (another session's work):
- `Tests/KokoPlatformTests/EngineObservingTests.swift`, `staleFocusBorderWhileScanning(lateBackgroundAX:)`, covers H1 and H3.
- `Tests/KokoCoreTests/FocusBorderObservationTests.swift` covers H2.

Proposed for option A, test-first:
1. **`WindowUnderCursorTests`:** a layer-0 entry with koko's pid in front is skipped by `windowUnderCursor` and `windowsNearCursor`. Pure core.
2. **`FocusBorderModelTests`:** the model carries the outlined window's CG id and is nil-id when nothing is outlined.
3. **`FocusBorderTests`:** the panel's level is `.normal`, and a draw orders it relative to the given window id. This needs a seam for the ordering call, or a check of `panel.level` only.
4. **Hand check:** a Chrome bubble or omnibox popup, PiP, and a free window over the zoned window are no longer crossed. After ⌘Tab and a click to the outlined window, the border is still whole.

## Open questions

- How long H1's scan really takes on the owner's Mac, and which apps are slow.
- Whether the apps the owner uses post AX focused/main-window changes on activation, and from the background.
- The real levels of NSPopover, AppKit tooltips, CleanShot floating screenshots, Zoom, Spotlight and notification banners.
- Whether the owner uses macOS Spaces or native fullscreen (H4).
- The H7 disagreement.
- The delay needed for option A's second re-order, and how a layer-0 panel with `.canJoinAllSpaces` / `.transient` behaves in Mission Control and Stage Manager.
- Whether the `windowNumber` equals CG window id behaviour holds on future macOS versions.
