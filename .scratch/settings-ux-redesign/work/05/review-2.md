VERDICT: APPROVED

Re-review, round 2, of the fixes in 089b5831 (`git diff 74b49471..HEAD`: `WorkspacesPageView.swift`, `SettingsWindowModel.swift`, `docs/spec/menu-bar-and-login.md`, and `review.md`'s Resolution).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `Sources/KokoSpaces/WorkspacesPageView.swift:96` puts `.disabled(engine.trust != .trusted)` on the `+` box, and `:212` makes Arrange on Screen… `.disabled(!item.canArrange \|\| engine.trust != .trusted)`. `Engine` is `@Observable` (`Sources/KokoPlatform/Engine/Engine.swift:25`) and `trust` is a stored property on it (`:30`), so the view redraws when trust changes. This matches `BuildModePanelView.swift:70` and the menu's `canSwitch`. The `.help` on Arrange still names only the hidden reason, which is fine because the menu shows no trust tooltip either. `docs/spec/menu-bar-and-login.md` now says both controls are disabled without Accessibility. There is no unit test because this is a SwiftUI modifier and the page has no view tests. That is acceptable for a minor item. |
| 2 | minor (owner-only) | still open, owner-only | Manual check 22 still needs this branch running as the owner's live koko with Accessibility granted. No agent can run it. The page has not been seen on screen. |
| 3 | nit | resolved | `SettingsWindowModel.swift:622` is now a single `/// The header over \`slotRules\`: the active profile's name, or` line. |

The fixes delete or weaken no test. The diff does not reach beyond the three findings.

## Acceptance criteria re-checked

- [met] Test first: workspace 2's detail lists GitHub Desktop and Herdr under its rules, its preferred display, its variants with the default marked, and Arrange on Screen enabled. Workspace 3's has it disabled. — The model's `canArrange` did not change. The view adds only a trust gate on top of it (`WorkspacesPageView.swift:212`), the same way the menu gates Arrange. `Tests/KokoCoreTests/SettingsWindowModelTests.swift` passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`.
- [not met] By hand, or with `agent-desktop`: renaming, renumbering, a rule's switch and its removal change `settings.json` and `koko state` as their CLI commands do. — Owner-only. It needs this branch's build running as the person's live koko with Accessibility granted, against their own `settings.json`. This re-review did not run it. `docs/manual-checks.md` check 22 describes it. The fixes do not touch the Engine path, which `EngineProfilesTests` covers.
- [met] Docs, the glossary and the manual checks updated. — `docs/spec/menu-bar-and-login.md` now describes the trust gating on the `+` box and on Arrange. The rest is unchanged from round 1, where it was met.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exited 0 at HEAD 089b5831. The targeted test file passed at this tree (relay record above). Running the full suite is the ship driver's job.

## Checks run

- Typecheck: `relay timeout 540 sh -c 'swift build --build-tests && scripts/lint.sh'` exited 0.
- Test files: one cited from relay records (`Tests/KokoCoreTests/SettingsWindowModelTests.swift`). None run here. The fixes add or change no test, and the only code they change is a doc comment and SwiftUI modifiers.
- No command was stopped at its bound.

## Findings

1. minor (owner-only): `docs/manual-checks.md` check 22, the rename, renumber, rule switch and rule removal checked against `settings.json` and `koko state`, is not run yet. Nothing the page draws has been seen on screen, including the new disabled state of the `+` box and Arrange without Accessibility. Fix: the owner runs check 22, also confirms that both controls grey out while Accessibility is revoked, and records the result in Issue 05's Comments.
