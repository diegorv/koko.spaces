VERDICT: APPROVED

Reviewed `git diff main...HEAD` (218291e2, 42dcf951, 1fc180e1, cc2a4500) in the worktree.

## Acceptance criteria

- [met] In build mode with default bindings and either valid variant prompt open, ordinary configured hotkeys remain registered and the global Escape is released. — `HotkeyService.swift:84-89` passes `isNamingVariant` and `renamingVariant` to the same `NamePromptModel` the panel uses (`NamePromptController.swift:38`). The tests `Esc is not registered while the new variant prompt is open…` and `…while a variant's rename prompt is open…` wait for `.escape` to go and then assert `registry.registered == everyHotkey` (`EngineHotkeyTests.swift:578`, `:604`). Both pass at HEAD. With the fix reverted (my mutation), both fail at those lines and hit the time limit.
- [met] Cancel closes each prompt, preserves the variant names, selection, workspace and build display, and restores the Escape registration. A subsequent global Escape leaves build mode. — Both tests call the Engine cancel methods the Cancel button calls (`NamePromptView.swift:130-131`). They assert the flag is cleared, `state.desk == before.desk` (build display and shown workspace), `state.workspaces == before.workspaces` (variants and `activeVariant`), and that `.escape` is registered again. They then press the registered Esc through the fake and assert `desk.view == .normal`. The rename test also asserts names `["Variant 1", "stacked"]` and `activeVariant == 1`.
- [met] Removing a variant that invalidates an open rename restores Escape to the still-open build session. Attempting a rename with an invalid index leaves Escape available. — `Esc is registered again when deleting a variant closes its rename prompt, and stays after an invalid rename` opens rename 1 and waits for Esc to be released. It deletes variant 0 and checks that `.escape` comes back, `renamingVariant == nil`, the names are `["stacked"]` and the view is still `.building` (this relies on `Engine.swift:461-463`). Then `openRenameVariant(1)` with one variant opens nothing (the guard in `Engine+Variants.swift:59`), and a pressed Esc leaves build mode. The test fails with the fix reverted.
- [met] Existing workspace and template prompt, recording and trust controls retain their behavior. The spec distinguishes the fake-registry assertions from the physical-key check. — All 27 tests in `EngineHotkeyTests.swift` pass at HEAD, including the workspace and template prompt tests, the revocation test, the recording test and the deleted-workspace rename test. In `docs/spec/build-mode-and-templates.md:29`, the spec says the tests use a fake hotkey registry and lists what they check. It says the physical Esc reaching Cancel is in the view code only, and that no one has pressed Esc in either variant prompt by hand. The hand check is recorded as not done at `:31`.
- [not met] At owner sign-off, verify that a physical Escape cancels each focused prompt while the build panel stays open. The catalogue scenario below covers the neighboring Add flow through AX. It does not press Escape in either prompt. — Owner-only: this needs a physical keypress on the owner's Mac. The build report and the spec (`build-mode-and-templates.md:31`, "Hand check, not done") both say it has not been done. presets-01 was not run (it is a live AX scenario).

## Findings

1. minor — `docs/spec/send-and-hotkeys.md:203` ("Esc while building") still lists the prompts that keep Esc unregistered as "a new workspace, a rename, a template's name or a template's new name". This branch makes that list incomplete. The Evidence line (`:205`) also lacks the three new variant tests. Fix: add "New variant… or a variant's Rename…" to the list and cite the three new `EngineHotkeyTests` names at `:205`, as `build-mode-and-templates.md:19` now does.
2. nit — The diff shifts `HotkeyService.swift` by up to two more lines (`wanted(of:)` 80→81, `setBuildModeBindings` 121→123). The citations outside `build-mode-and-templates.md` were not updated: `docs/spec/workspaces.md:51`, `:109` and `docs/spec/send-and-hotkeys.md:58`, `:66`, `:82`, `:197`, `:205`, `:213`, `:221` (`:79-90`, `:118-128` and others). Most were already one line off on main. Fix: refresh those ranges along with finding 1.

## Checks run by this review

- `relay check-records`: no record of this tree, so I cited 0 test files from records and ran every one myself.
- Typecheck `swift build --build-tests && scripts/lint.sh` (under `relay timeout 540`): exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/EngineHotkeyTests.swift` (under `relay timeout 300`): exit 0, 27 tests passed, including the 3 new ones.
- Mutation: I removed the two variant arguments from `HotkeyService.wanted(of:)` and ran the same file again. Exit 1: all 3 new tests failed (time limit, and expectations at `:578`, `:604`, `:616`). I restored the file from a saved copy, and `git status` is clean. The new tests can fail.
- `bun test src/scenarios-test/presets.test.ts src/scenarios-test/scenario-list.test.ts` (in `e2e`, under `relay timeout 300`): exit 0, 36 passed. These files cite anchors in the changed spec. The diff changes no headings.
- My test verdict rests on 3 test files, all run by me: `Tests/KokoPlatformTests/EngineHotkeyTests.swift`, `e2e/src/scenarios-test/presets.test.ts` and `e2e/src/scenarios-test/scenario-list.test.ts`. I did not run `EngineVariantsTests` or `NamePromptModelTests`, because the diff does not touch the Engine variant code or `NamePromptModel`.
- No command was stopped at its bound (no exit 124).
- Not run: the full suite (the ship driver runs it) and the presets-01 live scenario.

## Scope

The source change is limited to the two arguments and the doc comment in `HotkeyService.swift`. The other changes are tests in `EngineHotkeyTests.swift` and the spec entry the Issue names. The reducer, the hotkey table and the Carbon code are untouched. There is no scope creep.

## Resolution

- Finding 1 (minor), fixed: `docs/spec/send-and-hotkeys.md:203` now lists New variant… and a variant's Rename… among the prompts that keep Esc unregistered, and the Evidence line at `:205` cites the three new `EngineHotkeyTests` variant tests.
- Finding 2 (nit, docs only), fixed: the `HotkeyService.swift` line ranges in `docs/spec/workspaces.md:51`, `:109`, `docs/spec/send-and-hotkeys.md:58`, `:66`, `:74`, `:82`, `:197`, `:205`, `:213`, `:221`, `docs/spec/build-mode-and-templates.md:23`, `:277` and `docs/spec/menu-bar-and-login.md:108` now match the file at HEAD.
