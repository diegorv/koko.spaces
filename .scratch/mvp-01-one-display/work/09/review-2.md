VERDICT: APPROVED

Re-review, round 2, of the fix commit 6195d69 (`git diff f12fd1a..HEAD`) on branch issue/09-runtime-state-survives-relaunch.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Sources/KokoSpaces/KokoSpacesMain.swift:12` defines `static let bundleID = Bundle.main.bundleIdentifier ?? "dev.diegorv.koko-spaces"`; `main()` passes it to `LiveInstanceDetector(bundleID:)` (line 15), and `KokoSpacesApp.init` (`Sources/KokoSpaces/KokoSpacesApp.swift:21`) uses the same value for the runtime-state file and the TCC resetter. `LiveInstanceDetector.bundleID` is now a non-optional `String` and the `guard let … return false` is gone, so an unbundled copy queries `NSRunningApplication` for the installed id and, finding it (its own pid is excluded), hands over. `grep` finds no other `bundleIdentifier ??` fallback in `Sources`. No unit test covers the live detector (it wraps `NSRunningApplication`); the fake-detector path stays covered by `SingleInstanceTests` (2 pass). Acceptable for a minor finding on a live adapter. |
| 2 | minor | rejection stands | Spec line 336 and `GLOSSARY.md` name the kernel boot time as the boot-session source, so changing it to `kern.bootsessionuuid` is a spec change outside this Issue. The drift itself was never reproduced (round 1 called it a risk). The question is carried to the user in the deliver report. |
| 3 | nit | resolved | `Tests/KokoCoreTests/RuntimeStateCodecTests.swift:201-223`: step 1 renames `title` to `name` and removes `title`; step 2 sets `cleanShutdown` only when every workspace has a `String` `name`. In reverse order step 2 sees no names and writes `false`, so `#expect(decoded.cleanShutdown)` fails (the fixture's `cleanShutdown` is the default `false`, and step 2 overwrites it either way). The new test at line 240 starts at `schemaVersion` 2, so `migrations[(version - 1)...]` (`RuntimeStateCodec.swift:41`) runs only step 2; running step 1 too would drop every `name` and fail decoding. The original test is kept, not weakened: 10 tests became 11. |
| 4 | nit | resolved | `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:76-84`: one `log(_:_:)` helper, used at all three former call sites (lines 20, 24, 71), logs the message, the error type and the `NSError` code as `.public` and the error itself as `.private`. |

## Acceptance criteria re-checked

- [met] Codec tests: a state with two workspaces, members, both placement kinds, two display configurations and a parked window round-trips through JSON to an equal value; the JSON has a top-level `schemaVersion` and sorted keys; every dictionary in it is a JSON object with string keys, and no `_0` key appears; an unknown extra field is ignored; a missing optional field decodes to its default; the drag state is absent from the JSON. — the fix touches only the migration tests in `Tests/KokoCoreTests/RuntimeStateCodecTests.swift`; the round-trip, key, unknown-field, default and drag tests are unchanged; `scripts/test-file.sh Tests/KokoCoreTests/RuntimeStateCodecTests.swift` exit 0, 11 tests pass.
- [met] Engine tests with the in-memory file and an injected clock: a membership change is written once per event; a title-only change is written once after the debounce, and at once on quit and on screen lock; quit writes the clean-shutdown flag as true. — only the logging in `Engine+RuntimeState.swift` changed, not the write logic; `scripts/test-file.sh Tests/KokoPlatformTests/EngineRuntimeStateTests.swift` exit 0, 9 tests pass.
- [met] The single-instance check runs before the runtime state is read: a launch test with a fake instance detector shows that with another instance present nothing is read and the launch ends. — `KokoSpacesMain.main()` still runs `SingleInstance.launch` before `KokoSpacesApp.main()`; `scripts/test-file.sh Tests/KokoPlatformTests/SingleInstanceTests.swift` exit 0, 2 tests pass.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with no `warning:` lines, `scripts/lint.sh` exit 0; the targeted test files above plus `Tests/KokoPlatformTests/LiveRuntimeStateFileTests.swift` (4) exit 0. The full suite (`swift test`) is deliver's to run.

## Findings

None open or new.

## Other checks

- Regressions and scope: the fix commit touches only the four source/test files named by findings 1, 3 and 4 plus `review.md`'s Resolution. No test was deleted or weakened.
- Behavior note, not a finding: an unbundled `swift run` copy started while the installed koko is not running still uses the installed copy's `state.json`. Only one copy runs at a time then, so this is the intended outcome of the fix (one id), not two managers on one file.
- Not verified: a real unbundled or bundled second copy handing over to a running one (release gate), and `kern.boottime` behavior on a wall-clock step.
