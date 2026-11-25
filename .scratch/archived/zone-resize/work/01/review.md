VERDICT: APPROVED

## Acceptance criteria

- [met] The tests fail first, then pass. — I built commit 5bf1eb7 (the test file only) in a temporary detached worktree: `swift build --build-tests` exits 1 with `type 'ZoneGeometry' has no member 'movingDivider'`, `'Edge' is not a member type of enum 'KokoCore.ZoneGeometry'` and `value of type 'DragTuning' has no member 'magnetDistance'`. At HEAD (16ae514), `scripts/test-file.sh Tests/KokoCoreTests/ZoneDividerTests.swift` exits 0 (3 tests: 11 move rows, 4 border rows, 1 tuning check).
- [met] Every existing test passes unchanged. — `git diff main...HEAD --name-only -- Tests` lists only the new `ZoneDividerTests.swift`, so no existing test file changed. `DragTrackerTests` (9 tests, including the 3-argument `DragTuning` check at line 190, which still compiles because of the defaulted `magnetDistance`), `ZoneGeometryTests` (3) and `BuiltInTemplatesTests` (4) each exit 0 from `scripts/test-file.sh`. Deliver runs the full suite.

## Findings

1. **minor**, `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:81-85`: when the two sides of the run together are narrower than twice `minimumSide`, `lowest > highest`, the position becomes `highest`, and a zone before the line gets a negative width. The comment above line 85 says this case (a stored layout already under the minimum side) is handled. It only avoids the trap. I checked it with a temporary test, since removed: `[ZoneRect(0,0,0.5,1), ZoneRect(0.5,0,0.02,1), ZoneRect(0.52,0,0.03,1), ZoneRect(0.55,0,0.45,1)]`, moving zone 1's right edge to 0.53, returns zone 1 as `w: -0.05` and zone 2 as `x: 0.45`, which overlap. The built-in templates cannot reach this, and Plonk's editor enforces `minSide`, so it is rare. The fix: when `lowest > highest`, return nil (or the zones unchanged), add a table row for it, and reword the comment.
2. **nit**, `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:10`: `minimumSide` is `package` but nothing outside `KokoCore` uses it (SW-26: internal by default). The name also matches the local `minimumSide: CGFloat = 120` in `ZoneGeometry.inset` (`ZoneGeometry.swift:25`), which means points, not fractions, in the same type. The fix: make it internal, and consider a name that says it is a fraction (for example `minimumZoneFraction`).
3. **nit**, `Sources/KokoCore/Drag/DragTuning.swift:16`: the init's default `magnetDistance: Double = 0.02` repeats the value given in `standard` (line 24), so the tuning value now lives in two places. The default exists so that `DragTrackerTests.swift:190` compiles unchanged, which the second criterion requires. The fix: keep the default, or drop the explicit `magnetDistance: 0.02` from `standard` so the value is written once.

## Other checks

- Typecheck: `swift build --build-tests` exits 0 with 0 warnings. `scripts/lint.sh` exits 0.
- My test verdict rests on these test files: `Tests/KokoCoreTests/ZoneDividerTests.swift` (added), `Tests/KokoCoreTests/DragTrackerTests.swift` (covers `DragTuning`, which changed), and `Tests/KokoCoreTests/ZoneGeometryTests.swift` and `Tests/KokoCoreTests/BuiltInTemplatesTests.swift` (the type that was extended and the templates the rows use). I ran each one with `scripts/test-file.sh` and read each exit code on its own; all four exit 0. I did not run the full suite: deliver runs it.
- The Issue's Notes against the tests:
  - The rows cover Halves 0.62 (from both zones), Thirds (zone 2 unchanged), the Quarters top row (bottom row unchanged, so the corner-only touch stays out of the run), Priority's column line and its right-column row, the magnet (0.49 gives 1/2, 0.34 gives 1/3, 0.42 stays 0.42), and the clamp from both sides (0.97 gives 0.9, 0.02 gives 0.1).
  - Four border edges on Halves return nil.
  - Every move row checks that the area is unchanged, every zone stays in bounds and `overlaps` is false. Together these mean no gap and no overlap.
- A temporary probe test, since removed, also checked:
  - mirrored Priority (two left zones and one right zone move together);
  - a clamp on the y axis (Priority's zone 2 top edge at 0.99 gives 0.9);
  - Quarters' horizontal line from the bottom-left zone (only the left column changes);
  - Thirds' zone 1 left edge at 0.9 (clamped at 2/3 - 0.1);
  - an index out of range (nil).
- Spec decisions:
  - The run of edges grows by positive-length overlap (epsilon 0.001), so a corner-only touch is excluded.
  - The magnet stops are 1/4, 1/3, 1/2, 2/3 and 3/4, at `DragTuning.standard.magnetDistance` (0.02).
  - The clamp stops at `minimumSide` (0.1) rather than refusing the move.
  - The function returns nil on the border and keeps the input's order.
- Rules:
  - SW-14: the new file imports nothing.
  - SW-44 / ADR-0008: the source comment is at the top of the file, `THIRD_PARTY_NOTICES.md` is updated, and `minSide` is renamed to `minimumSide`.
  - SW-20: `@Test(arguments:)` with raw-identifier sentence names.
- Scope: the changed files are exactly the ones the Issue lists, plus `THIRD_PARTY_NOTICES.md` (required by SW-44) and the workflow's discovery record. There is no scope creep.

## Resolution

1. Fixed. When `lowest > highest`, `movingDivider` now returns the zones unchanged (not nil, so nil keeps meaning "a border edge" as the spec says). The comment is reworded and the doc comment names this case. New test: `a divider whose zones are already under the minimum side stays where it is`, using the reviewer's probe layout; it failed before the fix and passes after.
2. Fixed. Renamed to `minimumZoneFraction` and made it internal.
3. Fixed. The init default stays (DragTrackerTests:190 needs it); `standard` no longer repeats `magnetDistance: 0.02`, so the value is written once.
