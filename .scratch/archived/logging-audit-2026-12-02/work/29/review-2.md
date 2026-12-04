VERDICT: APPROVED

Re-review round 2 of Issue 29. The fix commit is ea4b49a0, after c470a978, which first committed review.md.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Engine+VariantRecovery.swift:43-48`: `reportMirrorProblem` now drops one trailing `.` before `eventLog.with(.variantRecovery).logError(action, error)`. All three callers pass sentences that end in a period: the archive at `:95-98`, the unverifiable mirror at `:137` and the settings write at `Engine+Settings.swift:317-319`. So every mirror line now reads `<action>: <Type> <code>`. The HUD still gets the full sentence, because `hud.announce(action)` at `:97` uses the caller's unmodified string. VariantMirrorRecoveryTests updates all three expected texts (`:240`, `:281`, `:284`), and the exact `…and retry: NSError 513` equality would fail if the period came back. The spec example at `docs/spec/persistence-and-recovery.md:253` matches. No other test or e2e file asserts these texts (`grep` for `and retry.`/`relaunch.` in Tests and e2e). |
| 2 | nit | resolved | `docs/spec/permissions-and-setup.md:127` now reads "the menu, the setup window and the `native tiling` log line; see persistence-and-recovery.md". |
| 3 | nit | rejection stands | The code for the directory-for-a-file failure comes from Foundation. The prefix check still pins the stage text and the `NSError` type, and the while-writing case pins the code exactly. |

## Acceptance criteria re-checked

- [met] **The mirror problem:** — The fix keeps the `<action>: <Type> <code>` shape at `.error` in `variant-recovery`, with the description private, for all three callers through the one function. The before-writing and while-writing texts still differ, and `VariantMirrorRecoveryTests` asserts both. That file passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift` (exit 0).
- [met] **Tests, written first and seen failing:** — The fix changes only expected texts in `VariantMirrorRecoveryTests.swift`. It deletes no test and adds no `#expect` to loosen one, and the exact-equality check at `:284` stays. The fix report says the file failed with the new texts before the code change. The commit layout is consistent with that, but I did not replay the red run.

## Checks

- Typecheck: `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`, exit 0.
- Test files: I cited 1 from relay records (VariantMirrorRecoveryTests, above) and ran 0 myself. The fix touches no other source or test file.
- The runner stopped no command at its bound. Not run: the full suite and e2e, which the ship driver runs.
- Scope: the fix touches only the one function, its test file and two spec docs, and the docs follow from findings 1 and 2.

## Findings

1. nit — `docs/spec/persistence-and-recovery.md:253`. Two parentheticals now stand side by side: "(the HUD sentence without its final period) (`before writing` when …)". Fix, optional: merge them into one parenthetical, or move the first one before the example.
