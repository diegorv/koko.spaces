VERDICT: APPROVED

## Acceptance criteria

- [met] Status menu model tests: "Settings…" present, launch at login gone from the menu. — `Tests/KokoCoreTests/StatusMenuModelTests.swift` "after the Delete submenu comes Settings… with ⌘, and launch at login is not in the menu" asserts the tail after Delete is exactly `[.settings, .debug, .quit]`, the title "Settings…" and the shortcut "⌘," / ","; every full-list test (launched, five workspaces, untrusted, tiling, unavailable hotkey) now ends `.settings, .debug, .quit`. `StatusMenuModel.Item` no longer has `.launchAtLogin` / `.loginItemApproval` and the init no longer takes `loginItem:` (`Sources/KokoCore/StatusMenu/StatusMenuModel.swift:73-74,145-146,191`), so the menu cannot draw them. `scripts/test-file.sh Tests/KokoCoreTests/StatusMenuModelTests.swift`: exit 0, 26 tests passed.
- [met] The launch-at-login tests pass against the new place. — `Tests/KokoPlatformTests/LaunchAtLoginTests.swift:27-41` "the Settings window mirrors each status the service reports" drives `LaunchAtLogin` with the fake service and checks `SettingsWindowModel.items` for all three statuses; the refused register/unregister tests are unchanged. `SettingsWindowView.swift:18-25` draws the checkbox from `SettingsWindowModel` and `launchAtLogin.status`. `scripts/test-file.sh Tests/KokoPlatformTests/LaunchAtLoginTests.swift`: exit 0, 8 tests; `SettingsWindowModelTests`: exit 0, 3 tests.
- [not met] Manual check after install: open Settings from the menu, toggle launch at login, read the version. — Owner's hand check after install (SW-24); not done by build or review. Nothing in the code blocks it: `KokoSpacesApp.swift:75-77` wires the controller with `Bundle.main.infoDictionary`, and `Bundle/Info.plist` carries `CFBundleShortVersionString` 0.1.0 and `CFBundleVersion` 1 (pinned by `AppVersionTests` "the app bundle's Info.plist carries both keys"), so the footer should read "Version 0.1.0 (1)".
- [met] The typecheck check and the full suite pass. — Typecheck run by this review: `swift build --build-tests` exit 0 (0 warnings), `scripts/lint.sh` exit 0. Targeted test files all exit 0 (list below). The full suite is deliver's to run.

## Findings

1. minor — `Sources/KokoSpaces/SettingsWindowView.swift:20-22` — In the menu, a click closed the menu, so a refused register was redrawn on the next open. In a window that stays open, the box only snaps back if SwiftUI resets the AppKit checkbox when the binding's value stays `false`. No test covers the view, and `LaunchAtLoginTests` checks only `status`. Fix: add one line to the owner's manual check: run unbundled (`swift run`, where register is refused), open Settings, tick the box, and confirm it stays unticked. If it stays ticked, force a redraw after `setEnabled`.
2. minor — `docs/spec/menu-bar-and-login.md:93-110`, `docs/spec/permissions-and-setup.md:79` — The as-built spec still puts the Launch at login checkbox in the menu ("After a separator, a 'Launch at login' checkbox…"; "Rename, Launch at login and Quit stay enabled"). No MVP 02 Issue has refreshed `docs/spec/` so far (`git log main -- docs/spec` ends at the MVP 01 snapshot), and no criterion asks for it, so this does not block. Fix: note it in the ledger for the end-of-MVP spec refresh.
3. nit — `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:108-109` — The comment says ⌘, "works while the menu is open". The build report says this was not checked, so the comment states unverified behaviour as fact. Fix: confirm it in the manual check, or reword the comment as the intent.
4. nit — `GLOSSARY.md:253-255` — The "Settings window" entry lists what the window holds today (the checkbox and the footer). It goes stale as soon as Issues 13 and 14 add sections. Fix: define the term by its role ("the window with koko's settings, opened by Settings… (⌘,)") and leave its contents to the spec.
5. nit — `Sources/KokoSpaces/SettingsWindowController.swift:37` — koko has no main menu, so ⌘W does not close the Settings window (the setup window has the same gap). This is outside this Issue. Fix: none now. Mention it if the owner finds it awkward during the hand check.

## Other checks

- Test files this verdict rests on, each run with `scripts/test-file.sh`, all exit 0: `Tests/KokoCoreTests/StatusMenuModelTests.swift` (26), `Tests/KokoCoreTests/SettingsWindowModelTests.swift` (3), `Tests/KokoCoreTests/AppVersionTests.swift` (4), `Tests/KokoPlatformTests/LaunchAtLoginTests.swift` (8), `Tests/KokoPlatformTests/EngineMenuTests.swift` (2), `Tests/KokoPlatformTests/EngineRuntimeStateTests.swift` (9), `Tests/KokoPlatformTests/LiveNativeTilingDetectorTests.swift` (6), `Tests/KokoPlatformTests/EngineRandomSequenceTests.swift` (3; it uses the changed `Support/RandomEngineRun.swift`).
- Typecheck: `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0.
- Issue notes: the window is one `NSWindow`, made on first use, reused, centred only once, with `isReleasedWhenClosed = false`, and brought front with `NSApp.activate()` plus `orderFrontRegardless` (as the setup window does, SW-17). The version comes from Info.plist. No empty sections are built. The checkbox still reads `LaunchAtLogin.status`, which refreshes on activation and on menu tracking.
- Scope: moving `LoginItemStatus.swift` from `StatusMenu/` to `SettingsWindow/` is a rename with no content change and follows the item's new owner. Nothing else is outside the Issue.
- Not verified: how the window looks (whether a grouped `Form` under `.fixedSize(vertical:)` sizes correctly), whether it comes to the front, and multi-display placement. These are hand checks.

## Resolution

1. Fixed: the Issue's notes add the manual-check details: run unbundled (`swift run`), tick Launch at login, confirm the box stays unticked (else force a redraw after `setEnabled`).
2. Not changed here: the ledger is the main session's to write. Passed on in the deliver report so the main session records it for the end-of-MVP `docs/spec/` refresh.
3. Fixed: the `settingsShortcut` comment now states the intent; the Issue's manual-check details add "confirm ⌘, opens Settings while the status menu is open".
4. Fixed: the GLOSSARY "Settings window" entry defines the term by its role, not its contents.
5. No change, as the review says: outside this Issue.
