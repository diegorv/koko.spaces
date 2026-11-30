# 02: The Apps page says an arrangement save replaces its rules, and its rows keep one layout

**What to build:** The Apps page's note also says that saving an arrangement replaces these rules with the desk's. Each app rule row stays on one line at the window's default width (680 pt), whatever the length of the app's name, and each of its controls has an accessible name that says both what it does and for which app.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: since `.scratch/arrangement-app-rules/` Issue 01, every save (menu, Settings window, CLI) rewrites the app rules, and a rule set by hand for an app that is closed at the save disappears. The Apps page does not say so; only the Settings window's replace alert and the menu's HUD do, after the fact.
- The note, replacing `SettingsWindowModel.appsNote`, keeps its two current facts and adds the save. Proposed: `A new window of each app joins its workspace without switching to it. Turn on Switch to its workspace to show that workspace and focus the window. Saving an arrangement replaces these rules with the apps on the desk.` The build may shorten it but keeps the three facts and stays true to `.scratch/arrangement-app-rules/spec.md` (the save on quit writes no rule, so do not say "every save" without checking which saves write).
- The layout: on 2026-11-29, at the default width, "Google Chrome" and "GitHub Desktop" put their picker, toggle and button on a second line while shorter names did not, so the rows had two heights. Each row's name, picker, toggle and remove button stay on one line; a name that does not fit is truncated, not wrapped. Do not drop the toggle's visible title to make room without asking: it is the only place that names what the checkbox does.
- Accessibility: an `agent-desktop snapshot` on 2026-11-29 read the picker, the checkbox and the remove button of the Chrome row all as `Google Chrome`. The remove button sets `accessibilityLabel("Remove Google Chrome")`, so the tool may be reading another attribute; check with VoiceOver before changing anything. Each control should be read as, for example, `Workspace for Google Chrome`, `Switch to its workspace, Google Chrome`, `Remove Google Chrome`.
- Update the Apps paragraph of `docs/spec/menu-bar-and-login.md`.
- No `E2E:` line: nothing moves on the desk.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: the Apps note names the save replacing the rules (assert on the new constant).
- [ ] By hand: with the owner's rules (Google Chrome, GitHub Desktop, Herdr, Claude, KokoBrain, Spotify) every row has the same height at the default width.
- [ ] By hand with VoiceOver: each row's three controls are read with the app's name and what they do.
- [ ] `docs/spec/menu-bar-and-login.md` updated.
- [ ] The typecheck check and the full suite pass.

## Comments
