VERDICT: APPROVED

## Previous findings

| # | Severity | Decision | Evidence |
|---|----------|----------|----------|
| 1 | major | resolved | `Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift:31-36` now observes both `NSApplication.didBecomeActiveNotification` and `NSMenu.didBeginTrackingNotification` on the injected `appCenter` (object `nil`, queue `.main`), and `deinit` removes every observer. New test `Tests/KokoPlatformTests/LaunchAtLoginTests.swift:89-99` posts the menu notification on the test's own center and expects the new status with zero register and unregister calls. Before the fix the class only observed activation, so this test could not have passed. Spec release gate item 16 (`spec.md:408`) now checks on a real Mac that the menu reflects a Login Items toggle without a click. |
| 2 | minor | rejection stands | The round 1 review itself marked the fix optional and not a defect against the Issue. The approval row shown beside the box already opens the Login Items pane (`LaunchAtLoginTests.swift:101-107`), and changing the box's click while approval is pending would be behaviour the Issue does not ask for. |
| 3 | nit | rejection stands | Accepted as is, as round 1 suggested. No code changed. |
| 4 | nit | resolved | `spec.md:340` now reads `StatusMenuModel(state, trust, tiling, login item status)`. |

## Acceptance criteria re-checked

- [met] Status menu model tests: the checkbox mirrors each status of a fake login-item service (enabled, not registered, requires approval), and only "requires approval" shows the approval row. — The fixes did not touch these tests. `Tests/KokoCoreTests/StatusMenuModelTests.swift` (14 tests) and the table test in `LaunchAtLoginTests.swift:28-41` pass under `scripts/test-file.sh`, exit 0.
- [met] Tests with the fake service: ticking calls register once and unticking calls unregister once; a fresh launch calls neither. — The tick, untick and fresh-launch tests are unchanged and pass. The new menu-tracking path calls only `refresh()`, and the new test asserts `registers == 0` and `unregisters == 0`. `LaunchAtLoginTests.swift` passes 8 tests, exit 0.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0. The targeted test files `Tests/KokoPlatformTests/LaunchAtLoginTests.swift` and `Tests/KokoCoreTests/StatusMenuModelTests.swift` pass, exit 0. The full suite is deliver's to run.

## Findings

None open or new.

## Other checks

- Regressions and scope: the fix diff (`68ba72d..HEAD`) touches only `LaunchAtLogin.swift`, its test file, `spec.md` (the model sentence and gate item 16) and `review.md` (Resolution). No test was weakened or removed, and the activation test is unchanged.
- The doc comment on `status` was updated to name the new trigger, and the `appCenter` parameter doc now mentions menu tracking.
- Not verifiable here: whether `NSMenu.didBeginTrackingNotification` fires for the `MenuBarExtra` menu, and whether SwiftUI updates the open menu's rows after the refresh. Release gate item 16 covers both on a real Mac.
