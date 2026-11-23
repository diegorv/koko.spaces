VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | RandomEvents.swift `variantAddedByHand` / `escapes` draw goes beyond the Issue's remedy | rejection stands | The review asked for no change; the fix commit 66e4f80 leaves the draw's logic alone (only the doc comment changed). RandomSequenceTests passes 4/4 on HEAD, no seed or counter touched by the fix. |
| 2 | nit | "No effect names key 3" checked only `.restore` | resolved | VariantTests.swift:20-25 adds `names(_:_:)` matching `.restore`, `.park` and `.focus` by window key; Sources/KokoCore/Events/Effect.swift:11-22 shows these are the only cases carrying a `WindowKey` (`activateKoko` and `announce` carry none). Both tests use it (VariantTests.swift:329, :354). The assertion is strictly stronger than before; VariantTests passes 28/28. |
| 3 | nit | Doc comment "and no other event makes one" can go stale | resolved | RandomEvents.swift:478-480: the clause is gone; the rest of the comment is unchanged and still accurate. |

## Acceptance criteria re-checked

- [met] Test first: `VariantTests."a zone the incoming variant seats an app in is not given to another window"`. From Full on `desk()`, into an appended "thirds" variant with no placements whose `thirds[1]` seats Notes (`com.apple.Notes`, whose window sits in the workspace the AW2724HF shows, so it is not gathered): member 1 goes to `thirds[0]` and member 2 to `thirds[2]`. No effect names key 3. It fails before the change (member 2 in `thirds[0]`). — VariantTests.swift:315-330: placements unchanged; the key-3 check now covers every effect kind that carries a window key (`names` helper). Passes on HEAD.
- [met] Test first: `VariantTests."a window goes to an empty zone even when that zone does not overlap its old one"`. From `desk()` (KokoBrain left half, Claude right half), into an appended "thirds" variant with no placements whose `thirds[0]` seats Notes (`com.apple.Notes`) and `thirds[1]` seats Claude (`com.anthropic.claudefordesktop`): member 2 goes to `thirds[1]` by its seat, and member 1 goes to `thirds[2]`, the only empty zone, which its left half does not overlap. No effect names key 3. It fails before the change (member 1 in `thirds[0]`). — VariantTests.swift:340-355: placements unchanged; key-3 check via `names`, covering restore, park and focus. Passes on HEAD.
- [met] `RandomSequenceTests`: the `spreads` counter is > 0 for the three seeds, every other guard counter stays > 0, the invariants hold at every step, and each seed replays to the same state. — The fix only edits a doc comment in RandomEvents.swift; `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exit 0, 4/4.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, each run on its own; VariantTests (28) and RandomSequenceTests (4) pass via `scripts/test-file.sh`. The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, arrangement A: MacBook main, AW2724HF above; recorded in Comments). Never close Herdr or T3 Code. Back up `settings.json` first and restore it byte for byte at the end, with koko quit. Quit only apps the check launched. — Not done: it needs an installed build on the owner's Mac after delivery. It does not hold back this review.

## Checks

- Fix diff (`git diff 3279c2c..HEAD`, excluding .scratch): only Tests/KokoCoreTests/VariantTests.swift (helper + two assertions) and Tests/KokoCoreTests/Support/RandomEvents.swift (doc comment). No source code, no test deleted or weakened, no scope creep.
- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/VariantTests.swift` exit 0 (28 tests); `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exit 0 (4 tests).
- Worktree clean before the review.

## Findings

None open or new.
