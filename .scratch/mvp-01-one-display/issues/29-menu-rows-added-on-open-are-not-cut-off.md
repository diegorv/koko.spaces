# 29: Menu rows added on open are not cut off

**What to build:** a menu row that appears because a setting changed while the menu was closed shows its whole title. In the release gate (item 19) the row "macOS window tiling is on…" showed as "macOS wind…tiling is on…". The two rows that depend on settings outside koko, that one and "Waiting for approval in System Settings…" (the longest title in the menu), are re-read when the menu starts tracking (`NSMenu.didBeginTrackingNotification`), a workaround from the platform check because a menu-bar agent is not activated when its menu opens. By then the menu has its width, and the row inserted afterwards is cut.

**Files:** Sources/KokoPlatform/NativeTiling/LiveNativeTilingDetector.swift, Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Sources/KokoSpaces/StatusMenu.swift, Tests/KokoPlatformTests/LiveNativeTilingDetectorTests.swift, Tests/KokoPlatformTests/LaunchAtLoginTests.swift

**Blocked by:** none

**Status:** wontfix

**Notes:**

- Seen in the release gate on 2026-11-18 with macOS tiling turned on while the menu was closed. Cause found by the MVP 01b architecture analysis: LiveNativeTilingDetector.swift:3-7 and :37-41, LaunchAtLogin.swift:15-19 and :32-36, StatusMenuModel.swift:97, :119, :165 and :185.
- **Decision needed before it runs** (why it is `needs-triage`):
  - Option A (smaller): keep `MenuBarExtra` and make both readings current before the menu opens: watch the window-tiling preferences for changes, and poll the login item status on a slow timer while the menu is closed. Unverified: whether a change to another app's preferences reaches koko, and how cheap the status read is.
  - Option B (larger): replace `MenuBarExtra` with an `NSStatusItem` and an `NSMenu` built from `StatusMenuModel`, whose `menuNeedsUpdate(_:)` re-reads both before layout. SW-17 allows this "only for a concrete need"; this is one.
- Whichever option: a test of the reader that a change made while the menu is closed is read before the next opening, and a hand check by the main session after delivery (turn tiling on with the menu closed, open the menu, the row shows in full).

**Rules:** SW-17, SW-22, SW-24.

- [ ] The option is chosen and recorded under Comments before the build starts.
- [ ] A test shows the reading is current before the menu opens.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, owner: deferred. A cosmetic corner case (only when one of the two settings changes while the menu is closed); revisit with MVP 05 (polish), where a move to `NSStatusItem` may come for other reasons. Do not run it before then.
- 2026-11-19, wontfix (owner's decision): not to be built, not even with MVP 05. A row added while the menu was closed may show cut off.
