VERDICT: APPROVED

## Acceptance criteria

- [met] A test pins the log message's content for a failed effect, if the logging seam allows one; otherwise the review checks the line by reading it. — The `Logger` is a static with no seam, so the branch pins the public summary with a pure function: `Tests/KokoPlatformTests/EffectFailureSummaryTests.swift` checks restore, park, focus, an app that has quit (`unknown app`) and activateApp. I read the line in `Sources/KokoPlatform/Engine/EffectDispatcher.swift:212-213`: `"effect not carried out: \(summary, privacy: .public): \(type, privacy: .public) \(code, privacy: .public) \(error, privacy: .private)"`. It holds the kind, the window key and the bundle id (`park of window 7 (com.apple.Safari)`), all public. The error stays `.private`, which is what the Issue's note and SW-28 ask for.
- [met] The typecheck check and the full suite pass. — I ran these myself in the worktree: `swift build --build-tests` exited 0 with 0 warnings, and `scripts/lint.sh` exited 0. `scripts/test-file.sh` passed on `EffectFailureSummaryTests` (3/3), `EngineEffectsTests` (5/5) and `EngineDispatchTests` (22/22). `EngineDispatchTests` drives `FakeWindowSystem` failures through the changed catch, so that path ran. The full suite is deliver's to run.
- [not met] The finding from a real display change is recorded in Comments. — The Issue has no Comments section yet. Only the owner can do this step (SW-24), by unplugging the display with the merged build and reading `/usr/bin/log show`. The Issue says "Afterwards", so it comes after delivery. No agent can meet it, so it does not hold back the verdict.

## Findings

1. minor — `Sources/KokoPlatform/Engine/EffectDispatcher.swift:206-208`: the dispatcher calls AppKit directly (`NSRunningApplication(processIdentifier:)`), not through its injected seams (SW-15). Tests run this lookup against the real process table using fake pids: a fake pid such as 412 can match a real process and log that process's bundle id. For `.activateApp` it also looks up pid -1, the activation lane, and then ignores the result. It affects only the log text, and the summary function itself is tested. Fix (optional, can wait for the follow-up): look up the bundle id only for window effects, or get it through the `WindowSystem` seam, so that fakes control it.
2. nit — `Tests/KokoPlatformTests/EffectFailureSummaryTests.swift:11-20`: the first test runs three table-shaped checks in one test body. SW-20 asks for `@Test(arguments:)`, and the discovery planned it, so one failing row would not hide the others. Fix: turn the cases into arguments, `(Effect, String)` pairs.
3. nit — `Sources/KokoPlatform/Engine/EffectDispatcher.swift:204-205`: the comment "SW-28: the effect's summary and the error's type and code are public" is accurate. I note it only so that whoever makes the inner `AXError` code public in the follow-up updates this comment too.

## Scope and correctness

- The diff covers exactly the Issue: no retry, no HUD, no behaviour change. The only other change is `import Foundation` becoming `import AppKit`, which the lookup needs and which other `KokoPlatform` files already import. `KokoCore` is untouched, so the SW-14 fence holds.
- `failureSummary(app:)` is `package` (SW-26) and has a `///` comment (SW-29). Its switch is exhaustive with no `default:` (SW-40). It contains no window title, so nothing personal becomes public.
- The test file matches SW-42: one type, named after the file.
- My test verdict rests on `Tests/KokoPlatformTests/EffectFailureSummaryTests.swift`, `Tests/KokoPlatformTests/EngineEffectsTests.swift` and `Tests/KokoPlatformTests/EngineDispatchTests.swift`. No test asserted the old log text (I searched for `effect not carried out` in `Tests/`).
- Not verified: the pid-to-bundle-id lookup against a real Accessibility failure. That is the owner's display check.

## Resolution

1. Fixed: the dispatcher looks up the bundle id only for window effects (`effect.window != nil`), so an activation no longer looks up the activation lane's pid -1. The lookup still calls `NSRunningApplication` directly rather than through the `WindowSystem` seam; it only affects log text, so moving it behind the seam is left to the follow-up.
2. Fixed: the window-effect cases are `@Test(arguments:)` rows of `(Effect, String)`.
3. No change: the comment is accurate now; the follow-up that makes the inner `AXError` code public updates it.
