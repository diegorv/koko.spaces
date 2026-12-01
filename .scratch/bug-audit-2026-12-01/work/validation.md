# Validation ledger

Baseline: `8a893529923ce3ef7d343f73a1893a4cae272249`, 2026-12-01. Swift 6.4.2, macOS arm64 target 26.0; Bun 1.4.5. All tests used existing unit-test seams, synthetic inputs, disposable processes or temporary files. No live E2E, app install, desk mutation, production settings change or remote release was performed.

## Existing test suites

| Command | Observed result |
| --- | --- |
| `swift test` | Exit 0: 593 platform tests in 54 suites, and 1,689 core tests in 104 suites. Total 2,282 passed. |
| `cd e2e && bun test` | Exit 0: 618 passed, 0 failed, 5,261 assertions across 52 files. |
| Additional invariant exploration | 100 deterministic seeds × 300 generated events; no normal-input invariant violation. See the invariant lane report for its separate damaged-input case. |

Ticket numbers below follow the owner-requested practical-risk order. The underlying reproduction results are unchanged.

## New regression evidence

These tests assert the intended safe behavior and intentionally fail on the audited revision. The evidence is a bug reproduction, not a failing existing product test. Audit Swift files were temporarily staged in the matching test targets, run together with `swift test --filter Audit`, and removed unchanged. Their sources are retained in `repros/`. The [full focused output](evidence/swift-repros.log) contains eight failed tests; seven support primary tickets and the scan-starvation case is retained as lower priority.

| Ticket | Reproduction / observed result |
| --- | --- |
| 01 | `AuditShownAtParkOnQuitTests`: Quit emits no restoration for a window independently observed at its park point. |
| 02 | `AuditLateAXRecoveryTests`: zero extra scans after recovery; the returned window joins workspace 1 instead of 3 after waiting-place expiry. |
| 03 | `AuditDisplayLateNameTests`: expected saved workspace 3, actual 2, both on live desk and in saved arrangement after Quit. |
| 04 | `python3 tmp/audit-2026-12-01/trust-probe/run.py`: both live isolated launch gates print admitted=1; exit 1. See single-instance-verified.log. |
| 05 | Production LiveSettingsFile probe: profiles before 2, after border change 0; active profile absent, backup false; exit 1. See settings-field-verified.log. |
| 06 | `ruby tmp/audit-2026-12-01/ci-release-check.rb`: main admitted as expected; fixture branch also admitted unexpectedly; exit 1. This checks the actual YAML predicate offline, not a remote publish. |
| 07 | `AuditEngineLockedLaunchTests`: member dictionary becomes empty; later observation does not preserve original membership. Independent reducer/codec probe also covered a display-less observation and a complete-list control. |
| 08 | `AuditUIReplaceConfirmationTests`: profile B’s saved variant becomes Writing after confirming profile A. |
| 09 | `AuditVariantConfirmationTests`: Production is absent after confirmation for Personal. |
| 10 | `AuditRenumberDurabilityTests`: both rule owner and preferred-display owner differ from the original Work workspace after restart. |
| 11 | `bun tmp/audit-2026-12-01/drivers-inventory-repro.ts`: created 42 but registered and closed owner window 41; exit 1. Complementary oracle fixture reports PASS/exit 0 for the same moved owner window that a healthy inventory reports FAIL/exit 1. Both combined in one ticket. |
| 12 | `bun tmp/audit-2026-12-01/e2e-owner-inventory.ts`: healthy process inventory detects exit; failed inventory reports PASS with “none listed running”; regression exit 1. |
| 13 | `bun test tmp/audit-2026-12-01/recovery-manifest.test.ts`: retry=1, manual=1, pending=true, ownerSettingsActive=false; exit 1. |
| 14 | `MirrorPendingOwnerIsolation.swift`: two failed mirror writes, clean quit, supported offline edit; wrong owner receives edit, disconnected-monitor layout absent from active runtime; exit 1. Archived originals remain recoverable. See mirror-verified.log. |

The coordinator reran the seven non-Swift-runner probes and the supported mirror probe, and inspected the focused Swift results. Independently generated evidence was cross-checked against the current source and earlier tickets. Hardware frequency, real locked-session inventories, actual AX timing and signed publication were not measured. Existing suites passing does not establish absence of bugs outside this coverage.

## Reproduction artifacts

Run `python3 .scratch/bug-audit-2026-12-01/work/reproduce.py swift` for the retained Swift fixtures, or `.../reproduce.py hermetic` for the CLI/harness/launch probes. The script stages files under the original temporary path so relative imports keep working; it refuses to replace an unrelated fixture and removes only the temporary Swift test-target copies it created. Standalone settings/mirror compilation commands are in the settings evidence report. These regressions are expected to fail until fixed. No live E2E command is part of this runner.

## E2E selection audit

The coordinator ran `--issue <absolute ticket path> --list` for all ten desk tickets, without touching the desk. Tickets 03, 09 and 08 resolve. The remaining seven correctly refuse a requested explicit catalogue row that has no implementation: 07/04/14 (`koko-01`), 10 (`presets-03`, and `displays-02` also absent), 02 (`apps-01`), 05 (`settings-01`) and 01 (`day-05`). Each ticket states this gap; no live sign-off or runnable full E2E coverage is claimed. These are catalogue commitments for eventual acceptance, not blockers to the isolated product correction. Existing tests and the audit regressions remain valid independently.
