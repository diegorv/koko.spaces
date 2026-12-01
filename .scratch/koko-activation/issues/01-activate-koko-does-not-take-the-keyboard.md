# 01: koko's own activation does not take the keyboard from another app

**Status:** needs-triage
**Blocked by:** none

## Problem

`Effect.activateKoko` exists so the keyboard never stays with a window koko just parked or that left the screen (`focusEffect(on:)` in `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift`, branch 1a of `activate` in `WorkspaceState+Activated.swift`, the sends in `WorkspaceState+Send.swift`). The platform carries it out with `NSApp.activate()` (`LiveWindowSystem.activateKoko`).

On the owner's Mac (build 0.2.688-3a29256, Darwin 25.6.0) it does not take the keyboard from Google Chrome:

1. Chrome in front with a window in workspace 1 on the AW2724HF; `koko switch` to an empty workspace on that display. Chrome stays the frontmost app, its keyboard on a window that is now parked.
2. Chrome with one window in workspace 1 (shown) and one parked in workspace 3. Minimizing the first makes Chrome focus the parked one; koko returns `activateKoko` (commit 3a292563), and Chrome stays in front with the keyboard on the off-screen window, so typing goes into a window nobody sees.

In case 2 the minimized window also stays koko's `focusedWindow`, since the activation of koko never arrives, so ⌘` to another parked window of the app switches nothing until the focus moves elsewhere.

## Cause, unverified

From memory, not checked against Apple's documentation: since macOS 14, `NSApplication.activate()` is cooperative, and the system may refuse it when the user did not interact with koko (a CLI request, or a reaction to another app's event). A hotkey, which koko receives, may still work; not checked.

## To decide

- How koko can take the keyboard here: the active app yielding (`yieldActivation`), another API, or focusing a koko panel.
- Or, when it cannot, which visible window should get the keyboard instead.

## Comments

- 2026-12-01, research: cause confirmed and options measured in `../research.md`. A koko hotkey takes the keyboard (2/2); `koko switch` from the CLI does not (2/2). In a harness, `kAXFrontmostAttribute` set on the app's own element took the keyboard from Chrome 3/3, with public API.
