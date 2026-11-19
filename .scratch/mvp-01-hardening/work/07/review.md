VERDICT: APPROVED

## Acceptance criteria

- [met] Failing tests show a window parked 40 points above the computed park point treated as having left, and not reported by `windowsLeftAtParkPoint`. — Mutation probe in a scratch copy (`git archive HEAD`), with `isAtParkPoint` changed back to main's `let point = parkPosition(of: window, on: main)`: `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift` exits 1. The row "Terminal where it was observed parked, 40 points above its park point" fails at ObservedTests.swift:299-300 (`state.windows == before.windows`, `state.workspaces == before.workspaces`: the window left). The row "where it was observed parked, 40 points above its park point" fails at :404 (not reported). `EngineDispatchTests.swift` exits 1 on "a window whose restore failed is reported where macOS parked it, above the requested park point". The rows use y 941 = 981 − 40, as the Issue asks.
- [met] With the fix they pass; a window never observed parked behaves as today; every existing test passes unchanged. — At HEAD, ObservedTests (34 tests), RuntimeStateCodecTests (12) and EngineDispatchTests (19) each exit 0. Existing rows have no `parkedAtY`, so nothing is recorded and `isAtParkPoint` falls back to `parkPosition` (WorkspaceState+Observed.swift:305). No existing assertion changed. The only edit to an existing test body (ObservedTests.swift:280-282, `var before` plus clearing window 1's `parkedTopLeft`) does nothing when nothing was recorded. `FakeWindowSystem.parkLandsAbove` defaults to 0, so no existing Engine test sees a different park. Being-moved rows: a probe without the `windowsBeingMoved` guard fails both being-moved rows (:302-304, :404). Full suite: deliver runs it.
- [met] State saved before the change still loads. — RuntimeStateCodecTests.swift:160-177 encodes a state with `parkedTopLeft` set, checks the key is there, removes it, and decodes the result to the original state (nil field). It passes. The synthesized `Codable` leaves a nil optional's key out, so the key-less JSON is the old shape.
- [met] The spec's `observed` row says the park point is the position macOS reported for the parked window, or the computed one before any was seen. — .scratch/mvp-01-one-display/spec.md:264: "A window's park point here is the top-left macOS reported for it while it was parked (macOS may refuse a park's y), or the computed park point before any was seen; it is forgotten once the window is seen shown on the main display."
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, each read from its own exit status. Every targeted test file listed below exits 0. Deliver runs the full suite.

## Findings

1. **minor**, .scratch/mvp-01-one-display/spec.md:230-237: the spec's `TrackedWindow` sketch, the persisted model just above the "JSON shape" note, still lists six fields. It does not show the new persisted `parkedTopLeft`, so the spec's model and the code's `TrackedWindow` (Sources/KokoCore/Workspace/TrackedWindow.swift:19) now differ. This spec file is in the Issue's Files list. Fix: add `var parkedTopLeft: CGPoint?   // top-left macOS reported while parked; nil before seen and once seen shown on the main display` to the sketch.
2. **nit**, Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:19: recording `parkedTopLeft` counts as an `.other` change, so the first observation after each park writes the runtime state at once and waits for it, though it moves, parks and re-assigns nothing (spec.md:327 asks for an immediate write only for those). The cost is one extra write per park cycle. It is also one write per observation while a user drags a parked window that shows on another display (OQ-1). Shown-frame refreshes already behave this way, so this is not new in kind. Fix: none needed in this Issue. If write volume ever matters, treat a `parkedTopLeft`-only change like a title-only change (debounced).
3. **nit**, .scratch/mvp-01-hardening/issues/07-park-point-is-where-macos-put-the-window.md:31 (Comments): it cites the full suite at 9508770, a pre-rebase commit that is not an ancestor of HEAD. `git diff 9508770 HEAD -- Sources Tests` is empty, so the claim still holds for the code. Fix: at delivery, cite the commit the suite actually runs on.

## Other checks

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- My test verdict rests on these files, each run at HEAD with `scripts/test-file.sh` and each exiting 0:
  - Core: ObservedTests (34), RuntimeStateCodecTests (12), RelaunchTests, InvariantTests, RandomSequenceTests, DisplayChangeTests, SwitchTests.
  - Platform: EngineDispatchTests (19), EngineObservingTests, EngineEffectsTests, EngineTests, EngineRuntimeStateTests.
- Mutation probes, in a scratch copy, one at a time:
  - `isAtParkPoint` ignoring `parkedTopLeft`: ObservedTests and EngineDispatchTests fail on the 40-point rows and on the Engine test.
  - Without the `windowsBeingMoved` recording guard: the two being-moved rows fail.
  - Without the `parkedTopLeft = nil` clearing: "a window seen shown on the main display no longer counts as at the position it was observed parked at" fails.
  - Without the `!isOnMain` recording condition: "a parked window observed back on screen is parked again with exactly one park effect" fails.
  - Without `!window.isLeftAlone`: earlier round 1 probe; the "observed while minimized" test covers it.
- Correctness read of `refresh`, `isAtParkPoint` and `windowsLeftAtParkPoint`:
  - Recording sits in the not-shown branch and does not change `isBackOnScreen` or the returned `Refresh`.
  - Clearing happens only on a shown window with its centre on the main display, after the being-moved early return.
  - Tab swaps keep the field, since they re-bind in place.
  - Relaunch's `takeVisibilities` does not clear it, but a window shown there is on the main display, so the stale point cannot match before the next observation clears it.
  - Re-parks (Observed.swift:192), switch parks, sends and display-change parks still aim at the computed point, as the Issue intends.
- Known limitation, not a finding: a switch away and back with no settled observation in between still compares against the computed point. The Issue chose that fallback. It is tracked in follow-up Issue 08, and in release-gate item 4's new fast switch-away-and-back hand check (spec.md:399).
- Scope: some files on the branch are outside the Issue's Files list, and each has a reason:
  - RuntimeStateCodecTests.swift: the Issue's Notes ask for the old-shape decode test.
  - FakeWindowSystem.swift and EngineDispatchTests.swift: the discovery record says a relayed owner request asked that the e2e tests park the way macOS does. With the default of 0, no existing test changes.
  - GLOSSARY.md: one sentence on the **Park point** term this Issue redefines.
  - Issue 08: the follow-up asked for in round 2.
  None of them is scope creep. The main session confirms the glossary edit. `ledger.md` is untouched.
- This review supersedes the earlier round-1 review.md (commit 0203d7a, Resolution in 286cceb), whose findings were all resolved or carried to Issue 08.
- The worktree was clean before this file. The review changed no source code.
- Not verified: behaviour on a real Mac (SW-24), including the fast switch-away-and-back hand check.

## Resolution

1. Fixed: the spec's `TrackedWindow` sketch (.scratch/mvp-01-one-display/spec.md) now lists `var parkedTopLeft: CGPoint?` with its comment.
2. No change, as the finding says: a `parkedTopLeft`-only change stays `.other`, like shown-frame refreshes. Debounce it like title-only changes if write volume ever matters.
3. Fixed at delivery: the Issue's delivery Comment cites the commit the deliver full suite ran on.
