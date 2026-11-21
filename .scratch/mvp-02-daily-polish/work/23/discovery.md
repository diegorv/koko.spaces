# Issue 23 discovery: the spec records the multi-display hand checks

Docs only, every change under `docs/spec/`. Same spec format as Issue 18 (`work/18`): a behavior's tag line, its evidence line ending in "Hand check: ...", and each file's "Multiple displays" and "Not covered" sections. No code, no tests; the check is that README counts match the tags.

## Where each Note goes (file:line on `ba2c8d9`)

- Parking (A, six `parking` arrangements, B): `parking-and-rescue.md:17` corner behavior gets `hand-checked`; `:159` Not covered, `:163`, `:172` Multiple displays. `displays.md:81` "Parked windows stay off ..." gets `hand-checked`.
- Tracked window moved by Accessibility (A): `displays.md:47` left alone, `:55` leaves, `:63` joins on the main display (all get `hand-checked`); `windows-come-and-go.md:95` gets `hand-checked`, `:131`; `focus-border.md:39` untracked window gets no border gets `hand-checked`, `:170`; `switching-and-show-all.md:208`.
- Drop with the cursor on the other display (A): `zones-drag-and-snap.md:103` gets `hand-checked`, `:201`, `:202`; `displays.md:55`, `:63`.
- Name prompt and build mode panel (A): `displays.md:71` gets `hand-checked`; `workspaces.md:37`, `:180`; `build-mode-and-templates.md:47`, `:175-176`; `bar-bridge.md:193`.
- HUD (A): `switching-and-show-all.md:70` gets `hand-checked`, `:213`; `displays.md:231`.
- koko active on an empty workspace (A): `send-and-hotkeys.md:125` gets `hand-checked`, `:219`; `switching-and-show-all.md:211`; `menu-bar-and-login.md:193`.
- Settings window on the AW2724HF (A): `menu-bar-and-login.md:96` gets `hand-checked`, `:192`.
- Main display A → B → A: `displays.md:103` and `:148` get `hand-checked`; snapping on the AW2724HF in `zones-drag-and-snap.md:29` (already hand-checked); no failed-move line in `parking-and-rescue.md:93`, `:170`.
- Drag across a boundary (B, Issue 22): `displays.md:59`, `:224`; `zones-drag-and-snap.md:204`; `windows-come-and-go.md:131`; focus border shown in `focus-border.md:31` (gets `hand-checked`, coordinates with the AW2724HF main not checked, `:172`).
- Not checked list: kept as "not checked" where each lives (unplug/replug `displays.md:213`, `parking-and-rescue.md:159`; lid; three displays; Dock; ⌘Tab `switching-and-show-all.md:215`; delete alert `workspaces.md:183`; border coordinates `focus-border.md:172`).
- Calculator log noise: `parking-and-rescue.md:93` evidence and `:170` (the failed-move log line bullet).
- `README.md:48-63` counts (Displays 0→7, Parking 3→4, Zones 5→6, Focus border 0→2, Switching 6→7, Send 3→4, Menu 6→7, Windows come and go 4→5) and gaps; `:69` rewritten. `displays.md:217-221` rewritten.

## Plan

1. Edit each file above; one commit per file group. 2. Recount tags against the README table with grep. 3. `git diff --stat main` shows only `docs/spec/` (plus this file). Typecheck runs as the targeted check; no test asserts spec text.

## Defaults taken

- `hand-checked` goes on a behavior only when a Note exercised that behavior; the evidence says which part was seen, and the unchecked parts stay named (for example ⌘Tab in "left alone", the drag overlay in "Zones show only on the main display").
- "Frames follow the new main display" and "What counts as a display change" stay untagged: only the zoned window's refit was seen, recorded under "Changing the main display".
- The Calculator `AccessibilityError 0` line is recorded as seen, not as a check: "A failed move is logged" keeps its tags.
- README's snapshot sentence (`:5`) and the 2026-11-20 checks (`:7`) are left as they are.

## Risks

Overclaiming a tag; each new tag's evidence quotes the arrangement, the date and what was seen.
