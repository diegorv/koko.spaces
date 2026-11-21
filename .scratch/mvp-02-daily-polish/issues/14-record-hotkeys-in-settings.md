# 14: Record hotkeys in Settings

**What to build:** The Settings window lists the hotkeys: one row per family (switch, send) where you record the modifiers, and one row per single binding where you record the whole combination. A combination another koko binding holds is refused with a message. A combination macOS or another app refuses shows "unavailable" on its row, as the menu does today. Changes apply at once, without a relaunch, and the menu's shortcut texts follow. A "Restore defaults" button, behind a confirmation, resets hotkeys, focus border and inset.

**Blocked by:** 11, 12

**Status:** resolved

**Notes:**

- The hotkey service already unregisters and registers every binding on a permission change; applying new bindings reuses that path.
- While a row is recording, koko's own hotkeys must not fire (or the press would switch workspaces); unregister during recording and register again after.
- The recorder is AppKit/SwiftUI UI that only a hand check covers; keep its logic (what a key event becomes, validation) in pure tested code.
- "Restore defaults" also covers what Issue 13 added; the inset still needs a relaunch.

- [x] Test first (SW-20): a recorded combination becomes a binding; a duplicate is refused; a family modifier change moves all nine bindings; restore defaults yields today's table.
- [x] Applying bindings re-registers them without a relaunch (Engine test with the fake registry).
- [x] Manual check after install: change the switch modifier and use it; record a duplicate and see it refused; restore defaults.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/14-record-hotkeys-in-settings`: Settings records hotkeys per row, refuses duplicates, moves a family's nine bindings on a modifier change, and restores defaults; the Engine re-registers bindings without a relaunch. Review round 1 APPROVED (review.md); a fix round added Engine tests for a refused hotkey listed as unavailable until restore, and for the re-register guard; round 2 APPROVED (review-2.md). Targeted: `swift build --build-tests` 0 warnings, `scripts/lint.sh` exit 0, EngineHotkeyTests 16/16. Full suite at e65ae7c: `swift test` exit=0, all passing. Manual check after install still open.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, build of main at ed680c5 installed): recording ⌃⌥ for the switch family made ⌃⌥3 switch and ⌃⌥⌘3 stop; ⌃⌥⌘M on New workspace was refused with "⌃⌥⌘M is already used by Build mode."; Restore defaults asked for confirmation and brought ⌃⌥⌘ back. **Not written**: `settings.json` kept `switchModifiers` ⌃⌥⌘, so recorded hotkeys are lost on relaunch (same `LiveSettingsFile.save` cause as Issue 13).
