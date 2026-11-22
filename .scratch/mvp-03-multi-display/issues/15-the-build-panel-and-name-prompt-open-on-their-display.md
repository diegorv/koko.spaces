# 15: The build panel and the name prompt open on their display

**What to build:** After Issue 14 build mode, new workspace and templates act on the build display, but both controllers still put their panel on the first screen (`Sources/KokoSpaces/BuildModePanelController.swift:44-48`, `Sources/KokoSpaces/NamePromptController.swift:69-74`). Put each panel on its display, and make the smoke checks run on each display.

Panels:
- Add a small DisplayID→NSScreen lookup in `Sources/KokoPlatform/Displays/` that matches by UUID and index the way `LiveDisplayProvider` builds DisplayIDs (`uuid(of:)` at `LiveDisplayProvider.swift:35-40`, `DisplayID.identify` at `Sources/KokoCore/Displays/DisplayID.swift:19`), falling back to the main screen. Its matching step is pure and tested.
- The build-mode panel opens on the build display (`BuildModePanelModel.display`, Issue 14), and the name prompt on the display its model names (`NamePromptModel.display`, Issue 14). `NamePromptController` reads `model.display`.
- Keep MVP 02's placement and change only the screen: the build panel's top sits 12 pt below the top of the matched NSScreen's visibleFrame, and the name prompt keeps its quarter-down position on its NSScreen. On the MacBook both panels sit exactly where they did in MVP 02. The placement step is part of the pure, tested lookup.

Smoke (`scripts/smoke/prompts.py` and `scripts/smoke/race.py` run once per display):
- `prompts.py` takes a display argument. It clicks that display's bare desktop (`pointer.swift`, Issue 09) before ⌃⌥⌘N and ⌃⌥⌘M, switches with `kk.switch(n, display=key)`, checks `kk.shown_on(key)`, and checks that the other display's shown workspace did not change. Today it switches with `switch_and_wait` (the main display's key since Issue 09), reads `active_number()` (main only) and deletes with `kk.delete_active_workspace` (the snapshot's `active`, `scripts/smoke/kk.py:224`), so a run "with focus on the AW" would not test the AW.
- `kk.py` gains `delete_shown_workspace(key)`.
- `scripts/smoke/ax.swift` prints window frames, and `prompts.py` checks that the name prompt and the build panel sit inside that display's frame.
- `race.py`'s AW run uses AW windows and `kk.shown_on`; today it starts each run with `switch_and_wait(HOME)`.
- Both read the roles of Issue 03 (HOME, OTHER, EMPTY). `scripts/smoke.sh` passes the display argument through and lists it in its usage lines.

**Files:** Sources/KokoPlatform/Displays/, Sources/KokoSpaces/BuildModePanelController.swift, Sources/KokoSpaces/NamePromptController.swift, Tests/KokoPlatformTests/, scripts/smoke.sh, scripts/smoke/prompts.py, scripts/smoke/race.py, scripts/smoke/kk.py, scripts/smoke/ax.swift, docs/spec/build-mode-and-templates.md

**Blocked by:** 14

**Status:** resolved

**Notes:**

- Line numbers are from main before Issue 02. Issues 02-14 move them; find the code by the names given.
- Owner answer 13 (2026-11-21, scope file): keep MVP 02's placement on whichever display the panel opens. Background: the plan first moved the build panel 12 pt below the core visibleFrame, which excludes `barTopInset`, so the panel would clear sketchybar but sit lower than in MVP 02 by `barTopInset` on the MacBook. That is a change on the main display nobody asked for (`docs/spec/bar-bridge.md:186` lists it as not built, decision 3 is "checks, not settings work", and answer 8 asks only for the build display), so this Issue keeps MVP 02's placement.
- Multiple displays: status to record in the spec: the DisplayID→screen lookup core-tested; panel and prompt placement on the AW2724HF hand-checked in arrangement A; arrangement B and lid closed not checked by hand.

- [x] Test first (SW-20): the DisplayID→screen matching picks the screen by UUID and index, and falls back to the main screen for an unknown DisplayID. The placement puts the build panel's top 12 pt below the top of the matched screen's visibleFrame, and the name prompt a quarter down its screen, on the MacBook and on the AW, and on the MacBook both match MVP 02's frames.
- [x] `scripts/smoke/prompts.py` and `scripts/smoke/race.py` take a display, act on it through `pointer.swift`, `kk.switch(n, display=key)`, `kk.shown_on(key)` and `kk.delete_shown_workspace(key)`, and check that the other display did not change. `prompts.py` checks with `ax.swift`'s frames that both panels sit inside that display.
- [x] docs/spec/build-mode-and-templates.md says the build panel and the name prompt open on their display, at MVP 02's placement, with each behaviour's multi-display status.
- [x] Manual check after install (owner, arrangement A; recorded in Comments): with focus on a window on the AW2724HF, ⌃⌥⌘N opens the name prompt on the AW, then the build panel on the AW, and the template picker changes the AW's zones while the MacBook's windows stay put. On the MacBook both panels sit where they did in MVP 02. `scripts/smoke.sh prompts` and `race` pass with focus on each display.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch issue/15-the-build-panel-and-name-prompt-open-on-their-display: the build panel and the name prompt are placed on their display's screen (DisplayID to screen by UUID and index, main-screen fallback), at MVP 02's offsets; prompts.py and race.py take a display; the spec states the placement and multi-display status. Fix round: kk.py free_roles fails clearly on an unnumbered workspace; the spec names the Rename… prompt's display. Tests: swift build --build-tests exit 0, scripts/lint.sh exit 0, swift test at cc0bd12 exit 0 (640 tests in 63 suites), py_compile kk.py exit 0. Reviews: round 1 APPROVED, round 2 APPROVED (one nit, the `spare =next` spacing in kk.py, left as is). Owner's manual check on the displays is still open.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at 7ac873d installed, "Click wallpaper to reveal desktop" set to "Only in Stage Manager" for the runs and unset again after): `scripts/smoke.sh prompts main`, `race main`, `prompts other` and `race other` all passed (prompts opens the name prompt and the build panel on the display it runs on). On the MacBook the build panel sat at (493,45,484,185): centred, 12 pt below the visible frame's top (33), as in MVP 02. The template picker on the AW was checked in Issue 14's hand check (Quarters gave the AW's new workspace four zones, the MacBook's windows kept their frames). T3 Code, an owner window in workspace 1, was moved to workspace 3 for the runs.
