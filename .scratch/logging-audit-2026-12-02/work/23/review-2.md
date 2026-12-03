VERDICT: APPROVED

Re-review round 2 of the fixes in `git diff cab3a454..HEAD` (commit 01927696).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Engine.swift:447` now reads `let app = (tracked ?? before.windows.values.first { $0.binding.pid == pid })?.fingerprint.app`, and the activation line logs `private: app?.rawValue`. The wiring test expects `com.apple.Terminal` on all three activation lines (`EngineDispatchTests.swift:762`). My mutation back to `tracked?.fingerprint.app` failed that test at `:762` (exit 1, 1 issue in 37 tests); I restored the file from a copy. |
| 2 | nit | not fixed (nit, not tracked) | `Engine.swift:400-402` is unchanged. Wording only. |
| 3 | minor | resolved in part, the rejection of the rest stands | `EngineDispatchTests.swift:763-767` takes the three lines from the last activation's `processed` line and checks that the `effects of <last>: ` line comes second and the `activation <last> pid 501 window <key11>` line comes third, so a swapped order fails. The `before` versus `state` lookup is not asserted. The fix step says both give the same key in this scenario, and that no criterion names this default. That holds: the criterion asks for the tracked key, `untracked cg <id>` or `none`, and not for which snapshot the key comes from. |

## Acceptance criteria re-checked

- [met] **The activation line:** — `Engine.swift:443-451` still writes one `activation <n>` line at the default (notice) level for every `.activated` event, whatever its effects. The fix only changed the private part, and the text and key lookup are as before. EngineDispatchTests passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` (exit 0). That record covers the three line texts and the new order check.
- [met] **The effects line:** — the fix leaves `EventLogLine.effects` and its call at `Engine.swift:442` alone. The new order check in the wiring test adds to the per-line check that an `effects of <n>: ` line follows each `processed` line with effects. The relay record above covers this test.

## Checks

- Typecheck `swift build --build-tests && scripts/lint.sh` (bounded 540 s): exit 0.
- Test files: I cited 1 from a relay record at this HEAD (`scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift`, exit 0) and ran 0 test files as checks. The fixes touch only `Engine.swift` and `EngineDispatchTests.swift`.
- Mutation probe: in `Engine.swift`, the private part went back to `tracked?.fingerprint.app`. `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` then exited 1 at `:762`. I restored the file from a copy, and the worktree is clean.
- The runner stopped no command at its bound.
- No test was weakened or deleted. The expected private parts were widened from `[nil, nil, "com.apple.Terminal"]` to Terminal on all three lines, which is the behaviour finding 1 asked for. The fixes add no code beyond the two files.

## Findings

1. nit — `docs/spec/persistence-and-recovery.md:248`: "A tracked window's bundle id is the private part." now reads narrower than the code. An untracked window, or no window, also gets the bundle id of another tracked window with the same pid. Fix: "The bundle id of the named tracked window, or else of any tracked window with that pid, is the private part."
2. nit — `Sources/KokoPlatform/Engine/Engine.swift:400-402`: carried over from round 1 and not fixed. "and an activation the window it named" has lost a verb, and line 402 is wrapped longer than its neighbours.
