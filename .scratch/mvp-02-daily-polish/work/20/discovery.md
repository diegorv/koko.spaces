# Issue 20 discovery

Undoes the live half of Issue 16 (`work/16/discovery.md`): same effect slot, same dispatcher lane, a different call. What differs is below.

## Files that change

- `Sources/KokoCore/Events/Effect.swift:14-15`: `focusDesktop` becomes `activateKoko` ("give the keyboard to koko, which shows no window").
- `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:51,78-88`: `focusDesktop(leaving:)` goes; the send and `focusEffect` (`WorkspaceState+Switch.swift:173-184`) return `[.activateKoko]` directly.
- `Sources/KokoCore/Workspace/WorkspaceState.swift:38-44`, `WorkspaceState+Activated.swift:15-28,50-53`: `isFinderActivationPending` and its branch go. koko's pid is untracked, so its activation takes the existing "untracked window" path (clears `focusedWindow`, returns `[]`).
- `Sources/KokoCore/Workspace/BundleID.swift:10`: `BundleID.finder` is left unused by the above; removed (one test spells the raw value instead).
- `Sources/KokoPlatform/WindowSystem/WindowSystem.swift:39-41`, `LiveWindowSystem.swift:86-90`: `focusDesktop()` becomes `activateKoko()`, live `NSApp.activate()`. Non-throwing: a cooperative refusal cannot be detected, so nothing is logged.
- `Sources/KokoPlatform/Accessibility/AccessibilityWorker+Windows.swift:53-71`, `AccessibilityElement.swift:109-126`: the Finder desktop path is deleted.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:15-17,46-47,197-259`: the desktop lane becomes koko's lane; rename only.
- `Sources/KokoSpaces/KokoSpacesApp.swift:88-104`: `.commands { CommandGroup(replacing: .appTermination) {} }` removes "Quit koko.spaces" (⌘Q) from the main menu; the status menu's Quit is untouched.
- Tests: `SendTests:137-262`, `SwitchTests:247-320`, `NewWorkspaceTests:198-209`, `EngineEffectsTests:63-160`, `EngineDispatchTests:89-245`, `EffectFailureSummaryTests:31`, `FakeWindowSystem:37-46,136`, `RandomEngineRun.swift:545,554`, `RandomEvents.swift:240`, `RandomSequenceTests.swift:106`.
- `scripts/smoke/kk.py:162-171` (koko's bundle with no focused window passes, instead of Finder's), `ax.swift:8-9` comment.
- Docs: `GLOSSARY.md:218`; `docs/spec/send-and-hotkeys.md:129-133,219`, `switching-and-show-all.md:36,211`, `parking-and-rescue.md:91-93`, `displays.md:219`, `menu-bar-and-login.md` (main menu while koko is active, ⌘Q, Quit), `README.md:53,58,59,62,63` (Issue 19's stale gaps) and `:69`.

## Plan

1. Core, test first: rename the effect in the tests; the last send and a switch to an empty workspace (and cancel back to one) yield `.activateKoko`; a new test sends koko's own activation (untracked pid, no window) after each and checks desk, memberships and visibility are unchanged. The Finder-pending tests go: "Finder's activation after a switch/send switches nothing" no longer holds by design (a real activation of a parked Finder window should switch). The "leaves the next activation free to switch" tests stay. Red (compile), then the reducer change, green; commit.
2. Platform, test first: fake records `.activateKoko`; the Engine test with a Finder window parked in workspace 2 ends with `.activateKoko`, then koko's activation, and no restore or focus of the Finder window, desk unchanged. Dispatch tests keep their lane semantics under the new name, minus the flag asserts. Then live `activateKoko`, delete the AX desktop code; commit.
3. ⌘Q out of the main menu; smoke `kk.py`; docs; targeted checks; commit.

## Defaults taken

- Name `activateKoko` (effect, window-system call, lane, log summary "activateKoko"); prose "koko's activation" / "koko takes the keyboard".
- Main menu: the Quit item is removed outright, not kept without a shortcut (Quit lives in the status menu). Other default items stay.
- Smoke check accepts koko only, not Finder, with no focused window: the Finder desktop path is gone.

## Risks

- `.commands` on a scene set made of one `MenuBarExtra`: compiles, but whether SwiftUI applies it to the main menu shows only on the real Mac (manual check). The app target has no tests.
- `NSApp.activate()` can be refused (cooperative activation); then the keyboard stays where it was, as before Issue 16. Accepted.
- Multiple displays: which display's menu bar shows koko's menus is untested.
