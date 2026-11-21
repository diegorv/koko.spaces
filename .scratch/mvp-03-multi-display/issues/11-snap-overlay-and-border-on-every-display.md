# 11: Snap, zone overlay and focus border work on every display

**What to build:** Owner decision 2, step 2: zones on every display. After Issue 10 a workspace has one zone layout per display configuration and carries it to whichever display shows it, but snapping, the overlay and the border still look only at the main display. Make them work on the display under the cursor.

Snapping:
- Replace `mainDisplayZones()` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:146-154`) with `zones(on: D)`: the zone layout of the workspace shown on display D, as global frames in D's visibleFrame.
- The highlight (`highlight(at:replacing:)`, `WorkspaceState+Pointer.swift:201-224`, zones read at `:208`) uses only the zones of the display under the cursor. When the cursor changes display, the highlight is reset before the hysteresis runs, so the 6 pt highlight inset (`Sources/KokoCore/Drag/DragTuning.swift:31`) can never keep a zone of the display the cursor just left.
- A snap (`WorkspaceState+Pointer.swift:63-71`, today `.zone(id:, display: main.id)` and the zone's frame on main) writes `.zone(id, display: D)` for the cursor's display D and restores the window in D's visibleFrame. The snap writes into the arrangement of the workspace shown on D, after the member has moved there (Issue 05), and uses that workspace's layout. Today `drop()` writes into the dragged window's own workspace (`:55`, `:67`).

Overlay:
- `ZoneOverlayModel` (`Sources/KokoCore/Drag/ZoneOverlayModel.swift:17-40`) gains the one display it draws: the cursor's display while a shown window moves without ⇧, the main display in build mode (until Issue 12). The cursor-on-main gate (`ZoneOverlayModel.swift:22`) goes, and the zones come from `zones(on:)` (`:37`).
- `ZoneOverlay` frames its panel to the union of the zones it is given (`Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:121-128`). Extract that rect computation into a pure function with a test, and keep the panel on the one display the model names, never a rect across both displays.

Focus border:
- `FocusBorderModel` (`Sources/KokoCore/Drag/FocusBorderModel.swift:14-26`) reads `state.activeWorkspace` (`:18`). Find instead the workspace that owns the focused member and require that it is shown on some display; the zone check stays. One panel keeps drawing it with the global flip (`Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:73-89`).

Smoke: `scripts/smoke/zones.py` loops over screens and snaps into both halves of each display using that display's visibleFrame. `kk.py` gains a helper that returns every screen's visibleFrame from the probe's `screens` (`scripts/smoke/probe.swift:6-9`; `kk.main_screen()` at `scripts/smoke/kk.py:156` returns only the main one). `setup.py` places TextEdit and a layout on the AW's workspace. A new `scripts/smoke.sh inset` (`scripts/smoke/inset.py`) reads barTopInset from settings.json and checks that a zoned window's y equals its display's visibleFrame top plus the inset, on each display.

**Files:** Sources/KokoCore/Drag/, Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift, Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift, Tests/KokoCoreTests/ZoneOverlayModelTests.swift, Tests/KokoCoreTests/DropTests.swift, Tests/KokoCoreTests/DragTrackerTests.swift, Tests/KokoCoreTests/FocusBorderModelTests.swift, Tests/KokoPlatformTests/EnginePointerTests.swift, Tests/KokoPlatformTests/, scripts/smoke.sh, scripts/smoke/zones.py, scripts/smoke/inset.py, scripts/smoke/kk.py, scripts/smoke/setup.py, docs/spec/zones-drag-and-snap.md, docs/spec/focus-border.md

**Blocked by:** 10

**Status:** ready-for-agent

**Notes:**

- Line numbers are from main before Issue 02. Issues 02-10 move them; find the code by the names given.
- The bar inset (owner decision 3) already applies to every display: `LiveDisplayProvider` insets every screen's visibleFrame by the one barTopInset (`Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:29-30`). No setting changes; this Issue only checks it on the AW2724HF.
- `ZoneOverlayModelTests.no zones show before a drag moves, while it resizes, or with the cursor on another display` (`Tests/KokoCoreTests/ZoneOverlayModelTests.swift:134-150`) pins the old rule in its `onTheSideDisplay` case. Replace that case with the new expectation, do not delete it; the Comments say owner decision 2 approves the change.
- In arrangement A the AW2724HF's bottom edge and the MacBook's top edge are both at y=0, and the MacBook's zones start below its menu bar, at y = 33 or more. The seam between the two displays' zones is therefore at least 33 pt wide, more than the 6 pt hysteresis, and the reset matters only for displays whose zones touch.
- FocusBorder.swift should need no change: it already flips by the first screen's height. Touch it only if the hand check shows the border in the wrong place on the AW.
- If one overlay panel cannot show over the AW's Space with "Displays have separate Spaces" on, the fallback is one panel per display. Decide that only if the hand check fails, and say so in the Comments.
- A free window on the AW still gets no border, as today on the MacBook.
- Owner question 6 (one layout per workspace) shapes `zones(on:)`; it is settled by Issue 10.
- Multiple displays: this Issue brings zones, snap, the overlay and the focus border to every display. Status to record in the spec: core- and Engine-tested on fixture A; overlay and border hand-checked on the AW2724HF in arrangements A and B; the border with the AW2724HF as main hand-checked once; three displays not checked.

- [ ] Test first (SW-20): on fixture A with the MacBook showing workspace 1 and the AW showing workspace 2, a drag of a workspace 1 window with the cursor on the AW2724HF highlights the AW's zones. The drop makes it a member of workspace 2 with `.zone(id, display: AW)` in workspace 2's layout, workspace 1 has no placement for it, and it is restored inside the AW's visibleFrame (top at y = -1050 on plain fixture A; the inset is checked by `scripts/smoke.sh inset`).
- [ ] Test first: a state `.moving(grab, highlighted: <a MacBook zone id>)` followed by a drag whose cursor is on the AW gives a highlight that is an AW zone or nil, and a drop there never writes the MacBook zone. A second case uses two test displays whose zones touch, with the cursor within 6 pt of the other display's zone (DragTrackerTests or DropTests).
- [ ] Test first: ZoneOverlayModelTests with the cursor on the AW: the model names the AW and lists only its zones; with the cursor on the MacBook, only the MacBook's; in build mode, the main display's.
- [ ] Test first: the pure overlay panel-frame function, given one display's zones, returns a rect inside that display's frame; given the model on fixture A, it never spans both displays.
- [ ] Test first: FocusBorderModelTests: a focused zoned window on the AW, in the workspace shown there, gets the border; a focused free window on the AW does not; a zoned member of a hidden workspace does not.
- [ ] Test first: EnginePointerTests, two-display case: a drop on an AW zone emits one restore at the AW zone's frame.
- [ ] Manual check after install (owner; recorded in Comments): with "Displays have separate Spaces" on, dragging a window on the AW2724HF shows the zone overlay on the AW only, and the focus border appears around a snapped window there; `scripts/smoke.sh zones` and `scripts/smoke.sh inset` pass in arrangements A and B (displayplacer); by sight, the zones sit about 3-4 pt over the 58 pt bar on both displays, as on the MacBook today.
- [ ] docs/spec/zones-drag-and-snap.md and docs/spec/focus-border.md describe snap, overlay and border on every display, each with its multi-display status.
- [ ] The typecheck check and the full suite pass.

## Comments
