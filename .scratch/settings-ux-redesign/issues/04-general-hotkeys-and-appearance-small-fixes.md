# 04: General, Hotkeys and Appearance: the small fixes

**What to build:**
- **General:** Launch at login (and the approval row while pending) and the bar top inset ("Space kept free at the top of each display, for a bar. Applies after koko relaunches."). Restore defaults leaves General.
- **Hotkeys:**
  - The note at the top goes. The switch and send rows carry the hint `Digits 1–9 · click to change the modifiers`, and the zone row `F1–F9 · click to change the modifiers`.
  - The last section has `Click a hotkey, then press its new keys. Esc cancels.` and Restore Default Hotkeys…, which asks first and resets the hotkeys only.
- **Appearance:** the focus border and the accordion padding, then Restore Defaults…, which asks first and resets the border width and the accordion padding. The border color stays, as today.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Today one Restore defaults resets the hotkeys, the border width and the accordion padding together (`Engine.restoreDefaults`). Split it into a hotkeys reset and an appearance reset; what each resets, taken together, is what the one reset did.
- `SettingsWindowModel.hotkeysNote` and `Page.note` for Hotkeys go; add the hint per `HotkeyRow`.
- Layout reference: the prototype's `GeneralPage`, `HotkeysPage` and `AppearancePage` (`Sources/KokoUXPrototype/PrototypeSettingsView.swift` on `prototype/settings-ux-redesign`).
- Update the Settings window part of `docs/spec/menu-bar-and-login.md`, the glossary's **Settings window** entry and the manual checks for Restore defaults.
- No `E2E:` line: nothing moves on the desk.

- [ ] Test first: General lists Launch at login and the bar top inset, and no Restore defaults.
- [ ] Test first: the switch, send and zone rows carry their hints and the Hotkeys page has no note.
- [ ] Test first: the hotkeys reset restores only the hotkeys; the appearance reset restores only the border width and the accordion padding.
- [ ] By hand, or with `agent-desktop`: each Restore asks first, names what it resets, and a Cancel changes nothing.
- [ ] Docs, the glossary and the manual checks updated.
- [ ] The typecheck check and the full suite pass.

## Comments
