VERDICT: APPROVED

## Acceptance criteria

- [met] Test first, in the status menu model's tests: with `pessoal` active on `built-in,externo 01` and nothing saved, the menu shows the profile line and "Save arrangement"; with one saved, "Replace saved arrangement"; with no active profile, `No active profile` and the item disabled. — `Tests/KokoCoreTests/StatusMenuModelTests.swift` "with pessoal active and nothing saved the menu names the profile and offers Save Arrangement" (asserts `state.combination == "built-in,externo 01"`, no saved arrangement, items `.activeProfile(title: "Profile: pessoal (built-in,externo 01)")`, `.saveArrangement(title: "Save Arrangement", isEnabled: true)`, `.profiles`), "with the combination saved the item reads Replace Saved Arrangement", "with no active profile the line says so and Save Arrangement is disabled" (`isEnabled: false`). The tests use members that did not exist before `f7e80264` (`.activeProfile`, `.saveArrangement`, `.profiles`), so they could not compile, let alone pass, before the change. Tests and code landed in one commit, so the red run is the build's claim and git history cannot show it. Titles are title case ("Save Arrangement"), following `docs/spec/menu-bar-and-login.md:59` ("Item titles are in title case"). Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/StatusMenuModelTests.swift`.
- [met] Test first, in `Tests/KokoPlatformTests`: the menu item's action saves the arrangement as Issue 05's button does and announces it on the HUD. — `Tests/KokoPlatformTests/EngineArrangementTests.swift` "the menu's Save Arrangement writes what the window's Save writes and announces it on the HUD": it saves through `changeArrangement(.save)` (Issue 05's button path), removes the save, calls `saveArrangementFromMenu()`, and expects the same `state.json` content and `hud.announcements == ["Saved the arrangement of built-in,externo 01 in profile trabalho"]`. Two more tests cover a replace without asking and the refusal on an empty desk. `Engine.saveArrangementFromMenu` (`Sources/KokoPlatform/Engine/Engine+Menu.swift:15-22`) calls the same `arrangementReply(app:action:.save,…)` that `changeArrangement` (`Engine+Settings.swift:163-167`) calls. The view's button calls it (`Sources/KokoSpaces/StatusMenu.swift:71`). Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineArrangementTests.swift`.
- [not met] The menu and "Profiles…" are hand-checked (`docs/manual-checks.md`). — Owner-only: manual check 17 is written (`docs/manual-checks.md:567-595`, with steps for the profile line, Save, Replace, the lid closed, Profiles… and no active profile) but it says "**Last done:** never". It needs the person's Mac, an AW2724HF and the lid closed, so no agent can run it. This does not hold back APPROVED.
- [met] `docs/spec/` (the status menu's section) updated. — `docs/spec/menu-bar-and-login.md:70-76` adds "Then, after a separator, the active profile's items" (the line, Save/Replace Saved Arrangement and its HUD outcome, Profiles…, and that the menu follows the state, pointing to manual check 17). The evidence at `:80` names the new tests. `:86` lists Save Arrangement and Profiles… among the items that stay enabled while koko is untrusted. `:102` now places the unavailable hotkeys row after Profiles…. `:110` says Profiles… opens the Profiles page.
- [met] The typecheck check and the full suite pass. — I ran the typecheck (`swift build --build-tests && scripts/lint.sh`) under `relay timeout 540`: exit 0. The targeted test files pass (see Tests below). Running the full suite is the ship driver's job, once before delivery, so this review did not run it.

## Tests

My test verdict rests on six test files.

- Cited from relay records at this HEAD (3): `Tests/KokoCoreTests/StatusMenuModelTests.swift`, `Tests/KokoPlatformTests/EngineArrangementTests.swift`, `Tests/KokoPlatformTests/EngineMenuTests.swift`. Each passed at this tree, relay record: `scripts/test-file.sh <file>`, exit=0.
- Run by me (3). These are the other suites that read `StatusMenuModel.items`, so a change to the item list could break them:
  - `Tests/KokoCoreTests/OtherDisplayWorkspaceTests.swift`: 19 tests, exit 0.
  - `Tests/KokoCoreTests/DeleteTests.swift`: 9 tests, exit 0.
  - `Tests/KokoCoreTests/MainDisplayReadsTests.swift`: 5 tests, exit 0.
- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- The runner stopped no command at its bound (no exit 124).
- I also checked these by reading the code:
  - `resolveArrangement(.save)` produces exactly one message, so the HUD shows one line.
  - The core emits no `.announce` effect for a save, so nothing is announced twice.
  - `state.savedArrangement` is the active profile's arrangement for the connected combination, so "Replace" is keyed correctly.
  - Manual check 17 step 4 (lid closed) keeps `check17` active under the profile-choice rule (`WorkspaceState+ProfileChoice.swift`): either only `check17` matches, or two profiles match and the last one stays.

## Findings

1. nit — `docs/spec/permissions-and-setup.md:79`: this file still says "Rename…, Settings… and Quit stay enabled" while koko is not trusted. Save Arrangement and Profiles… now stay enabled too, and `docs/spec/menu-bar-and-login.md:86` already says so. Fix: add them to this sentence. It could also mention that a Save the Engine refuses while koko is untrusted is announced on the HUD.
2. nit — `docs/spec/menu-bar-and-login.md:80`: the section's Evidence names the new tests, but it does not cite the new code: `StatusMenuModel.swift` (the three items in `init`), `StatusMenu.swift:65-74` and `Engine+Menu.swift:15-22`. Its older line ranges (`StatusMenu.swift:44-73`) have also shifted. Fix: add the new code references and refresh the ranges.

## Resolution

- Finding 1 (nit, docs): fixed. `docs/spec/permissions-and-setup.md:79` now lists Rename…, Save Arrangement, Profiles…, Settings… and Quit as enabled while untrusted, and says a refused Save is announced on the HUD; its Evidence range is now `StatusMenu.swift:43-84`.
- Finding 2 (nit, docs): fixed. `docs/spec/menu-bar-and-login.md:80` Evidence now cites `StatusMenuModel.swift:66-76`, `:119-122`, `:258-264` (the profile items), `StatusMenu.swift:65-74`, `Engine+Menu.swift:15-22`, and the ranges this branch shifted are refreshed (`StatusMenuModel.swift:93-105`, `:207-209`, `:232-242`, `StatusMenu.swift:44-84`).
- Criterion 3 (manual check 17, owner-only): not fixable here; it needs the owner's Mac and the AW2724HF with the lid closed. It stays "Last done: never" in `docs/manual-checks.md`.
