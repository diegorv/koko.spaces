# 05: A window koko does not track is never grabbed

**What to build:** the owner runs JankyBorders, which draws the focus border as a layer-0 window of the app `borders`, 14 points larger than the focused window on every side and in front of it. It is resized whenever the focused window is. At mouse-down, `windowUnderCursor` (Sources/KokoCore/Drag/WindowUnderCursor.swift) returns that border window, which is not a member, so the drag arms nothing. Issue 04's switch (`switchToResizedCandidate` in Sources/KokoPlatform/Pointer/PointerService.swift) never runs either, because the grabbed border window changes size along with the window being resized. Found during Issue 03's check 7 on 2026-11-19, with the build at e14394f: Notes alone in a workspace, a free placement at 0,84 960x930. Grabbing its right edge at x=962 resized Notes to 1300 on screen, but the placement stayed at 960. The window list at the cursor was the Dock (layer 20), `borders` (layer 0, -14,70 1328x958, contains the point) and Notes (layer 0, near).

Make the pointer look only at windows koko tracks:

- `PointerService` gets the tracked windows from the Engine it is connected to (`connect(to:)`, PointerService.swift:87): the pid and window ID of every window in the state's `windows`. It filters the window list to those before `windowUnderCursor`, `windowsNearCursor` and the bounds reads during the drag. A window that koko does not track, such as a focus border, an overlay or a window of an app outside every workspace, is passed over as if it were not there.
- The core is unchanged. A tracked window that may not be armed (left alone, parked, of another workspace) is still turned down by `grab(at:over:)` (WorkspaceState+Pointer.swift).

**Files:** Sources/KokoPlatform/Pointer/PointerService.swift, Sources/KokoPlatform/Engine/Engine.swift, Tests/KokoPlatformTests/EnginePointerTests.swift

**Blocked by:** 04

**Status:** wontfix

**Notes:**

- **Test first**, in EnginePointerTests with the fake window list. A fake border is a layer-0 entry of another pid that no member owns, in front of the window it borders, 14 points larger on every side, and resized with it at each step:
  - a mouse-down inside a member under its border arms that member;
  - the reproduced case: a free member under its border, mouse-down 2 points right of its right edge, the member and its border grow; the drop records the member's free placement at its dropped frame;
  - the same with Halves, A and B in zones and the border around A, grabbed 2 points outside A's right edge over B: the divider moves to A's dropped edge;
  - a move by the title bar under the border onto a zone snaps the member, as without a border;
  - a mouse-down over an untracked window with no member under it arms nothing.

  Run them and see them fail before the change.
- If an existing test fails because its window list holds windows the fake state does not track, stop and ask. Do not edit it without approval.
- Update the doc comments of `PointerService` and `windowUnderCursor` to say that only tracked windows are grabbed.

**Rules:** SW-7, SW-8, SW-15, SW-22, SW-23.

- [ ] The tests fail first, then pass; every existing test passes unchanged.
- [ ] A focus border or any other untracked window in front of a member never takes its grab.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, wontfix (owner's decision): filtering the grab to tracked windows broke four existing EnginePointerTests, because their helper does not handle `launched` before the mouse-down. Fixing it means changing the `makeEngine()` and `settle()` test helpers; the owner judged that not worth the risk and lives with the limitation. The code stays on branch `issue/05-overlays-are-not-grabbed`, not merged. What the limitation is, from the window list on this Mac with JankyBorders running: every window has a `borders` window 14 points larger, just behind it and in front of the windows behind it. A grab inside a window's edge works. A grab a few points outside it lands on that border and is not recorded, and Issue 04's switch does not help, because the border is resized along with the window. Workaround: grab the edge from inside the window being resized.
