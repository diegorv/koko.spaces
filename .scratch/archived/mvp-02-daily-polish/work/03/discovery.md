# Issue 03 discovery

## Files that change

- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:203` (`carryOut`'s catch): the line gains a public summary of the effect before the error's type and code; the error itself stays `.private`.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:214` (the `Effect` extension): a `package func failureSummary(app:)` that names the kind, the window key and the bundle id, e.g. `park of window 7 (com.apple.Safari)`, `activateApp of com.apple.finder`.
- New `Tests/KokoPlatformTests/EffectFailureSummaryTests.swift`: one row per effect kind (SW-20), pinning the summary text.

## Plan

1. Discovery; commit.
2. Test first: `EffectFailureSummaryTests` with `@Test(arguments:)` over restore, park, focus, activateApp, plus an unknown app; see it fail to build; add `failureSummary(app:)`; see it pass; commit.
3. Use it in the log line. The bundle id of a window effect comes from `NSRunningApplication(processIdentifier: binding.pid)?.bundleIdentifier`, read in the catch (the dispatcher is `@MainActor`, and the app that just failed is usually still running); an activation names its own bundle id. Targeted checks; commit.

## Seam

The `Logger` is static and has no seam; a pure function that builds the public part is the seam the Issue's first criterion allows. The review checks that the log line interpolates it with `privacy: .public`.

## Defaults taken

- Bundle id from the live pid, not from the state: the dispatcher holds no state, and the pid is what the failing call talked to. A quit app gives `unknown app`.
- Kind names are the `Effect` case names (`restore`, `park`, `focus`, `activateApp`); `announce` never reaches a lane, so it never fails, but the switch still names it (SW-40).
- No pid in the line: the Issue asks for kind, bundle id and window key only.

## Risks and a finding

- `(error as NSError).code` of a Swift enum numbers payload cases first: checked with `swiftc`, `AccessibilityError.failed(code:)` bridges to 0 and `.cannotComplete` to 1. So the "AccessibilityError 0" seen four times is `.failed(code:)`, an AX error other than a timeout; its `AXError` code sits in the private description and shows only as `<private>`. Making that inner code public is a one-line follow-up the Issue does not ask for; left out and reported.
- Real display change: only the owner can do it (SW-24); the Comments criterion stays open for them.
