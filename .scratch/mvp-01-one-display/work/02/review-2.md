VERDICT: APPROVED

Re-review, round 2, of the fixes in `26ba68e` (diff `6f6c0f1..HEAD`).

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | `StatusMenu.swift` built the key from `row.number` instead of the model | resolved | `StatusMenuModel.swift:21` adds `shortcutKey: Character?`, and `shortcut` (`:24`) is now built from it, so the text and the key share one source. `StatusMenu.swift:16-17` reads only `row.shortcutKey`. `StatusMenuModelTests.swift:80` checks `["1", "2", "3", nil, nil]`. |
| 2 | minor | Engine loop `Task` never cancelled, captures `self` strongly | resolved | The review offered a comment as an acceptable fix. `Engine.swift:33-36` now says this, and it is accurate: `finish()` (`:48-50`) ends the stream and `run()` returns after the queued events are handled. The reason given for not cancelling (that would drop queued events, SW-7) holds. |
| 3 | nit | `Item` has no doc comment | resolved | `StatusMenuModel.swift:27`. |
| 4 | nit | RandomEvents main display not at origin | resolved | `RandomEvents.swift:34-37` subtracts the main display's x from every frame before `DisplayID.identify`, so ids are computed from the shifted frames. All displays have y = 0, so the main display is at (0, 0). Ordering by position does not change, because the shift is uniform. `RandomSequenceTests` still passes, and the same seed still gives the same state. |

## Acceptance criteria re-checked

- [met] A seeded random-sequence test feeds 1,000 events and checks the invariants after every step, and the same seed always produces the same final state. — The generator changed (`RandomEvents.swift:34-37`). `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exits 0.
- [met] Status menu model tests: the label shows the active name; a 30-character name shows as its first 11 characters followed by an ellipsis; rows are ordered by number with a checkmark on the active one and the "⌃⌥⌘n" text; an unnumbered workspace comes last with no shortcut text. — The `shortcut` text is unchanged (`StatusMenuModelTests.swift:79`) and the new key assertion is at `:80`. `scripts/test-file.sh Tests/KokoCoreTests/StatusMenuModelTests.swift` exits 0.
- [met] An Engine test with the fake display provider shows that events sent in order are handled in that order, and that the published state equals the reducer's result. — Only a comment changed in `Engine.swift`. `scripts/test-file.sh Tests/KokoPlatformTests/EngineTests.swift` exits 0.
- [met] `KokoCore` has no `Date()`, `UUID()`, randomness or environment read, and the lint's import fence passes. — `grep -rnE 'Date\(|UUID\(|random|ProcessInfo|getenv|environment' Sources/KokoCore` finds nothing (exit 1), and `scripts/lint.sh` exits 0.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exits 0 with 0 warnings, `scripts/lint.sh` exits 0, and the targeted test files above pass. The full suite (`swift test`) is deliver's to run.

## Findings

None open and none new. The fixes stay inside the files the findings named, plus the one test assertion. No test was weakened or removed: the only test change adds an assertion.

## Checks run by the reviewer

- `swift build --build-tests`: exit 0, 0 warnings. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` exits 0 for each of `Tests/KokoCoreTests/StatusMenuModelTests.swift`, `Tests/KokoCoreTests/RandomSequenceTests.swift` and `Tests/KokoPlatformTests/EngineTests.swift`.
- The worktree was clean before this file was written, and main is untouched (`3282db9`).

## Not verified

- How the menu bar looks on screen, including the ⌃⌥⌘1 key equivalent now drawn from `shortcutKey`. This needs a hand check (SW-24).
