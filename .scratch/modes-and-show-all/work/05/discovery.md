# Issue 05 discovery: send during show all sends the window with the keyboard

## Where it goes wrong today
- During show all every window is shown, so an activation of window B of a hidden workspace takes branch 1 of `activate` (`WorkspaceState+Activated.swift:40-45`): `focusedWindow = B`, B's own (hidden) workspace's `lastFocused`, `focusedDisplay = B.display`. Nothing switches; that stays.
- `sendFrontWindow` (`WorkspaceState+Send.swift:26-41`) takes `frontWindow(on: targetDisplay)` (`:146-155`), the *shown* workspace's `lastFocused`, so B is ignored; and it stays in show all (`:37`).

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:26`: during show all `sendFrontWindow` branches to a new private rule: the window is `focusedWindow` (the tracked window with the keyboard). Nil or not tracked → `[.announce("No koko window has the keyboard")]`, no state change. Left alone or not shown → nothing (as a left-alone front window today). Then the same "No workspace n" and own-workspace checks; otherwise `move(...)`, target `lastFocused`, then show all ends: `desk.view = .normal`, `reassertEveryDisplay()`, focus the target display's shown workspace's member first in `focusHistory` (`focusShownMember`), else `.activateKoko`. `handle(_:)` appends "Show all ended" (Issue 01), since the view left showingAll.
- Doc comments of `sendFrontWindow` and `frontWindow(on:)` (it no longer serves send during show all).
- `Tests/KokoCoreTests/RandomSequenceTests.swift:237` comment ("only a send to another display restores") goes stale: during show all a hidden window sent to the same display's workspace is restored too.
- Docs: `docs/spec/send-and-hotkeys.md` "Which window counts as the front window" (:123), "Sending during show all" (:179-185); `docs/spec/switching-and-show-all.md` "What works differently during show all" (:205, :211), "How show all ends" (:219-226, the send hotkey now ends it).

## Tests (test-first)
- `SendTests` (fixture A, `twoDisplays()`): before show all send 12 to hidden workspace 3; show all; click 12 (`activated 501/12`); ⌃⌥⌘⇧2 → 12 (not 11, the MacBook's last focused) restored on the AW2724HF + moved line, focus 11, "Show all ended", view normal. A second case: the keyboard on the AW2724HF's Notes 21, send to hidden 3 → parked at the AW corner, koko activated.
- `ShowAllTests`: an untracked window activated during show all → send gives only `.announce("No koko window has the keyboard")` and the state is equal before/after; koko's own activation (no window) the same.
- Rewrite (behavior changed by this Issue): `ShowAllTests."sending the front window during show all moves its membership and parks it only when show all ends"` and `SendTests."during show all a send to a hidden workspace moves only the membership…"`: the send now ends show all and parks at once.
- Prior art: those two tests; `SendTests."sending a window from the AW2724HF to a hidden workspace parks it at the AW2724HF's corner"`.

## Risks
- `focusedWindow` can be stale when an observation's frontmost is untracked (it changes nothing); activations clear it, so the risk is a send of the last tracked window focused. Accepted.
- Engine/random tests that send during show all now see parks and a HUD line; found by running the targeted files.

## Defaults taken
- "Records it as that display's front window": `focusedWindow` and `focusedDisplay` already are; no new state, `activate` unchanged.
- A send that sends nothing (no keyboard window, unknown number, own workspace) keeps show all.
- Focus after the send ends show all: the target display's shown member first in the focus history (as a normal send), else koko; never the window just parked.
- `koko send --window front` is refused during show all (Issue 01); unchanged.
- Multi-display: core tests on fixture A; not hand-checked on two monitors.
