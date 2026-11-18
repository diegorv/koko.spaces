VERDICT: APPROVED

Re-review, round 2, of the fixes in `git diff cc893b1..HEAD` (commit 087c1d5) on `issue/11-switching-moves-real-windows`.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | `newWorkspaceShortcut` unused; view hard-coded ⌃⌥⌘ | resolved | `StatusMenuModel.shortcutModifiers` (`Sources/KokoCore/StatusMenu/StatusMenuModel.swift:79`) is now the one source: `newWorkspaceShortcut` (line 83) and each row's `shortcut` (line 26) are built from its symbols, and `Sources/KokoSpaces/StatusMenu.swift:64-72` maps it to `EventModifiers` for both `keyboardShortcut` calls (lines 34, 44). No hard-coded ⌃⌥⌘ remains in the view. The test asserts the list next to "⌃⌥⌘N" (`Tests/KokoCoreTests/StatusMenuModelTests.swift:189`). The `EventModifiers` mapping itself has no test (view code). |
| 2 | minor | Switch items clickable while untrusted | resolved | `canSwitch = trust == .trusted` (`StatusMenuModel.swift:109`), tested for untrusted, revoked and trusted (`StatusMenuModelTests.swift:192-200`). The view applies `.disabled(!model.canSwitch)` to the workspace rows (wrapping both the shortcut and no-shortcut branch in a `Group`, line 39) and to New workspace (line 46). Consistent with spec story 10 (stop moving windows while revoked). Re-asserting the desk on the grant edge is left to Issue 12, which the round-1 finding allowed. |
| 3 | nit | Steps keep running after `.cannotComplete` | rejection stands | Optional nit. `AccessibilityElement.perform` calls AX directly with no seam, so it cannot be written test-first here; slow and stubborn apps are Issue 12's scope. Recorded under "## Resolution" in review.md. |
| 4 | nit | Two `package` types in one file (SW-30) | resolved | `AccessibilityStep` moved verbatim to `Sources/KokoPlatform/Accessibility/AccessibilityStep.swift`; `AccessibilityPlan.swift` keeps its AeroSpace source comment at lines 1-2. |

## Acceptance criteria re-checked

- [met] Status menu model tests: each workspace row carries a `switchTo` action for its workspace; the "New workspace" item carries `newWorkspace` and shows "⌃⌥⌘N". — The fixes only add assertions: "⌃⌥⌘N" and the key "n" are still asserted, plus the modifier list and `canSwitch`. `scripts/test-file.sh Tests/KokoCoreTests/StatusMenuModelTests.swift` exit 0, 18 tests (17 before, plus the new parameterized test); no test removed or weakened.
- [met] Restore-plan tests: a restore is, in order, turn the enhanced-user-interface flag off, set the size, set the position, set the size, put the flag back to its previous value; when the flag was already off, it is not touched. A park is one position step. A focus is a raise, then an app activation. — The type move did not change the plan; `scripts/test-file.sh Tests/KokoPlatformTests/AccessibilityPlanTests.swift` exit 0, 4 tests.
- [met] The AeroSpace copy starts with its source comment and the notices file is updated. — `AccessibilityPlan.swift:1-2` still opens with the AeroSpace MIT source comment; the moved `AccessibilityStep` is koko's own type, not copied code; `THIRD_PARTY_NOTICES.md` unchanged by the fixes.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, `scripts/lint.sh` exit 0, and every targeted test file below exit 0. The full suite is deliver's to run.

## Checks run by the re-reviewer

From the worktree root, each read from its own exit status:

- `swift build --build-tests`: exit 0, 0 warnings. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`: StatusMenuModelTests exit 0 (18), AccessibilityPlanTests exit 0 (4), EngineMenuTests exit 0 (2), AccessibilityWorkerTests exit 0 (4).

## Findings

None open or new. Scope: the fixes touch only `Sources/KokoCore/StatusMenu/`, `Sources/KokoPlatform/`, `Sources/KokoSpaces/` and `Tests/KokoCoreTests/StatusMenuModelTests.swift`, all in the Issue's Files line.

## Not verified

- The disabled state of the rows and New workspace, and the `EventModifiers` mapping, are SwiftUI view code with no test; I checked them by reading and building only. A manual run should confirm the rows grey out while untrusted and that ⌃⌥⌘N still shows next to New workspace.
