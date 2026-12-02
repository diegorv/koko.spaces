# Bug audit 2026-12-02

A read-only audit of koko at `de420a071cd5cb47e8f3e2b97abc44d03738309b`, run from the dotfiles repo when koko became the owner's default window manager in place of AeroSpace. It covered the reducer (switching, windows coming and going), the Engine, displays, zones and drag, the CLI and socket, accessibility, persistence, concurrency, hotkeys and panels, the test suites and CI, and the bar bridge with the dotfiles' sketchybar-v2.

Method: per area, one agent read the code and specs and reported findings with a trigger and file:line evidence; a second agent tried to refute each one by reading the code again. Nothing was built, run or reproduced live: every finding is from reading code, and "confirmed" means the second reading traced the trigger through the code. Findings already covered by `bug-audit-2026-11-30`, `bug-audit-2026-12-01` or another open Issue were not filed again.

The owner decided on 2026-12-02 to file the tickets below as `needs-triage`.

## Filed

| Issue | Finding |
|---|---|
| [01](issues/01-coalesce-window-scans.md) | Every scan trigger cancels the scan in flight, so one hung app plus steady clicking starves every observation |
| [02](issues/02-relaunch-after-a-crash.md) | After a crash nothing restarts koko, so hidden workspaces' windows stay parked |
| [03](issues/03-ci-runs-the-e2e-native-and-drift-checks.md) | CI never builds the e2e native helpers (the kh selftest is skipped), and the e2e drift guard skips Swift-only changes |
| [04](issues/04-name-prompt-blocks-bring-in.md) | ⌘Tab during the new-workspace name prompt pulls a hidden workspace's window in, and Cancel drops it elsewhere |
| [05](issues/05-back-after-move-or-swap.md) | ⌃⌥⌘B does nothing after a move or swap leaves a display's previous equal to what it shows |
| [06](issues/06-panels-below-the-bar-inset.md) | The HUD and the build mode panel ignore `barTopInset` and cover the bar |
| [07](issues/07-accordion-inner-edge-resize.md) | Resizing an accordion window by its inner edge moves the divider by the accordion offset |
| [08](issues/08-blocked-socket-is-not-not-running.md) | A socket the CLI cannot reach is reported as "koko is not running", with the stale state file and exit 0 |
| [09](issues/09-test-the-switch-url-trust-gate.md) | The switch URL's trust check is the only guard and has no test |
| [10](issues/10-spec-drift-from-the-audit.md) | Spec, skill and comment lines that no longer match the code |

## Added to existing Issues

- `bug-audit-2026-12-01/issues/05-preserve-unedited-profile-data.md`: every settings write, not only the profiles list, rewrites untouched entries from the sanitized decode.
- `late-first-window/issues/01-a-running-apps-first-window-is-not-tracked.md`: the AX notification registrations whose failures are dropped and never retried, found separately by the engine, accessibility and concurrency areas.

## Plausible, not filed

The second reading found the code supports these, but one link depends on runtime behaviour nobody checked. File one when it shows up on the desk.

- A type error in `focusBorderColor`, `focusBorderWidth`, `barTopInset` or `templates` sets the whole `settings.json` aside, losing profiles, rules and hotkeys (`Sources/KokoCore/Settings/UserSettings+Codable.swift:21`). The set-aside is the documented policy; the finding is that four fields do not degrade on their own as the others do.
- A `state.json` set aside (a schema bump or a downgrade) leaves no visible sign, and the first-launch variants write then prunes numbers 2 to 9 from `settings.json` (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:20`).
- Unplugging the left of two monitors with the same UUID puts its workspace on the right one (`Sources/KokoCore/Displays/DisplayID.swift:28`).
- After an unplug and replug, hidden workspaces treat the built-in display as theirs, so a bar pill opens them there (`Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:130`).
- A changed `barTopInset` is not applied to zoned windows at relaunch, though Settings says it applies after a relaunch (`Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:152`).
- A window that fails the eligibility rule in its first 5 s stays unmanaged until koko restarts (`Sources/KokoCore/Eligibility/Eligibility.swift:35`); related to `late-first-window` 01.
- A running app without a Dock icon counts as a gone process for waiting places (`Sources/KokoCore/Workspace/WorkspaceState+WaitingPlaces.swift:66`).
- Windows an app restores minimized or hidden never fill their waiting place (`Sources/KokoCore/Workspace/WorkspaceState+Fill.swift:139`).
- The HUD has no width cap, so a long one-line announcement runs off screen (`Sources/KokoPlatform/HUD/LiveHUD.swift:42`).
- The Debug menu's "Register hotkeys" probe cannot work beside the live HotkeyService and can take build mode's Esc (`Sources/KokoPlatform/Debug/DebugProbes.swift:51`).
- Reading one window takes a chain of sequential AX round trips, so a busy app with many windows misses the 3 s deadline (`Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:25`).
- koko's own parks and restores trigger full rescans whose reads can queue ahead of a switch's remaining moves (`Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:71`).
- Test gaps: catalogue scenarios with no file, and a run that skips them reports PASS (`e2e/src/catalogue.ts:38`); the Retina HUD crash fix has no regression test (`Sources/KokoPlatform/HUD/LiveHUD.swift:42`); unbounded `waitUntil` helpers ignore cancellation, so `.timeLimit` cannot stop a hung test (`Tests/KokoPlatformTests/EngineObservingTests.swift:190`); a mouse tap refused at grant time is untested (`Sources/KokoPlatform/Pointer/PointerService.swift:95`).

## Refuted

- The fill gate blocking fills in build mode: documented (apps-come-back spec, `windows-come-and-go.md:40`).
- A hotkey another app held at launch never being retried: no realistic path in the code.
- Wall-clock thresholds and pinned random seeds in the suites: within what the tests need.
