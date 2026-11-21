# 12: A Settings window with launch at login and the version

**What to build:** "Settings…" in the status menu, with ⌘, as its shortcut, opens a Settings window. In this first version it holds the launch-at-login checkbox, which leaves the menu, and shows the version and build in its footer.

**Blocked by:** 08

**Status:** ready-for-agent

**Notes:**

- The checkbox keeps today's behaviour: it shows what macOS reports, and a refused register leaves it showing that (existing tests).
- The version comes from the bundle's Info.plist (short version and build), which nothing in the app reads today.
- koko is a menu-bar app with no Dock icon; the window must come to the front when opened from the menu, and reopen rather than duplicate.
- Later Issues add sections (13: focus border and inset; 14: hotkeys). Leave room for them; do not build empty sections.

- [ ] Status menu model tests: "Settings…" present, launch at login gone from the menu.
- [ ] The launch-at-login tests pass against the new place.
- [ ] Manual check after install: open Settings from the menu, toggle launch at login, read the version.
- [ ] The typecheck check and the full suite pass.
