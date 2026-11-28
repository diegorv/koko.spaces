VERDICT: CHANGES_REQUESTED

## Acceptance criteria

- [met] Persist a desk, change a connected display's resolution while stopped, and relaunch with unchanged physical frames; free windows receive proportional mapping and zoned windows receive new zone frames. — The Engine fixture starts from persisted bytes and checks the physical free and zoned frames after the offline resize.
- [met] Verify launch effects through a fake window system, then subsequent observations, persistence round-trip and another launch/switch. State-only frame assertions are insufficient. — The two cases observe the restored geometry, decode the saved state, launch again, switch away and switch back.
- [not met] Compute final launch restores consistently with first-variant selection and settings adoption; no duplicate/obsolete restore overrides the final arrangement. — The one-display variant control passes. The two-display probe in finding 1 produces two restores for one member during the same launch.
- [met] Preserve ordinary shown-window positions on unchanged-display relaunch, hidden-workspace parking, membership, rescue and bar constraints. — The ordinary relaunch, switch and display-change suites preserve shown positions on unchanged displays, workspace membership, hidden parking and rescue. Native frames use the existing bar-clamped geometry.
- [met] Keep minimized, hidden-app and fullscreen windows left alone, and retain accordion restoration behavior. — The shared desk assertion checks isLeftAlone and computes zone frames using the existing accordion layout. Relaunch and accordion suites passed.
- [met] Add failing free and ordinary-zoned regressions that cannot be masked by a variant reset independently generating a restore. — The ordinary free and zoned fixtures use the first variant throughout. Each asserts the exact fake window-system operation and physical frame.

## Findings

1. **Major** — `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:102`. The launch removes variant-restored keys from the resized-display set, but `assertDesk` can still emit another restore when the tracked display differs from the workspace's display. I reduced the primary display width from 1512 to 800 while stopped, keeping window 11 at x=900 and moving the adjacent display origin to 800. Relaunch selected the edited first variant. The original physical frame is now on the adjacent display. The production reducer returned two restores for window 11. Ensure a variant restore records its final display or consolidate final restores by target while updating tracked display state. Cover this exact two-display transition, the final frame and the member's display. The temporary test `/tmp/KokoAuditResizeReviewTests.swift` used the regular core fixtures. Its transcript is `/tmp/koko16-review-probe.log`.

## Verification

Reviewed `09046762` against `ece31bec`. Relay had no receipts for the rebased source tree. I ran eleven targeted suites covering relaunch, workspace switching, display changes, accordion layout, Engine display handling, observation and dispatch. All 177 tests passed (60 platform and 117 core). The targeted command log is `/tmp/koko-16-18-20-review-tests.log`. Configured Swift build with tests and lint passed, recorded in `/tmp/koko-16-18-20-review-build.log`. `git diff --check` passed. Full-suite verification belongs to delivery. The owner still needs to run koko-01 and the offline-resolution hand check.
