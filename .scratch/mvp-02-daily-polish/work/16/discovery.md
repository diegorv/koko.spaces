# Issue 16 discovery

Repeats Issue 02's pattern (`work/02/discovery.md`): one effect, one window-system call, one dispatcher lane. What differs is below.

## Files that change

- `Sources/KokoCore/Events/Effect.swift:15`: `activateApp(BundleID)` becomes `focusDesktop` (no payload: it only ever named Finder).
- `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:50-55`: the empty-focus path calls a shared rule, `focusDesktop(leaving:)`, which returns `[.focusDesktop]` and sets `isFinderActivationPending` only when the window that was in front is known and not Finder's (send: the sent member; switch: `focusedWindow`).
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:29,90,177`: `focusEffect` falls back to the same rule when the active workspace has no shown member (switch and cancel of a new workspace).
- `WorkspaceState.swift:38` flag doc, `WorkspaceState+Activated.swift:18-24` doc, `GLOSSARY.md:218` "Effect".
- `Sources/KokoPlatform/WindowSystem/WindowSystem.swift:39`, `LiveWindowSystem.swift:86`, `AccessibilityWorker+Windows.swift:53`, `AccessibilityElement.swift` (desktop lookup), `EffectDispatcher.swift:197-261`: `focusDesktop()`.
- Tests: `SendTests`, `SwitchTests`, `EngineEffectsTests`, `EngineDispatchTests`, `EffectFailureSummaryTests`, `FakeWindowSystem`, `RandomEngineRun.swift:554`, `RandomEvents.swift:240`, `RandomSequenceTests.swift:106`.
- `scripts/smoke/ax.swift` (a `focused` mode: front app and its focused window's CG id), `kk.py` (parked window ids from `state.json`), `prompts.py` (two checks).

## Plan

1. SwitchTests: a switch to an empty workspace yields `[parks…, .focusDesktop]`; a switch to one with a shown member still focuses it (existing tests). Red, then the rename + shared rule, green; commit.
2. SendTests: the existing last-send tests expect `.focusDesktop`; add one where Finder's following activation names no window (the desktop): nothing focused, no switch. EngineEffectsTests: the last send with a Finder window parked in workspace 2 reaches the fake as park, then `focusDesktop`, never a focus or restore of the Finder window, and the desk stays. Commit.
3. Live `focusDesktop`, smoke check, glossary; targeted checks; commit.

## Desktop focus: the pick

AX on Finder's desktop element, then activation. A read-only probe of Finder here: the application's children are the menu bar and an `AXScrollArea` (description "desktop", no CG window id, its own `AXWindow`), which is also Finder's `AXFocusedWindow` when no other window is key. Its `AXMain` and `AXFocused` report not settable (while already main and focused), so the live call sets both `AXMain` and `AXFocused` (it fails only when neither is accepted) and activates Finder after them, so Finder's key window on activation is the desktop. Activation alone was not picked: `NSRunningApplication.activate()` has no option that keeps the key window from coming forward. The desktop is found as Finder's application child with role `AXScrollArea` (the description may be localized). If both writes fail, Finder is still activated (Issue 02 behaviour) and the effect is logged as failed.

## Defaults taken

- `isFinderActivationPending` is kept: the desktop focus is unverified, and if it fails Finder's activation still names a parked window; the flag stops the desk switch then (Issue 02's tests stay). The switch case sets it too, but only when the window in front is known and not Finder's, so a switch between empty workspaces (Finder already front, focused window unknown) leaves no stuck flag. If the smoke run shows Finder's `activated` names the desktop, the flag can go in a follow-up.
- Finder not running: nothing happens, as today.

## Risks

- Unverified live: whether setting `AXMain`/`AXFocused` on the desktop makes it key. Only `smoke.sh prompts` after install proves it; setup's Finder window in workspace 2 is the failing case.
- Multiple displays: which display's desktop gets the keyboard is untested.
- Existing engine tests that switch to an empty workspace now see a `focusDesktop` call; exact-call assertions may need the new call.
