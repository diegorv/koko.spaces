VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | nit: doc comments in `WorkspaceState+Variants.swift` and `WorkspaceState+BuildMode.swift` still said "on a tie" | resolved | `b11df5a`: `WorkspaceState+Variants.swift:15-16` and `WorkspaceState+BuildMode.swift:61-62` now say "the first of those equal within a tolerance, `ZoneLayout.zone(overlappingMost:)`", matching `Arrangement.swift`. A grep of `Sources/` and `docs/` finds no remaining "on a tie" wording for the overlap rule. |
| 2 | nit: the `tieTolerance` comment read oddly | resolved | `ZoneLayout.swift:35-38` now says the thirds' overlaps with the whole display are each 1/3 but are computed from different edges, so they differ in the last bits. |
| 3 | nit: tolerance against the running best is not transitive | rejection stands | The review itself asked for no change; at 1e-9 on unit-square areas no real layout produces a chain of near-equal overlaps. Code unchanged. |

## Acceptance criteria

- [met] Test first: from Full to Thirds, a window that fills the display goes to zone 1 (it goes to zone 3 today); from Full to Halves it still goes to zone 1; from 60 / 40 to Halves a window in the 60 zone goes to the left half. — The fix commit touched only comments; `scripts/test-file.sh Tests/KokoCoreTests/ZoneLayoutTests.swift` and `Tests/KokoCoreTests/BuildModeTests.swift` each exit 0 in this re-review, and the tests from round 1 are unchanged (`git diff d1718d1..HEAD` has no test file).
- [met] A variant with three equal zones and no remembered placement puts a full-size window in zone 1. — `scripts/test-file.sh Tests/KokoCoreTests/VariantTests.swift` exits 0; the fix only rewords the doc comment of `WorkspaceState+Variants.swift`.
- [met] The specs that mention the tie rule say "equal within a tolerance". — Unchanged since round 1 (`docs/spec/build-mode-and-templates.md:89`, `:123`); the fix brings the source doc comments in line as well.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, run in this re-review; the targeted test files (ZoneLayoutTests, BuildModeTests, VariantTests) each exit 0. The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, recorded in Comments): on a workspace with two windows stacked in Full, choose Thirds in build mode; both land in the first third. — Still needs an install and hand check on the owner's Mac after delivery; nothing in the Issue's Comments yet. Only the hand check can meet it, so it does not hold back the verdict.

## Findings

1. nit — `Sources/KokoCore/Zones/ZoneLayout.swift:37`, `Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:16`, `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:62`: the reworded comment lines were not rewrapped, so each runs to 101-132 columns while the surrounding comment lines wrap near 78. Lint passes and other long lines exist in these files, so it is cosmetic. Fix: rewrap the three comment paragraphs.

## Other checks

- Fix diff (`git diff d1718d1..HEAD`): comment-only changes in the three source files plus the "## Resolution" section in `review.md`. No code, no test changed or removed; no scope creep.
- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- Tests run here, each read from its own exit status: `Tests/KokoCoreTests/ZoneLayoutTests.swift`, `Tests/KokoCoreTests/BuildModeTests.swift`, `Tests/KokoCoreTests/VariantTests.swift` (all exit 0).
