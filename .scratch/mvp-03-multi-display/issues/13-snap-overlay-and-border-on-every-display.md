# 13: Snap, zone overlay and focus border work on every display

**What to build:** Owner decision 2, step 2: zones on every display. After Issue 12 a workspace has one zone layout per display configuration and carries it to whichever display shows it, but snapping, the overlay and the border still look only at the main display. Make them work on the display under the cursor. This lifts Issue 04's overlay gate (no zones for a drag of another display's window).

Snapping:
- Replace `mainDisplayZones()` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:146-154`) with `zones(on: D)`: the zone layout of the workspace shown on display D, as global frames in D's visibleFrame.
- The highlight (`highlight(at:replacing:)`, `WorkspaceState+Pointer.swift:201-224`, zones read at `:208`) uses only `zones(on: D)` for the display D under the cursor. The hysteresis looks the current zone up in that same list (`:208-213`), so a zone of the display the cursor just left can never be kept, and no new drag state is needed.
- A snap: for a `.moving` drop without ⇧ whose highlighted zone is in `zones(on: D)` for the cursor's display D, the cross-display branch (Issue 06, `WorkspaceState+Pointer.swift:59-71`) first moves the member with the shared helper, then writes `.zone(id, display: D)` into the arrangement of the workspace shown on D, and emits one restore at the zone's frame in D's visibleFrame. With ⇧, or with no highlight, the free placement stays. After Issue 04, `drop()` writes into the dragged window's own workspace (`:55`, `:67`), and Issue 06's cross-display branch returns with a free placement before the snap check.

Overlay:
- `ZoneOverlayModel` (`Sources/KokoCore/Drag/ZoneOverlayModel.swift:17-40`) gains `display: DisplayID?`, the one display it draws, nil when hidden. It draws the cursor's display while a shown window moves without ⇧, in the normal view and in build mode alike. In build mode with no such move it draws the main display (the build display from Issue 14). Otherwise a build-mode drag onto the other display would show zones without a highlight, then snap into a zone the user never saw. The cursor-on-main gate (`ZoneOverlayModel.swift:22`) and Issue 04's gate go, and the zones come from `zones(on:)` (`:37`).
- `ZoneOverlay` frames its panel to the union of the zones it is given (`Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:121-128`). Extract that rect computation into a pure function with a test, and keep the panel on the one display the model names, never a rect across both displays.

Focus border:
- `FocusBorderModel` (`Sources/KokoCore/Drag/FocusBorderModel.swift:14-26`) reads `shownWorkspace(on: main)` since Issue 08 (`:18`). Find instead the workspace that owns the focused member and require that it is shown on some display; the zone check stays. One panel keeps drawing it with the global flip (`Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:73-89`).

Smoke:
- `scripts/smoke/zones.py` loops over `kk.screens()` (Issue 03). On each display it drags TextEdit there (it joins that display's workspace), snaps it into both halves using that display's visibleFrame and checks the focus border, then returns it to the main display's left half, where `setup.py` left it. It first fails with a clear message when a display's shown workspace lacks a two-zone layout. No smoke tool chooses a template, and `setup.py` keeps TextEdit in its HOME workspace, which `prompts` and `race` rely on.
- A new `scripts/smoke.sh inset` (`scripts/smoke/inset.py`) does the same for y: it reads barTopInset from settings.json and checks that a zoned window's y equals its display's visibleFrame top plus the inset, on each display.
- `smoke.sh` lists `inset`, rewords `zones`, and widens its usage `sed -n` range.

**Files:** Sources/KokoCore/Drag/, Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift, Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, scripts/smoke.sh, scripts/smoke/zones.py, scripts/smoke/inset.py, docs/spec/zones-drag-and-snap.md, docs/spec/focus-border.md

**Blocked by:** 12

**Status:** resolved

**Notes:**

- Line numbers are from main before Issue 02. Issues 02-12 move them; find the code by the names given.
- The bar inset (owner decision 3) already applies to every display: `LiveDisplayProvider` insets every screen's visibleFrame by the one barTopInset (`Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:29-30`). No setting changes; this Issue only checks it on the AW2724HF.
- Tests that pin main-only snapping, overlay and border are replaced, not weakened, under owner decision 2, and the Comments name each one: those of Issues 04, 06 and 09 (a free drop on the AW, cross-display free drops, FocusBorderModel on main) and `ZoneOverlayModelTests.no zones show before a drag moves, while it resizes, or with the cursor on another display` (`Tests/KokoCoreTests/ZoneOverlayModelTests.swift:134-150`, its `onTheSideDisplay` case). Since Issue 12 Halves covers the whole AW, so they fail as written. The free-drop cases hold ⇧ to keep testing free placements, and new cases without ⇧ expect the snap. Any guard counter that stops firing is listed.
- `ZoneOverlayModel.init` gains `display: DisplayID?`. The existing whole-model expectations in ZoneOverlayModelTests and DropTests gain `Fixtures.mainDisplay.id`, or nil, and nothing else changes.
- In arrangement A the AW2724HF's bottom edge and the MacBook's top edge are both at y=0, and the MacBook's zones start below its menu bar, at y = 33 or more. The seam between the two displays' zones is therefore at least 33 pt wide, more than the 6 pt hysteresis; the touching-zones case below uses two test displays.
- FocusBorder.swift should need no change: it already flips by the first screen's height. Touch it only if the hand check shows the border in the wrong place on the AW.
- If one overlay panel cannot show over the AW's Space with "Displays have separate Spaces" on, the fallback is one panel per display. Decide that only if the hand check fails, and say so in the Comments.
- A free window on the AW still gets no border, as today on the MacBook.
- The scope keeps clipping the border at a display edge out of MVP 03 unless the hand check shows a spill. The manual check looks for one at the y=0 seam of arrangement A.
- Owner question 6 (one layout per workspace) shapes `zones(on:)`; it is settled by Issue 12.
- Multiple displays: this Issue brings zones, snap, the overlay and the focus border to every display. Status to record in the spec: core- and Engine-tested on fixture A; overlay and border hand-checked on the AW2724HF in arrangements A and B; the border with the AW2724HF as main hand-checked once; three displays not checked.

- [x] Test first (SW-20): on fixture A with the MacBook showing workspace 1 and the AW showing workspace 2, a drag of a workspace 1 window with the cursor on the AW2724HF highlights the AW's zones. The drop without ⇧ makes it a member of workspace 2 with `.zone(id, display: AW)` in workspace 2's layout, workspace 1 has no placement for it, and one restore puts it inside the AW's visibleFrame (top at y = -1050 on plain fixture A; the inset is checked by `scripts/smoke.sh inset`). The same drop with ⇧ held, or with no zone highlighted, records a free placement.
- [x] Test first: a state `.moving(grab, highlighted: <a MacBook zone id>)` followed by a drag whose cursor is on the AW gives a highlight that is an AW zone or nil, and a drop there never writes the MacBook zone. A second case uses two test displays whose zones touch, with the cursor within 6 pt of the other display's zone, and expects the zone of the display under the cursor (DragTrackerTests or DropTests).
- [x] Test first: ZoneOverlayModelTests with the cursor on the AW: the model names the AW and lists only its zones; with the cursor on the MacBook, only the MacBook's. In build mode with no window moving, the model names the main display; in build mode while a shown window moves without ⇧ with the cursor on the AW, it names the AW.
- [x] Test first: the pure overlay panel-frame function, given one display's zones, returns a rect inside that display's frame; given the model on fixture A, it never spans both displays.
- [x] Test first: FocusBorderModelTests: a focused zoned window on the AW, in the workspace shown there, gets the border; a focused free window on the AW does not; a zoned member of a hidden workspace does not.
- [x] Test first: EnginePointerTests, two-display case: a drop on an AW zone emits one restore at the AW zone's frame.
- [x] The tests listed in Notes are replaced, not weakened, and the Comments name each one.
- [ ] Manual check after install (owner, in arrangements A and B; recorded in Comments): with "Displays have separate Spaces" on, dragging a window on the AW2724HF shows the zone overlay on the AW only, and the focus border appears around a snapped window there; `scripts/smoke.sh zones` and `scripts/smoke.sh inset` pass (displayplacer); by sight, the zones sit about 3-4 pt over the 58 pt bar on both displays, as on the MacBook today. In A, the owner snaps a window to the AW's bottom half, and the Comments record whether the border's outer half shows on the MacBook.
- [x] docs/spec/zones-drag-and-snap.md and docs/spec/focus-border.md describe snap, overlay and border on every display, each with its multi-display status.
- [x] The typecheck check and the full suite pass.

## Comments

### 2026-11-22, branch issue/13-snap-overlay-and-border-on-every-display (build)

New tests (tests and code went in one commit, so the red runs are not in history): `CrossingDisplaysTests` "a drop without ⇧ on a zone of the other display moves it to the workspace shown there, in that zone", "a drop with the cursor on the other display's menu bar, under no zone, makes a free placement there" (both A and B, both directions), "a tall window dropped without ⇧ on a zone of the AW2724HF snaps there, whatever display holds its centre" and, from review round 1 (red first), "a snap on the window's own display that shows another workspace writes the zone into its owner"; `DropTests` "a move highlighting a MacBook zone that goes on to the AW2724HF highlights only its zones and snaps there" and "with two displays whose zones touch, the cursor 3 pt over the seam highlights the zone of the display under it"; `ZoneOverlayModelTests` "a drag with the cursor on the side display shows only the side display's zones" and "in build mode the overlay shows the main display without a move and the cursor's display during one"; `FocusBorderModelTests` "a focused zoned window on the AW2724HF, in the workspace shown there, is outlined", "a focused free window on the AW2724HF has no border", "a focused zoned member of a hidden workspace has no border with two displays"; `EnginePointerTests` "on arrangement A a drop on a zone of the AW2724HF emits one restore at that zone's frame"; `ZoneOverlayTests` (KokoPlatform, new file) for `ZoneOverlay.panelFrame(for:displays:)`, four tests.

Replaced under owner decision 2 (old name → new name):
- `ZoneOverlayModelTests` "no zones show before a drag moves, while it resizes, or with the cursor on another display" → "no zones show before a drag moves or while it resizes"; its `onTheSideDisplay` case moved to the new "a drag with the cursor on the side display shows only the side display's zones", which expects the side display's zones.
- Issue 04's `ZoneOverlayModelTests` "a drag of a window on the AW2724HF shows no zones over either display and its drop snaps nowhere" → "a drag of a window on the AW2724HF shows the zones of the display under the cursor and snaps there".
- `MembersOnEveryDisplayTests` "a free drop that stays on the AW2724HF records the dropped frame there in its workspace" → "a ⇧ drop that stays on the AW2724HF records the dropped frame there in its workspace" (holds ⇧, same free-placement assertions); the `byDrag` case of "a window placed in a zone and moved from the MacBook to the AW2724HF keeps its member in the AW2724HF's workspace, placed freely" holds ⇧, name unchanged.
- Issue 06's `CrossingDisplaysTests` "a drop with the cursor and the window's centre on the other display moves it to the workspace shown there" → "a ⇧ drop with the cursor and the window's centre on the other display moves it to the workspace shown there"; "a tall window dropped with the cursor on the AW2724HF and its centre on the MacBook keeps its workspace" → "a tall window ⇧-dropped with the cursor on the AW2724HF and its centre on the MacBook keeps its workspace". Both hold ⇧ with the same assertions.
- `DropTests` "a drop with the cursor and the window's centre on another display moves it to the workspace shown there" → "a ⇧ drop with the cursor and the window's centre on another display moves it to the workspace shown there"; "a drop with the cursor on another display after the dragged window was seen there moves it there" → "a ⇧ drop with the cursor on another display after the dragged window was seen there moves it there". Both hold ⇧.
- Issue 09's `MainDisplayReadsTests` "with the focus on the AW2724HF, the bar's active workspace and the focus border follow the MacBook, and the menu both displays" → "with the focus on the AW2724HF, the bar's active workspace follows the MacBook, the menu both displays, and the focus border the focused window" (after focusing Notes on the AW2724HF the border is Notes' frame; the bar keeps the MacBook's workspace).

Changed in form: every `ZoneOverlayModel(zones:highlighted:)` in ZoneOverlayModelTests and DropTests gains `display:` (`Fixtures.mainDisplay.id`, or nil when hidden), nothing else.

Guard counters: none stopped firing; `RandomSequenceTests` and `EngineRandomSequenceTests` pass with every `> 0` guard.

Defaults taken: a snap onto another display crosses whatever display holds the dropped frame's centre (the restore puts the window inside the zone's display), so the tall-window rule applies to free drops only; with the cursor on no display (a gap) there is no highlight, the overlay hides in the normal view and shows the main display in build mode; the overlay panel is the zones' union clipped to the named display's `frame` (not its visibleFrame), nil with no zones or a display not connected.

Checks: typecheck (`swift build --build-tests && scripts/lint.sh`) passes; the touched and related test files pass one by one. Full suite and the manual check not run here.

### 2026-11-22, branch issue/13-snap-overlay-and-border-on-every-display (deliver)

Snap, zone overlay and focus border now follow the display under the cursor (or the focused window) on every display. Review round 1: CHANGES_REQUESTED (empty Comments, stale displays.md behavior, stale test names in five specs, snap writing into the shown workspace instead of the owner); all four fixed (59f9d45, 670e2a7, 2d571ac, c866d41). Round 2: APPROVED with one nit (stale DropTests name and free-placement wording in zones-drag-and-snap.md), fixed in b5b7ce5. Round 3: APPROVED, no findings. Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0; full suite (`swift test`) at b5b7ce5 exit 0, 606 tests in 63 suites, 0 failures. The owner's manual check in arrangements A and B is still open.
