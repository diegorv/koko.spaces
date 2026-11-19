# Issue 04 discovery

A refactor with no behaviour change; no earlier work folder has this shape. The Issue's line numbers are at eaf4e93; at ca62b2f `observe` is `WorkspaceState+Observed.swift:21-131`.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift` only.
  - `observe` (:21-131) keeps its first guard (:22) and becomes `guard let decision = decide(observation) else { return [] }; return apply(decision, of: observation)`.
  - New `private struct Decision` (next to `Refresh`/`Sighting`, :158-172): `main`, `isSettled`, `wasLeftAlone`, `gone: Set<WindowKey>`, `leftForAnotherDisplay: Set<WindowKey>`, `tabSwaps: [(window: WindowKey, candidate: WindowCandidate)]`, `newcomers: [(app:, candidate:)]`, `escaped: Set<WindowKey>`.
  - New `private mutating func decide(_:) -> Decision?`: today's :24-91 plus the swap pairing (:88-96). It keeps the display adoption, `eligibility.forgetWindows`, `eligibility.isManaged` and the per-window `refresh` in today's order. `.leaves` goes to `leftForAnotherDisplay`, not `gone`; the candidate loop skips a key in either set (today's `leaving`). A swapped window is a tab swap, not gone; a swapped candidate is a tab swap, not a newcomer.
  - New `private mutating func apply(_:of:) -> [Effect]`: today's :97-130 in order: re-bind each swap's window id, refresh it (an `.escaped` outcome joins `escaped`, other outcomes ignored as today), forget `gone ∪ leftForAnotherDisplay` sorted by key (one sorted pass, as today), follow comebacks, set `isDeskReassertPending` and pick the moves, return early while the left button is down, join newcomers in their order, re-park escaped windows.
  - `observe`'s doc comment gains one line saying it decides, then applies; the two new functions get `///` comments (SW-29).

## Plan

1. Write discovery.md, commit.
2. Split in one commit (pure move of code into the two functions; there is no seam to test first: the Issue forbids new tests and edits).
3. Targeted checks: `swift build --build-tests && scripts/lint.sh`; test files ObservedTests, DisplayChangeTests, LeftAloneComebackTests, RelaunchTests, RandomSequenceTests (KokoCoreTests), EngineRandomSequenceTests, EngineObservingTests (KokoPlatformTests). No test file is touched.

## Prior-art tests

None to copy: the unchanged exact-effect tests (SW-23) and random sequences listed in the Issue are the check.

## Risks

- Equivalence points: a key that left earlier in the loop is skipped for a second candidate with the same sighting (both sets checked); a gone window is never refreshed in the loop, so only gone keys are removed by a swap; forget order is the sorted union, as today. Swap iteration order follows a `Dictionary`, as today; each swap touches only its own window, so order does not matter.
- `decide` is not pure (the Issue says so): it mutates displays, eligibility and refreshed windows.

## Defaults taken

- Names: `decide(_:)`, `apply(_:of:)`, `Decision`, `leftForAnotherDisplay`, `tabSwaps`, `newcomers`.
- The Issue is `needs-triage`; the workflow assigned it, so it is built as written.
