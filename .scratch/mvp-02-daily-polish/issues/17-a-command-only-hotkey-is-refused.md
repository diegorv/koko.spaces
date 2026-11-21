# 17: A ⌘-only hotkey is refused

**What to build:** Settings accepts a hotkey whose only modifier is ⌘, such as ⌘C, ⌘Q or ⌘, (review of Issue 14, `work/14/review.md` finding 4). koko then registers it system-wide and every app loses that shortcut, with no warning. Refuse a combination whose modifiers are only ⌘, with or without ⇧, the way a combination with no modifier but ⇧ is refused today, and say why on the row. This covers the switch and send families too: ⌘1–9 are tab shortcuts in most apps.

**Files:** Sources/KokoCore/Hotkeys/, Sources/KokoSpaces/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- The check belongs in `HotkeySettings.problem` (`Sources/KokoCore/Hotkeys/HotkeySettings.swift`), next to `.noModifier`, so recording (`HotkeyRow.recording`) and loading `settings.json` refuse the same combinations. On load, a hotkeys entry with a problem already falls back to the defaults (Issue 11), so a hand-edited ⌘-only hotkey falls back too.
- The default table uses ⌃⌥⌘ and is not affected. ⌘⌥, ⌘⌃ and the others stay allowed.
- Keys outside the key-code table (F1, arrows) stay refused on the family rows: pressing the modifiers with a letter records them (owner's decision, `work/14/review.md` finding 3).

- [ ] Test first (SW-20): ⌘C and ⇧⌘C are refused with a message that says a ⌘-only hotkey would take the shortcut from every app; ⌥⌘C is accepted; a family with ⌘ as its only modifier is refused.
- [ ] A `settings.json` whose hotkeys hold a ⌘-only combination loads today's default hotkeys and keeps the rest of the file (LiveSettingsFile test).
- [ ] The typecheck check and the full suite pass.
