VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: empty footer `VStack` in the workspace section | resolved | `Sources/KokoSpaces/SettingsWindowView.swift:359-371`: the footer computes `reason` and builds the `VStack` only when `reason != nil \|\| hint != nil`, so with an active profile and two displays the footer builder yields nothing. It compiles (typecheck exit 0). It is SwiftUI with no unit test, so the "no blank gap" part waits on manual check 15 step 1 (`docs/manual-checks.md:522`), which now expects exactly that. Owner-only. |
| 2 | minor: no model test that the pickers follow the active profile | resolved | `Tests/KokoCoreTests/SettingsWindowModelTests.swift:522-540` "the pickers follow the active profile's slots and preferences": `casa` (rule `sala`, prefers 2) and `trabalho` (rule `externo 01`, prefers 3 on `built-in`) give different `slots` and `preferredSlot` per active profile, so a model that ignored the active profile or read the wrong one's preferences would fail it. Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`. |
| 3 | nit: stale `SettingsWindowModel.swift` evidence ranges | resolved | `docs/spec/menu-bar-and-login.md:104` now cites `:232-261`, `:290-326`, `:429-443`. I compared endpoints with `main`: old `:219`/`:245`/`:274`/`:310`/`:408`/`:422` have the same text as new `:232`/`:261`/`:290`/`:326`/`:429`/`:443`. |

## Acceptance criteria re-checked

- [met] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `pessoal` active and a rule for `externo 01`, each workspace row offers None, `built-in` and `externo 01`, and shows the stored preference. — The fixes do not touch the projection (`SettingsWindowModel.swift:420-428`) or the existing test, and they add a per-profile case next to it. Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`.
- [not met] The picker is hand-checked (`docs/manual-checks.md`). — Owner-only: manual check 15 (with step 1's new footer expectation) needs the owner's Mac with the AW2724HF and still reads "Last done: never".
- [met] `docs/spec/` (the Settings window's section) updated. — The evidence ranges in `docs/spec/menu-bar-and-login.md:104` now point at their code (checked against `main`). The prose was not changed by the fixes.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exit 0, run here. The targeted test file of the fixes passed (relay record). The full suite is the ship driver's to run before delivery.

## Checks

- Typecheck: `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`: exit 0.
- Test files cited from relay records: 1 (`scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`, exit 0). Test files run here: 0. The fixes change no other source or test file (`git diff 6fcce068..HEAD` touches `SettingsWindowView.swift`, which no test drives, `SettingsWindowModelTests.swift`, `docs/manual-checks.md`, `docs/spec/menu-bar-and-login.md` and the review's Resolution).
- No command was stopped at its bound.
- Regressions and scope: no test was weakened or deleted. The footer still shows the disabled reason and the single-display hint when either one is set. No scope creep.

## Findings

1. nit — `docs/spec/menu-bar-and-login.md:104` (Evidence): the test names listed there do not include the new `SettingsWindowModelTests` case "the pickers follow the active profile's slots and preferences", although the paragraph says "The preference is kept per profile, so another active profile shows its own." Fix: add that test name to the evidence list after "with no active profile the workspace rows are disabled with their reason".
