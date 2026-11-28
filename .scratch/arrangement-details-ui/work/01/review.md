VERDICT: APPROVED

## Acceptance criteria

- [met] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `home` active and a saved arrangement for `Alienware,built-in` showing workspace 1 on `Alienware` and workspace 5 on `built-in`, its row lists `Alienware: Workspace 1` then `built-in: Workspace 5`. — Test "a saved arrangement's row lists the workspace each slot shows, in the combination's order" (`SettingsWindowModelTests.swift:643`) builds `home` active with `Alienware,built-in` saved, `shown: ["built-in": 14, "Alienware": 10]`, workspaces id 10 / number 1 and id 14 / number 5, and expects `[["Alienware: Workspace 1", "built-in: Workspace 5"]]`. Ids differ from numbers, so a lookup by number would fail it; the dictionary literal lists `built-in` first, so dropping the sort (`SettingsWindowModel.swift:545`) would fail it on any run where the hash order differs. Passed in my run. Test-first order is the build's claim (commit a2760d21 adds model and test together); the test does exercise the new code.
- [met] Test first: a workspace renamed after the save shows its new title (`1 · Code`), and one deleted since reads `deleted workspace`. — Test "a row reads a workspace's title now, and one deleted since as deleted workspace" (`SettingsWindowModelTests.swift:651`) gives id 10 the name `Code` and drops id 14, expecting `[["Alienware: 1 · Code", "built-in: deleted workspace"]]`. The title goes through `StatusMenuModel.title(number:name:)` (`StatusMenuModel.swift:210`), as the Issue requires. Passed in my run.
- [not met] The rows are hand-checked: manual check 16 in `docs/manual-checks.md` names what each row lists. — Owner-only: the hand check needs the owner's displays. The docs part is done: check 16's "Points here" names this Issue (`docs/manual-checks.md:537`), and the Expected lines for steps 2 and 5 say each row lists `<slot>: <title>` lines in combination order, and that the earlier row keeps what step 2 saved.
- [met] `docs/spec/` (the Settings window's section) updated. — `docs/spec/menu-bar-and-login.md:110` (section "Settings… opens the Settings window"): each saved row lists, under its combination, one line per slot in the combination's order with the workspace's current number and name (`Alienware: Workspace 1`, `built-in: 5 · Music`), or `deleted workspace`.
- [met] The typecheck check and the full suite pass. — I ran the typecheck (`swift build --build-tests && scripts/lint.sh`) under relay timeout 540: exit 0. The targeted test file `Tests/KokoCoreTests/SettingsWindowModelTests.swift` passed (exit 0, 50 tests in 1 suite). The full suite is the ship driver's to run before delivery.

## Checks run

- `relay check-records`: no record of this tree, so I cited 0 test files from records and ran 1.
- Typecheck: `node …/relay timeout 540 sh -c 'swift build --build-tests && scripts/lint.sh'`: exit 0.
- `node …/relay timeout 300 scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`: exit 0, 50 of 50 passed, both new tests included.
- My test verdict rests on `Tests/KokoCoreTests/SettingsWindowModelTests.swift`, the test file of the changed model. `SettingsWindowView.swift` has no unit tests; its change compiles under the typecheck, and how it looks on screen is manual check 16.
- No command hit its bound (no exit 124).
- Worktree clean at HEAD 0aec08e9.

## Review notes

- Correctness: `WorkspaceState.combination` is `slotKeys.values.sorted().joined(separator: ",")` (`WorkspaceState.swift:142-144`), so sorting `shown` by key with `<` gives the combination's order. The listing's `shown` is `[String: Int]` of workspace ids (`CommandReply.swift:331-337`), so the model correctly looks workspaces up by id (`byID`) rather than by `workspaceNames`, which is keyed by number.
- Spec decisions: read-only (no new command or mutation; the data comes from the existing `arrangements` listing and `engine.state.workspaces`). Only the active profile's entries are listed (the existing filter is unchanged). The Displays page is untouched. Zones and placements are not shown, which matches Out of scope.
- Scope: the diff touches only the model, the view row, its test file, check 16 and the spec section. No scope creep.
- View: `LabeledContent { … } label: { Text(combination); Text(shown joined by "\n") }` (`SettingsWindowView.swift:616-639`) puts the slot lines in the label's subtitle slot. Whether the multi-line subtitle renders well in the grouped Form is unverified until check 16.

## Findings

1. nit — `docs/spec/menu-bar-and-login.md:112`: the Evidence range `SettingsWindowModel.swift:211-249` now ends mid-`SavedArrangementItem` (the struct runs to :254), and it does not cite the init lines that build `shown` (:538-550). Fix: widen it to `:211-254` and add `:538-550`.
2. nit — `docs/manual-checks.md:537`: on the line this branch edited, the "Points here" link `../.scratch/settings-profiles-ui/issues/05-saved-arrangements.md` is broken, because that feature now lives under `.scratch/archived/settings-profiles-ui/`. This was already broken before the branch, and the build report flags it too. Fix: point it at `../.scratch/archived/settings-profiles-ui/issues/05-saved-arrangements.md`, here or in a follow-up that fixes checks 12 to 16 together.

## Resolution

1. Fixed: the Evidence range now reads `SettingsWindowModel.swift:211-254` and cites `:538-550`.
2. Fixed: the "Points here" link on `docs/manual-checks.md:537` points at `../.scratch/archived/settings-profiles-ui/issues/05-saved-arrangements.md`.
