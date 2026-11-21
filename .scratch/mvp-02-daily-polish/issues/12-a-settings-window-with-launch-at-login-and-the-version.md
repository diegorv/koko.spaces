# 12: A Settings window with launch at login and the version

**What to build:** "Settings…" in the status menu, with ⌘, as its shortcut, opens a Settings window. In this first version it holds the launch-at-login checkbox, which leaves the menu, and shows the version and build in its footer.

**Blocked by:** 08

**Status:** resolved

**Notes:**

- The checkbox keeps today's behaviour: it shows what macOS reports, and a refused register leaves it showing that (existing tests).
- The version comes from the bundle's Info.plist (short version and build), which nothing in the app reads today.
- koko is a menu-bar app with no Dock icon; the window must come to the front when opened from the menu, and reopen rather than duplicate.
- Later Issues add sections (13: focus border and inset; 14: hotkeys). Leave room for them; do not build empty sections.
- Manual check details: also run unbundled (`swift run`, where macOS refuses the register), open Settings, tick Launch at login and confirm the box stays unticked; if it stays ticked, the view needs a forced redraw after `setEnabled`. Confirm ⌘, opens Settings while the status menu is open.

- [x] Status menu model tests: "Settings…" present, launch at login gone from the menu.
- [x] The launch-at-login tests pass against the new place.
- [x] Manual check after install: open Settings from the menu, toggle launch at login, read the version.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/12-a-settings-window-with-launch-at-login-and-the-version`: Settings window model (launch at login, version), "Settings…" in the status menu opens it, launch at login moved out of the menu, glossary entry. Fix round: glossary by role, shortcut comment as intent, manual check details. Tests: build + lint exit 0, StatusMenuModelTests 26 passed, full suite at 411fdd9 exit 0 (0 failures). Reviews: round 1 APPROVED, round 2 APPROVED. Manual check after install is still the owner's to do.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, build of main at ed680c5 installed): Settings… in the status menu opens the window; launch at login checked registers koko (`sfltool dumpbtm` shows it enabled), stays checked when the window reopens, and unchecked again disables it (left off, as before). The footer reads "Version 0.1.0 (1)". ⌘, was not checked: a synthesized click on the menu item does not make koko active.
