# 01: koko's own activation does not take the keyboard from another app

**Status:** needs-triage

**Blocked by:** none

## Problem

On the owner's Mac (build 0.2.688-3a29256, Darwin 25.6.0), switching to an empty workspace from the CLI can leave Google Chrome frontmost with the keyboard on a parked window. In the December 1 comparison, Chrome remained frontmost after both CLI switches. The same switch through a synthetic koko hotkey made koko frontmost in both runs. [Experiment results](../research.md#experiments-on-the-owners-mac-2026-12-01)

The owner reported two ways to encounter the bug.

1. Chrome in front with a window in workspace 1 on the AW2724HF; `koko switch` to an empty workspace on that display. Chrome stays the frontmost app, its keyboard on a window that is now parked.
2. Chrome with one window in workspace 1 (shown) and one parked in workspace 3. Minimizing the first makes Chrome focus the parked one; koko returns `activateKoko` (commit 3a292563), and Chrome stays in front with the keyboard on the off-screen window, so typing goes into a window nobody sees.

In case 2 the minimized window also stays koko's `focusedWindow`, since the activation of koko never arrives, so ⌘` to another parked window of the app switches nothing until the focus moves elsewhere.

## Activation behavior

`Effect.activateKoko` asks koko to take the keyboard when no eligible shown window is left to focus. Most requests come from `focusEffect(on:)` in [WorkspaceState+Switch.swift](../../../Sources/KokoCore/Workspace/WorkspaceState+Switch.swift), which switches, Back, Cancel, workspace moves and swaps, `koko focus-display`, ending show all, `--switch` app rules and a display change that parks the focused window all use. Branch 1a of [window activation](../../../Sources/KokoCore/Workspace/WorkspaceState+Activated.swift) also goes through `focusEffect(on:)`. The only other requests come from the sends in [WorkspaceState+Send.swift](../../../Sources/KokoCore/Workspace/WorkspaceState+Send.swift): the front-window send and, during show all, the send of the window with the keyboard. The research counts about fifteen paths. [LiveWindowSystem.activateKoko](../../../Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift) calls `NSApp.activate()`.

Since macOS 14, AppKit treats activation as a request it may decline. Apple does not specify the refusal criteria. The hotkey and CLI runs establish which app ended up frontmost on this Mac. Why AppKit treated the two triggers differently and whether the same behavior occurs on other macOS versions remain open. [AppKit documentation collected in the research](../research.md#apples-documentation)

## To decide

- How koko can take the keyboard here: the active app yielding (`yieldActivation`), another API, or focusing a koko panel.
- Or, when it cannot, which visible window should get the keyboard instead.

## Comments

- 2026-12-01, research. In a separate harness, setting `kAXFrontmostAttribute` on its own Accessibility element took the keyboard from Chrome in all three runs. This option still needs testing inside koko. [Experiments and options](../research.md#options)
