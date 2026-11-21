VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:58-64`: the `catch` around the `.bad` removal and the move now returns `UserSettings()` before `write`, so `settings.json` keeps its bytes. Test `a corrupt file that cannot be set aside is left as it is` (`Tests/KokoPlatformTests/LiveSettingsFileTests.swift:92-108`) makes `removeItem` fail with a read-only `settings.json.bad` folder holding a file, then checks the returned settings and that `settings.json` still holds `not json`. Without the `return`, `write` would overwrite the writable `settings.json`, so the test exercises the fix. Passes. The doc comment was updated to match (`:52-54`). |
| 2 | nit | rejection stands | No change was asked for. The synchronous load is still documented at `LiveSettingsFile.swift:29-30`. |
| 3 | nit | resolved | Test `with no file and a folder that cannot be written the copied settings are still returned` (`LiveSettingsFileTests.swift:110-122`): with a read-only folder, the copied inset 40 is returned and no file exists. Passes. |
| 4 | nit | rejection stands | The fix belongs outside this repo (dotfiles' sketchybar spec and setup, `scripts/smoke/zones.py` assumption). The Resolution records it for the owner. |

## Acceptance criteria re-checked

- [met] Test first (SW-20): codec round trip; a missing file plus defaults values yields settings with those values; a missing file without defaults yields the built-in defaults; a corrupt file is moved to `.bad` and defaults are used. — The fix keeps the corrupt-file path: `a corrupt file is set aside as bad and the built-in settings replace it, without the defaults keys` still passes unchanged. The new test adds the case where the move fails. `scripts/test-file.sh Tests/KokoPlatformTests/LiveSettingsFileTests.swift` exit 0, 7 tests. No test was weakened or deleted (`git diff 0b025be..HEAD -- Tests` adds lines only).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, `scripts/lint.sh` exit 0, and the touched test file passes (above). The full suite (`swift test`) is deliver's to run.

## Findings

No open or new findings.

- Regressions: none found. The change is one `return` plus a comment, and it only affects the path where removing the old `.bad` copy or the move throws. If the removal succeeds and the move then fails, the older `.bad` copy is gone but `settings.json` survives, so nothing current is lost.
- Scope: the fix commit (17cda2b) touches only `LiveSettingsFile.swift`, its test file and this Issue's review record.
- The new tests rely on POSIX permissions; this run was not root (uid 501), so the permission failures are real here. Run as root, they would not exercise the failure paths.

## Checks run

- `swift build --build-tests`: exit 0, 0 warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/LiveSettingsFileTests.swift`: exit 0, 7 tests passed.
- Not run: the full suite (deliver's job) and the real-launch SW-24 check.
