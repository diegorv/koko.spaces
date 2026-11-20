# 03: Accessibility onboarding with no restart

**What to build:** on a launch without the Accessibility permission, koko shows one small setup window and a warning in the menu bar; the moment the user grants the permission, koko starts its services with no restart and shows a one-line tip on the HUD. If the permission is revoked while koko runs, the services stop and the menu says so. When macOS's own window tiling is on, the setup window and the menu say where to turn it off; Accessibility is the only permission koko ever asks for.

**Blocked by:** 02

**Status:** resolved

**Notes:**

- **Trust source** (SW-15): a protocol with a live implementation and a fake. The live one:
  - reads `AXIsProcessTrusted` at launch;
  - re-reads 250 ms after the system's accessibility distributed notification, because the notification can arrive before the value changes;
  - re-reads when koko becomes active;
  - polls every 1 s, and only while untrusted.

  Time comes from an injected clock, so tests never wait.
- **Services lifecycle** (seam 2), in the Engine: a small service protocol with start and stop. Services start on the untrusted-to-trusted edge and stop on the reverse edge. Nothing event-related exists before the first grant. This Issue registers no real service yet; later Issues register the observers, effect dispatch, hotkeys and the event tap.
- **Native-tiling detector** (SW-15) [OQ-14]: a protocol with a live implementation and a fake. The live one reads the Desktop & Dock tiling settings of macOS 15 and later (tile by dragging to a screen edge, tile while holding ⌥) at launch and when koko becomes active, and never writes them. The expected defaults keys are `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag` and `EnableTilingOptionAccelerator` in the `com.apple.WindowManager` domain, and an absent key means the option is on (both from memory; the platform check in Issue 07 confirms them). Tiling counts as on when any of these options is on.
- **Status menu model** gains the trust and tiling state:
  - untrusted: a warning glyph in the label and a first row, "Accessibility permission needed", that opens the setup window (stories 9, 19);
  - after a revocation: the row also says that windows stay parked until the permission is granted again (story 10);
  - tiling on: a row, "macOS window tiling is on…", that opens the setup window at its tiling section (story 13).
- **Setup window** (SW-17): SwiftUI content in an AppKit-owned window created by the composition root. It is shown at launch when untrusted and closes itself on the grant. Closing it by hand leaves koko in the menu bar. Its content comes from a pure setup window model of the trust and tiling state:
  - one sentence on why koko needs Accessibility (to move and park other apps' windows);
  - "Open System Settings", which deep-links into Privacy & Security, Accessibility;
  - "Reveal koko.spaces in Finder";
  - "Reset entry…", which asks for confirmation and then resets only koko's own Accessibility entry, through a small resetter protocol with a fake. Nothing resets it automatically (story 7);
  - while tiling is on: one sentence on why macOS's tiling fights koko's zones, and where to turn it off (System Settings > Desktop & Dock, the window tiling options). koko never changes the setting.
- **HUD**: Plonk's HUD, trimmed to text only, fading by itself. It is a main-actor class injected through the composition root, with no shared singleton (SW-16, SW-44, notices updated). On the grant edge it shows "Drag a window to see zones. Hold ⇧ to place it freely." (story 12).

**User stories:** 5, 6, 7, 8, 9, 10, 11, 12, 13, 19.
**Glossary:** setup window, trust source, service, native tiling, HUD, status menu model, Engine.
**Rules:** SW-3, SW-9, SW-11, SW-15, SW-16, SW-17, SW-18, SW-22, SW-24, SW-28, SW-37, SW-44.

- [x] Engine tests with a fake trust source and fake services: no service starts while untrusted; services start exactly once on the grant edge; they stop on revocation and start again on a second grant.
- [x] Trust source tests with an injected clock: the poll runs every 1 s only while untrusted and stops once trusted; a system notification leads to exactly one re-read 250 ms later.
- [x] Status menu model tests: untrusted shows the warning glyph and the "Accessibility permission needed" row first; after a revocation that row also says windows stay parked until it is granted; trusted shows neither; the tiling row shows only while the fake detector reports tiling on.
- [x] Setup window model tests: the tiling section is present only while tiling is on, and the Accessibility section only while untrusted.
- [x] Native-tiling detector tests over a fake defaults reader: all three options off reads as off; any one on, or an absent key, reads as on.
- [x] A test with a fake resetter: the reset runs only after the confirmation is answered yes, and cancelling calls nothing. A search of the sources finds exactly one call site of the resetter, behind that confirmation.
- [x] An Engine test with a fake HUD shows the grant edge produces exactly one announcement with the tip's exact text.
- [x] The HUD copy starts with its source comment and the notices file is updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-17, branch `issue/03-accessibility-onboarding`: trust source (1 s poll while untrusted, 250 ms re-read on the system notification, delivered immediately), Engine starts services on the grant edge and stops them on revocation, grant tip on the HUD, status menu and setup window show the Accessibility and native-tiling states, confirmed permission reset. Fix round after review 1: notification observer uses `.deliverImmediately`, HUD assertions on revoke and re-grant, `ScheduledCall` in its own file, notices list every ported test, trust edges logged, Issue 07 tiling check. Deliver fix: release-gate step 17 uses `log stream --level info`. Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0; full `swift test` passed (96 tests in 19 suites, exit 0). Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED.

- 2026-11-20, owner decision after the as-built spec: the code wins. The tiling row opens the whole setup window, the same as the Accessibility row; it does not jump to the tiling section. The model comment now says so. See docs/decisions/mvp-02-scope.md.
