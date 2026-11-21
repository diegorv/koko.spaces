# 18: The as-built spec covers MVP 02

**What to build:** `docs/spec/` is still the MVP 01 snapshot: its README says "nothing from MVP 02 onward is described here", and `menu-bar-and-login.md` still puts Launch at login in the menu (review of Issue 12, `work/12/review.md` finding 2). Bring every spec file up to date with what MVP 02 Issues 01–17 built, read from the code and tests on `main`, in the spec's own format: tags on each behavior's first line, an evidence line with `file:line` and test names, and a "Multiple displays" section per file.

**Files:** docs/spec/

**Blocked by:** 16, 17

**Status:** resolved

**Notes:**

- The format and the tags are in `docs/spec/README.md`. Evidence is `tested` only when a test is named; a manual check left open in an Issue keeps the behavior `untested` or makes it `hand-checked` only if its Issue's Comments record the result.
- Likely files: `parking-and-rescue.md` (01, 04), `send-and-hotkeys.md` (02, 06, 07, 11, 14, 16, 17), `switching-and-show-all.md` (06, 16), `workspaces.md` and `menu-bar-and-login.md` (05, 12), `focus-border.md` (08, 13), `build-mode-and-templates.md` (09, 10), `persistence-and-recovery.md` (08, 15). `koko state` (15) may need its own file. A new file is fine when no existing one fits.
- Known gaps go under each file's "not covered": ⌘W does not close the Settings or setup window (`work/12/review.md` finding 5); hotkey labels follow US key positions (`work/14/review.md` finding 6); the open manual checks of Issues 01, 02, 03, 05, 09, 10, 12, 13, 14.
- Multiple displays: the owner has not hand-tested several monitors. Every MVP 02 behavior that depends on them says so explicitly.
- Docs only: no source or test file changes.

- [x] Every behavior Issues 01–17 added or changed appears in the spec file it belongs to, with its tags and an evidence line whose `file:line` and test names exist on `main`.
- [x] `menu-bar-and-login.md` and `permissions-and-setup.md` no longer put Launch at login in the menu; the Settings window is described.
- [x] The README no longer says MVP 02 is left out, and states which snapshot the spec reflects.
- [x] Each touched file's "Multiple displays" section says, for the MVP 02 behaviors, what was and was not checked.
- [x] No file outside `docs/spec/` changes.

## Comments

- 2026-11-21, branch `issue/18-the-as-built-spec-covers-mvp-02`: `docs/spec/` now covers the MVP 02 behaviors of Issues 01–17 (Settings window, settings.json, hotkeys, parking corner and running rescue, Delete submenu, templates, focus border, bar inset, `koko state`), with evidence lines on code on `main`, an index that states the MVP 02 snapshot, and multi-display status per behavior. Full suite: 452 tests in 54 suites passed (exit 0). Reviews: round 1 CHANGES_REQUESTED, fix round ran, round 2 APPROVED.
