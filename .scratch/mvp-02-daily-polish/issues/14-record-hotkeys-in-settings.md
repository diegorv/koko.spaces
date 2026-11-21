# 14: Record hotkeys in Settings

**What to build:** The Settings window lists the hotkeys: one row per family (switch, send) where you record the modifiers, and one row per single binding where you record the whole combination. A combination another koko binding holds is refused with a message. A combination macOS or another app refuses shows "unavailable" on its row, as the menu does today. Changes apply at once, without a relaunch, and the menu's shortcut texts follow. A "Restore defaults" button, behind a confirmation, resets hotkeys, focus border and inset.

**Blocked by:** 11, 12

**Status:** ready-for-agent

**Notes:**

- The hotkey service already unregisters and registers every binding on a permission change; applying new bindings reuses that path.
- While a row is recording, koko's own hotkeys must not fire (or the press would switch workspaces); unregister during recording and register again after.
- The recorder is AppKit/SwiftUI UI that only a hand check covers; keep its logic (what a key event becomes, validation) in pure tested code.
- "Restore defaults" also covers what Issue 13 added; the inset still needs a relaunch.

- [ ] Test first (SW-20): a recorded combination becomes a binding; a duplicate is refused; a family modifier change moves all nine bindings; restore defaults yields today's table.
- [ ] Applying bindings re-registers them without a relaunch (Engine test with the fake registry).
- [ ] Manual check after install: change the switch modifier and use it; record a duplicate and see it refused; restore defaults.
- [ ] The typecheck check and the full suite pass.
