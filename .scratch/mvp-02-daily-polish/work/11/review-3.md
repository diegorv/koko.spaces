VERDICT: APPROVED

Re-review, round 3, of the fixes in `cb97150..HEAD` (e258adf) on branch `issue/11-hotkeys-are-read-from-settings-json`, against `.scratch/mvp-02-daily-polish/work/11/review-2.md` and `.scratch/mvp-02-daily-polish/issues/11-hotkeys-are-read-from-settings-json.md`.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | nit | resolved | `Tests/KokoPlatformTests/LiveSettingsFileTests.swift:132` now asserts `SettingsCodec.decodeReportingHotkeys(Data(contentsOf: settingsURL)).hotkeysError == nil`. `decodeReportingHotkeys` (`Sources/KokoCore/Settings/SettingsCodec.swift:36`) decodes the `hotkeys` entry on its own and reports why it fails, so the test would now fail if `save` kept the file's `{"back": {"key": "F1"}}` entry. The diff adds one line and changes or removes nothing else; the two existing assertions are kept. |

## Acceptance criteria re-checked

- [met] Test first (SW-20): default bindings equal today's table; decoding custom families and singles; invalid sets fall back to defaults. — The fix only strengthens the save-over-a-bad-hotkey test, which is part of the fallback coverage. `LiveSettingsFileTests` passes (14 tests).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 `warning:` lines and `scripts/lint.sh` exit 0, both run by this review. `scripts/test-file.sh Tests/KokoPlatformTests/LiveSettingsFileTests.swift` exit 0. The full suite is deliver's to run.

## Findings

None open or new.

## Checks run by this review

- `swift build --build-tests`: exit 0, no warnings. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/LiveSettingsFileTests.swift`: exit 0, 14 tests passed.
- Scope: `cb97150..HEAD` touches only that test file and the review record (`review-2.md`'s Resolution). No source change, no scope creep, no test weakened.
- Not verified: the new assertion was not watched failing against a reverted `save`; its failure mode is shown by `SettingsCodecTests`, where a bad hotkeys entry reports a non-nil `hotkeysError`.
