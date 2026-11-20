# 15: Zones on every drag, on the real desktop

**What to build:** as soon as the user moves any shown managed window on the main display, the active workspace's zones appear with the one under the cursor highlighted, and dropping snaps the window and keeps it there across switches. Holding ⇧ hides the zones for a free placement, and pressing or releasing ⇧ takes effect at once, even without moving the mouse. None of this asks for any permission other than Accessibility.

**Blocked by:** 07, 11, 14

**Status:** resolved

**Notes:**

- **Pointer input** (SW-8): Issue 06's mouse tap as a service, so it runs only while trusted. It listens to mouse events only.
  - At mouse-down the shell reads the CoreGraphics window list and resolves the grabbed window with `windowUnderCursor` (Issue 14), so a hung app costs nothing.
  - Frames during the drag also come from the CoreGraphics window list.
  - Mouse-up also asks for an observation (the trigger left out of Issue 08).
- **⇧ without a keyboard tap**: while a drag is moving, the Engine reads the modifier flags of the combined session state on a 30 Hz timer (injected clock) and sends a ⇧ change as one pointer event. The timer stops on mouse-up. A keyboard tap is never installed, because it may trigger the Input Monitoring prompt.
- **Overlay panels**: Plonk's zone overlay, trimmed (SW-44, notices updated): a plain appearance struct, a six-colour palette, no Plonk config, no interactive picker. Click-through, non-activating AppKit panels sit above normal windows and draw the zone overlay model. They fade in over 0.12 s and out over 0.09 s, instantly under Reduce Motion.
- **macOS tiling row re-read on menu open** (Issue 07, fact 8): `LiveNativeTilingDetector` reads the tiling keys only at start and on `NSApplication.didBecomeActiveNotification`, and opening the menu bar menu does not activate koko, so the "macOS window tiling is on…" row neither appears nor goes away while koko runs. Re-read the keys whenever the status menu opens, as `LaunchAtLogin` does with `NSMenu.didBeginTrackingNotification` (Issue 19).

**User stories:** 11, 39, 40, 42, 43, 44, 47.
**Glossary:** zone overlay, drag tracker, snap, free placement, service.
**Rules:** SW-8, SW-10, SW-11, SW-17, SW-22, SW-37, SW-44.

- [x] An Engine test with a fake mouse tap, a fake flags source and an injected clock: while a drag is moving, the flags are read every 1/30 s and a ⇧ change becomes exactly one pointer event; nothing is read before the drag moves or after mouse-up.
- [x] An Engine test: a mouse-down resolves the grabbed window through `windowUnderCursor` over the fake CoreGraphics window list, and a mouse-up requests exactly one observation.
- [x] An Engine test with a fake trust source: the mouse tap starts on the grant edge and stops on revocation.
- [x] Overlay timing tests: the appearance struct fades in over 0.12 s and out over 0.09 s, and both are zero under Reduce Motion.
- [x] The copied files start with source comments; the notices file is updated.
- [x] A test with a fake defaults reader and a fake menu-open notification: turning tiling on or off while koko runs shows or hides the "macOS window tiling is on…" row the next time the menu opens, without koko becoming active.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/15-zones-on-every-drag`: pointer input through the Engine (mouse tap on the trust edge, `windowUnderCursor` over the CoreGraphics list, one observation per mouse-up, 30 Hz ⇧ reads while dragging), zone overlay panels with Plonk's fades and Reduce Motion, notices entry, and the tiling row re-read on menu open. Fix round after review 1: Engine-driven ⇧ tests, and the fake's CoreGraphics list split from Accessibility; findings 4-6 rejected, 1 recorded as a known limit. Tests: typecheck and lint exit 0; full suite `swift test` at ca81f6c exit 0 (KokoPlatformTests 116, KokoCoreTests 203, all pass). Reviews: round 1 APPROVED, round 2 APPROVED.

- 2026-11-20, owner decision after the as-built spec: the code wins. ⇧ is read from the first drag event after any press, also over the desktop or an unmanaged window; the core ignores those readings. See docs/decisions/mvp-02-scope.md.
