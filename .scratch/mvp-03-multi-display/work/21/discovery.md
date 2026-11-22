# Issue 21 discovery: Issue 19's rule holds on the real Mac

Base: main at ad32100. Issue 19's rule (`cross` gives the keyboard when `focusedWindow == key`) is right; `focusedWindow` is wrong when the crossing comes.

## Cause (platform event order)

A passive probe (AX observers on every regular app, NSWorkspace activations and launches, and `state.json`'s `lastFocused` polled every 100 ms; it moves nothing) ran on 2026-11-22 during another session's smoke run with main installed:

- A launched app's first window exists and is focused before NSWorkspace posts `didLaunchApplication` (Terminal: `didActivate` at 24.489 s, `didLaunch` at 24.615 s with `front=Terminal/365558` already). koko watches an app only from the first scan that lists it, so it gets no focus change for that window; the one activation is the post-scan one asked by `didActivate`, whose scan runs before the window is listed, so `activate` clears `focusedWindow`. The scan after `didLaunch` joins the window and sends no activation. `lastFocused` stayed empty in every workspace after the launches of Terminal, Chrome and Spotify until each app was activated again. iTerm2 (`didActivate` 321.991, `didLaunch` 322.126) posted a focus change for its new window at 322.479 that the probe saw, yet koko never made that window a workspace's most recent member: koko's own observer missed it. VS Code, whose window opened 200 ms after `didLaunch`, was focused normally: it depends on timing. Run 1 follows: the AX move crosses with `focusedWindow == nil`.
- A background app posts focus changes naming its own window while another app is frontmost (Chrome, window 363649, with Finder in front): koko takes them as activations. The scan they ask for corrects it (its activation names the frontmost app), but only once it lands.
- Run 2's "GitHub Desktop sent" needs the MacBook to be the focused display after the mouse-down on the AW; the replay below gives "nothing sent" before the fix. Both fail for the same reason: no activation names Terminal's window.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:193-216` `apply` (the new function at the end of the file, so the specs' cited lines move by one): before the crossings of a settled observation, the frontmost app's focused window (`frontmostPID`, `frontmostWindow`), when it is a tracked shown window other than `focusedWindow`, takes the focus as `activate` branch 1 would (`markFocused`, `focusedWindow`, `focusedDisplay`). The crossing then sees it, and an observation after a drop that crossed without the keyboard hands it over. Doc comment of `observe`.
- `Sources/KokoCore/Workspace/WorkspaceState.swift:25-35`: `focusedWindow`/`focusedDisplay` docs name the observation.
- `docs/spec/send-and-hotkeys.md:121-123` (and the multi-display line `:234`): what the rule reads, with this evidence.

## Plan

1. Engine tests first in `Tests/KokoPlatformTests/EngineEveryDisplayTests.swift` (arrangement A, the loop running as in Issue 18's test). Run 1: the MacBook shows empty Workspace 1, the AW Workspace 2 (Herdr, GitHub Desktop); Terminal's launch in the platform's order (`requestScan(thenActivate:)` with no window listed yet, then the window and `requestScan()`), the AX move onto the AW (`requestScan()`), ⌃⌥⌘⇧1: Terminal restored on the MacBook, a member of Workspace 1. Run 2: GitHub Desktop in Workspace 1 on the MacBook, activated; Terminal launched there and moved onto the AW as in run 1; a mouse-down on its title bar, drag and drop on the MacBook (no activation: Terminal is in front), ⌃⌥⌘⇧2: Terminal on the AW in Workspace 2, GitHub Desktop untouched. See both fail. Commit.
2. The change in `apply`. Green. Commit.
3. Docs. Targeted checks (`EngineEveryDisplayTests`, `ObservedTests`, `CrossingDisplaysTests`, `ActivatedTests`, `RandomSequenceTests`, `EngineRandomSequenceTests`, `EngineObservingTests`, typecheck). Commit.

## Prior art

`work/18`: `EngineEveryDisplayTests."⌘Tab to a parked window shows its workspace…"` (loop running, `settle()`, `requestScan(thenActivate:)` then `scanning?.value`); `EnginePointerTests` for pointer events through the Engine; `work/19` `CrossingDisplaysTests` keyboard section.

## Defaults taken

- A frontmost window that is parked, untracked or missing changes nothing (a failed AX read reports no window): parked ones stay with `activate`'s switch branches, which only a real activation starts.
- Only settled observations (the same as crossings), so a display change never sets `focusedDisplay` from a stale window display.
- Not the platform: the post-scan activation and the trigger order stay; AeroSpace reads the frontmost app's focused window on each refresh the same way (`work/18`).
- The manual check after install (runs 1 and 2, `scripts/smoke.sh displays` in A and B) needs this build installed: deliver's or the owner's step, not run here (another session was driving the desk).

## Risks

- An observation landing before koko's own focus effect can hand the focus back to the old frontmost window for a moment; the activation that follows the effect corrects it. Not when `focusedWindow` already is that window (a send to the other display keeps the keyboard on the source display, owner answer 5).
- Engine tests whose fake `frontmostWindow` disagrees with the activations they send may change; the targeted run reads them.
- Multi-display status: two-display behaviour, Engine-tested on arrangement A; the hand check is open.
