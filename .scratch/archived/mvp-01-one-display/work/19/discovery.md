# Issue 19 discovery

Repeats the seam pattern of Issue 03 (work/03: `TrustSource`, `AccessibilityEntryResetter` with live and fake) and the status menu model rows of Issue 03/06. Only what differs is listed. New files unless a line is given.

## Files
- Core: `StatusMenu/LoginItemStatus.swift`, the status macOS reports, as `enabled`, `notRegistered`, `requiresApproval`.
- Core: `StatusMenu/StatusMenuModel.swift:30-39,59-83`: `init` gains `loginItem: LoginItemStatus`; items gain `.launchAtLogin(isChecked:)` (ticked only for `enabled`) and `.loginItemApproval` (only for `requiresApproval`), both after the workspaces and before `.quit` (story 17 order).
- Platform `LoginItem/`:
  - `LoginItemService.swift`: the seam (SW-15): `status`, `register() throws`, `unregister() throws`, `openLoginItemsSettings()`.
  - `LiveLoginItemService.swift`: `SMAppService.mainApp`; `notFound` and unknown future cases read as `notRegistered`.
  - `LaunchAtLogin.swift`: `@Observable` main-actor holder of the last status read. Reads it at init and when koko becomes active; `setEnabled(_:)` registers or unregisters once, logs a failure, then re-reads. It never registers on its own.
- App: `StatusMenu.swift:13-38` draws the checkbox (a binding to `setEnabled`) and the approval row; `StatusMenuLabel.swift:11` passes the status; `KokoSpacesApp.swift:16-36` builds `LaunchAtLogin(service: LiveLoginItemService())` (SW-16).
- Tests: `StatusMenuModelTests` (existing item lists gain the unticked checkbox; new table over the three statuses); `KokoPlatformTests/LaunchAtLoginTests.swift` with `Support/FakeLoginItemService.swift`.

## Plan (one commit per step, test first)
1. `LoginItemStatus` + model rows + model tests.
2. Seam, fake, `LaunchAtLogin` + tests (fresh launch calls neither; tick registers once; untick unregisters once; the model mirrors each fake status; a failed call keeps the status macOS reports; activation re-reads).
3. Live service, menu view and composition root.

## Prior art
`StatusMenuModelTests` (`@Test(arguments:)` over trust), `AccessibilityEntryResetterTests` + `FakeAccessibilityEntryResetter` (counting fake), `LiveNativeTilingDetectorTests` (activation through an injected `NotificationCenter`).

## Defaults taken
- Approval row text: "Waiting for approval in System Settings…"; it calls `SMAppService.openSystemSettingsLoginItems()`. Checkbox text: "Launch at login".
- Ticking the checkbox while approval is pending registers again (the box is unticked, so a click means "turn on").
- Status is re-read at launch, after each tick or untick, and on `NSApplication.didBecomeActiveNotification` (the tiling detector's trigger), not on a timer.
- No code copied: Plonk's `AppDelegate+Login.swift` is the same idea in a different shape, so no notice is added.

## Risks
- `register()` throws when koko runs unbundled (`swift run`); the box then stays unticked. Real registration, the approval flow and launch after login are verified by hand (SW-24, release gate 16).
- A menu-bar agent may not become active when its menu opens, so a change made in System Settings shows after the next activation or tick, not instantly.
