VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `restore(_:)` in `Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift:140` now finds the variant with `variants.firstIndex(where: { $0.name == entry.variantName })` and uses that index for `remembered`, the write and `activateVariant`. The stored index is no longer read there. Variant names are unique per workspace: `Workspace.refusal(forVariantName:renaming:)` (`Sources/KokoCore/Workspace/Workspace.swift:106`) refuses a name another variant has, ignoring case, and `WorkspaceState+Variants.swift:231,243` checks it on create and rename. So the exact-name lookup finds one variant at most. A case-only rename counts as a rename and skips the variant, which `docs/spec/displays.md:41` allows ("deleted or renamed since is skipped"). The new test "a saved variant whose index shifted after an earlier variant was deleted is found by name on replug" saves with variant 1 "Stacked" active, removes variant 0, replugs, and checks for no HUD line, active variant 0 and the saved zone layout. This is the same scenario as the round 2 probe, which failed against the old index-and-name check, so the test can fail. Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SavedArrangementTests.swift`. |

## Acceptance criteria

- [met] Test first: after the Dell is unplugged and replugged, the same combination applies the saved workspaces and layouts exactly, and nothing from another combination leaks in. — The replug tests in `SavedArrangementTests` pass, and the new one adds the shifted-index case. Relay record: `scripts/test-file.sh Tests/KokoCoreTests/SavedArrangementTests.swift`.
- [met] Test first: a saved workspace that was deleted is skipped on apply and reported. — The workspace-skip path in `restore(_:)` did not change. "a saved variant that was deleted is skipped on apply and reported" still passes, since no variant with that name exists any more. Same relay record.
- [met] Specs, the glossary (arrangement, combination) and the skill updated. — `docs/spec/displays.md:41` and `docs/spec/persistence-and-recovery.md` already describe the name-based skip ("deleted or renamed"), and the `SavedWorkspace` doc comment now says the apply finds the variant by its name. The glossary and the skill needed no change.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`: exit 0. The targeted test files pass at this tree (relay records). The ship driver runs the full suite once before delivery.

## Checks

- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- Cited from relay records (exit=0 at this HEAD), 2 test files: `Tests/KokoCoreTests/SavedArrangementTests.swift` and `Tests/KokoPlatformTests/EngineArrangementTests.swift`. Passed at this tree, relay record: `scripts/test-file.sh <file>` for each. Run by me: 0 test files.
- The runner stopped no command at its bound (no exit 124).
- The fix diff (`3f899358..HEAD`) only adds one test and deletes or weakens none. It touches only `restore(_:)`, the `SavedWorkspace` doc comment, the test file and the review's Resolution, so there is no scope creep.

## Findings

None.
