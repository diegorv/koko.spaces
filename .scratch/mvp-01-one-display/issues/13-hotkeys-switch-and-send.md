# 13: Hotkeys to switch, send and create workspaces

**What to build:** the keyboard drives the desk. ⌃⌥⌘1 to ⌃⌥⌘9 switch to workspace n from any app without the key reaching it, and a digit with no workspace behind it shows "No workspace n" on the HUD. ⌃⌥⌘⇧1 to ⌃⌥⌘⇧9 send the front window to workspace n, where it waits at the same frame while focus moves to another window here, and ⌃⌥⌘N creates a new workspace; a hotkey that fails to register appears as a disabled menu row naming the conflict.

**Blocked by:** 07, 11

**Status:** ready-for-agent

**Notes:**

- **Hotkey service** (SW-8): Issue 06's Carbon hotkey wrapper as a service, so it registers on the grant edge and unregisters on revocation.
- **Bindings table** (data): ⌃⌥⌘1–9 → `switchToNumber(n)`, ⌃⌥⌘⇧1–9 → `sendFrontWindow(toNumber: n)`, ⌃⌥⌘N → `newWorkspace`. Issues 16 and 20 add ⌃⌥⌘M and ⌃⌥⌘0 to the same table. The bindings are data, so MVP 05 can make them configurable.
- **`switchToNumber(n)`** (core): with no workspace n, announce "No workspace n" and change nothing. Otherwise it acts like `switchTo`.
- **`sendFrontWindow(toNumber: n)`** (core), as in the spec's "Core rules" table:
  - The front window is the active workspace's most recently focused member, which activation events keep current.
  - If it is not a tracked member of the active workspace, nothing changes.
  - n missing: announce. n active: no-op.
  - Otherwise the member moves to workspace n with a free placement at its current frame, the window is parked, and the active workspace's next most recently focused member is focused.

  The membership is per window, so two windows of one app can live in different workspaces (UX-2).
- **Menu**: the status menu model shows a disabled row for each binding that failed to register, naming the key combination.

**User stories:** 22 (hotkey), 49, 53, 58, 59, 60.
**Glossary:** send, switch, workspace number, member, most recently focused member, bindings table, HUD.
**Rules:** SW-8, SW-10, SW-11, SW-22, SW-23, SW-37, SW-40; ADR-0002.

- [ ] Reducer tests: `switchToNumber(3)` with no workspace 3 returns exactly one announcement, "No workspace 3", and changes nothing; with a workspace 3 it returns the same state and effects as `switchTo` it.
- [ ] Reducer tests for sending: the front window moves to workspace 2 with a free placement at its current frame, is parked, and focus goes to the active workspace's next most recently focused member. Sending to the active workspace changes nothing. Sending to a missing number announces it. With no tracked front window, nothing changes.
- [ ] A reducer test: two windows of the same app sent to different workspaces stay apart after switching back and forth, and each comes back at its own frame.
- [ ] A bindings-table test: every binding maps to the expected event (⌃⌥⌘1–9, ⌃⌥⌘⇧1–9, ⌃⌥⌘N), and no two bindings share a key combination.
- [ ] A status menu model test: a binding that failed to register appears as a disabled row naming its key combination.
- [ ] An Engine test with a fake trust source and a fake hotkey service: hotkeys register on the grant edge, unregister on revocation, and a fired hotkey becomes its event in the stream.
- [ ] The random-sequence generator includes `switchToNumber` and `sendFrontWindow`, and the invariants hold.
- [ ] The typecheck check and the full suite pass.

## Comments
