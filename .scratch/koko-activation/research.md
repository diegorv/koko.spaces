# Research: koko's own activation and the keyboard

Question: how can koko (an `LSUIElement` menu-bar app) take the keyboard from another app when the owner did not just press a koko key? Issue: `issues/01-activate-koko-does-not-take-the-keyboard.md`.

## Answer

`NSApp.activate()` is a request since macOS 14, and macOS refuses it unless the request follows input koko received. On the owner's Mac (macOS 26, Darwin 25.6) a koko hotkey takes the keyboard and a CLI request or another app's event does not. Setting `kAXFrontmostAttribute` to true on koko's own Accessibility element took the keyboard from Chrome in every run, with public API and the Accessibility trust koko already has.

## Apple's documentation

- `NSApplication.activate()` (14.0+): "calling this method doesn't guarantee app activation. For cooperative activation, the other app should call yieldActivation(to:)". https://developer.apple.com/documentation/appkit/nsapplication/activate()
- AppKit release notes for macOS 14: activation "is driven by user intent" and "treated by the system as a request and is not always guaranteed to be honored". https://developer.apple.com/documentation/macos-release-notes/appkit-release-notes-for-macos-14
- WWDC23 "What's new in AppKit": "Activate is now a request, as opposed to a command… the ignoringOtherApps parameter and option are ignored." https://developer.apple.com/videos/play/wwdc2023/10054/
- The guaranteed path is the active app yielding (`yieldActivation(to:)`), which Chrome never does for koko. Apple gives no criteria for a refusal. https://developer.apple.com/documentation/appkit/passing-control-from-one-app-to-another-with-cooperative-activation
- `kAXFrontmostAttribute` is documented only as "whether the application… is active"; nothing documents setting it. https://developer.apple.com/documentation/applicationservices/kaxfrontmostattribute
- Nothing found about a further change in macOS 15 or 26.

## Other window managers

None relies on `NSApp.activate()` to move the keyboard across apps. yabai, Amethyst, Loop and AltTab call the private SkyLight `_SLPSSetFrontProcessWithOptions`; AltTab's comment: "macOS 14 downgraded NSRunningApplication.activate to an advisory 'request'". For an empty space yabai makes Finder frontmost with no window (`_SLPSSetFrontProcessWithOptions(&finder_psn, 0, 0x400)`, `window_manager.c` L1933, L2110, L2482 at 477e859). AeroSpace and Amethyst leave the keyboard where it was (open issues AeroSpace #576, Amethyst #533). Links and line numbers: the prior-art report in this session; repos cloned at the commits named there.

## In koko

- `activateKoko` is a bare `NSApp.activate()` (`LiveWindowSystem.swift`), on its own dispatcher lane, with no check of `NSApp.isActive` and no log, so a refusal is silent.
- It is reached from about fifteen paths. Those from another app's event never get a koko input: branch 1a of `activate` (a minimize), a `--switch` app rule, a window back from being left alone, a display change that parks the focused window. The CLI socket paths have no input either.
- Issue 20 (2026-11-21) passed its smoke runs through `open koko://switch…`; opening a URL makes LaunchServices activate koko, which may have hidden the refusal.
- The E8 probe (`.scratch/focus-border-crossing/probes/e8-own-app-activates.swift`; its log was local and is not kept) saw an accessory probe stay inactive after `NSApp.activate()` on macOS 26.7.3.
- `FakeWindowSystem.activateKoko()` only records the call; no test can see a refusal.

## Experiments on the owner's Mac (2026-12-01)

A harness bundle with `LSUIElement` (scratchpad `activation/harness.swift`, not kept in the repo) acted 1.5 s after launch with Google Chrome frontmost and no input, then a synthetic F19 key was posted. "Active" is `lsappinfo front`, `NSApp.isActive` and the harness receiving the key; System Events never reports an `LSUIElement` app as frontmost, so its answer was ignored.

| Approach | Runs | Result |
| --- | --- | --- |
| `NSApp.activate()` | 3 | refused every time |
| `NSApp.activate(ignoringOtherApps: true)` | 6 | active in some runs, lost again 0.3-1 s later in about half |
| `NSRunningApplication.current.activate(options: [])` | 3 | returned false |
| `NSRunningApplication.current.activate(from: Chrome, options: [])` | 3 | returned true, active and lost again in 2 |
| `AXUIElementSetAttributeValue(AXUIElementCreateApplication(getpid()), kAXFrontmostAttribute, true)` | 3 | active, stayed, got the key |
| key-capable `.nonactivatingPanel`, `makeKeyAndOrderFront` | 6 | the panel got the key, Chrome stayed the active app (its menu bar) |
| `_SLPSSetFrontProcessWithOptions(own psn, 0 or window, 0x200)` (private) | 6 | active, stayed, got the key |
| `_SLPSSetFrontProcessWithOptions(finder psn, 0, 0x400)` (private, yabai) | 3 | Finder frontmost with no window |

koko itself, Chrome frontmost on the AW2724HF, workspace 1 empty:

| Trigger | Runs | Frontmost after 1.5 s |
| --- | --- | --- |
| hotkey ⌃⌥⌘1 (synthetic CGEvent) | 2 | koko.spaces |
| `koko switch 1 --display <AW>` | 2 | Google Chrome |

## Options

1. `activateKoko` sets `kAXFrontmostAttribute` on koko's own element (public API, uses the trust koko has; worked 3/3 in the harness). Not yet tried inside koko's process, nor from an AX worker thread.
2. The private SkyLight call (what yabai, Amethyst, Loop and AltTab do). Worked 6/6; a private symbol can change in a macOS update.
3. Finder frontmost with no window (yabai): the keyboard goes to the desktop instead of koko. Private call too; breaks with `CreateDesktop=false`.
4. Keep `NSApp.activate()` and accept the refusal outside hotkeys (AeroSpace's choice).

Not checked: option 1 inside koko, its behaviour with build mode or a name prompt open, and on another macOS version.

## Independent evaluation

A fresh agent judged the options from the code (2026-12-01):

- Option 1, with the call on a dedicated `AccessibilityWorker` for koko's own pid, never on the main thread (`LiveWindowSystem.swift` warns that an Accessibility call into koko's own process can deadlock) and not through `worker(forPID:)`, which would start an AXObserver on koko. The harness made the call on its main thread and it returned in about 80 ms, but that main thread was idle.
- The call becomes asynchronous (up to the 1 s AX timeout): a newer `.focus` can land first and then lose the keyboard to koko's activation still in flight.
- Make `activateKoko` throw, so a refusal is logged as "effect not carried out"; that part has a unit seam in `FakeWindowSystem`.
- When koko does become active, the scan sends `activated(koko, nil)`, the core clears `focusedWindow` and switches nothing, which also ends the stale focused window of the Issue's case 2.
- Option 2 (SkyLight) is the fallback if option 1 fails live; it needs an ADR, since ADR-0003 turned SkyLight down. Option 3 is rejected (Finder's activation can name a tracked parked window and switch, and Finder posts late focus changes), and so is option 4.
- Missed by the options: a shown window on another display could take the keyboard, a complement only; the key panel is unsafe, since Chrome stays frontmost and the next scan can switch back.

Live checks before shipping, with Chrome frontmost: a CLI switch to an empty workspace, the minimize case, a `--switch` app rule and a display change, each checked with `lsappinfo front` and a posted key, then ⌘`; no stall with the delete confirmation, the name prompt or build mode open; fast switches between an empty and a non-empty workspace end on the new window; several displays.
